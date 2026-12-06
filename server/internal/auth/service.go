package auth

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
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
	ErrRateLimited = errors.New("login rate limited")
	ErrDeviceLimit = errors.New("active device limit reached")
	ErrInvalidRequest = errors.New("invalid authentication request")
)

var uuidPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$`)
var e164Pattern = regexp.MustCompile(`^\+[1-9][0-9]{7,14}package auth

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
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
	ErrRateLimited = errors.New("login rate limited")
	ErrDeviceLimit = errors.New("active device limit reached")
	ErrInvalidRequest = errors.New("invalid authentication request")
)

var uuidPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$`)
)
var emailPattern = regexp.MustCompile(`^[^@\s]+@[^@\s]+\.[^@\s]+package auth

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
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
	ErrRateLimited = errors.New("login rate limited")
	ErrDeviceLimit = errors.New("active device limit reached")
	ErrInvalidRequest = errors.New("invalid authentication request")
)

var uuidPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$`)
)
var usernamePattern = regexp.MustCompile(`^[a-z0-9_]{3,32}package auth

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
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
	ErrRateLimited = errors.New("login rate limited")
	ErrDeviceLimit = errors.New("active device limit reached")
	ErrInvalidRequest = errors.New("invalid authentication request")
)

var uuidPattern = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$`)
)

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
	Email string
	Username string
	DisplayName string
	Password string
	VerificationToken string
	DeviceName string
	Platform string
}

type LoginInput struct {
	Identifier string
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
	in.Email = strings.ToLower(strings.TrimSpace(in.Email))
	in.Username = strings.ToLower(strings.TrimSpace(in.Username))
	in.DisplayName = strings.TrimSpace(in.DisplayName)
	if !e164Pattern.MatchString(in.Phone) || (in.Email!="" && (len(in.Email)>254 || !emailPattern.MatchString(in.Email))) || (in.Username!="" && !usernamePattern.MatchString(in.Username)) || len(in.DisplayName)<1 || len(in.DisplayName)>80 || !validDevice(in.DeviceName,in.Platform) { return Session{},ErrInvalidRequest }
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
	_,err=tx.Exec(ctx,`INSERT INTO accounts(id,phone_e164,email,username,display_name,password_hash) VALUES($1,$2,NULLIF($3,''),NULLIF($4,''),$5,$6)`,accountID,in.Phone,in.Email,in.Username,in.DisplayName,passwordHash)
	if err!=nil {
		if strings.Contains(strings.ToLower(err.Error()),"unique"){return Session{},ErrAccountExists}
		return Session{},errors.New("registration unavailable")
	}
	_,err=tx.Exec(ctx,`INSERT INTO devices(id,account_id,device_name,platform,last_seen_at) VALUES($1,$2,$3,$4,$5)`,deviceID,accountID,in.DeviceName,in.Platform,now)
	if err!=nil{return Session{},errors.New("registration unavailable")}
	_,err=tx.Exec(ctx,`INSERT INTO refresh_sessions(id,account_id,device_id,token_hash,expires_at) VALUES($1,$2,$3,$4,$5)`,sessionID,accountID,deviceID,refreshHash,refreshExpires)
	if err!=nil{return Session{},errors.New("registration unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,sessionID,now); if err!=nil{return Session{},err}
	if err=tx.Commit(ctx); err!=nil{return Session{},errors.New("registration unavailable")}
	return Session{AccountID:accountID,DeviceID:deviceID,AccessToken:access,RefreshToken:refresh,TokenType:"Bearer",AccessExpiresAt:accessExpires,RefreshExpiresAt:refreshExpires},nil
}

func (s *Service) Login(ctx context.Context,in LoginInput,remoteIP string)(Session,error){
	identifier,ok:=normalizeLoginIdentifier(in.Identifier)
	if in.Identifier=="" { identifier,ok=normalizeLoginIdentifier(in.Phone) }
	if !ok||len(in.Password)==0||len(in.Password)>128||!validDevice(in.DeviceName,in.Platform)||strings.TrimSpace(remoteIP)==""{return Session{},ErrInvalidCredentials}
	identifierHash,ipHash:=s.loginRateHashes(identifier,remoteIP)
	if err:=s.recordLoginAttempt(ctx,identifierHash,ipHash);err!=nil{return Session{},err}
	var accountID,passwordHash,status string
	err:=s.db.QueryRow(ctx,`SELECT id::text,password_hash,status FROM accounts WHERE phone_e164=$1 OR lower(email)=$1 OR lower(username)=$1`,identifier).Scan(&accountID,&passwordHash,&status)
	if err!=nil||status!="active"||!verifyPassword(passwordHash,in.Password){return Session{},ErrInvalidCredentials}
	deviceID,err:=newUUID();if err!=nil{return Session{},err}
	sessionID,err:=newUUID();if err!=nil{return Session{},err}
	refresh,refreshHash,err:=newRefreshToken();if err!=nil{return Session{},err}
	now:=s.now().UTC(); refreshExpires:=now.Add(30*24*time.Hour)
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{});if err!=nil{return Session{},errors.New("login unavailable")}
	defer func(){_ = tx.Rollback(context.Background())}()
	if _,err=tx.Exec(ctx,"SELECT pg_advisory_xact_lock(hashtextextended($1,0))","devices:"+accountID);err!=nil{return Session{},errors.New("login unavailable")}
	var activeDevices int
	if err=tx.QueryRow(ctx,"SELECT count(*) FROM devices WHERE account_id=$1 AND revoked_at IS NULL",accountID).Scan(&activeDevices);err!=nil{return Session{},errors.New("login unavailable")}
	if activeDevices>=10{return Session{},ErrDeviceLimit}
	_,err=tx.Exec(ctx,`INSERT INTO devices(id,account_id,device_name,platform,last_seen_at) VALUES($1,$2,$3,$4,$5)`,deviceID,accountID,in.DeviceName,in.Platform,now)
	if err!=nil{return Session{},errors.New("login unavailable")}
	_,err=tx.Exec(ctx,`INSERT INTO refresh_sessions(id,account_id,device_id,token_hash,expires_at) VALUES($1,$2,$3,$4,$5)`,sessionID,accountID,deviceID,refreshHash,refreshExpires)
	if err!=nil{return Session{},errors.New("login unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,sessionID,now);if err!=nil{return Session{},err}
	if err=tx.Commit(ctx);err!=nil{return Session{},errors.New("login unavailable")}
	_,_ = s.db.Exec(ctx,"DELETE FROM auth_login_attempts WHERE identifier_hash=$1",identifierHash)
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
		JOIN devices d ON d.id=rs.device_id AND d.account_id=rs.account_id AND d.revoked_at IS NULL
		WHERE rs.token_hash=$1 AND rs.revoked_at IS NULL AND rs.expires_at>$2 AND a.status='active'
		FOR UPDATE OF rs`,oldHash,s.now().UTC()).Scan(&sessionID,&accountID,&deviceID)
	if err!=nil{return Session{},ErrInvalidCredentials}
	refresh,newHash,err:=newRefreshToken();if err!=nil{return Session{},err}
	now:=s.now().UTC(); refreshExpires:=now.Add(30*24*time.Hour)
	_,err=tx.Exec(ctx,"UPDATE refresh_sessions SET token_hash=$2,expires_at=$3 WHERE id=$1",sessionID,newHash,refreshExpires)
	if err!=nil{return Session{},errors.New("session refresh unavailable")}
	access,accessExpires,err:=signAccess(s.accessSecret,accountID,deviceID,sessionID,now);if err!=nil{return Session{},err}
	if err=tx.Commit(ctx);err!=nil{return Session{},errors.New("session refresh unavailable")}
	return Session{AccountID:accountID,DeviceID:deviceID,AccessToken:access,RefreshToken:refresh,TokenType:"Bearer",AccessExpiresAt:accessExpires,RefreshExpiresAt:refreshExpires},nil
}

