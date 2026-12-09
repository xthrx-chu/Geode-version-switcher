# Geode launcher adapter

GVS is a standalone tweak. It targets the existing Geode launcher process and does not require source changes to the Geode repository.

## Launcher integration

The standalone tweak:

1. Injects only into bundle identifier com.geode.launcher.
2. Hooks RootViewController.viewDidLoad and adds a GD Versions button.
3. Uses the launcher's Documents directory as the root for Applications/.
4. Stages the selected IPA's validated .app bundle into Documents/Applications/.
5. Copies the installed Geometry Dash LCAppInfo.plist metadata to the staged bundle.
6. Runs the fork's LCAppInfo executable preparation and existing signing flow.
7. Sets the launcher's selected application and existing container preferences.
8. Calls the launcher's existing LCUtils.launchToGuestApp() route.

The launch route is enabled only when the sandboxed LiveContainer runtime is present. Direct-install mode is not treated as a supported alternate-version launch route.

## Optional Save Swapper

The tweak only passes a save directory to GVSSaveSwapper if it can identify the two expected Geometry Dash save files in a dedicated directory containing no unrelated entries. Otherwise the Save Swapper control is not shown. The framework API remains available to an embedding host that can supply the exact save directory.

## Injection

- Theos/ElleKit package: GVSCore-tweak-iOS-arm64.deb.
- Manual injection: GVSCore.dylib with GVSCore.plist, filtered to com.geode.launcher.

Do not install this launcher tweak in Documents/Tweaks; the fork's built-in TweakLoader loads that directory in the guest application process.

## Verification requirements

- Build and test the Swift package.
- Build the iOS arm64 dynamic framework and inspect its binary and Info.plist.
- Verify the standalone dylib contains the launcher bootstrap.
- Verify the tweak filter targets only com.geode.launcher.
- Import two legally obtained IPAs and verify distinct .app directories under Documents/Applications/.
- Verify the launch adapter copies valid LiveContainer metadata and selects the staged folder.
- Verify a missing LiveContainer runtime rejects launch.
- Verify Save Swapper defaults to disabled and does not appear when no safe dedicated save directory is available.
- Verify version selection does not alter the supplied save directory.
- Test injection and launch on a physical iOS device.
