# Concrete launch adapters

GVS now ships two concrete adapter implementations. They are integration
boundaries, not claims that undocumented host APIs are already wired up.

## 1. LiveContainer launcher adapter

`GVSLiveContainerLaunchAdapter` implements `GVSLaunchAdapter` using
`GVSLiveContainerBridge`. The LiveContainer app target must implement that
bridge against the exact LiveContainer revision it ships.

Required bridge behavior:

- Import the supplied, verified IPA using LiveContainer's own supported import
  and signing pipeline.
- Return the stable LiveContainer guest-app identifier.
- Launch that guest app through LiveContainer's supported launch API.
- Keep guest app containers distinct. Never reuse one guest identifier for two
  GVS installation IDs.
- Preserve the user's existing signing, certificate, JIT and entitlement setup.

GVS persists the mapping from its installation UUID to the host guest identifier
in an adapter-owned JSON file. A missing/corrupt mapping is an error; GVS does
not guess container paths or edit LiveContainer's private database. Forgetting
a mapping does not uninstall a guest app.

## 2. Native tweak adapter

`GVSNativeTweakLaunchAdapter` implements the same contract through
`GVSNativeRuntimeBridge`. It is intended to run inside a supported native
host/tweak environment and select a game version that the host has already
installed.

It cannot make arbitrary IPA switching possible inside an ordinary sideloaded
app. iOS code signing, immutable signed app bundles, entitlements and sandbox
boundaries prevent a framework from simply replacing the running Geometry Dash
binary with another IPA. The native bridge must report availability and reject
unsupported hosts. The adapter never modifies signatures or app bundles.

## Launcher UI wiring

The launcher should inject one configured adapter into
`GVSLaunchCoordinator`. The selected installation is passed through the
compatibility engine first, then its stored IPA URL is supplied to the adapter.
The launcher must show adapter errors verbatim and must not display a successful
launch state until the host confirms launch.

Recommended UI states:

- **Imported** — IPA is validated and stored by GVS.
- **Prepared** — host accepted/imported the IPA and GVS has a stable mapping.
- **Launching** — host launch request is in progress.
- **Running** — only after an explicit host acknowledgement.
- **Unavailable** — host bridge, signing or compatibility requirement failed.

## Remaining host-specific work

This repository cannot implement the private side of LiveContainer from the
outside. The next integration commit must be made in the launcher/LiveContainer
app target and implement `GVSLiveContainerBridge` against a pinned revision.
Likewise, a native tweak target must implement `GVSNativeRuntimeBridge` and
prove its supported installation model. Until those host implementations and
physical-device tests exist, the adapters compile as contracts but cannot launch
a game on their own.
