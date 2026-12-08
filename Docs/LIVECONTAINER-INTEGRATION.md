# LiveContainer and launcher integration

## Purpose

This document defines the adapter work required to launch real installations. It does not guess private or version-dependent LiveContainer APIs.

## Framework integration

Embed and sign `GVSCore.framework` in the Geode iOS launcher. Implement `GVSLaunchAdapter` against the exact supported LiveContainer version. The adapter receives a `GVSInstallation` and must:

1. Confirm the selected source archive exists and its SHA-256 matches the registry.
2. Use LiveContainer's supported import/install API.
3. Associate the guest application identifier with the GVS installation ID.
4. Keep each imported app's container identity distinct.
5. Preserve the user's signing and JIT configuration.
6. Launch only the selected guest application through the supported LiveContainer route.
7. Return structured errors if API, signing, JIT or installation prerequisites are unavailable.

Do not manipulate undocumented LiveContainer databases or hardcode private container paths. Do not duplicate LiveContainer's signing, installation or JIT logic.

## Geode application staging

GVS can extract the selected IPA's validated `Payload/*.app` into the Geode directory URL supplied by the host, under `Applications/`. Staging is not equivalent to registering or launching the app. The host must provide the supported install/launch route and comply with iOS signing and sandbox restrictions.

## Save-data behavior

Game-version selection, import, staging and launch do not invoke Save Swapper and do not change save data. Separate guest application containers may naturally have separate app data according to LiveContainer's own behavior; GVS does not silently copy or redirect saves between them.

The optional `GVSSaveSwapper` is a separate, disabled-by-default feature. If the host can legitimately access the target save directory, a user may explicitly enable Save Swapper and confirm each profile activation. Each activation creates a backup before replacing the supplied save directory. This feature is not tied to version selection and is not an automatic cross-version save migration mechanism.

A normal sideloaded launcher cannot assume it can read another app's private container. If the host does not own or have permission to access the supplied save directory, the operation must fail. Do not use private sandbox paths or jailbreak-only access as a fallback.

## Version mapping

Persist LiveContainer guest application identifiers in an adapter-owned mapping keyed by GVS installation ID. Keep private LiveContainer implementation details out of the core model.

## Acceptance tests

- Import two user-provided GD IPA files with different versions.
- Create two distinct LiveContainer guest entries through supported APIs.
- Verify distinct guest identifiers.
- Stage app bundles under the host's Geode Applications directory.
- Launch each version independently through the host.
- Verify JIT state is not silently changed.
- Verify ordinary version selection does not alter saves.
- Verify Save Swapper defaults to disabled and requires explicit confirmation.
- Verify Save Swapper creates a recoverable backup before changing the supplied save directory.
- Remove one GVS mapping without deleting an unrelated guest application.
- Test cancellation, low storage, signing failure and LiveContainer API unavailability.

Only mark launch integration complete after testing on a physical iOS/iPadOS device with the exact LiveContainer build recorded.
