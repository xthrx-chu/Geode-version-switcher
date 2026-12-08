# Geode Version Switcher

Geode Version Switcher (GVS) is an iOS/iPadOS version-management framework and launcher UI for user-supplied Geometry Dash IPA files.

**Current status: core foundation plus a native profile-isolation tweak.** IPA inspection, local archive registration, version selection, compatibility evaluation, profile/backup primitives, and a UIKit manager screen are implemented. The rootless Theos tweak and Settings pane isolate Documents and Application Support data for a native Geometry Dash installation. LiveContainer import/launch and a cross-process native launch bridge remain host-integration work; the project does not claim end-to-end version launching yet.

## Goals

- Import user-supplied IPA files and inspect them without executing them.
- Keep multiple source IPAs and installation records side-by-side.
- Select a game version from a launcher-facing UIKit screen.
- Evaluate Geode loader compatibility from explicit, evidence-backed rules.
- Keep mod-profile and save-backup namespaces separate per installation.
- Integrate with LiveContainer through its supported import, signing and launch APIs.
- Offer native profile isolation on supported rootless jailbreak/tweak-loader environments.

## Safety and platform constraints

GVS does not download, redistribute, decrypt, resign, patch, or execute Geometry Dash binaries. The user supplies the IPA and remains responsible for lawful access and a valid installation/signing route. iOS code signing and LiveContainer constraints remain in force.

The native tweak does **not** replace the installed executable or clone an app. It isolates the native game's Documents and Application Support directories under a profile selected in Settings. For multiple independently installed game builds, use the LiveContainer route.

## Repository layout

- `Sources/GVSCore/`: reusable Swift core, IPA inspection, registry, compatibility, profile and backup primitives, launch contracts.
- `Tweak/`: rootless Theos tweak, Settings profile selector, package metadata and build instructions.
- `Tests/GVSCoreTests/`: Swift unit tests.
- `Docs/ARCHITECTURE.md`: component boundaries and integration plan.
- `Docs/LIVECONTAINER-INTEGRATION.md`: LiveContainer integration contract and acceptance gates.
- `.github/workflows/ci.yml`: Swift build/tests and rootless tweak package build.

## Build and test

Core (Swift 5.9+, macOS):

```sh
swift package resolve
swift build
swift test
```

Native tweak (Theos + iOS SDK):

```sh
cd Tweak
make package FINALPACKAGE=1
```

GitHub Actions builds the Swift package and produces a rootless `.deb` artifact for the tweak. A successful simulator/CI build does not replace on-device testing.

## Integration

Embed `GVSCore` in the Geode iOS Launcher and present `GVSVersionManagerViewController`. Supply a concrete `GVSLaunchAdapter` only after verifying the exact LiveContainer revision or native runtime API. See the integration documents before connecting a launch backend.

## Compatibility data

`GVSCompatibilityEngine` fails closed: an absent rule is `unknown`, not compatible. Do not mark a game/Geode pair verified without a reproducible test on the corresponding build.

## Licensing

This project is licensed under the **MIT License**. See [LICENSE](LICENSE). Copyright (c) 2026 xthrx-chu. Redistributions must retain the copyright and permission notice.

Third-party dependencies retain their own licences and notices. ZIPFoundation retains its separate MIT licence through Swift Package Manager.
