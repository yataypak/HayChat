# Direct WebRTC data link prototype

## Implemented

- Direct WebRTC peer connection using an ordered SCTP data channel.
- Manual offer/answer signaling: users exchange versioned SDP JSON out-of-band.
- ICE gathering wait with a bounded timeout.
- Incoming text frames and connection/ICE state events.
- A diagnostic UI to create an offer, answer it, apply the answer and exchange test text.
- STUN discovery uses the public Google STUN endpoint by default.

## How to test

1. Install the same development build on two Android devices.
2. On device A, open Settings -> Direct connection test -> Create offer and copy the JSON.
3. Send the offer privately to device B (do not post it publicly; it contains network candidates).
4. On device B, paste it into the offer field and choose Answer offer.
5. Send the generated answer privately back to A.
6. On device A, paste the answer and choose Apply answer.
7. When the data channel reports open, send only non-sensitive test text.

## Security and reliability limits

- WebRTC's DTLS/SCTP protects the transport link, but this prototype does not yet authenticate the remote identity or provide application-level end-to-end encryption.
- Do not send private messages, files, credentials or personal data through this diagnostic page.
- QR identity invitations and SDP signaling are separate right now; a signed identity-to-session binding and transcript authentication must be completed before the transport can be used by the chat repository.
- Manual signaling is not convenient for everyday users. A signaling rendezvous service or a reliable local exchange mechanism will be needed for normal use.
- STUN is used for NAT discovery. Some networks require TURN relay; no TURN service or credentials are configured. Direct connectivity is therefore not guaranteed.
- If both devices are offline, messages cannot be delivered. This prototype has no store-and-forward mailbox, push notifications or background delivery.
- The diagnostic page is not wired into message delivery state or chat history.

## Next engineering gates

1. Bind signed Ed25519 identities to the WebRTC handshake and verify both sides' transcript.
2. Add a reviewed message E2EE protocol and key rotation; never treat WebRTC DTLS as a replacement for app E2EE.
3. Add candidate exchange/rendezvous and optional TURN with explicit relay disclosure.
4. Connect transport to a durable outbox and authenticated delivery acknowledgements.
5. Add reconnect, duplicate suppression, replay protection, packet limits and integration tests on physical devices.
