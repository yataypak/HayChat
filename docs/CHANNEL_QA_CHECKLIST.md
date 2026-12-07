# HayChat channel QA checklist

This checklist is for validating channel behavior against a configured Matrix homeserver.

## Automated regression coverage
- [x] Announcement permission preset: ordinary members cannot send message or encrypted-message events.
- [x] Announcement permission preset: reactions remain available.
- [x] Public discussion channel: use the normal public room preset.
- [x] Private discussion channel: retain the existing call-member event restriction.
- [ ] Run the Flutter regression test and Android release build in CI.

## Manual acceptance checks before release
- [ ] Create a community (Space) and create an announcement channel inside it.
- [ ] Confirm an ordinary joined member can read messages and react, but cannot publish.
- [ ] Confirm an authorized moderator/owner can publish in the announcement channel.
- [ ] Create a discussion channel and confirm ordinary members can send and receive messages.
- [ ] Confirm channel membership and permissions remain correct after leaving and rejoining.
- [ ] Confirm channel list refreshes after adding or removing a child room.
- [ ] Repeat on a physical Android phone and tablet.

## Release caveat
Client-side presets do not replace server-side authorization. Repeat permission checks against the deployed HayChat homeserver; do not enable public production registration until homeserver policy and services are configured.
