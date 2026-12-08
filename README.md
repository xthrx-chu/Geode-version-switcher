# Geode Version Switcher

GVS is a dynamic iOS framework intended to be embedded in the Geode iOS launcher. It provides two independent features:

- **Game Version Swapper** — imports user-provided Geometry Dash IPAs, tracks each build, and stages each validated `.app` bundle in the Geode-owned `geode/Applications/` directory.
- **Optional Save Swapper** — a separate, opt-in save-profile manager. It is disabled by default, requires explicit enablement and confirmation for every save switch, and creates a safety backup before replacing the supplied save directory.

**Release outputs:** `GVSCore.framework` and a standalone `GVSCore.dylib` (both iOS device arm64). The dylib release includes its Swift module metadata. Both are built from the same source and published with SHA-256 checksums. The repository does not build a Theos/`.deb` injection tweak.

## Game version storage

The host passes a Geode directory URL it owns. When that directory is `/geode`, GVS stages bundles at:

```text
/geode/Applications/
  2.209-<installation-id>.app/
  2.208-<installation-id>.app/
```

The framework validates IPA structure and extracts only the single `Payload/*.app` bundle. Unsafe paths and symlinks are rejected, existing bundles are never overwritten, and original IPA archives are retained with SHA-256 verification. Staging an app bundle does not itself install or launch it; the host must provide a supported iOS application launch/import route and satisfy signing, provisioning and sandbox rules.

Version selection and staging never change save data.

## Optional Save Swapper

Save Swapper is a distinct secondary feature. It starts **disabled** and is not called by game-version selection, IPA import, app staging or launch. The host supplies the exact save directory URL it owns. The user must enable Save Swapper and explicitly confirm each profile activation. Before activation, GVS copies the current save directory to `SaveSwapBackups/`, stages the selected profile, and performs a rollback-capable directory replacement.

Turning Save Swapper off does not change the currently active save. No automatic save switching occurs when changing Geometry Dash versions. The framework cannot access another app's sandbox unless the embedding host has legitimate access and supplies that URL.

## Launcher integration

Embed and sign `GVSCore.framework` in the Geode iOS launcher. Supply host-owned URLs:

```swift
let manager = try GVSVersionManager()
let appStore = GVSApplicationStore(geodeDirectoryURL: geodeDirectoryURL)
let saveSwapper = GVSSaveSwapper(rootURL: gvsSupportDirectoryURL)

let controller = GVSVersionManagerViewController(
    manager: manager,
    launchHandler: verifiedLaunchHandler,
    applicationStore: appStore,
    saveSwapper: saveSwapper,
    saveDirectoryURL: gameSaveDirectoryURL
)
```

The launch handler must use a supported Geode/LiveContainer API. GVS does not call private APIs, modify iOS installation databases, resign binaries, or bypass platform restrictions.

## Build and test

```sh
swift package resolve
swift build
swift test
xcodebuild -project GVSCore.xcodeproj -scheme GVSCore -configuration Release -destination 'generic/platform=iOS' BUILD_LIBRARY_FOR_DISTRIBUTION=YES CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions runs Swift tests, builds and verifies the iOS ARM64 framework and standalone dylib, uploads both build artifacts, and attaches both packages plus SHA-256 checksums to automatic prereleases from `main` and stable releases from `v*` tags.

## Compatibility

`GVSCompatibilityEngine` fails closed: a missing game/Geode rule is `unknown`, not compatible. Do not claim historical-version support without a reproducible test.

## Licensing

MIT License. Copyright (c) 2026 xthrx-chu. See [LICENSE](LICENSE). Third-party dependencies retain their own licences.
