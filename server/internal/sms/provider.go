// Package sms contains outbound SMS provider adapters.
package sms

import "context"

// Provider sends a one-time verification message. Implementations must never
// log message bodies, phone numbers, credentials, or provider response bodies.
type Provider interface {
	SendVerification(ctx context.Context, phone, code string) error
}
