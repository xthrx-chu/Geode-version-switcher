# Geode launcher adapter

GVS is a standalone tweak. It targets the existing Geode launcher process and does not require source changes to the Geode repository.

## Launcher integration

The standalone tweak:

1. Hooks RootViewController.viewDidLoad and viewDidAppear and adds a GD Versions button when the launcher screen is visible.
2. Resolves the Geode host Documents directory through LCPath.docPath.
3. Stages the selected IPA's validated .app bundle into Documents/Applications/.
4. Copies the installed Geometry Dash LCAppInfo.plist metadata to the staged bundle.
5. Runs the fork's LCAppInfo executable preparation and existing signing flow.
6. Writes the selected application and existing container preferences through Utils.getPrefsGC.
7. Calls the launcher's existing LCUtils.launchToGuestApp() route.

The launch route is enabled only when the sandboxed LiveContainer runtime is present. Direct-install mode is not treated as a supported alternate-version launch route.

## Built-in TweakLoader

For this fork, copy GVSCore.dylib into the Geode launcher's Documents/Tweaks directory. The fork's TweakLoader loads dylibs into the guest execution context hosted by the Geode process. GVS hooks the existing RootViewController and attaches the button when the launcher screen becomes visible again. The tweak uses LCPath.docPath so its app storage and staged bundles remain in the Geode host Documents directory.

The injection filter is not used by the built-in TweakLoader. It is included for ElleKit or other injectors that support bundle filters.

## Optional Save Swapper

The tweak only passes a save directory to GVSSaveSwapper if it can identify the two expected Geometry Dash save files in a dedicated directory containing no unrelated entries. Otherwise the Save Swapper control is not shown. The framework API remains available to an embedding host that can supply the exact save directory.

## Injection packages

- Rootless ElleKit package: GVSCore-tweak-iOS-arm64.deb.
- Manual injection: GVSCore.dylib with GVSCore.plist, filtered to com.geode.launcher.

## Verification requirements

- Build and test the Swift package.
- Build the iOS arm64 dynamic framework and inspect its binary and Info.plist.
- Verify the standalone dylib contains the launcher bootstrap.
- Verify the tweak filter targets only com.geode.launcher.
- Verify the built-in TweakLoader loads GVSCore.dylib from Documents/Tweaks.
- Import two legally obtained IPAs and verify distinct .app directories under Documents/Applications/.
- Verify the launch adapter copies valid LiveContainer metadata, prepares/signs the executable, and selects the staged folder.
- Verify a missing LiveContainer runtime rejects launch.
- Verify Save Swapper defaults to disabled and does not appear when no safe dedicated save directory is available.
- Verify version selection does not alter the supplied save directory.
- Test injection and launch on a physical iOS device.
