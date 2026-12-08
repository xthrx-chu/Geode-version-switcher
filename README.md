# Geode Version Switcher

Geode Version Switcher (GVS) is an iOS/iPadOS version-management framework and launcher UI for user-supplied Geometry Dash IPA files.

**Current status: foundation implementation.** IPA inspection, local archive registration, version selection, compatibility evaluation, isolated profile metadata, and a UIKit manager screen are implemented as the first increment. Actual installation and launch are deliberately delegated to a separately verified LiveContainer/native adapter; this repository does not claim that those adapters are complete yet.

## Goals

- Import IPA files supplied by the user and inspect them without executing them.
- Keep multiple source IPAs and installation records side-by-side.
- Select a game version from a launcher-facing UIKit screen.
- Evaluate Geode loader compatibility from explicit, evidence-backed rules.
- Keep mod-profile and save-backup namespaces separate per installation.
- Integrate with LiveContainer through a version-specific adapter, without duplicating its signing, container, or launch implementation.
- Offer an optional native/tweak adapter only in environments that explicitly support it.

## Safety and platform constraints

GVS does not download, redistribute, decrypt, resign, patch, or execute Geometry Dash binaries. The user supplies the IPA and remains responsible for having lawful access and a valid installation/signing route. Import only stores the original archive and its metadata. iOS code signing and LiveContainer constraints remain in force.

A selected version is not launched by swapping a running process's executable. A launch adapter must prepare/launch the selected app using supported platform mechanisms. The default adapter intentionally reports that no launch backend is configured.

## Repository layout

- `Sources/GVSCore/`: reusable Swift core, IPA inspection, registry, compatibility, profile and backup primitives, launch contracts.
- `Tests/GVSCoreTests/`: unit tests.
- `Docs/ARCHITECTURE.md`: component boundaries and integration plan.
- `Docs/LIVECONTAINER-INTEGRATION.md`: integration contract and acceptance gates.
- `.github/workflows/ci.yml`: Swift package validation.

## Build and test

Requires Swift 5.9+ and a macOS runner for iOS-facing integration work.

```sh
swift package resolve
swift test
```

The core package can also be built for an iOS target from Xcode. This initial package does not include a signed host app, provisioning profile, LiveContainer entitlement, or a distributable IPA.

## Integration

Embed `GVSCore` in the Geode iOS Launcher and present `GVSVersionManagerViewController`. Supply a concrete `GVSLaunchAdapter` implementation after verifying the exact LiveContainer API/version or the supported native runtime. See the integration documents before connecting a launch backend.

## Compatibility data

`GVSCompatibilityEngine` fails closed: an absent rule is `unknown`, not compatible. Do not mark a game/Geode pair verified without a reproducible test on the corresponding build.

## Licensing

This project is licensed under the **MIT License**. See [LICENSE](LICENSE). Copyright (c) 2026 xthrx-chu. Redistributions must retain the copyright and permission notice.

Third-party dependencies retain their own licences and notices. In particular, ZIPFoundation retains its separate MIT licence through Swift Package Manager.
