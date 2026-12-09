# Architecture

## Deliverables

GVS is maintained as a standalone project. The iOS device build produces GVSCore.framework and GVSCore.dylib from the same target. The dylib includes a launcher-process bootstrap and is packaged separately for supported tweak injectors.

The Geode source repository is not modified.

## Launcher injection

- The injection filter targets com.geode.launcher.
- GVSBootstrap.m hooks the launcher's RootViewController and adds the GD Versions entry point.
- GVSGeodeHostRuntime.m adapts the launcher's existing Utils, LCPath, LCUtils, LCAppInfo, and LiveContainer metadata facilities.
- The tweak ignores all other bundle identifiers, including the Geometry Dash guest process.
- The launch adapter requires the fork's sandboxed LiveContainer route and fails closed if it is unavailable.

## Game Version Swapper

- Inspects user-supplied IPA files without executing them.
- Stores source IPAs and SHA-256 hashes in GVS Application Support.
- Tracks versions independently in the GVS registry.
- Stages each validated Payload/*.app bundle in the launcher's Documents/Applications directory.
- Copies the existing LiveContainer app metadata and invokes the fork's LCAppInfo preparation/signing flow so the selected version uses the existing Geometry Dash data container.
- Never overwrites a conflicting staged bundle.

## Optional Save Swapper

- Separate GVSSaveSwapper subsystem and launcher screen.
- Disabled by default; no automatic calls from version selection or launch.
- Requires explicit enablement and confirmation for every activation.
- Stores named save profiles independently from game-version records.
- Creates a timestamped backup before every activation.
- Replaces only a host-supplied dedicated save directory using staging and rollback.
- The injected UI exposes the feature only when a safe dedicated save directory can be identified.

## Storage layout

    Geode launcher Documents/
      Applications/
        <game-version>-<installation-uuid>.app/
          Info.plist
          LCAppInfo.plist

    GVS Application Support/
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
- The tweak only injects into com.geode.launcher.
- No Geode source files are changed by this repository.
- A successful framework build does not prove compatibility on a physical device; launcher injection and game launch still require device testing.
