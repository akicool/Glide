<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/icon-dark.png">
    <img src="docs/icon-light.png" width="128" alt="Glide icon: three slanted bars">
  </picture>
</p>

<h1 align="center">Glide</h1>

<p align="center">Switch macOS apps with two or three fingers on the trackpad.</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/demo-dark.gif">
    <img src="docs/demo-light.gif" width="600" alt="Two fingers slide right on a MacBook trackpad: the app switcher opens, the selection moves along, and lifting the fingers opens the chosen app. A three-finger tap then goes back to the first app.">
  </picture>
</p>

Glide opens the app switcher from the trackpad, without taking over the three- and four-finger swipes macOS uses.

| Gesture | What it does |
|---|---|
| Tap with three fingers | Goes straight to the previous app |
| Slide two fingers left or right | Opens the app switcher and moves through it. Lift to select, add a third finger to cancel |

<p align="center"><img src="docs/settings.png" width="460" alt="Glide settings window"></p>

## Features

- **Stays out of the way.** By default a slide counts only if it starts in the top third of the trackpad, so sideways scrolling and swipe-to-go-back keep working below it. You can switch to the whole trackpad, which replaces both.
- **Two panels to choose from.** Use the system app switcher, or Glide's own panel, which appears at once.
- **Speed that scales.** The more apps are open, the less travel each one takes. A slider sets the overall speed.
- **Haptic feedback** on every step: off, weak, medium or strong.
- **Exclusions.** Turn the slide off in apps that need two-finger swipes themselves, including launchers that float above other windows.
- **Live preview** of your fingers in the settings window.
- Runs from the menu bar, with an optional Dock icon and launch at login.

The interface is in English and Russian. It follows the macOS language, or you can pick one in the settings.

## Install

1. Download the DMG from the [latest release](https://github.com/akicool/Glide/releases/latest) and drag Glide to Applications.
2. Open Glide. It is not notarized by Apple, so macOS blocks it the first time. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.
3. Allow Glide in **System Settings → Privacy & Security → Accessibility**. It needs this to send Cmd+Tab and to hold back scrolling while you slide.

Glide needs macOS 13 or later. It has been used only on an Apple silicon MacBook with macOS 27.2; the Intel version is included but has not been tried on an Intel Mac.

### Build from source

You need Xcode 26 or later (for the Icon Composer icon).

```bash
git clone https://github.com/akicool/Glide.git
cd Glide
./build.sh --install
open /Applications/Glide.app
```

### Access stops working after an update

The app is signed ad hoc, so macOS treats every version as a new app. Remove Glide from the Accessibility list with **−**, then add it again with **+**. Turning the switch off and on is not enough.

Don't paste an icon into Finder's Get Info window either: that breaks the signature, and macOS then refuses access. Edit `Assets/AppIcon.icon` in Icon Composer and rebuild.

## How it works

- Finger positions come from Apple's private `MultitouchSupport` framework, loaded at run time. This rules out the Mac App Store, and a macOS update may break it.
- `GestureCore` turns those positions into actions. It makes no system calls, so it is covered by unit tests with simulated finger movement.
- With the system panel, the actions become synthetic Cmd+Tab key presses. macOS waits a moment before drawing the switcher, so Glide ignores movement for the first 0.2 s to keep the selection from running ahead. [Touch-Tab](https://github.com/ris58h/Touch-Tab) handles the delay in a similar way.
- Glide's own panel has nothing to wait for: it draws the running apps in most-recently-used order and activates the chosen one itself.

## Development

```bash
swift test      # gesture tests
./build.sh      # builds build/Glide.app
./dmg/make.sh   # builds build/Glide-<version>.dmg (needs create-dmg)
```

To check that the trackpad is being read, without sending any keys:

```bash
build/Glide.app/Contents/MacOS/Glide --probe 10
```

## License

[MIT](LICENSE)
