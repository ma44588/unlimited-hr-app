# Unlimited HR — mobile app (Flutter)

Employee self-service app for Odoo, by Unlimited Solutions. Arabic first (RTL), English second.

## How it talks to Odoo
- Server side is the Odoo addon `us_hr_mobile_api` (separate repo, deployed on Odoo.sh, Odoo 20).
- REST under `<server>/api/hr/v1`. Every response is `{"ok": true, "data": ...}` or `{"ok": false, "error": {"code", "message"}}`.
- Auth: `POST /auth/login` with employee_code + 6-digit PIN + device_id → Bearer token. Send `X-Device-Id` on every call.
- Endpoints: /info, /auth/login, /auth/logout, /auth/change-pin, /me, /attendance, /attendance/check, /location/ping, /leaves/types, /leaves, /advances, /advances/{id}/cancel, /requests.
- All HTTP goes through `lib/core/api_client.dart`. Don't call Dio anywhere else.

## Demo mode
Typing `demo` as the server URL makes `ApiClient` answer from `lib/core/fake_backend.dart` instead of the network.
Keep the fake responses in exactly the same shape as the real API. When adding a new endpoint, add it to the fake backend too.
Demo logins: any employee code (MGR... = manager), any 6 digits, `000000` = wrong PIN.

## Structure
- lib/app: theme (brand colours), router (go_router, redirects on session)
- lib/core: api_client, fake_backend, session (flutter_secure_storage)
- lib/features/<feature>/: screens and services per feature
- State: flutter_riverpod 2.x

## Brand
Deep #421C63, purple #7A4793 / #6A3A88, magenta #9A3367 / #8E3A6E, charcoal #575656.
Calm gradient: 135deg #421C63 → #6A3A88 55% → #8E3A6E. Font: IBM Plex Sans Arabic.
The approved screen designs are in the interactive prototype (Unlimited HR prototype artifact).

## Working rules (from the owner)
- Don't change the design or layout on your own. Show options first and wait for approval.
- Login screen colourway is still being chosen. Don't restyle it until told which one.

## Run
- Web: `flutter run -d chrome`
- iOS simulator: `open -a Simulator && flutter run`
- Tests: `flutter test`, `flutter analyze`
