package main

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
)

type deviceSession struct {
	SessionID  string     `json:"session_id"`
	DeviceID   string     `json:"device_id"`
	DeviceName string     `json:"device_name"`
	Platform   string     `json:"platform"`
	CreatedAt  time.Time  `json:"created_at"`
	LastSeenAt *time.Time `json:"last_seen_at,omitempty"`
	ExpiresAt  time.Time  `json:"expires_at"`
	Current    bool       `json:"current"`
}

type sessionsResponse struct {
	OK       bool            `json:"ok"`
	Sessions []deviceSession `json:"sessions"`
}

type revokeSessionsRequest struct {
	SessionID string `json:"session_id,omitempty"`
	AllOthers bool   `json:"all_others,omitempty"`
}

type revokeSessionsResponse struct {
	OK      bool  `json:"ok"`
	Revoked int64 `json:"revoked"`
}

func (a api) listSessions(w http.ResponseWriter, r *http.Request) {
	identity, ok := r.Context().Value(authContextKey{}).(authContext)
	if !ok {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "authentication_required"})
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 4*time.Second)
	defer cancel()
	rows, err := a.db.Query(ctx, `SELECT rs.id::text, d.id::text, d.device_name, d.platform,
		rs.created_at, d.last_seen_at, rs.expires_at, (rs.id=$2)
		FROM refresh_sessions rs
		JOIN devices d ON d.id=rs.device_id AND d.account_id=rs.account_id
		WHERE rs.account_id=$1 AND rs.revoked_at IS NULL AND rs.expires_at > now()
		  AND d.revoked_at IS NULL
		ORDER BY (rs.id=$2) DESC, d.last_seen_at DESC NULLS LAST, rs.created_at DESC`,
		identity.AccountID, identity.SessionID)
	if err != nil {
		authInternalError(w)
		return
	}
	defer rows.Close()
	result := sessionsResponse{OK: true, Sessions: make([]deviceSession, 0)}
	for rows.Next() {
		var item deviceSession
		if err := rows.Scan(&item.SessionID, &item.DeviceID, &item.DeviceName, &item.Platform,
			&item.CreatedAt, &item.LastSeenAt, &item.ExpiresAt, &item.Current); err != nil {
			authInternalError(w)
			return
		}
		result.Sessions = append(result.Sessions, item)
	}
	if err := rows.Err(); err != nil {
		authInternalError(w)
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(result)
}

func (a api) revokeSessions(w http.ResponseWriter, r *http.Request) {
	identity, ok := r.Context().Value(authContextKey{}).(authContext)
	if !ok {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "authentication_required"})
		return
	}
	var input revokeSessionsRequest
	if !decodeAuthJSON(w, r, &input) {
		return
	}
	input.SessionID = strings.TrimSpace(input.SessionID)
	if input.AllOthers == (input.SessionID != "") {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "choose_session_or_all_others"})
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 4*time.Second)
	defer cancel()
	var tag pgconn.CommandTag
	var err error
	if input.AllOthers {
		tag, err = a.db.Exec(ctx, `UPDATE refresh_sessions SET revoked_at=now()
			WHERE account_id=$1 AND id<>$2 AND revoked_at IS NULL AND expires_at>now()`,
			identity.AccountID, identity.SessionID)
	} else {
		tag, err = a.db.Exec(ctx, `UPDATE refresh_sessions SET revoked_at=now()
			WHERE account_id=$1 AND id=$2 AND id<>$3 AND revoked_at IS NULL AND expires_at>now()`,
			identity.AccountID, input.SessionID, identity.SessionID)
	}
	if err != nil {
		authInternalError(w)
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(revokeSessionsResponse{OK: true, Revoked: tag.RowsAffected()})
}
