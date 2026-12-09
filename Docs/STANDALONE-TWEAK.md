# Standalone tweak

GVS is a standalone iOS framework and tweak. Its source, framework, injection library, filter, package, and IPA assembly workflow are maintained in this repository. The official Geode source repository is used only as a release input and is never modified.

## Target

The injected framework hooks the official Geode launcher's `RootViewController` and adds a GD Versions button. It uses the official launcher's `Utils`, `LCPath`, `LCUtils`, `LCAppInfo`, and `GCSharedUtils` runtime interfaces.

The official IPA is repackaged with the app bundle identifier `com.xthrx.geode-version-switcher`. GVS is loaded by an `LC_LOAD_DYLIB` entry in the launcher executable and resides at `Frameworks/GVSCore.framework`.

## Install

**Injected IPA (recommended):**

1. Download the injected IPA from the latest GVS release.
2. Import it into LiveContainer.
3. Allow LiveContainer to re-sign the modified app.
4. Launch Geode Version Switcher and open GD Versions.

The IPA is unsigned because modifying the executable and bundle metadata invalidates the upstream signature. It is not intended for direct installation without signing.

**ElleKit-compatible jailbreak:** install GVSCore-tweak-iOS-arm64.deb.

**TrollFools or another compatible injector:** inject GVSCore.dylib into the renamed launcher app and use GVSCore.plist as the filter for `com.xthrx.geode-version-switcher`.

## Runtime limits

Launching requires the official launcher's sandboxed LiveContainer runtime classes and selectors. GVS delegates executable preparation and signing to the official `LCAppInfo` implementation and uses the launcher's current signing credentials. It does not bypass code signing.

If the required runtime is unavailable, GVS still allows IPA inspection and staging but disables launching. Direct-install mode is not treated as a supported version-switching route.

Save Swapper remains independent and disabled by default. The injected UI exposes it when the host can identify both expected Geometry Dash save files. Profile creation and activation touch only `CCGameManager.dat` and `CCLocalLevels.dat`, preserve unrelated files, and back up both saves before replacement.

## Repository boundary

All GVS source, injection metadata, packaging, and release automation live in `xthrx-chu/Geode-version-switcher`. No files in `geode-sdk/ios-launcher` or `xthrx-chu/Geode-ios-launcher-GSV` are modified.
