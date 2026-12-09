# Architecture

## Deliverables

GVS is maintained as a standalone project. The iOS device build produces GVSCore.framework and GVSCore.dylib from the same target. The dylib includes a launcher-process bootstrap and is packaged separately for supported tweak injectors.

The Geode source repository is not modified.

## Launcher injection

- The injection filter targets com.geode.launcher for ElleKit-based installation.
- GVSBootstrap.m hooks RootViewController.viewDidLoad and viewDidAppear, and attaches the GD Versions button when the launcher screen is visible.
- The fork's built-in TweakLoader can load GVSCore.dylib from Documents/Tweaks in the Geode-hosted guest execution process. The launcher and guest execution share the Geode process, so the RootViewController hook can attach when the launcher is shown again.
- GVSGeodeHostRuntime.m adapts the fork's Utils, LCPath, LCUtils, LCAppInfo, and LiveContainer metadata facilities.
- Host Documents storage is resolved through LCPath.docPath; guest save data is resolved separately through LCPath.dataPath.
- The launch adapter requires the fork's sandboxed LiveContainer route and fails closed if it is unavailable.

## Game Version Swapper

- Inspects user-supplied IPA files without executing them and requires an arm64 Mach-O executable.
- Stores source IPAs and SHA-256 hashes in the Geode host Documents/GeodeVersionSwitcher directory.
- Tracks versions independently in the GVS registry.
- Stages each validated Payload/*.app bundle in the launcher's Documents/Applications directory.
- Copies the existing LiveContainer app metadata and invokes the fork's LCAppInfo preparation/signing flow.
- Never overwrites a conflicting staged bundle.

## Optional Save Swapper

- Separate GVSSaveSwapper subsystem and launcher screen.
- Disabled by default; no automatic calls from version selection or launch.
- Requires explicit enablement and confirmation for every activation.
- Stores named save profiles independently from game-version records.
- Creates a timestamped backup before every activation.
- Copies and replaces only CCGameManager.dat and CCLocalLevels.dat.
- Preserves unrelated files in the same data directory.
- Creates a backup of both save files before each activation and rolls back failed replacements.
- The injected UI exposes the feature only when both expected files are regular files.

## Storage layout

    Geode launcher Documents/
      Applications/
        <game-version>-<installation-uuid>.app/
          Info.plist
          LCAppInfo.plist
      GeodeVersionSwitcher/
        registry.json
        Installations/<uuid>/source.ipa
        save-swapper.json
        SaveProfiles/<profile-uuid>/
        SaveSwapBackups/<timestamp-uuid>/

## Safety invariants

- Imported binaries are never executed during inspection or staging.
- Archive traversal and symlink entries are rejected.
- Source IPA hashes are checked before staging.
- Existing staged applications are never overwritten by a conflicting bundle.
- Game-version selection never changes save data.
- Save switching is separate, disabled by default, explicit, backed up, and rollback-capable.
- The tweak uses the fork's existing launch/signing APIs and does not bypass code signing.
- No Geode source files are changed by this repository.
- A successful framework build does not prove compatibility on a physical device; launcher injection and game launch still require device testing.
