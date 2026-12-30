<div align="center">

<img src="docs/assets/icon.png" width="128" alt="MyDock icon">

# MyDock

**A minimalist, local-first Dock manager for macOS.**

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black)
![Swift 6](https://img.shields.io/badge/Swift-6-orange)
![Version 0.1.0](https://img.shields.io/badge/version-0.1.0-lightgrey)

</div>

MyDock lets you keep several Docks for different kinds of work and switch between them. Use it to manage the native macOS Dock, or replace it with a custom Dock that holds apps, files, links and live widgets.

## Features

- **Profiles**: separate Docks, switched from the menu bar, with keyboard shortcuts, gestures or a Focus filter.
- **Custom Dock**: running apps, minimized windows, magnification, folders, auto-hide and side or bottom placement.
- **Appearance**: materials including Liquid Glass (macOS 26+), tint, border, shadow, spacing, indicators and shape presets.
- **35 widget families**: clock, timers, notes, calculator, system and network activity, calendar, reminders, weather, stocks, business metrics, AI usage and more.
- **Safety**: changes to the native Dock are snapshotted, verified and rolled back on error.
- **Privacy**: data stays on your Mac, credentials are kept in Keychain and excluded from backups.

## Install from source

MyDock has no published release yet. To build it you need Swift 6 and the macOS 26 SDK.

```sh
git clone https://github.com/nequs96/MyDock.git
cd MyDock
./BuildMyDock.sh
open build/MyDock.app
```

See [installation and signing](docs/INSTALLATION.md) and [uninstalling](docs/UNINSTALL.md).

## Permissions

Some features are optional and ask for access only when used, for example Accessibility for window controls. See [permissions](docs/PERMISSIONS.md).

## Status

MyDock is in development. Automated tests run on macOS, but several behaviours still need acceptance on real hardware and with live provider accounts. See [implementation status](docs/IMPLEMENTATION_STATUS.md).

## Documentation

- [Development](docs/DEVELOPMENT.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Backup format](docs/BACKUP_FORMAT.md)
- [Manual acceptance checks](docs/ACCEPTANCE_TESTS.md)
- [Feature matrix](docs/reference/FEATURE_MATRIX.md)
- [Support](docs/SUPPORT.md)

MyDock is an independent project with original code and branding, not affiliated with Apple.
