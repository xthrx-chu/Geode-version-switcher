# Geode launcher integration

GVS is shipped as `GVSCore.framework`, not as an injected Theos tweak. Embed and sign the framework in the Geode iOS launcher target.

## Game version manager

1. Construct `GVSVersionManager`.
2. Supply a URL for the Geode data directory owned by the launcher.
3. Construct `GVSApplicationStore(geodeDirectoryURL:)`.
4. Present `GVSVersionManagerViewController` with a launch handler backed by a supported Geode/LiveContainer API.
5. The Stage .app action extracts the validated IPA app bundle into `<geodeDirectoryURL>/Applications/`.

The framework does not install or launch a nested .app by itself. iOS signing, provisioning, sandboxing and the host's supported launch API remain required.

## Optional Save Swapper

The secondary save manager is independent from version management:

1. Resolve the exact save directory URL from the host's supported APIs. Never guess another app's container path.
2. Construct `GVSSaveSwapper(rootURL:)` using GVS-owned Application Support.
3. Pass it and the save directory URL to `GVSVersionManagerViewController`.
4. Save Swapper appears as a separate screen and is disabled by default.
5. Users must explicitly enable it. Every activation requires confirmation.
6. Before replacing the save directory, GVS stores a backup under `SaveSwapBackups/`.

Selecting, importing, staging or launching a game version does not call Save Swapper. Turning Save Swapper off does not change the current save. If the embedding app cannot access the target save directory, the operation must fail rather than trying jailbreak paths or private APIs.

## Verification requirements

- Build and test the Swift package.
- Build the iOS arm64 dynamic framework and inspect its binary and Info.plist.
- Import two legally obtained IPAs and verify distinct .app directories under Geode Applications.
- Verify traversal/symlink entries are rejected and existing app bundles are not overwritten.
- Verify Save Swapper defaults to disabled.
- Verify save profile activation is rejected while disabled.
- Verify an explicit activation backs up the previous save and performs a recoverable replacement.
- Verify version selection does not alter the supplied save directory.
- Implement and test the launch handler in the actual Geode host app on a physical iOS device.