func (s *Service) Logout(ctx context.Context,token string)error{
	if len(token)<40||len(token)>64{return nil}
	_,err:=s.db.Exec(ctx,"UPDATE refresh_sessions SET revoked_at=$2 WHERE token_hash=$1 AND revoked_at IS NULL",hashRefreshToken(token),s.now().UTC())
	if err!=nil{return errors.New("logout unavailable")}
	return nil
}


func (s *Service) loginRateHashes(identifier,ip string)([]byte,[]byte){
	identifierMAC:=hmac.New(sha256.New,s.accessSecret);_,_=identifierMAC.Write([]byte("haychat:login-identifier:v1\\x00"+identifier))
	ipMAC:=hmac.New(sha256.New,s.accessSecret);_,_=ipMAC.Write([]byte("haychat:login-ip:v1\\x00"+ip))
	return identifierMAC.Sum(nil),ipMAC.Sum(nil)
}

func (s *Service) recordLoginAttempt(ctx context.Context,phoneHash,ipHash []byte)error{
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{});if err!=nil{return errors.New("login unavailable")}
	defer func(){_=tx.Rollback(context.Background())}()
	if _,err=tx.Exec(ctx,"SELECT pg_advisory_xact_lock(hashtextextended($1,0))","login-phone:"+hex.EncodeToString(phoneHash));err!=nil{return errors.New("login unavailable")}
	if _,err=tx.Exec(ctx,"SELECT pg_advisory_xact_lock(hashtextextended($1,0))","login-ip:"+hex.EncodeToString(ipHash));err!=nil{return errors.New("login unavailable")}
	now:=s.now().UTC()
	if _,err=tx.Exec(ctx,"DELETE FROM auth_login_attempts WHERE created_at < $1",now.Add(-24*time.Hour));err!=nil{return errors.New("login unavailable")}
	var phoneCount,ipCount int
	if err=tx.QueryRow(ctx,"SELECT count(*) FROM auth_login_attempts WHERE identifier_hash=$1 AND created_at>$2",phoneHash,now.Add(-15*time.Minute)).Scan(&phoneCount);err!=nil{return errors.New("login unavailable")}
	if err=tx.QueryRow(ctx,"SELECT count(*) FROM auth_login_attempts WHERE ip_hash=$1 AND created_at>$2",ipHash,now.Add(-15*time.Minute)).Scan(&ipCount);err!=nil{return errors.New("login unavailable")}
	if phoneCount>=5||ipCount>=30{return ErrRateLimited}
	if _,err=tx.Exec(ctx,"INSERT INTO auth_login_attempts(phone_hash,ip_hash,created_at) VALUES($1,$2,$3)",phoneHash,ipHash,now);err!=nil{return errors.New("login unavailable")}
	if err=tx.Commit(ctx);err!=nil{return errors.New("login unavailable")}
	return nil
}

