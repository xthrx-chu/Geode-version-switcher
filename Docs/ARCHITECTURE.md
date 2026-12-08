# Architecture

## Deliverable

GVS is a dynamic Swift framework: `GVSCore.framework`, built for iOS device arm64 and embedded in the Geode iOS launcher. The old Theos injection package and PreferenceLoader bundle are retired; no .deb or injected dylib is the product.

## Independent subsystems

### Game Version Swapper

- Inspects user-supplied IPA files without executing them.
- Stores source IPAs and SHA-256 hashes in GVS Application Support.
- Tracks versions independently in the GVS registry.
- Stages a validated `Payload/*.app` bundle in the host-supplied Geode directory's `Applications/` folder.
- Never overwrites an existing staged app.
- Version selection and staging do not touch save data.

### Optional Save Swapper

- Separate `GVSSaveSwapper` subsystem and launcher screen.
- Disabled by default; no automatic calls from version selection or launch.
- Requires the user to enable the feature and confirm each activation.
- Stores named save profiles independently from game-version records.
- Creates a timestamped backup of the current save directory before every activation.
- Replaces the host-supplied save directory using staging and rollback.
- Disabling the feature does not modify the current save.

### Launcher and host adapter

The Geode host embeds the framework, supplies URLs inside containers it owns, and implements a launch handler against a supported API. GVS does not guess sandbox paths, invoke undocumented private APIs, alter installation databases, resign apps, or bypass code signing.

## Storage layout

```text
GVS Application Support/
  registry.json
  Installations/<uuid>/source.ipa
  save-swapper.json
  SaveProfiles/<profile-uuid>/
  SaveSwapBackups/<timestamp-uuid>/

<Geode data directory>/
  Applications/
    <game-version>-<installation-uuid>.app/
```

The host supplies the Geode directory URL. If it represents `/geode`, staged bundles are under `/geode/Applications/`.

## Safety invariants

- Imported binaries are never executed during inspection or staging.
- Archive traversal and symlink entries are rejected.
- Source IPA hashes are checked before staging.
- Existing staged applications are never overwritten.
- Game-version selection never switches save data.
- Save switching is separate, disabled by default, explicit, backed up and rollback-capable.
- A framework build does not prove a host launch path or physical-device compatibility.
