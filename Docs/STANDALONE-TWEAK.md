# Standalone tweak

GVS is a standalone iOS tweak. Its source, framework, injection library, filter, and package are maintained in this repository. It does not require changes to the Geode source repository.

## Target

The tweak hooks the Geode launcher's RootViewController and adds a GD Versions button. It requires the fork's launcher classes and LiveContainer runtime; it does not depend on the guest app's bundle identifier remaining unchanged.

The launcher fork resolves guest application bundles from its Documents/Applications directory. GVS resolves that host Documents directory through LCPath.docPath, stages each version there as a separate app bundle, copies the existing LiveContainer metadata, and calls the fork's LCAppInfo executable preparation/signing routine before launch.

## Install

**Built-in Geode TweakLoader:**

1. Extract GVSCore.dylib from the standalone tweak ZIP.
2. Copy it into the Geode launcher's Documents/Tweaks directory.
3. Launch Geometry Dash once through Geode, then return to the launcher. The fork loads tweak dylibs in its hosted guest execution process; GVS hooks the shared RootViewController and adds the button when the launcher screen appears.

**ElleKit-compatible jailbreak:** install GVSCore-tweak-iOS-arm64.deb.

**TrollFools or another compatible app injector:** inject GVSCore.dylib into the Geode launcher app and use GVSCore.plist as the filter for com.geode.launcher.

The built-in TweakLoader does not use GVSCore.plist; the filter is included for other injectors.

## Runtime limits

Launching requires the fork's sandboxed LiveContainer runtime classes: RootViewController, Utils, LCPath, LCUtils, and LCAppInfo. GVS delegates executable preparation and signing to the fork's existing LCAppInfo implementation and uses the launcher's current signing credentials. It does not bypass code signing.

If the required runtime is unavailable, GVS still allows IPA inspection and staging but disables launching. Direct-install mode is not treated as a supported version-switching route.

Save Swapper remains independent and disabled by default. The injected UI exposes it only when the host provides a dedicated save directory containing the expected Geometry Dash save files without unrelated files. If that safe directory cannot be resolved, Save Swapper remains available through the framework API for a host that can supply the exact directory.

## Repository boundary

All GVS source, injection metadata, packaging, and release automation live in xthrx-chu/Geode-version-switcher. No files in xthrx-chu/Geode-ios-launcher-GSV are modified.
