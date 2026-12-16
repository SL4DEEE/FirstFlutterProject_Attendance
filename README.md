# Student Attendance Management System

Flutter + Supabase foundation for a university attendance app. The current code covers app setup, email/password login, password reset, profile loading, the initial PostgreSQL schema, and RLS. Role dashboards, schedules, QR attendance, reports, notifications, and exports are planned phases and are not implemented yet.

## Prerequisites

- Git
- Flutter stable SDK with Dart 3.10 or newer
- Google Chrome for the web preview
- Android Studio and Android SDK to build/run Android
- macOS and Xcode to build/run iOS
- A Supabase project and its project URL and publishable key

On Windows, install Flutter from the [official Flutter setup guide](https://docs.flutter.dev/install). Add the Flutter `bin` directory to `PATH`, open a new PowerShell window, and check the installation:

```powershell
flutter --version
flutter doctor -v
```

The app can be previewed in Chrome without Android Studio. `flutter doctor` may report missing Android or iOS toolchains if you have not installed those platform tools; those are only needed for their respective builds.

## Get the project

```powershell
git clone https://github.com/SL4DEEE/FirstFlutterProject_Attendance.git
Set-Location FirstFlutterProject_Attendance
flutter pub get
```

Android, iOS, and web scaffolding is already included. Do not run `flutter create` unless you intentionally need to regenerate platform files.

## Configure Supabase

1. Create a Supabase project or use an existing project with an empty application schema. In the Supabase Dashboard, open **SQL Editor** and run [`supabase/migrations/20261216000000_initial_schema.sql`](supabase/migrations/20261216000000_initial_schema.sql) once. It creates the application tables, the profile trigger and backfill, constraints, indexes, helper functions, and RLS policies. Do not run it a second time; the migration is not idempotent.
2. In **Authentication → Providers**, enable Email. Keep public sign-up disabled for the university account flow unless you intend to allow self-registration. Configure the site URL and allowed redirect URLs for password reset emails.
3. Create test users in **Authentication → Users**. The database assigns each new profile the `student` role. Staff roles must be granted from a trusted admin session after checking the person’s identity. Never accept a role from the Flutter client or user-editable metadata.
4. Copy the project URL and **publishable key** from **Project Settings → API Keys**. A publishable key is intended for client apps. Never use or commit a `service_role` or secret key in Flutter.

The migration backfills Auth users that existed before it was applied, so the previously created test account gets a student profile when this migration runs. The app currently has no sign-up screen; users must be provisioned in Supabase Auth by an administrator.

## Run in Chrome

From PowerShell in the project directory:

```powershell
flutter run -d chrome --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Replace both placeholders with values from your Supabase project. Use the project URL and publishable key only. With no values, the app shows a setup screen. After configuration, signed-out users see Login; password reset uses Supabase Auth email.

To stop the development server, press `Ctrl+C` in that terminal.

### Web release preview

```powershell
flutter build web --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
python -m http.server 8000 --bind 127.0.0.1 --directory build/web
```

Open `http://127.0.0.1:8000` in Chrome. Stop the local server with `Ctrl+C`. The `build` directory is ignored by Git.

## Run on Android or iOS

After installing and configuring the platform tools:

```powershell
flutter devices
flutter run -d YOUR_DEVICE_ID --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

For an Android release APK:

```powershell
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

iOS builds require macOS and Xcode.

## Check the project

```powershell
flutter analyze
flutter test
flutter build web
```

The current widget test covers the Supabase setup screen. These commands do not verify a hosted database, RLS, or a live sign-in; run those checks against the configured Supabase project after applying the migration and creating a test user.

## Architecture and schema

- `lib/app`: Material 3 theme and GoRouter.
- `lib/core`: build-time configuration and shared Supabase client.
- `lib/features/authentication`: Supabase Auth repository, login, reset, and auth state.
- `lib/features/home`: authenticated profile loading.
- `supabase/migrations`: normalized identity, academic, scheduling, attendance, correction, notification, and audit schema with RLS.

Academic years contain semesters. Courses contain sections; subjects are offered to a section in a semester through a teacher-assigned class offering. Schedules and enrollments belong to offerings. Sessions belong to offerings; QR token hashes belong to sessions; attendance records uniquely pair a session and student. Corrections reference attendance records. Profiles represent Supabase Auth users.

Students can read only their own profile, enrollments, and attendance. Teachers are scoped to assigned offerings. Admin management is enforced by active profile roles in PostgreSQL policies. Authorization does not rely on `user_metadata`. `attendance_tokens` is not available to regular clients and stores only token hashes.

The secure QR creation/check-in RPC, realtime monitoring, role-specific dashboards, academic management UI, reporting, local notifications, and PDF/CSV exports remain future work. QR codes alone cannot prove a student is physically present in a classroom.

## Local configuration and credentials

Configuration is passed at build/run time through `--dart-define`; it is not read from `.env.example`. Do not put real keys in source files, commit them, or place a service-role key in a client build. Publishable keys are public client credentials, but access control must still come from RLS.

If the app reports `PGRST205` / `Could not find the table 'public.profiles'`, the migration has not been applied to that Supabase project (or its Data API schema cache has not refreshed). Apply the SQL migration in the Dashboard, then reload the app.
