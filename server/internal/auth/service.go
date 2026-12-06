package auth

import (
	"context"
	"errors"
	"net/mail"
	"regexp"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/yataypak/HayChat/server/internal/verification"
)

var (
	ErrInvalidCredentials = errors.New("invalid credentials")
	ErrAccountExists = errors.New("account already exists")
	ErrInvalidRequest = errors.New("invalid authentication request")
)

var e164Pattern = regexp.MustCompile(`^\+[1-9][0-9]{7,14}$`)

type Service struct {
	db *pgxpool.Pool
	accessSecret []byte
	now func() time.Time
}

type Session struct {
	AccountID string `json:"account_id"`
	DeviceID string `json:"device_id"`
	AccessToken string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	TokenType string `json:"token_type"`
	AccessExpiresAt time.Time `json:"access_expires_at"`
	RefreshExpiresAt time.Time `json:"refresh_expires_at"`
}

type RegisterInput struct {
	Phone string
	DisplayName string
	Password string
	VerificationToken string
	DeviceName string
	Platform string
}

type LoginInput struct {
	Phone string
	Password string
	DeviceName string
	Platform string
}

func New(db *pgxpool.Pool, accessSecret []byte) (*Service, error) {
	if db == nil || len(accessSecret) < 32 { return nil, errors.New("auth service requires database and 32-byte access secret") }
	return &Service{db:db, accessSecret:append([]byte(nil),accessSecret...), now:time.Now}, nil
}

