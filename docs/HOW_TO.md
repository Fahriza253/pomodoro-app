# Application Build Guide

This page provides a complete guide to building the application in a local development environment. The primary target is **Android**. This guide also covers secondary targets, namely **Linux desktop** and the creation of an _installer_ for **Windows**.

_Note: The iOS build configuration exists in the repository, but it is not covered in this document because it is not part of the primary local development workflow._

## Prerequisites

Before running commands in the terminal, ensure that the following components are available on your computer:

- **[Flutter SDK](https://docs.flutter.dev/get-started/install)** is installed, with a Dart SDK version that satisfies the constraints defined in the `pubspec.yaml` file.
- **Android Studio** or the **Android SDK** is installed and configured.
- **A physical device (phone)** or an **emulator** is ready to run the application.

Open a terminal in the _repository root_ (the main project directory), then verify your system setup by running:

```bash
flutter doctor
```

## Android: Build and Run

The following workflow is the most commonly used sequence for daily local development:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

### Important Considerations

- The `flutter run` command automatically detects connected physical devices or active emulators. If more than one device is available, Flutter prompts you to select one.
- `build_runner` is used to run _code generation_, including code generation for the Drift database.
- Run `build_runner` again whenever you make _schema changes_ to the database or any other code change that requires _code generation_.

## Linux Desktop

Support for the Linux desktop target is secondary. At present, system features such as OS _notifications_, _keep-screen-on_, and _Focus monitoring_ are not supported. In-app notifications rely solely on the _alert tone_.

### 1. Installing Audio Dependencies

On Debian or Ubuntu, install the following audio dependencies so that the _alert tone_ can function:

```bash
sudo apt install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
```

### 2. Build and Run

Use the following commands to build and run the application:

```bash
flutter build linux --debug
flutter run -d linux
```

The database file is stored in the following directory: `~/.local/share/com.dpzstudio.pomodoro_app/pomodoro.sqlite`

## Windows Installer

There are two methods for creating an _installer_ on the Windows platform:

1. **GitHub Actions (automated)**: uses the [Build Windows Release](https://www.google.com/search?q=../.github/workflows/windows-release.yml) workflow.
2. **Local build**: runs the _packaging_ process on your own local computer for testing purposes.

### Method 1: Automated Release via GitHub Actions

This workflow produces an _unsigned_ _installer_ for the _current-user_ scope, compatible with Windows 10 or later.

You **do not need to install the Visual C++ runtime** on the target computer, because the MSVC runtime DLLs for the release build are bundled directly with the executable (_app-local_).

#### Steps to retrieve the release package

1. Run the workflow from the **GitHub Actions** tab.
2. Download the artifact named `windows-release`.
3. Extract the downloaded ZIP file.
4. Run the `pomodoro_<version>_setup.exe` file.

> **Note:** The ZIP file contains the _installer_ file, not a _portable app_ folder. Artifacts on GitHub Actions are retained for **7 days**.

### Method 2: Local Windows Build

Make sure the [Flutter prerequisites for Windows](https://docs.flutter.dev/platform-integration/windows/setup) and [Inno Setup version 6.3 or later (6.x series)](https://jrsoftware.org/isdl.php) are installed.

Run the following script in **PowerShell** from the _repository root_:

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

The final _installer_ is located in the following directory: `build/windows/installer/pomodoro_<version>_setup.exe`

#### Version Format

The version number is derived from the _four-part Windows file version_. For example, version `1.2.0+3` in `pubspec.yaml` is converted to `1.2.0.3`, producing an _installer_ named `pomodoro_1.2.0.3_setup.exe`.

The installer script ([release.iss](https://www.google.com/search?q=../windows/installer/release.iss)) packages the entire Release x64 _bundle_, including Flutter assets, _plugin libraries_, and the MSVC runtime _app-local_.

### Installer Behavior and Special Considerations

- **Installation location**: by default, the application is installed to `%LOCALAPPDATA%\Programs\Pomodoro` without requiring administrator access.
- **Shortcuts and registration**: the installer automatically adds a shortcut to the Start Menu, provides an optional Desktop shortcut, and registers **Pomodoro** in the Windows _Installed Apps_ list.
- **Application updates**: running a new installer updates the existing installation.
- **Upgrade tip**: close the application before upgrading. Old _portable_ folders are not deleted automatically.
- **Identity and data**: the installed application shares the same identity and saved data as the _portable_ version when run by the same Windows user.
- **Uninstall process**: removes the application files and shortcuts, but **retains user data** that has been saved.
- **Testing**: avoid running the installed version and the _portable_ version at the same time.
- **Debug builds**: _debug_ versions are not bundled into the _installer_. The command `flutter build windows --debug` can still be used for local development, but it requires the Visual C++ debug runtime from Visual Studio. This runtime is not provided by the standard Visual C++ Redistributable and is not licensed by Microsoft for redistribution.

### Installer Testing (Smoke Check)

You can test on a clean Windows computer (without any Visual C++ components):

1. **Installation test**: run the installer as a _standard user_. Confirm that no administrator prompt appears and that the installation location matches the default.
2. **Launch test**: leave the Desktop shortcut option unchecked. Open **Pomodoro** from the Start Menu, then confirm that the _timer_ and saved data load correctly.
3. **Re-install test**: close the application, then run the installer again with the Desktop shortcut option checked. Confirm that the application remains registered as a single entry in Windows and that previous data is not lost.
4. **Uninstall test**: remove the application through _Windows Settings_. Confirm that all installation files and both shortcuts are deleted.
5. **Data verification test**: reinstall the application, then confirm that previously saved data is still present and intact.

## Final Verification (Sanity Check)

After a successful build or run, it is strongly recommended to perform the following code quality checks before creating a _pull request_ or _commit_:

```bash
flutter analyze
flutter test
```

## Optional: Short-Duration Debug Tag

For _manual QA_ purposes, you can enable a special _Debug Tag_ with a duration of 5 seconds. Please note that this feature is intended for testing only and is not meant for normal daily use.

```bash
flutter run --dart-define=DEBUG_SHORT_TAG=true
```
