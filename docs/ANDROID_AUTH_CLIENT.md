# Android authentication client

The Flutter Android client includes a login screen backed by the API authentication endpoints.

## Login

The screen accepts a single identifier field. The value may be an E.164 phone number, email address, or username. The client sends:

```json
{
  "identifier": "+905551112233",
  "password": "user-password",
  "device_name": "Android Telefon",
  "platform": "android"
}
```

Endpoint: `POST /v1/auth/login`.

## API address

Enter the API origin in the login screen, for example `https://api.example.com`. HTTPS is required. The address is saved locally as a non-secret preference. For managed builds it can also be supplied with:

```sh
flutter build apk --release --dart-define=HAYCHAT_API_BASE_URL=https://api.example.com
```

The user can still change the address in the login screen.

## Session handling

- Access and refresh tokens are stored using Android secure storage through `flutter_secure_storage`.
- On app startup, the client attempts `POST /v1/auth/refresh` with the saved refresh token.
- Logout calls `POST /v1/auth/logout` and clears local tokens even if the server cannot be reached.
- The client uses the platform TLS certificate validation and does not accept cleartext HTTP.

## Current scope and limitations

This is the first client-side authentication integration, not a complete messaging client. Registration, the phone OTP screens, email ownership verification, password recovery, profile alias management, and authenticated chat API requests are not wired into the Flutter UI yet. The existing conversation list and chat repository remain demo data; successful login must not be interpreted as proof that messages are being sent to other users.
