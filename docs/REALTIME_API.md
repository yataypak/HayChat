# HayChat Messaging API Contract (Draft v1)

This document describes the current authenticated REST message foundation and the planned WebSocket transport. It is not a claim that a production service is deployed.

## Transport and authentication

- HTTPS REST is used for authentication, conversation history, message submission, and future upload negotiation.
- WSS is planned for real-time events. It is not implemented yet.
- REST endpoints require `Authorization: Bearer <access_token>`. Access tokens must not be placed in URLs, logs, or analytics.
- Refresh tokens are stored using platform-backed secure storage.
- All requests use TLS in deployed environments. The server enforces active conversation membership and active device ownership for message operations.
- Each client message carries a unique UUID `client_message_id`; the server deduplicates retries per sender device.

## Implemented REST endpoints

### GET /v1/conversations

Returns up to 200 conversations for the authenticated account, newest activity first. Conversations the account has left are excluded.

### GET /v1/conversations/{conversationID}/messages?limit=50&before={messageID}

Returns opaque encrypted message envelopes for a conversation the authenticated account belongs to. The limit is bounded to 1–100. Results are returned newest first; use the last returned message ID as the next `before` cursor.

Each message contains the server message ID, conversation ID, sender account/device IDs, client message ID, type, base64 ciphertext, base64 encrypted header, optional reply ID, and creation time.

### POST /v1/conversations/{conversationID}/messages

Request:

```json
{
  "client_message_id": "uuid",
  "message_type": "text",
  "ciphertext": "base64-encoded-ciphertext",
  "encrypted_header": "base64-encoded-encrypted-header",
  "reply_to_message_id": null
}
```

The API validates the active member/device relationship, message type, UUIDs, and payload size. It stores the message and creates pending outbox rows for active recipient devices in one transaction. The sender-device/client-message ID pair is idempotent: a retry returns the existing server message ID. Successful new submissions return HTTP 202.

The server does not accept a plaintext `text` field. The current Flutter preview UI has not yet been connected to this API and does not yet encrypt outgoing messages.

## Planned WebSocket event envelope

Every WebSocket frame will be a UTF-8 JSON object with this envelope:

```json
{
  "v": 1,
  "eventId": "uuid",
  "type": "message.send",
  "sentAt": "2026-12-06T10:00:00.000Z",
  "deviceId": "device-uuid",
  "payload": {}
}
```

Planned server events include `message.accepted`, `message.created`, `message.delivery`, `conversation.read`, `typing.changed`, `sync.required`, `session.revoked`, and `error`.

## Reliability and sync requirements

- Client keeps a durable outbox with states: queued, sending, accepted, delivered, failed.
- Server outbox rows are dispatched to active recipient devices and acknowledged only after successful delivery.
- Reconnects replay unacknowledged events from a per-device cursor.
- Client applies events transactionally and advances the cursor only after local commit.
- Exponential backoff with jitter is required; retries must not silently discard unsent messages.
- Message order is determined by server sequence within a conversation, not device wall-clock time.

## Security requirements

- Production message payloads must be end-to-end encrypted before leaving the device. The current repository does not yet implement the cryptographic client protocol.
- Attachment bytes must be encrypted client-side before upload; signed URLs must be short-lived and scoped to a single object.
- Key bundles/prekeys must be authenticated, rate-limited, and protected against replay.
- Group membership changes must trigger cryptographic membership updates before new members can read subsequent messages.
- Logs must exclude access tokens, message bodies, ciphertext payloads, attachment contents, and private key material.
- The API must enforce payload size, upload quotas, per-account/device rate limits, and abuse controls.

## Not yet implemented

The Flutter app still uses `DemoChatRepository`; it does not call the new REST endpoints. WebSocket transport, outbox dispatch workers, delivery/read acknowledgements, durable local sync, media storage, push notifications, calls, and E2EE remain pending.
