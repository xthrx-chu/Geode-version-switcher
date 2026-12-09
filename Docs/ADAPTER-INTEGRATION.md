# Standalone Geode launcher tweak

GVS is a standalone iOS dynamic framework/tweak. It attaches a **GD Versions** control to the existing Geode launcher at runtime; the Geode launcher repository does not need source changes or a rebuild.

## Supported host

The runtime bridge targets the sandboxed Geode LiveContainer host APIs already present in the user's launcher fork:

- `LCPath.bundlePath` supplies the host-owned `Applications` directory.
- `LCAppInfo` prepares and signs each imported app using the host's existing signing implementation.
- `LCPath.dataPath` supplies the exact save directory for the optional save manager.
- `LCUtils.launchToGuestApp` launches the selected guest app through the host's existing launch path.

The framework checks these APIs at runtime and fails closed if the expected host is unavailable. It does not patch, overwrite, re-sign or install apps into the device's system application bundle. Non-sandboxed/jailbreak mode is not supported by this adapter.

## Install and use

1. Install the GVS framework/dylib into the Geode launcher through the existing supported tweak/framework loader. No Geode source changes are required.
2. Open the Geode launcher and tap **GD Versions**.
3. Import legally obtained Geometry Dash IPAs. GVS validates the archive and stores the source IPA in its own Application Support directory.
4. Select a version and tap **Launch**. GVS stages its app bundle under the host-provided `Applications` directory, asks the host to prepare/sign it, then requests launch through `LCUtils.launchToGuestApp`.
5. The app selection changes while the data container remains the shared `GeometryDash` container. Version switching does not activate or change save profiles.

## Optional Save Swapper

Save Swapper is a separate screen, only shown when the host supplies an existing save directory. It is disabled by default and requires explicit opt-in before profile activation. Each activation creates a backup and attempts rollback if the replacement fails.

## Verification

CI verifies Swift compilation, unit tests, the iOS arm64 framework and dylib packaging. A physical-device launch remains the final host-specific acceptance test; simulator/build success does not prove that a signed guest IPA will launch on a device.
