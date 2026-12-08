# LiveContainer and launcher integration

## Purpose

This document defines the adapter work required to make GVS launch real installations. It intentionally does not guess private or version-dependent LiveContainer APIs.

## Integration contract

Implement `GVSLaunchAdapter` in the Geode iOS Launcher integration project. The adapter receives a `GVSInstallation` and must:

1. Confirm the selected archive still exists and its SHA-256 matches the registry.
2. Use the supported LiveContainer import/install API for the pinned LiveContainer version.
3. Associate the resulting guest application/container identifier with the GVS installation ID.
4. Keep each GD version's application data and Geode profile isolated.
5. Preserve the user's existing signing and JIT configuration.
6. Launch only the selected guest application through the supported LiveContainer launch route.
7. Return a structured error if the requested API, signing state, JIT state, or installation is unavailable.

Do not directly manipulate undocumented LiveContainer databases or hardcode its private container paths. Do not duplicate LiveContainer's signing, installation, or JIT logic.

## Version mapping

Persist the LiveContainer guest application identifier in a separate adapter-owned mapping keyed by GVS installation ID. Do not put private LiveContainer implementation details into the core model.

## Native adapter

A native/tweak adapter is a separate implementation of the same protocol. It must detect the current installation environment and refuse unsupported configurations. A normal sideloaded app cannot assume it can inject arbitrary native code or alter another app's signature.

## Acceptance tests

- Import two user-provided GD IPA files with different versions.
- Create two distinct LiveContainer guest entries using supported APIs.
- Verify distinct application/container identifiers.
- Verify separate Geode loader and mod profile paths.
- Launch each version independently.
- Verify JIT state is not silently changed.
- Verify saves and preferences do not cross-contaminate.
- Remove one GVS mapping without deleting an unrelated guest application.
- Test cancellation, low storage, signing failure, and LiveContainer API unavailability.

Only mark the adapter complete after testing on a physical iOS/iPadOS device with the exact LiveContainer build recorded.
