package main

import (
	"context"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	authservice "github.com/yataypak/HayChat/server/internal/auth"
)

var messageUUIDPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$`)

type conversationSummary struct {
	ID        string    `json:"id"`
	Kind      string    `json:"kind"`
	Title     string    `json:"title,omitempty"`
	UpdatedAt time.Time `json:"updated_at"`
}

type encryptedMessage struct {
	ID              string    `json:"id"`
	ConversationID  string    `json:"conversation_id"`
	SenderAccountID string    `json:"sender_account_id"`
	SenderDeviceID  string    `json:"sender_device_id"`
	ClientMessageID string    `json:"client_message_id"`
	MessageType     string    `json:"message_type"`
	Ciphertext      string    `json:"ciphertext"`
	EncryptedHeader string    `json:"encrypted_header"`
	ReplyToMessageID *string  `json:"reply_to_message_id,omitempty"`
	CreatedAt       time.Time `json:"created_at"`
}

type sendEncryptedMessageRequest struct {
	ClientMessageID string  `json:"client_message_id"`
	MessageType     string  `json:"message_type"`
	Ciphertext      string  `json:"ciphertext"`
	EncryptedHeader string  `json:"encrypted_header"`
	ReplyToMessageID *string `json:"reply_to_message_id"`
}

func newMessageUUID() (string, error) {
	var b [16]byte
	if _, err := rand.Read(b[:]); err != nil {
		return "", errors.New("could not create message identifier")
	}
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	raw := hex.EncodeToString(b[:])
	return fmt.Sprintf("%s-%s-%s-%s-%s", raw[:8], raw[8:12], raw[12:16], raw[16:20], raw[20:]), nil
}

func (a api) listConversations(w http.ResponseWriter, r *http.Request, claims authservice.Claims) {
	if a.db == nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "database_unavailable"})
		return
	}
	rows, err := a.db.Query(r.Context(), `
		SELECT c.id::text, c.kind, COALESCE(c.title, ''), c.updated_at
		FROM conversations c
		JOIN conversation_members cm ON cm.conversation_id = c.id
		WHERE cm.account_id = $1 AND cm.left_at IS NULL
		ORDER BY c.updated_at DESC, c.id DESC
		LIMIT 200
	`, claims.Subject)
	if err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "conversations_unavailable"})
		return
	}
	defer rows.Close()
	items := make([]conversationSummary, 0)
	for rows.Next() {
		var item conversationSummary
		if err := rows.Scan(&item.ID, &item.Kind, &item.Title, &item.UpdatedAt); err != nil {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "conversations_unavailable"})
			return
		}
		items = append(items, item)
	}
	if rows.Err() != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "conversations_unavailable"})
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(items)
}

func (a api) listConversationMessages(w http.ResponseWriter, r *http.Request, claims authservice.Claims) {
	if a.db == nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "database_unavailable"})
		return
	}
	conversationID := r.PathValue("conversationID")
	if !messageUUIDPattern.MatchString(conversationID) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_conversation_id"})
		return
	}
	limit := 50
	if raw := r.URL.Query().Get("limit"); raw != "" {
		value, err := strconv.Atoi(raw)
		if err != nil || value < 1 || value > 100 {
			writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_limit"})
			return
		}
		limit = value
	}
	before := strings.TrimSpace(r.URL.Query().Get("before"))
	if before != "" && !messageUUIDPattern.MatchString(before) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_cursor"})
		return
	}
	var member bool
	if err := a.db.QueryRow(r.Context(), `
		SELECT EXISTS(SELECT 1 FROM conversation_members
		WHERE conversation_id=$1 AND account_id=$2 AND left_at IS NULL)
	`, conversationID, claims.Subject).Scan(&member); err != nil || !member {
		writeJSON(w, http.StatusNotFound, response{OK: false, Error: "conversation_not_found"})
		return
	}
	rows, err := a.db.Query(r.Context(), `
		SELECT m.id::text, m.conversation_id::text, m.sender_account_id::text,
		       m.sender_device_id::text, m.client_message_id::text, m.message_type,
		       m.ciphertext, m.encrypted_header, m.reply_to_message_id::text, m.created_at
		FROM messages m
		WHERE m.conversation_id=$1
		  AND ($2::uuid IS NULL OR (m.created_at,m.id) <
		      (SELECT cursor.created_at,cursor.id FROM messages cursor
		       WHERE cursor.id=$2 AND cursor.conversation_id=$1))
		ORDER BY m.created_at DESC, m.id DESC
		LIMIT $3
	`, conversationID, nullableUUID(before), limit)
	if err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "messages_unavailable"})
		return
	}
	defer rows.Close()
	items := make([]encryptedMessage, 0)
	for rows.Next() {
		var item encryptedMessage
		var ciphertext, header []byte
		if err := rows.Scan(&item.ID, &item.ConversationID, &item.SenderAccountID,
			&item.SenderDeviceID, &item.ClientMessageID, &item.MessageType,
			&ciphertext, &header, &item.ReplyToMessageID, &item.CreatedAt); err != nil {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "messages_unavailable"})
			return
		}
		item.Ciphertext = base64.StdEncoding.EncodeToString(ciphertext)
		item.EncryptedHeader = base64.StdEncoding.EncodeToString(header)
		items = append(items, item)
	}
	if rows.Err() != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "messages_unavailable"})
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(items)
}

func nullableUUID(value string) any {
	if value == "" {
		return nil
	}
	return value
}

func (a api) sendEncryptedMessage(w http.ResponseWriter, r *http.Request, claims authservice.Claims) {
	if a.db == nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "database_unavailable"})
		return
	}
	conversationID := r.PathValue("conversationID")
	if !messageUUIDPattern.MatchString(conversationID) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_conversation_id"})
		return
	}
	var req sendEncryptedMessageRequest
	if !decodeRequest(w, r, &req) {
		return
	}
	if !messageUUIDPattern.MatchString(req.ClientMessageID) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_client_message_id"})
		return
	}
	switch req.MessageType {
	case "text", "image", "video", "audio", "file", "location":
	default:
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_message_type"})
		return
	}
	ciphertext, err := base64.StdEncoding.DecodeString(req.Ciphertext)
	if err != nil || len(ciphertext) < 1 || len(ciphertext) > 1<<20 {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_ciphertext"})
		return
	}
	header, err := base64.StdEncoding.DecodeString(req.EncryptedHeader)
	if err != nil || len(header) < 1 || len(header) > 16<<10 {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_encrypted_header"})
		return
	}
	if req.ReplyToMessageID != nil && !messageUUIDPattern.MatchString(*req.ReplyToMessageID) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_reply_id"})
		return
	}
	messageID, err := newMessageUUID()
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, response{OK: false, Error: "message_id_unavailable"})
		return
	}
	ctx := r.Context()
	tx, err := a.db.Begin(ctx)
	if err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
		return
	}
	defer func() { _ = tx.Rollback(context.Background()) }()
	var member bool
	err = tx.QueryRow(ctx, `
		SELECT EXISTS(
			SELECT 1 FROM conversation_members cm
			JOIN devices d ON d.account_id=cm.account_id
			WHERE cm.conversation_id=$1 AND cm.account_id=$2
			  AND cm.left_at IS NULL AND d.id=$3 AND d.revoked_at IS NULL
		)
	`, conversationID, claims.Subject, claims.DeviceID).Scan(&member)
	if err != nil || !member {
		writeJSON(w, http.StatusNotFound, response{OK: false, Error: "conversation_not_found"})
		return
	}
	if req.ReplyToMessageID != nil {
		var replyExists bool
		if err := tx.QueryRow(ctx, `
			SELECT EXISTS(SELECT 1 FROM messages WHERE id=$1 AND conversation_id=$2)
		`, *req.ReplyToMessageID, conversationID).Scan(&replyExists); err != nil || !replyExists {
			writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_reply_id"})
			return
		}
	}
	var createdAt time.Time
	err = tx.QueryRow(ctx, `
		INSERT INTO messages(id,conversation_id,sender_account_id,sender_device_id,
			client_message_id,message_type,ciphertext,encrypted_header,reply_to_message_id)
		VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9)
		ON CONFLICT(sender_device_id,client_message_id) DO NOTHING
		RETURNING created_at
	`, messageID, conversationID, claims.Subject, claims.DeviceID, req.ClientMessageID,
		req.MessageType, ciphertext, header, req.ReplyToMessageID).Scan(&createdAt)
	if errors.Is(err, pgx.ErrNoRows) {
		var existingID, existingConversation string
		err = tx.QueryRow(ctx, `
			SELECT id::text,conversation_id::text FROM messages
			WHERE sender_device_id=$1 AND client_message_id=$2
		`, claims.DeviceID, req.ClientMessageID).Scan(&existingID, &existingConversation)
		if err != nil || existingConversation != conversationID {
			writeJSON(w, http.StatusConflict, response{OK: false, Error: "idempotency_conflict"})
			return
		}
		if err := tx.Commit(ctx); err != nil {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
			return
		}
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		w.WriteHeader(http.StatusOK)
		_ = json.NewEncoder(w).Encode(map[string]any{"ok": true, "message_id": existingID, "client_message_id": req.ClientMessageID, "duplicate": true})
		return
	}
	if err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
		return
	}
	_, err = tx.Exec(ctx, `
		INSERT INTO message_outbox(message_id,recipient_account_id,recipient_device_id,event_ciphertext)
		SELECT $1,cm.account_id,d.id,$2
		FROM conversation_members cm
		JOIN devices d ON d.account_id=cm.account_id
		WHERE cm.conversation_id=$3 AND cm.left_at IS NULL
		  AND d.revoked_at IS NULL AND d.id<>$4
		ON CONFLICT(message_id,recipient_device_id) DO NOTHING
	`, messageID, ciphertext, conversationID, claims.DeviceID)
	if err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
		return
	}
	if _, err = tx.Exec(ctx, "UPDATE conversations SET updated_at=$2 WHERE id=$1", conversationID, createdAt); err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
		return
	}
	if err := tx.Commit(ctx); err != nil {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "message_send_unavailable"})
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(http.StatusAccepted)
	_ = json.NewEncoder(w).Encode(map[string]any{"ok": true, "message_id": messageID, "client_message_id": req.ClientMessageID, "accepted_at": createdAt})
}
