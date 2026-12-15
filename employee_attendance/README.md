# Einstellen Employee Attendance

A Flutter client for the existing Einstellen Platform identity and HRMS APIs. It uses Cupertino controls on iOS and Material 3 on Android. Platform verifies employee access, selects the company, and records punch times. The app uses Platform’s session and CSRF cookies and stores the session in device secure storage. It displays the signed-in name and email returned by Platform. The attendance calendar uses the selected company’s existing monthly attendance API and shows each date’s status and recorded times.

## Source layout

| Folder | Responsibility |
| --- | --- |
| `lib/main.dart` and `lib/app/` | Flutter entry point, app composition, and the controller that coordinates sign-in and attendance |
| `lib/features/views/` | Sign-in, employee workspace, attendance, and employee tools. Screen-specific widgets live with their feature. |
| `lib/core/network/` | Platform HTTP client, cookies, CSRF, and API errors |
| `lib/core/services/` | Secure session storage and device location |
| `lib/core/widgets/` | Reusable Einstellen buttons, cards, headers, and navigation |
| `lib/models/` | Platform account, company, session, and attendance models |
| `lib/theme/` | Design tokens and Cupertino and Material theme configuration |
| `test/support/` | Fixtures shared by the app and local Platform tests |

## Employee workspace

The selected company’s Platform permissions and enabled features determine which employee pages appear. The app includes Home, Profile and documents, Assets, Attendance and corrections, Time off, My requests, My learning, Exit, Directory, Org chart, Approvals, My salary, Payslips, Tax, Form 16, My expenses, My advances, and Security.

Employees can edit contact details, confirm asset receipt, request attendance corrections and time off, raise and reply to help desk tickets, complete text lessons and exit tasks, submit draft expenses, request advances, and sign out another session. Available PDF documents use the phone’s share sheet.

The **Open on Platform website** button provides access to workflows such as attachment uploads, expense drafting, approval decisions, resignation, tax declarations, learning quizzes and videos, and authenticator setup. The browser uses its own Platform session. If prompted, sign in and select the same company there.

## Run locally

Use Flutter 3.44 and a Platform backend checkout that contains the identity and HRMS routes. The app uses the routes in `origin/feature/phase6-enterprise` at `9f42b0aa`. The Platform `release` checkout in this workspace contains scaffolding.

1. Start Platform’s backend and database using its backend README. Enable HRMS for a company and give a current employee sign-in access using their work email.
2. In this app directory run `flutter pub get`.
3. Run `BYPASS_PERMISSION_LOCATION_ALWAYS=1 flutter run -d <ios-device>` on the iOS simulator or `flutter run -d <android-device>` on an Android emulator.
4. Debug builds default to `http://127.0.0.1:8000` on iOS and `http://10.0.2.2:8000` on Android. Allow the corresponding host in Django. A physical phone needs an API address reachable from the phone. When building an iOS profile app for a local HTTP demo, pass `--dart-define=ALLOW_LOCAL_PLATFORM=true` with the local API URL. Release builds require HTTPS.

The local Platform demo on this Mac uses `admin@einstellen.ai` and code `123456`. The code is enabled by Platform’s local development configuration and is only for this demo instance.

The iOS build flag limits the location plugin to foreground permission. In release builds, specify an HTTPS Platform origin. Copy `env.example.json` to `env.local.json`, edit the origin, and pass `--dart-define-from-file=env.local.json` to Flutter. The equivalent argument is `--dart-define=PLATFORM_API_URL=https://your-platform-host`.

## Match Platform UAT

Build with `--dart-define-from-file=env.example.json` to use the same identity and attendance API as `https://uat-platform.einstellen.ai`. Sign in with the work email you use on that website and the code UAT emails you. The active company and available memberships come from the same Platform session API. The local demo account and its fixed code only apply to the local configuration.

## Platform routes

| Action | Existing API |
| --- | --- |
| Start sign-in | `GET /v1/auth/csrf/` and `POST /v1/auth/code/` |
| Verify | `POST /v1/auth/verify/` and, when prompted, `POST /v1/auth/mfa/` |
| Restore session or select company | `GET /v1/session/` and `POST /v1/session/tenant/` |
| Restore attendance | `GET /v1/hrms/me/attendance/` |
| Check in or out | `POST /v1/hrms/me/attendance/punch/` with `mobile: true` and explicit `direction: in` or `direction: out` |
| Log out | `POST /v1/auth/logout/` |

Check-in sends foreground latitude, longitude, and accuracy. After a failed attendance write, the app reads current status before it enables another punch. The Platform endpoint checks the requested direction under an employee lock, so a repeated check-in can't turn into a checkout. An offline logout clears the session on the device. A connection is required for server-side revocation.

The existing sign-in API accepts work email. SMS codes are unavailable. Companies using mandatory SSO or first-time MFA enrollment use the Platform web sign-in flow for those steps. The existing attendance policy treats a check-in left open for more than 20 hours as missed. Overnight shifts within that limit stay open across midnight. The app displays the day’s first check-in and latest checkout in the company’s attendance time zone, matching the website’s attendance card.

## Verify

Run `flutter analyze` and `flutter test`. With the local demo running, run `flutter test --dart-define=TEST_LOCAL_PLATFORM=true test/local_platform_test.dart` to verify the Flutter client against Platform using the separate smoke-test account. On each target device, log in with a demo employee, switch companies when prompted, deny then allow location, and check in. Disconnect during a new punch and confirm the app requires refreshed status when the result is unknown. Repeat a tap, verify a normal overnight shift, and log out mid-shift. After logging back in and selecting the same company, check out and confirm the recorded time.
