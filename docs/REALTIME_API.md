# HayChat Real-time API Contract (Draft v1)

This document defines the client/server boundary before a production transport is connected. It is a draft contract, not a claim that a backend is currently deployed.

## Transport and authentication

- HTTPS REST for authentication, device registration, conversation history and upload negotiation.
- WSS for real-time events. The client authenticates with a short-lived access token and a registered device identifier.
- Access tokens must not be placed in URLs, logs or analytics. Refresh tokens are stored using platform-backed secure storage.
- All requests use TLS. The server enforces authorization for every conversation and message identifier.
- Each client event carries a unique `eventId`; the server deduplicates retries.

## Event envelope

Every WebSocket frame is a UTF-8 JSON object with this envelope:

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

Server events include the same envelope and may include `sequence` for ordered replay within a conversation.

## Client commands

### message.send

```json
{
  "conversationId": "conversation-uuid",
  "clientMessageId": "uuid",
  "kind": "text",
  "ciphertext": "base64-encoded-encrypted-payload",
  "replyToMessageId": null
}
```

The server validates membership and size limits, stores the opaque ciphertext, and acknowledges the client message identifier. Plaintext message content must not be sent to or logged by the production server.

### message.retry

Retries use the original `clientMessageId`. The server must be idempotent and return the original server message if it was already accepted.

### conversation.read

```json
{
  "conversationId": "conversation-uuid",
  "lastReadMessageId": "message-uuid"
}
```

Read receipts are emitted only when the account privacy setting permits them.

### typing.update

```json
{
  "conversationId": "conversation-uuid",
  "isTyping": true,
  "expiresInMs": 5000
}
```

Typing is ephemeral, rate-limited, and expires automatically. It must not be persisted as message history.

## Server events

- `message.accepted`: confirms server persistence and returns `serverMessageId`, `clientMessageId`, and `sequence`.
- `message.created`: delivers a new opaque message envelope to authorized conversation devices.
- `message.delivery`: reports device delivery state when enabled.
- `conversation.read`: reports the last read message when privacy settings allow it.
- `typing.changed`: ephemeral typing state.
- `sync.required`: tells the client to fetch events after its last acknowledged cursor.
- `session.revoked`: invalidates a device session and requires re-authentication.
- `error`: stable machine-readable code and safe user-facing message.

## Reliability and sync

- Client keeps a durable outbox with states: queued, sending, accepted, delivered, failed.
- The outbox is idempotent by `clientMessageId`; reconnects replay unacknowledged commands.
- Server maintains a per-user/device sync cursor. Clients request events after the last committed cursor.
- Client applies events transactionally and advances the cursor only after local commit.
- Exponential backoff with jitter is required; retry limits must not silently discard unsent messages.
- Message order is determined by server sequence within a conversation, not device wall-clock time.

## Security requirements

- Production message payloads are end-to-end encrypted before leaving the device. The backend stores opaque ciphertext and routing metadata only.
- Attachment bytes are encrypted client-side before upload; signed URLs are short-lived and scoped to a single object.
- Key bundles/prekeys are authenticated, rate-limited and protected against replay.
- Group membership changes trigger cryptographic membership updates before new members can read subsequent messages.
- Logs exclude access tokens, message bodies, ciphertext payloads, attachment contents and private key material.
- The API must enforce payload size, upload quotas, per-account/device rate limits and abuse controls.

## Not yet implemented

The repository currently contains client-side domain contracts and a preview-only repository. There is no deployed API, WebSocket server, authentication service, encrypted database, production outbox or cryptographic session implementation yet.
