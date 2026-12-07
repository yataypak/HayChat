# HayChat project baseline

## Product
HayChat is a privacy-focused messenger built on the restored Flutter/Matrix client source.

## Confirmed product decisions
- Federation: closed to external homeservers; only the HayChat service is intended for end users.
- Registration: email or phone number plus a unique username; email and phone remain private by default.
- Backup: user choice — local export, supported personal cloud, or HayChat-hosted encrypted backup.
- Encryption: preserve Matrix end-to-end encryption and device verification.
- Platforms: Android phones/tablets, Android TV and Mi Box, iOS, web, Windows, macOS, and Linux.
- Android TV: remote/D-pad navigation is required; do not ship a reduced TV-only feature set.
- Main product areas: Messages; Channels & Communities; Discover; My Files; Profile & Settings.

## Current source baseline
- Restored Flutter/Matrix client source from the last successful Android universal build commit.
- Android TV / Mi Box launcher support and manifest entries are already present.
- HayChat navy/cyan theme defaults and the closed-homeserver client policy are applied.
- HayChat 2D HC speech-mark vector assets are in the logo vector folder.
- Preserve upstream source notices and protocol/security code.

## Important deployment requirement
A closed federation is not achieved by a client setting alone. The production HayChat homeserver, registration policy, domain, TLS, push gateway, media storage, and backup service must be configured before public registration can go live.

## Licensing
The restored FluffyChat-derived client is licensed AGPL-3.0-or-later. Keep required notices and comply with the license when modifying, distributing, or offering the software as a network service. This is free software, not a permissive proprietary license.


## Build validation
- The Android CI workflow is configured to run on pushes to `main` and the recovery branch.
- Treat the current APK as a development build until the release signing and production homeserver are configured.
