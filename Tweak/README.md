# GVS Profile Isolation tweak

This Theos tweak is injected into the already-installed Geometry Dash process. It isolates the app's user-domain **Documents** and **Application Support** directories under a named profile. Geometry Dash save files stored in Documents and Geode data stored in Application Support therefore remain separated between profiles.

## Requirements

- A jailbroken/rootless iOS or iPadOS device with ElleKit/Substitute-compatible Logos injection
- Theos and an iOS SDK to build the package
- Geometry Dash installed with bundle identifier `com.robtop.geometryjump`

This is not an IPA installer, executable patcher, signer, or app-cloning mechanism. It does not switch the installed Geometry Dash executable or bypass iOS code-signing and sandbox rules. Use the LiveContainer adapter for multiple independently installed game builds. The tweak provides profile isolation for one supported native installation.

## Select a profile

After installing the package, open **Settings → GVS Profile Isolation** and enter a profile identifier containing letters, digits, hyphens, or underscores. The value is stored in the global preference domain `com.xthrx.gvs`, key `ActiveProfile`. If unset or invalid, `default` is used.

The selected profile is read when Geometry Dash starts. Fully terminate and relaunch Geometry Dash after changing it. The first use of a profile starts with empty isolated directories; existing data is not automatically copied or deleted. Back up existing saves before adopting profile isolation.

## Build

From this directory with Theos installed:

```sh
make package FINALPACKAGE=1
```

The package builds the bundle-filtered tweak and its Settings preference pane. If the tweak cannot create a profile directory, it falls back to the original directory rather than preventing the game from launching.

## Data layout

For a selected profile named `stable`, the tweak uses:

- `Documents/.gvs-profiles/stable/Documents`
- `Library/Application Support/.gvs-profiles/stable/Application Support`

Only the target Geometry Dash process is hooked. Other applications are unaffected.
