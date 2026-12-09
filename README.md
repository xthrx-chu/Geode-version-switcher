# Geode Version Switcher

GVS is a standalone iOS framework and injection package for the official Geode iOS launcher. All GVS implementation, packaging, and injection work is maintained here; the upstream Geode repository is used only as a release source and is never modified.

## Features

- **Game Version Swapper** — imports user-provided Geometry Dash IPAs, validates their archive structure and arm64 executable, stores each source with a SHA-256 digest, and stages each version as a separate app bundle in the Geode launcher's Applications directory.
- **Separate launcher interfaces** — adds independent **Geode Version Switcher** and **Geode Save Switcher** entries to **Settings → Advanced** without modifying the Geode repository.
- **Native launch adapter** — uses the official launcher's LiveContainer runtime APIs to select, prepare, sign, and launch a staged version. It fails closed if the expected runtime API is unavailable.
- **Geode Save Switcher** — a dedicated Advanced-settings screen for named profiles, manual backups, restore, rename, delete, and ZIP import/export. It is disabled by default, requires confirmation for every activation, and is independent of game-version selection.

## Release versioning

Releases use semantic version tags in `MAJOR.MINOR.PATCH` form (`vMAJOR.MINOR.PATCH`).

- The `MAJOR.MINOR` baseline comes from the `Version:` field in `DEBIAN/control` (currently `0.1.0`).
- Builds from `main` use the GitHub Actions run number as the patch component, producing tags such as `v0.1.123`.
- A pushed `vMAJOR.MINOR.PATCH` tag is published with that exact version as a stable release.
- The generated Debian package version matches the release version.

To bump the major or minor version, update the baseline `Version:` in `DEBIAN/control`; the workflow supplies the patch number for main builds.

## Official Geode IPA build

GitHub Actions downloads the latest stable IPA asset from [geode-sdk/ios-launcher](https://github.com/geode-sdk/ios-launcher/releases/latest) on each non-PR release build. It verifies the official bundle identifier and arm64 executable, embeds `GVSCore.framework`, adds a Mach-O `LC_LOAD_DYLIB` entry to the Geode launcher executable, and changes the app bundle identifier to:

```
com.xthrx.geode-version-switcher
```

The upstream repository is not forked, committed to, or modified by this workflow. If the latest stable official release does not contain exactly one compatible IPA asset, the injection job fails instead of substituting another build.

The resulting IPA is unsigned for import into LiveContainer. Modifying the executable and bundle metadata invalidates the upstream signature; LiveContainer must re-sign the app when importing it. The IPA is not intended for direct installation without signing.

## Release outputs

GitHub Actions builds and publishes:

- **GVS-Geode-<release>-<version>.ipa** — official Geode launcher with GVSCore.framework embedded and loaded at startup, bundle ID `com.xthrx.geode-version-switcher`.
- **GVSCore.framework** — iOS device arm64 framework.
- **GVSCore.dylib** — standalone iOS device arm64 injection library.
- **GVSCore-tweak-iOS-arm64.deb** — rootless ElleKit package targeting the renamed launcher bundle.
- **GVSCore-tweak-iOS-arm64.zip** — raw dylib, injection filter, and installation instructions.
- SHA-256 checksums for release packages.

The framework and injected dylib are built from the same source.

## Geode storage and launch

The launcher runtime resolves guest application bundles from its Applications directory. GVS stages imported versions there using unique folder names:

```
Documents/
  Applications/
    2.209-<installation-id>.app/
    2.208-<installation-id>.app/
```

The native adapter copies the existing Geometry Dash LiveContainer metadata and invokes the launcher's application preparation/signing routine before launch, so versions use the existing game data container. Version selection and staging do not switch save data.

## Install

1. Download the injected `.ipa` from the latest GVS release.
2. Import it into LiveContainer.
3. Let LiveContainer sign the modified app during import.
4. Launch the renamed Geode app and open **GD Versions**.

The standalone framework and dylib are also published for manual integration or compatible injection workflows. The standalone tweak filter targets `com.xthrx.geode-version-switcher`.

## Geode Save Switcher

Open **Settings → Advanced → Geode Save Switcher**. This is a separate interface from Geode Version Switcher. Create profiles from the current save, import/export profiles as ZIP archives, rename/delete profiles, create manual backups, and restore backups. Save switching is disabled by default; enable it explicitly and confirm every profile switch or restore. Each operation first backs up the current save.

Only `CCGameManager.dat` and `CCLocalLevels.dat` are replaced. Unrelated files are preserved. ZIP imports are restricted to exactly those two regular files and bounded to 128 MiB per file / 256 MiB total. Game-version import, selection, staging and launch never call the Save Switcher.

## Build and test

```sh
swift package resolve
swift build
swift test
xcodebuild -project GVSCore.xcodeproj -scheme GVSCore -configuration Release -destination 'generic/platform=iOS' BUILD_LIBRARY_FOR_DISTRIBUTION=YES CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions runs Swift tests, builds and verifies the iOS arm64 framework and dylib, packages the standalone tweak, fetches the latest stable official Geode IPA, injects the framework, validates the resulting IPA, uploads build artifacts, and publishes automatic prereleases from `main` and stable releases from `v*` tags.

## Compatibility

The native adapter checks the expected official Geode/LiveContainer runtime classes and selectors before enabling launch. GVSCompatibilityEngine fails closed: a missing game/Geode rule is unknown, not compatible. Do not claim historical-version support without a reproducible test.

## Licensing

MIT License. Copyright (c) 2026 xthrx-chu. See LICENSE. Third-party dependencies retain their own licences.
