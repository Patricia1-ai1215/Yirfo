# Flutter app

The Flutter app lives in this directory. `stitch_yirfohealthqueue_design_system/`
contains the canonical light and dark HTML references. `/screens/:screenId`
opens the native Flutter screen. Add `?reference=true` to open the supplied
HTML design reference; `?functional=true` remains a backwards-compatible
alias for the native screen.

`tool/generate_reference_screens.py` packages the 116 HTML references into a
Flutter JSON asset and deduplicates their repeated embedded logo. Run it
after updating the source designs. The HTML uses the Tailwind CDN and Google
Fonts, so exact typography and styling require an internet connection.

## Run

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

For an Android emulator, pass `http://10.0.2.2:3000/api/v1` as
`API_BASE_URL`. The default is `http://localhost:3000/api/v1`.
Open `/screens` to browse screens. Selecting a row opens the native Flutter
screen; its image icon opens the exact HTML reference. Authentication routes
also use native Flutter forms by default. Append `?reference=true` to view the
matching HTML reference.

Patient, doctor, reception, clinic-admin, platform-admin, onboarding, clinic
lookup, and invitation flows use their feature BLoCs and Clean Architecture
layers. The patient, doctor, and platform profile screens use the authenticated
user from `/auth/me`; name and phone changes are saved through `PATCH /auth/me`.
The system/error-state catalog entries remain presentation-only by design and
do not display sample business data.

The reset form consumes `/reset-password?token=...`; temporary passwords stay
in memory only and are cleared after use. The current backend records reset
tokens but has no configured email-delivery provider, so production password
recovery still requires SMTP/provider configuration.

## Structure

- `lib/core/` contains configuration, app-wide errors/results, networking,
  secure token storage, routing, design tokens, and dependency registration.
- `lib/features/<feature>/domain/` contains pure Dart entities, repository
  contracts, and use cases.
- `lib/features/<feature>/data/` contains Dio data sources and repository
  implementations.
- `lib/features/<feature>/presentation/` contains BLoCs/Cubits and Flutter
  pages.
- `lib/features/appointments/` implements the patient booking journey: clinic
  and doctor details, server-computed slots, booking, appointment history,
  cancellation, and short-lived check-in QR codes.
- `lib/features/doctor/` loads the connected doctor's scoped day list, supports
  individual and grouped completion/absence actions with the backend's undo
  batch, and displays the doctor's history and summary.
- `lib/features/reception/` loads clinic-scoped queue and arrival data, calls
  the next patient, creates walk-in tickets, checks in appointments/QR tokens,
  and pauses or resumes the queue.
- `lib/features/admin/` loads clinic-scoped dashboard/staff data, creates staff
  accounts with one-time temporary-password disclosure, issues single-use
  receptionist/doctor invitations, and activates or deactivates staff through
  the admin API.
- `lib/features/clinics/` keeps public clinic-code lookup for patient booking
  and accepts staff invitation tokens through the auth BLoC. A patient account
  must use the invited email; successful acceptance refreshes its in-memory
  role and routes it into the receptionist or doctor experience.

Staff invitations are bound to one clinic and the invited email, store only a
hash of the 256-bit token, expire after seven days, and are consumed atomically.
There is no email-delivery provider configured, so an administrator must share
the one-time QR/code with the invited person over a private channel.

Presentation blocs depend on use cases, not data sources or repositories.
Spacing and theme values are centralized under `lib/core/theme/`.

The appointment API remains authoritative for available slots and booking
rules. The UI only submits the selected doctor, date, and start time; it does
not infer availability or generate check-in credentials locally.
