# Build guide

Build and run the Pomodoro app on your machine. Android is the main target. This page also covers Linux desktop and building a Windows installer. The repo includes iOS project files; local iOS workflow is out of scope here.

## Prerequisites

You need:

- [Flutter SDK](https://docs.flutter.dev/get-started/install) with a Dart SDK that satisfies the constraints in `pubspec.yaml`
- Android Studio or the Android SDK
- A physical Android device or emulator

Open a terminal at the repository root and run:

```bash
flutter doctor
```

## Android: build and run

Typical daily loop:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

- `flutter run` uses a connected device or active emulator. With more than one target, Flutter asks you to pick one.
- `build_runner` runs code generation, including Drift.
- Run `build_runner` again after database schema changes or any edit that needs codegen.

## Linux desktop

Linux is a secondary target. OS notifications, keep-screen-on, and Focus mode are not available there. Alerts use the in-app alert tone only.

### Audio dependencies

On Debian or Ubuntu, install GStreamer so alert tones can play:

```bash
sudo apt install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
```

### Build and run

```bash
flutter build linux --debug
flutter run -d linux
```

SQLite database path: `~/.local/share/com.dpzstudio.pomodoro_app/pomodoro.sqlite`

## Windows installer

Two ways to produce an installer:

1. [Build Windows Release](../.github/workflows/windows-release.yml) on GitHub Actions
2. Local packaging on a Windows PC (for testing)

### GitHub Actions

The workflow builds an unsigned per-user installer for Windows 10 or later.

Target machines do not need a separate Visual C++ runtime install. Release builds ship MSVC runtime DLLs beside the executable (app-local).

1. Start the workflow from the GitHub Actions tab.
2. Download the `windows-release` artifact.
3. Extract the ZIP.
4. Run `pomodoro_<version>_setup.exe`.

The ZIP contains the installer, not a portable app directory. Artifacts are kept for 7 days.

### Local Windows build

Install the [Flutter Windows toolchain](https://docs.flutter.dev/platform-integration/windows/setup) and [Inno Setup 6.3 or later (6.x)](https://jrsoftware.org/isdl.php).

From the repository root in PowerShell:

```powershell
flutter pub get
dart run build_runner build
flutter analyze --fatal-infos --fatal-warnings
flutter build windows --release
# MSVC CRT app-local bundling: retrieves the latest Redist\MSVC\v*\x64\Microsoft.VC*.CRT version
# (skipping the empty v145 folder on VS 2026 runners), or VC\Tools\MSVC\*\bin\Hostx64\x64.
./windows/ci/bundle_msvc_runtime.ps1
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" windows/installer/release.iss
if ($LASTEXITCODE -ne 0) { throw "Installer compilation failed" }
```

Installer output: `build/windows/installer/pomodoro_<version>_setup.exe`

#### Version format

The installer uses the four-part Windows file version from `pubspec.yaml`. For example, `1.2.0+3` becomes `1.2.0.3`, so the file is named `pomodoro_1.2.0.3_setup.exe`.

[release.iss](../windows/installer/release.iss) packages the Release x64 bundle: Flutter assets, plugin libraries, and the app-local MSVC runtime.

### Installer behavior

- Default install path: `%LOCALAPPDATA%\Programs\Pomodoro` (no administrator rights).
- Creates a Start Menu shortcut, optional Desktop shortcut, and an Installed Apps entry for Pomodoro.
- A newer installer replaces the existing install.
- Close the app before upgrading. Leftover portable folders are not deleted automatically.
- For the same Windows user, the installed app shares app identity and data with a portable build.
- Uninstall removes program files and shortcuts; saved user data remains.
- Do not run the installed build and a portable build at the same time.
- The installer never includes debug builds. `flutter build windows --debug` still works for local dev but needs the Visual C++ debug runtime from Visual Studio. That runtime is not in the standard redistributable and is not licensed for redistribution.

### Installer smoke test

On a Windows PC without Visual C++ components:

1. Run the installer as a standard user. Expect no administrator prompt and the default install path.
2. Skip the Desktop shortcut, open Pomodoro from Start Menu, and confirm the timer and existing data load.
3. Close the app, run the installer again with the Desktop shortcut enabled. Windows should list one app; data should remain.
4. Uninstall from Windows Settings. Program files and both shortcuts should be gone.
5. Reinstall and confirm earlier data is still present.

## Before a commit or pull request

```bash
flutter analyze
flutter test
```

## Optional: short-duration debug Tag

For manual QA you can enable a 5-second Debug Tag. For testing only, not everyday use.

```bash
flutter run --dart-define=DEBUG_SHORT_TAG=true
```