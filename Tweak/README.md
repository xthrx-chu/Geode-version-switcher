# GVS Profile Isolation tweak

This Theos tweak is injected into the already-installed Geometry Dash process. It isolates the app's user-domain **Documents** and **Application Support** directories under a named profile. Geometry Dash save files stored in Documents and Geode data stored in Application Support therefore remain separated between profiles.

## Requirements

- A jailbroken/rootless iOS or iPadOS device with ElleKit/Substitute-compatible Logos injection
- Theos and an iOS SDK to build the package
- Geometry Dash installed with bundle identifier `com.robtop.geometryjump`

This is not an IPA installer, executable patcher, signer, or app-cloning mechanism. It does not switch the installed Geometry Dash executable or bypass iOS code-signing and sandbox rules. Use the LiveContainer adapter for multiple independently installed game builds. The tweak provides profile isolation for one supported native installation.

## Select a profile

The tweak reads the global preference domain `com.xthrx.gvs`, key `ActiveProfile`. Set it to a short profile identifier containing letters, digits, hyphens, or underscores. If unset or invalid, `default` is used. The selected value is read at process startup; fully terminate and relaunch Geometry Dash after changing it.

On a rootless jailbreak, the preference is normally stored at:

`/var/jb/var/mobile/Library/Preferences/com.xthrx.gvs.plist`

Use a preference editor or a rootless-jailbreak shell to set the key. Do not edit the file while Geometry Dash is running.

## Build

From this directory with Theos installed:

```sh
make package FINALPACKAGE=1
```

The package installs a bundle-filtered dynamic library and only targets Geometry Dash. If the tweak cannot create a profile directory, it falls back to the original directory rather than preventing the game from launching.

## Data layout

For a selected profile named `stable`, the tweak uses:

- `Documents/.gvs-profiles/stable/Documents`
- `Library/Application Support/.gvs-profiles/stable/Application Support`

Existing game data is not moved or deleted. The first profile starts with an empty isolated data directory; back up existing saves before adopting profile isolation.