func normalizeLoginIdentifier(value string)(string,bool){
	value=strings.ToLower(strings.TrimSpace(value))
	if e164Pattern.MatchString(value){return value,true}
	if len(value)<=254&&emailPattern.MatchString(value){return value,true}
	if usernamePattern.MatchString(value){return value,true}
	return "",false
}

func validDevice(name,platform string)bool{
	name=strings.TrimSpace(name)
	if len(name)<1||len(name)>80{return false}
	switch platform{case "android","ios","web","desktop":return true}
	return false
}


type Device struct {
	ID string `json:"id"`
	Name string `json:"device_name"`
	Platform string `json:"platform"`
	CreatedAt time.Time `json:"created_at"`
	LastSeenAt *time.Time `json:"last_seen_at,omitempty"`
}

func (s *Service) Authenticate(ctx context.Context,token string)(Claims,error){
	claims,err:=parseAccess(s.accessSecret,token,s.now().UTC())
	if err!=nil{return Claims{},ErrInvalidCredentials}
	var active bool
	err=s.db.QueryRow(ctx,`SELECT EXISTS(
		SELECT 1 FROM refresh_sessions rs
		JOIN accounts a ON a.id=rs.account_id
		JOIN devices d ON d.id=rs.device_id AND d.account_id=rs.account_id
		WHERE rs.id=$1 AND rs.account_id=$2 AND rs.device_id=$3
		  AND rs.revoked_at IS NULL AND rs.expires_at>$4
		  AND a.status='active' AND d.revoked_at IS NULL
	)`,claims.SessionID,claims.Subject,claims.DeviceID,s.now().UTC()).Scan(&active)
	if err!=nil||!active{return Claims{},ErrInvalidCredentials}
	return claims,nil
}

func (s *Service) ListDevices(ctx context.Context,accountID string)([]Device,error){
	rows,err:=s.db.Query(ctx,`SELECT id::text,device_name,platform,created_at,last_seen_at
		FROM devices WHERE account_id=$1 AND revoked_at IS NULL ORDER BY last_seen_at DESC NULLS LAST,created_at DESC`,accountID)
	if err!=nil{return nil,errors.New("could not list devices")}
	defer rows.Close()
	devices:=make([]Device,0)
	for rows.Next(){
		var d Device
		if err:=rows.Scan(&d.ID,&d.Name,&d.Platform,&d.CreatedAt,&d.LastSeenAt);err!=nil{return nil,errors.New("could not list devices")}
		devices=append(devices,d)
	}
	if err:=rows.Err();err!=nil{return nil,errors.New("could not list devices")}
	return devices,nil
}

func (s *Service) RevokeDevice(ctx context.Context,accountID,deviceID string)error{
	if !uuidPattern.MatchString(deviceID){return ErrInvalidRequest}
	tx,err:=s.db.BeginTx(ctx,pgx.TxOptions{});if err!=nil{return errors.New("could not revoke device")}
	defer func(){_=tx.Rollback(context.Background())}()
	tag,err:=tx.Exec(ctx,"UPDATE devices SET revoked_at=$3 WHERE id=$1 AND account_id=$2 AND revoked_at IS NULL",deviceID,accountID,s.now().UTC())
	if err!=nil{return errors.New("could not revoke device")}
	if tag.RowsAffected()!=1{return ErrInvalidRequest}
	if _,err=tx.Exec(ctx,"UPDATE refresh_sessions SET revoked_at=$3 WHERE device_id=$1 AND account_id=$2 AND revoked_at IS NULL",deviceID,accountID,s.now().UTC());err!=nil{return errors.New("could not revoke device")}
	if err=tx.Commit(ctx);err!=nil{return errors.New("could not revoke device")}
	return nil
}

