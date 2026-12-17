// Loaded into /usr/bin/perl: since macOS 15.4 only Apple-signed processes may read
// now-playing information. Writes each change to stdout as one line of JSON and reads
// commands from stdin: "toggle", "next", "previous", "seek <seconds>".
#import <AppKit/AppKit.h>
#import <dlfcn.h>
#import <objc/message.h>

typedef void (*Register)(dispatch_queue_t);
typedef void (*GetInfo)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*GetPlaying)(dispatch_queue_t, void (^)(Boolean));
typedef void (*GetPID)(dispatch_queue_t, void (^)(int));
typedef Boolean (*SendCommand)(int, CFDictionaryRef);
typedef void (*SetElapsed)(double);

static GetInfo getInfo;
static GetPlaying getPlaying;
static GetPID getPID;
static NSUInteger lastArtworkHash;
static NSUInteger generation;
static NSString *lastTitle;

static id infoValue(NSDictionary *info, NSString *key) {
    return info[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:key]];
}

/// Live streams have an infinite duration, which JSON cannot carry.
static NSNumber *finite(NSNumber *value) {
    return value && isfinite(value.doubleValue) ? value : @0;
}

static void emit(NSDictionary *info, BOOL playing, int pid, NSData *artwork) {
    NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
    NSMutableDictionary *line = [@{
        @"title": infoValue(info, @"Title") ?: @"",
        @"artist": infoValue(info, @"Artist") ?: @"",
        @"duration": finite(infoValue(info, @"Duration")),
        @"elapsed": finite(infoValue(info, @"ElapsedTime")),
        @"playing": @(playing),
        @"app": app.bundleIdentifier ?: @"",
    } mutableCopy];
    NSDate *timestamp = infoValue(info, @"Timestamp");
    line[@"timestamp"] = @((timestamp ?: NSDate.date).timeIntervalSince1970);
    line[@"hasArtwork"] = artwork.length ? @YES : @NO;
    // Artwork is large; send it only when it changes.
    NSUInteger hash = artwork.hash ^ artwork.length;
    if (artwork.length && hash != lastArtworkHash) line[@"artwork"] = [artwork base64EncodedStringWithOptions:0];
    lastArtworkHash = artwork.length ? hash : 0;

    NSMutableData *data = [[NSJSONSerialization dataWithJSONObject:line options:0 error:nil] mutableCopy];
    [data appendBytes:"\n" length:1];
    [NSFileHandle.fileHandleWithStandardOutput writeData:data];
}

static void fetchArtwork(void (^completion)(NSData *)) {
    Class request = NSClassFromString(@"MRNowPlayingRequest");
    SEL pathSelector = NSSelectorFromString(@"localNowPlayingPlayerPath");
    SEL initSelector = NSSelectorFromString(@"initWithPlayerPath:");
    SEL artworkSelector = NSSelectorFromString(@"requestNowPlayingItemArtworkOnQueue:completion:");
    id path = [request respondsToSelector:pathSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(request, pathSelector) : nil;
    if (!path || ![request instancesRespondToSelector:initSelector]
        || ![request instancesRespondToSelector:artworkSelector]) return completion(nil);
    __block id instance = ((id (*)(id, SEL, id))objc_msgSend)([request alloc], initSelector, path);
    ((void (*)(id, SEL, id, id))objc_msgSend)(instance, artworkSelector, dispatch_get_main_queue(), ^(id artwork, NSError *error) {
        SEL data = NSSelectorFromString(@"imageData");
        completion([artwork respondsToSelector:data] ? ((id (*)(id, SEL))objc_msgSend)(artwork, data) : nil);
        instance = nil;
    });
}

static void refresh(void) {
    // One track change produces several notifications in a row.
    NSUInteger current = ++generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (current != generation) return;
        getInfo(dispatch_get_main_queue(), ^(CFDictionaryRef raw) {
            NSDictionary *info = [(__bridge NSDictionary *)raw copy] ?: @{};
            getPlaying(dispatch_get_main_queue(), ^(Boolean playing) {
                getPID(dispatch_get_main_queue(), ^(int pid) {
                    fetchArtwork(^(NSData *artwork) { emit(info, playing, pid, artwork); });
                });
                // The artwork of a new track can arrive after its other details.
                NSString *title = infoValue(info, @"Title") ?: @"";
                if (![title isEqual:lastTitle]) {
                    lastTitle = title;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1500 * NSEC_PER_MSEC),
                                   dispatch_get_main_queue(), ^{ refresh(); });
                }
            });
        });
    });
}

__attribute__((visibility("default"))) void perch_media(void) {
    @autoreleasepool {
        void *remote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW);
        Register registerForNotifications = dlsym(remote, "MRMediaRemoteRegisterForNowPlayingNotifications");
        SendCommand sendCommand = dlsym(remote, "MRMediaRemoteSendCommand");
        SetElapsed setElapsed = dlsym(remote, "MRMediaRemoteSetElapsedTime");
        getInfo = dlsym(remote, "MRMediaRemoteGetNowPlayingInfo");
        getPlaying = dlsym(remote, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
        getPID = dlsym(remote, "MRMediaRemoteGetNowPlayingApplicationPID");
        if (!registerForNotifications || !sendCommand || !setElapsed || !getInfo || !getPlaying || !getPID) {
            fprintf(stderr, "MediaRemote functions not found\n");
            exit(1);
        }
        for (NSString *name in @[@"InfoDidChange", @"ApplicationIsPlayingDidChange", @"ApplicationDidChange"]) {
            [NSNotificationCenter.defaultCenter
                addObserverForName:[NSString stringWithFormat:@"kMRMediaRemoteNowPlaying%@Notification", name]
                object:nil queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *note) { refresh(); }];
        }
        registerForNotifications(dispatch_get_main_queue());
        refresh();

        NSFileHandle.fileHandleWithStandardInput.readabilityHandler = ^(NSFileHandle *handle) {
            NSData *data = handle.availableData;
            if (!data.length) exit(0);
            NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            for (NSString *command in [text componentsSeparatedByString:@"\n"]) {
                if ([command isEqual:@"toggle"]) sendCommand(2, NULL);
                else if ([command isEqual:@"next"]) sendCommand(4, NULL);
                else if ([command isEqual:@"previous"]) sendCommand(5, NULL);
                else if ([command hasPrefix:@"seek "]) setElapsed([command substringFromIndex:5].doubleValue);
            }
        };
        CFRunLoopRun();
    }
}
