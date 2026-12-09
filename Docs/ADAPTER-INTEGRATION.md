# Geode launcher adapter

GVS is a standalone tweak. It targets the existing Geode launcher process and does not require source changes to the Geode repository.

## Launcher integration

The standalone tweak:

1. Adds separate **Geode Version Switcher** and **Geode Save Switcher** rows to the launcher's existing **Settings → Advanced** section by hooking the SettingsVC table data source and selection handler. The Geode repository is not modified.
2. Resolves the Geode host Documents directory through LCPath.docPath.
3. Stages the selected IPA's validated .app bundle into Documents/Applications/.
4. Copies the installed Geometry Dash LCAppInfo.plist metadata to the staged bundle.
5. Runs the fork's LCAppInfo executable preparation and existing signing flow.
6. Writes the selected application and existing container preferences through Utils.getPrefsGC.
7. Calls the launcher's existing LCUtils.launchToGuestApp() route.

The launch route is enabled only when the sandboxed LiveContainer runtime is present. Direct-install mode is not treated as a supported alternate-version launch route.

## Built-in TweakLoader

For this fork, copy GVSCore.dylib into the Geode launcher's Documents/Tweaks directory. The fork's TweakLoader loads dylibs into the guest execution context hosted by the Geode process. GVS hooks the launcher's SettingsVC table methods and inserts the switcher row into the Advanced section; the home screen remains unchanged. The tweak uses LCPath.docPath so its app storage and staged bundles remain in the Geode host Documents directory.

The injection filter is not used by the built-in TweakLoader. It is included for ElleKit or other injectors that support bundle filters.

## Geode Save Switcher

The dedicated **Geode Save Switcher** Advanced-settings row opens a standalone profile and backup manager. It provides profile creation, rename, delete, ZIP import/export, manual backup, backup restoration and explicit profile activation. The switcher is disabled by default and requires confirmation for each restore or activation.

The tweak resolves the Geometry Dash save directory under `LCPath.dataPath/GeometryDash/Documents` first, with known `Documents` and application-support layouts as fallbacks. The screen still opens when those files are missing and explains how to make them available; creating profiles, switching and restoring require both files to be detected as regular files. Profile switches and restores replace only those two files and preserve unrelated files. Every replacement first creates a recoverable backup. ZIP imports accept exactly those two files and reject paths, directories, duplicate entries and oversized data.

## Injection packages

- Rootless ElleKit package: GVSCore-tweak-iOS-arm64.deb.
- Manual injection: GVSCore.dylib with GVSCore.plist, filtered to com.xthrx.geode-version-switcher.

## Verification requirements

- Build and test the Swift package.
- Build the iOS arm64 dynamic framework and inspect its binary and Info.plist.
- Verify the standalone dylib contains the launcher bootstrap.
- Verify the tweak filter targets only com.xthrx.geode-version-switcher.
- Verify the built-in TweakLoader loads GVSCore.dylib from Documents/Tweaks.
- Import two legally obtained IPAs and verify distinct .app directories under Documents/Applications/.
- Verify the launch adapter copies valid LiveContainer metadata, prepares/signs the executable, and selects the staged folder.
- Verify a missing LiveContainer runtime rejects launch.
- Verify Save Swapper defaults to disabled, appears when both save files exist (even alongside unrelated files), and remains unavailable when either save file is missing.
- Verify version selection does not alter the supplied save directory.
- Test injection and launch on a physical iOS device.
