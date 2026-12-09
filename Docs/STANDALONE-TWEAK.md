# Standalone tweak

GVS is built in its own repository and injects into the Geode launcher without changing the Geode source repository.

## Target

The tweak filter targets the Geode launcher bundle identifier, \`com.geode.launcher\`. It hooks the launcher's \`RootViewController\` and adds a **GD Versions** button. It deliberately ignores other processes, including Geometry Dash.

The launcher fork resolves guest application bundles from its Documents \`Applications/\` directory. GVS uses that same host-owned directory and stages each version as a separate \`.app\` bundle. It copies the existing LiveContainer metadata so the selected version reuses the existing Geometry Dash data container.

## Install

- **ElleKit-compatible jailbreak:** install \`GVSCore-tweak-iOS-arm64.deb\`.
- **TrollFools or another app injector:** inject \`GVSCore.dylib\` into the Geode launcher app. Keep the filter set to \`com.geode.launcher\`.

Do not place this launcher tweak in Geode's \`Documents/Tweaks\` folder. The fork's built-in TweakLoader loads that folder into the guest application process, not the launcher process.

## Runtime limits

Launching requires the fork's sandboxed LiveContainer runtime classes (\`Utils\`, \`LCPath\`, \`LCUtils\`, and \`LCAppInfo\`). If those classes or the supported launch route are unavailable, GVS still allows IPA inspection and staging but does not pretend that launch succeeded. Direct-install mode is not treated as a supported version-switching route.

Save Swapper remains independent and disabled by default. The injected UI exposes it only when the host provides a dedicated save directory containing the expected Geometry Dash save files without unrelated files. If that safe directory cannot be resolved, Save Swapper remains available through the framework API for a host that can supply the exact directory.

## Repository boundary

All GVS source, injection metadata, packaging, and release automation live in \`xthrx-chu/Geode-version-switcher\`. No files in \`xthrx-chu/Geode-ios-launcher-GSV\` are modified.