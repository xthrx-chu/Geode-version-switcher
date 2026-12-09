# Geode Version Switcher

GVS is a standalone iOS tweak and framework for the Geode iOS launcher. Its source, injection hook, framework, dylib, and package are maintained in this repository; it does not require changes to the Geode source repository.

## Features

- **Game Version Swapper** — imports user-provided Geometry Dash IPAs, validates their archive structure and executable, stores each source with a SHA-256 digest, and stages each version as a separate app bundle in the Geode launcher's Documents/Applications directory.
- **Launcher interface** — hooks the fork's RootViewController and adds a GD Versions button without modifying the Geode source.
- **Native launch adapter** — uses the fork's existing LiveContainer runtime and LCAppInfo metadata to select, prepare, sign, and launch a staged version. It fails closed if the required runtime is unavailable.
- **Optional Save Swapper** — a separate profile manager, disabled by default, requiring explicit enablement and confirmation for every activation. It backs up the current save before replacing it.

## Release outputs

GitHub Actions builds and publishes:

- GVSCore.framework — iOS device arm64 framework.
- GVSCore.dylib — standalone iOS device arm64 injection library.
- GVSCore-tweak-iOS-arm64.deb — ElleKit-compatible tweak package targeting com.geode.launcher.
- GVSCore-tweak-iOS-arm64.zip — raw dylib, injection filter, and installation instructions.
- SHA-256 checksums for release packages.

The framework and injected dylib are built from the same source.

## Geode storage and launch

The Geode launcher fork resolves guest application bundles from its Documents/Applications directory. GVS stages versions there using a unique folder name:

    Documents/
      Applications/
        2.209-<installation-id>.app/
        2.208-<installation-id>.app/

The tweak copies the existing Geometry Dash LiveContainer metadata and invokes the fork's LCAppInfo preparation/signing routine before launch, so versions use the existing game data container. Version selection and staging do not switch save data.

## Install

**Built-in Geode TweakLoader (recommended for this fork):**

1. Extract GVSCore.dylib from the standalone tweak ZIP.
2. Copy it into the Geode launcher's Documents/Tweaks directory.
3. Launch Geometry Dash once through Geode, then return to the launcher. The fork loads tweak dylibs in its hosted guest execution process; GVS uses the shared process to hook RootViewController and adds the button when the launcher screen appears.

**ElleKit-compatible jailbreak:** install GVSCore-tweak-iOS-arm64.deb.

**TrollFools or another compatible injector:** inject GVSCore.dylib into the Geode launcher app and use GVSCore.plist as the filter for com.geode.launcher.

The tweak uses LCPath docPath to access Geode's host Documents directory even after the guest game's home directory is selected.

## Optional Save Swapper

Save Swapper is independent from version management. It starts disabled and is never called by IPA import, version selection, staging, or launch. Users must enable it and confirm every activation. A backup is created before replacement, and failed replacements are rolled back.

The injected launcher UI exposes Save Swapper only when it can identify a dedicated directory containing the expected Geometry Dash save files without unrelated files. If that directory cannot be safely resolved, the UI does not guess or replace a broader application directory. A host that knows the exact save directory can use the framework API directly.

## Build and test

    swift package resolve
    swift build
    swift test
    xcodebuild -project GVSCore.xcodeproj -scheme GVSCore -configuration Release -destination 'generic/platform=iOS' BUILD_LIBRARY_FOR_DISTRIBUTION=YES CODE_SIGNING_ALLOWED=NO build

GitHub Actions runs Swift tests, builds and verifies the iOS ARM64 framework and dylib, packages the standalone tweak, uploads build artifacts, and publishes automatic prereleases from main and stable releases from v* tags.

## Compatibility

GVSCompatibilityEngine fails closed: a missing game/Geode rule is unknown, not compatible. Do not claim historical-version support without a reproducible test.

## Licensing

MIT License. Copyright (c) 2026 xthrx-chu. See LICENSE. Third-party dependencies retain their own licences.
