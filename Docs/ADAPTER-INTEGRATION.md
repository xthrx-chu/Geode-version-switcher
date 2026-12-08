# Concrete launch adapters

GVS ships two adapter implementations. They are integration boundaries, not claims that undocumented host APIs are already wired up.

## 1. LiveContainer launcher adapter

`GVSLiveContainerLaunchAdapter` implements `GVSLaunchAdapter` using `GVSLiveContainerBridge`. The LiveContainer app target must implement that bridge against the exact LiveContainer revision it ships.

Required bridge behavior:

- Import the supplied, verified IPA using LiveContainer's own supported import and signing pipeline.
- Return the stable LiveContainer guest-app identifier.
- Launch that guest app through LiveContainer's supported launch API.
- Keep guest app containers distinct. Never reuse one guest identifier for two GVS installation IDs.
- Preserve the user's existing signing, certificate, JIT and entitlement setup.

GVS persists the mapping from its installation UUID to the host guest identifier in an adapter-owned JSON file. A missing/corrupt mapping is an error; GVS does not guess container paths or edit LiveContainer's private database. Forgetting a mapping does not uninstall a guest app.

## 2. Native profile-isolation tweak

`Tweak/` contains a rootless Theos package that injects only into the native Geometry Dash bundle identifier `com.robtop.geometryjump`. It provides a Settings pane for choosing a profile and redirects Foundation/C user-domain Documents and Application Support lookups into profile-specific directories.

This provides real data isolation for one already-installed native game. It does **not** install, re-sign, replace, or select another Geometry Dash executable, and it does not implement `GVSNativeRuntimeBridge` across process boundaries. Multiple game builds still require a supported host such as LiveContainer.

## Launcher UI wiring

The launcher should inject one configured adapter into `GVSLaunchCoordinator`. The selected installation is passed through the compatibility engine first, then its stored IPA URL is supplied to the adapter. The launcher must show adapter errors verbatim and must not display a successful launch state until the host confirms launch.

Recommended UI states:

- **Imported** — IPA is validated and stored by GVS.
- **Prepared** — host accepted/imported the IPA and GVS has a stable mapping.
- **Launching** — host launch request is in progress.
- **Running** — only after an explicit host acknowledgement.
- **Unavailable** — host bridge, signing or compatibility requirement failed.

## Remaining host-specific work

The LiveContainer bridge must be implemented in the launcher/LiveContainer app target against a pinned revision. A native launch bridge must be implemented only where the host can safely communicate with the injected runtime. Until those host implementations and physical-device tests exist, the launch adapters cannot launch a game on their own.