func (s *Service) Register(ctx context.Context, in RegisterInput) (Session,error) {
	in.Phone = strings.TrimSpace(in.Phone)
	in.DisplayName = strings.TrimSpace(in.DisplayName)
	if !e164Pattern.MatchString(in.Phone) || len(in.DisplayName)<1 || len(in.DisplayName)>80 || !validDevice(in.DeviceName,in.Platform) { return Session{},ErrInvalidRequest }
	passwordHash,err:=hashPassword(in.Password); if err!=nil { return Session{},err }
	accountID,err:=newUUID(); if err!=nil{return Session{},err}
	deviceID,err:=newUUID(); if err!=nil{return Session{},err}
	sessionID,err:=newUUID(); if err!=nil{return Session{},err}
	refresh,refreshHash,err:=newRefreshToken(); if err!=nil{return Session{},err}
	now:=s.now().UTC(); refreshExpires:=now.Add(30*24*time.Hour)
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{}); if err!=nil{return Session{},errors.New("registration unavailable")}
	defer func(){_ = tx.Rollback(context.Background())}()
	if err=verification.ConsumeGrantTx(ctx,tx,in.Phone,"signup",in.VerificationToken,now); err!=nil {
		if errors.Is(err,verification.ErrInvalidCode){return Session{},ErrInvalidCredentials}
		return Session{},errors.New("registration unavailable")
	}
	_,err=tx.Exec(ctx,`INSERT INTO accounts(id,phone_e164,display_name,password_hash) VALUES($1,$2,$3,$4)`,accountID,in.Phone,in.DisplayName,passwordHash)
	if err!=nil {
		if strings.Contains(strings.ToLower(err.Error()),"unique"){return Session{},ErrAccountExists}
		return Session{},errors.New("registration unavailable")
	}
	_,err=tx.Exec(ctx,`INSERT INTO devices(id,account_id,device_name,platform,last_seen_at) VALUES($1,$2,$3,$4,$5)`,deviceID,accountID,in.DeviceName,in.Platform,now)
	if err!=nil{return Session{},errors.New("registration unavailable")}
	_,err=tx.Exec(ctx,`INSERT INTO refresh_sessions(id,account_id,device_id,token_hash,expires_at) VALUES($1,$2,$3,$4,$5)`,sessionID,accountID,deviceID,refreshHash,refreshExpires)
	if err!=nil{return Session{},errors.New("registration unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,now); if err!=nil{return Session{},err}
	if err=tx.Commit(ctx); err!=nil{return Session{},errors.New("registration unavailable")}
	return Session{AccountID:accountID,DeviceID:deviceID,AccessToken:access,RefreshToken:refresh,TokenType:"Bearer",AccessExpiresAt:accessExpires,RefreshExpiresAt:refreshExpires},nil
}

func (s *Service) Login(ctx context.Context,in LoginInput)(Session,error){
	in.Phone=strings.TrimSpace(in.Phone)
	if !e164Pattern.MatchString(in.Phone)||len(in.Password)==0||len(in.Password)>128||!validDevice(in.DeviceName,in.Platform){return Session{},ErrInvalidCredentials}
	var accountID,passwordHash,status string
	err:=s.db.QueryRow(ctx,`SELECT id::text,password_hash,status FROM accounts WHERE phone_e164=$1`,in.Phone).Scan(&accountID,&passwordHash,&status)
	if err!=nil||status!="active"||!verifyPassword(passwordHash,in.Password){return Session{},ErrInvalidCredentials}
	deviceID,err:=newUUID();if err!=nil{return Session{},err}
	sessionID,err:=newUUID();if err!=nil{return Session{},err}
	refresh,refreshHash,err:=newRefreshToken();if err!=nil{return Session{},err}
	now:=s.now().UTC(); refreshExpires:=now.Add(30*24*time.Hour)
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{});if err!=nil{return Session{},errors.New("login unavailable")}
	defer func(){_ = tx.Rollback(context.Background())}()
	_,err=tx.Exec(ctx,`INSERT INTO devices(id,account_id,device_name,platform,last_seen_at) VALUES($1,$2,$3,$4,$5)`,deviceID,accountID,in.DeviceName,in.Platform,now)
	if err!=nil{return Session{},errors.New("login unavailable")}
	_,err=tx.Exec(ctx,`INSERT INTO refresh_sessions(id,account_id,device_id,token_hash,expires_at) VALUES($1,$2,$3,$4,$5)`,sessionID,accountID,deviceID,refreshHash,refreshExpires)
	if err!=nil{return Session{},errors.New("login unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,now);if err!=nil{return Session{},err}
	if err=tx.Commit(ctx);err!=nil{return Session{},errors.New("login unavailable")}
	return Session{AccountID:accountID,DeviceID:deviceID,AccessToken:access,RefreshToken:refresh,TokenType:"Bearer",AccessExpiresAt:accessExpires,RefreshExpiresAt:refreshExpires},nil
}

func (s *Service) Refresh(ctx context.Context,token string)(Session,error){
	if len(token)<40||len(token)>64{return Session{},ErrInvalidCredentials}
	oldHash:=hashRefreshToken(token)
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{});if err!=nil{return Session{},errors.New("session refresh unavailable")}
	defer func(){_ = tx.Rollback(context.Background())}()
	var sessionID,accountID,deviceID string
	err=tx.QueryRow(ctx,`SELECT rs.id::text,rs.account_id::text,rs.device_id::text
		FROM refresh_sessions rs JOIN accounts a ON a.id=rs.account_id
		WHERE rs.token_hash=$1 AND rs.revoked_at IS NULL AND rs.expires_at>$2 AND a.status='active'
		FOR UPDATE OF rs`,oldHash,s.now().UTC()).Scan(&sessionID,&accountID,&deviceID)
	if err!=nil{return Session{},ErrInvalidCredentials}
	refresh,newHash,err:=newRefreshToken();if err!=nil{return Session{},err}
	now:=s.now().UTC(); refreshExpires:=now.Add(30*24*time.Hour)
	_,err=tx.Exec(ctx,"UPDATE refresh_sessions SET token_hash=$2,expires_at=$3 WHERE id=$1",sessionID,newHash,refreshExpires)
	if err!=nil{return Session{},errors.New("session refresh unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,now);if err!=nil{return Session{},err}
	if err=tx.Commit(ctx);err!=nil{return Session{},errors.New("session refresh unavailable")}
	return Session{AccountID:accountID,DeviceID:deviceID,AccessToken:access,RefreshToken:refresh,TokenType:"Bearer",AccessExpiresAt:accessExpires,RefreshExpiresAt:refreshExpires},nil
}

func (s *Service) Logout(ctx context.Context,token string)error{
	if len(token)<40||len(token)>64{return nil}
	_,err:=s.db.Exec(ctx,"UPDATE refresh_sessions SET revoked_at=$2 WHERE token_hash=$1 AND revoked_at IS NULL",hashRefreshToken(token),s.now().UTC())
	if err!=nil{return errors.New("logout unavailable")}
	return nil
}

func validDevice(name,platform string)bool{
	name=strings.TrimSpace(name)
	if len(name)<1||len(name)>80{return false}
	switch platform{case "android","ios","web","desktop":return true}
	return false
}

// ValidateEmail is intentionally not used for account identity; HayChat
// accounts are phone-number based. Keep this helper out of request flows.
var _ = mail.ParseAddress
