# HayChat project baseline

## Product identity
- Product name: HayChat
- Tagline: Özgürce konuş. Güvende kal.
- Brand system: flat 2D HC speech mark; navy #00102B, cyan #00BFEF, white #FFFFFF.
- Visual direction: friendly, calm, professional. No 3D, bevel, metallic treatment, glow or drop shadow.

## Current development scope
- First target: Android phones and tablets only.
- Android TV / Mi Box, iOS, web and desktop are later platform targets; do not include them in the current Android phone/tablet APK build.
- Main product areas: Messages; Channels & Communities; Discover; My Files; Profile & Settings.

## Confirmed product decisions
- Federation: closed to external homeservers; only the HayChat service is intended for end users.
- Registration: email or phone number plus a unique username; email and phone remain private by default.
- Backup: user choice — local export, supported personal cloud, or HayChat-hosted encrypted backup.
- Encryption: preserve Matrix end-to-end encryption and device verification.
- Preserve upstream source notices, protocol and security implementation.

## Current source baseline
- Flutter/Matrix client source restored from the last known working Android build baseline.
- HayChat navy/cyan theme defaults and HayChat 2D HC vector brand assets are present.
- Android launcher label is HayChat.
- Android CI builds separate ARM64 and ARM32 release APKs for phones/tablets.

## Important deployment requirement
A closed federation is not achieved by a client setting alone. The production HayChat homeserver, registration policy, domain, TLS, push gateway, media storage, and backup service must be configured before public registration can go live. Until then, do not represent registration or backend services as production-ready.

## Licensing
The restored FluffyChat-derived client is licensed AGPL-3.0-or-later. Keep required notices and comply with the license when modifying, distributing, or offering the software as a network service. This is free software, not a permissive proprietary license.

## Build validation
- Android CI is configured for Android phone/tablet ARM64 and ARM32 release APKs.
- Test builds without a private upload key use the debug signing key and are not Play Store publishable.
- Treat APKs as development builds until release signing and production services are configured.
