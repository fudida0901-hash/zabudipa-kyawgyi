# ZABUDIPA KYAWGYI

Flutter mobile application for ZABUDIPA KYAWGYI's tea stock management.

## Part 1 scope

- Material 3 app theme using the approved forest green, cream white, and gold palette.
- Burmese-first typography using `google_fonts` and Noto Sans Myanmar.
- Reusable cards, buttons, input fields, summary cards, product cards, state views, dialogs, and navigation shell.
- Feature folders prepared for authentication, dashboard, products, inventory, stock movements, price management, reports, staff management, and profile.
- Empty states are used until the backend is available; no fabricated production records are shown.

## Run

From this directory:

```bash
flutter pub get
flutter run
```

SQLite is used for a durable offline stock-movement queue and cached dashboard/
product responses. Network failures queue authorized stock requests with their
original idempotency key; the server remains authoritative during synchronization.

## Part 2 API connection

The authentication screens now connect to the NestJS API. The default API URL is `http://localhost:3000/api`; override it for an Android emulator with:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
```

For a physical device, use the backend machine's LAN address instead of
`10.0.2.2`. Production builds must use an HTTPS API URL; Socket.IO realtime
updates use the same host and the `/realtime` namespace.

## Notifications

The authenticated app includes a PostgreSQL-backed notification center with All,
Unread, and Important filters, read state, preferences, realtime Socket.IO
delivery, and offline cache fallback. The backend creates notifications only
from persisted stock, low-stock, and price events.

FCM push delivery is enabled when the Flutter Android/iOS Firebase application
configuration is installed and the backend has `FCM_SERVICE_ACCOUNT_JSON` set
in its private environment. Never commit either Firebase platform config or the
service account JSON. Without that deployment configuration, the in-app and
realtime notification paths remain available.

## Build

```bash
flutter test
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com/api
flutter build ios --release --no-codesign --dart-define=API_BASE_URL=https://api.example.com/api
```

The Android emulator development command is intentionally HTTP-only. Do not ship
cleartext HTTP or development credentials in a production build.
