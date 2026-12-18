<p align="center">
  <img src="docs/icon.png" width="128" alt="Perch icon">
</p>

<h1 align="center">Perch</h1>

<p align="center">
  Dynamic Island for your MacBook notch: now playing, calendar, file shelf and
  timer in a small, private macOS app.
</p>

<p align="center">
  <a href="#türkçe">Türkçe</a>
</p>

<p align="center">
  <img src="docs/screenshot.png" width="600" alt="Perch panel">
</p>

## Features

- **Now playing:** cover, title, seek bar and controls for whatever macOS
  reports as playing: Spotify, Apple Music, YouTube in a browser and others.
- **Calendar:** the next seven days and their events.
- **Shelf:** drop files on the notch, then drag them out again or send them
  with AirDrop. Files are never copied.
- **Timer:** one click for 1 to 45 minutes, with the remaining time shown next
  to the notch.
- **System:** CPU, memory, disk and battery.
- **Stays out of the way:** a switch in the panel keeps the notch at its
  physical size in apps with long menus. Google Chrome is preset.
- **English and Turkish**, following the language of your Mac.

## Requirements

- A MacBook with a notch
- macOS 14 Sonoma or later
- Xcode 16 or later to build

Perch was developed and checked on macOS 27.3 with an M5 Pro MacBook Pro.

## Build and install

```sh
git clone https://github.com/br9/Perch.git
cd Perch
Scripts/build.sh            # builds build/Perch.app
Scripts/build.sh install    # also copies it to /Applications and launches it
```

The build is signed with the first code signing identity in your keychain, or
ad hoc if there is none. With ad hoc signing macOS may ask for permissions
again after each build.

## Privacy

Perch has no network access, and macOS enforces that rather than the code
merely promising it:

| Process | Job | Isolation |
| --- | --- | --- |
| `Perch` | Interface | App Sandbox without the network entitlement |
| `PerchMedia` | Now playing | Own sandbox profile: no network, no file writes, no reading `/Users`, may launch only `/usr/bin/perl` |
| `PerchRuler` | Menu bar measurements | No sandbox: macOS 27 refuses Accessibility requests from sandboxed processes. Reads only the frames of menu items |

Perch stores only which apps keep the notch small and whether it has run
before. Permissions are optional:

- **Calendar**, to show your events.
- **Accessibility**, to measure how close menus come to the notch. Only the
  position of menu items is read, never their names. Without it, use the
  per-app switch.

## How now playing works

Since macOS 15.4 only processes signed by Apple may read now-playing
information. `PerchMedia` therefore loads a small library
([`Bridge/media.m`](Bridge/media.m)) into the system's `/usr/bin/perl`, which
listens for MediaRemote notifications and passes each change on as a line of
JSON.

> [!NOTE]
> MediaRemote is a private framework. A macOS update can break this feature,
> and it rules out the Mac App Store.

## Project layout

```
Sources/
  Perch/
    App/          Entry point
    Notch/        Window, layout, tabs and menu bar space
    Media/        Now-playing model and player
    Home/         Home tab and calendar
    Shelf/  Countdown/  System/  Settings/
    Shared/       Reusable controls
  PerchMedia/     XPC service: now playing
  PerchRuler/     XPC service: menu bar measurements
  HelperAPI/      XPC protocols and sandbox helper
Bridge/           Library loaded into perl
Resources/        Info.plists, entitlements, icon, translations
Scripts/          build.sh, make_icon.swift
```

English text in the source is the translation key. To add a language, copy
`Resources/tr.lproj`, translate the values, then add the language to
`CFBundleLocalizations` in `Resources/Info.plist` and to `Scripts/build.sh`.

## License

[MIT](LICENSE)

Perch is not affiliated with Apple. Dynamic Island is a trademark of Apple Inc.

---

## Türkçe

Perch, MacBook çentiğini iPhone'daki Dynamic Island gibi kullanışlı hâle
getiren küçük bir macOS uygulamasıdır. Çalan medyayı (Spotify, Apple Music, tarayıcıdaki YouTube…),
takvimini, bir dosya rafını, zamanlayıcıyı ve sistem durumunu gösterir.

- Derlemek ve kurmak için: `Scripts/build.sh install`
- Dil, Mac'in diline göre Türkçe ya da İngilizce olur.
- İnternet erişimi yoktur; bunu macOS'in yalıtımı sağlar.
- Menüsü uzun uygulamalarda panelin sağ altındaki anahtarla çentik küçük
  tutulabilir.
- Çalan medya bilgisi Apple'ın resmî olarak açmadığı bir yoldan okunur; bir
  macOS güncellemesi bu özelliği bozabilir.

Ayrıntılar yukarıdaki İngilizce bölümde.
