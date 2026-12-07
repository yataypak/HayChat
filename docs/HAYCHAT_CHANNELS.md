# HayChat Channel System — Implementation Plan

## Product contract

HayChat remains a conventional messenger for direct and group conversations, with a first-class channel experience. A channel is not a read-only broadcast feed: members can participate in its conversation when the channel's permissions allow it.

## Reuse the existing Matrix foundation

The current app is a Flutter/Matrix client and already has support for Matrix Spaces, room hierarchy discovery, public-room search, room membership, room timelines, and room-level permissions. Build on those primitives; do not introduce a parallel message database or replace the existing chat engine.

### Mapping

- **Community / channel collection:** a Matrix Space (`m.space`).
- **Channel conversation:** a normal Matrix room linked as a child of that Space.
- **Channel messages:** the existing room timeline and message composer, preserving encryption, media, replies, reactions, receipts, and sync behavior supported by the homeserver.
- **Public/private access:** Matrix room visibility, invite/join rules, and Space child membership.
- **Roles and moderation:** Matrix power levels and state-event permissions. The UI must reflect server permissions; hiding a button is not authorization.

This mapping makes each channel a real conversation room and allows multiple channels to live inside one community.

## Channel creation flow

1. Collect channel name, description, optional avatar/cover, category, and visibility.
2. Create a Space for a new community, or select an existing Space.
3. Create a normal child room for the channel, with the chosen visibility and initial power levels.
4. Link the channel room to the Space using the Matrix Space child state event.
5. Open the channel conversation using the existing room route and chat view.
6. Show clear progress and recoverable errors. If child-room creation succeeds but linking fails, expose a retry path rather than silently leaving an orphaned channel.

## Channel experience

- Channel directory with search and categories.
- Community page listing its channels and descriptions.
- Channel conversation with text, images, video, files, voice messages, replies, reactions, and pinned messages where supported by the existing Matrix implementation.
- Join/leave, invite, mute, mark unread, and report/block flows.
- Channel details showing members, rules, media/files, and notification preferences.
- Empty, loading, offline, permission-denied, and failed-to-load states.

## Roles

- **Owner:** manages community settings and appoints administrators.
- **Administrator:** manages channels, membership, and moderation within granted Matrix power levels.
- **Moderator:** moderates messages and members only where the server grants the relevant permissions.
- **Member:** reads and participates according to channel policy.
- **Read-only member:** can read but cannot send; enforce through room power levels.

Role labels are HayChat presentation metadata. Actual authority must always be enforced by Matrix room power levels and state-event permissions.

## Privacy and security requirements

- Never treat a client-side role flag as authorization.
- Do not expose private Space or room identifiers in public discovery results.
- Respect end-to-end encryption settings and existing Matrix key management.
- Validate membership and permissions again before privileged actions.
- Avoid logging message bodies, access tokens, or encryption material.
- Make public/private status visible before a user joins.
- Preserve existing direct chats, group chats, backups, and account data.

## UI integration sequence

1. Add a dedicated **Channels** entry to the primary navigation without removing Chats.
2. Add channel discovery and category browsing.
3. Add create-channel and create-community flows.
4. Add channel details, member/role management, and moderation controls.
5. Connect channel opening to the existing room chat screen.
6. Add widget and integration tests for create, join, send, permission denial, leave, and sync updates.

## Acceptance criteria

- A user can create a community and at least one channel within it.
- A second user can discover or receive an invite to the channel and join when allowed.
- Joined members can exchange messages in the channel; it is not merely an announcement page.
- Read-only members cannot send even if they bypass the UI.
- Private channels are not discoverable to unauthorized users.
- Channel messages use the existing Matrix timeline and continue to sync across devices.
- Existing direct and group messaging flows remain unchanged.
- Layout works on narrow Android screens and larger desktop/tablet layouts.

## Implementation note

This document defines the architecture and acceptance contract. It does not claim that the UI or APK is already implemented. Code changes must be made in small, testable commits against the current repository and built with the repository's pinned Flutter/FVM toolchain.
