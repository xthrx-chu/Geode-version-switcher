# Standalone tweak

GVS is a standalone iOS tweak. Its source, framework, injection library, filter, and package are maintained in this repository. It does not require changes to the Geode source repository.

## Target

The tweak filter targets the Geode launcher bundle identifier, com.geode.launcher. It hooks the launcher's RootViewController and adds a GD Versions button. It ignores other processes, including the Geometry Dash guest process.

The launcher fork resolves guest application bundles from its Documents/Applications directory. GVS stages each version there as a separate app bundle. It copies the existing LiveContainer metadata and calls the fork's LCAppInfo executable preparation and signing routine before launch, allowing versions to reuse the existing Geometry Dash data container.

## Install

- ElleKit-compatible jailbreak: install GVSCore-tweak-iOS-arm64.deb.
- TrollFools or another compatible app injector: inject GVSCore.dylib into the Geode launcher app and use GVSCore.plist as the filter for com.geode.launcher.

Do not place this launcher tweak in Geode's Documents/Tweaks folder. The fork's built-in TweakLoader loads that folder into the guest application process, not the launcher process.

## Runtime limits

Launching requires the fork's sandboxed LiveContainer runtime classes: Utils, LCPath, LCUtils, and LCAppInfo. GVS delegates executable preparation and signing to the fork's existing LCAppInfo implementation and uses the launcher's current signing credentials. It does not bypass code signing.

If the required runtime is unavailable, GVS still allows IPA inspection and staging but disables launching. Direct-install mode is not treated as a supported version-switching route.

Save Swapper remains independent and disabled by default. The injected UI exposes it only when the host provides a dedicated save directory containing the expected Geometry Dash save files without unrelated files. If that safe directory cannot be resolved, Save Swapper remains available through the framework API for a host that can supply the exact directory.

## Repository boundary

All GVS source, injection metadata, packaging, and release automation live in xthrx-chu/Geode-version-switcher. No files in xthrx-chu/Geode-ios-launcher-GSV are modified.
