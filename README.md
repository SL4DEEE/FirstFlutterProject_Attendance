# Student Attendance Management System

Flutter + Supabase foundation for a university attendance app. The repository currently implements **Phase 1 (app foundation)** and **Phase 2 (backend foundation)**. Subject, schedule, role dashboard, QR check-in, reporting, and exports are represented in the schema or dependencies where relevant, but their user workflows are later phases and are not claimed as implemented yet.

## Architecture

- `lib/app`: Material 3 themes and GoRouter configuration.
- `lib/core`: app configuration and shared Supabase client provider.
- `lib/features/authentication`: Supabase email/password login, password reset, and profile repository.
- `lib/features/setup`: setup screen shown until public Supabase config is provided.
- `supabase/migrations`: normalized PostgreSQL schema, indexes, constraints, auth profile trigger, and RLS policies.
- Supabase Auth owns credentials and sessions. PostgreSQL `profiles.role` is the authorization source; clients cannot set roles during account creation. The auth trigger creates a student profile with a fixed default role, and an administrator provisions staff roles through a protected operation or trusted SQL tooling.

The Flutter app only receives a Supabase URL and publishable/legacy anon key. It must never receive a service-role key. RLS is enabled on every public application table. Helper checks are in the unexposed `app_private` schema and use the authenticated profile record rather than editable `user_metadata` claims.

## Entity relationships

`profiles` identify authenticated users. `courses` own `sections`; `subjects` and `sections` are offered in a `semester` through `class_offerings`, each assigned to one teacher. Weekly `class_schedules` belong to an offering. Students join offerings through `enrollments`. An offering has actual `attendance_sessions`; QR token hashes belong to sessions; attendance records uniquely pair a student with a session. Corrections reference records, notifications target profiles, and audit logs capture privileged activity. `academic_years` contain semesters, while `attendance_settings` stores institution-level grace and QR lifetime rules.

## Requirements

- Flutter SDK with Dart 3.10 or newer.
- Supabase CLI for local database work (or a Supabase project and SQL editor).
- Android Studio/Xcode as needed for native device builds.

Flutter 3.50.3 (Dart 3.14.3) is available through Puro in the current environment. Android, iOS, and web scaffolding is generated and package resolution completed. The Supabase CLI and Docker are not installed here, and no hosted project credentials were supplied, so the migration and live authentication/database flow have not been run.

## Setup

1. Create a Supabase project. In Authentication settings, keep public sign-up disabled for this university account flow, enable email/password sign-in, and configure email confirmation and redirect URLs for your deployed app.
2. Apply `supabase/migrations/20261216000000_initial_schema.sql` to a new project using the Supabase CLI migration workflow or SQL editor. Do not run it twice on a database where its types/tables already exist.
3. Create the first admin account through a trusted admin-only workflow. The auth trigger creates new profiles as `student`; promote the first staff account only from a trusted SQL session after verifying its identity. Never let client registration select its own role.
4. Generate Flutter platform scaffolding if this repository does not already have it: `flutter create --platforms=android,ios,web .`.
5. Resolve dependencies with `flutter pub get`.
6. Run the app with the project URL and **publishable/anon key**:

   ```sh
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

   In PowerShell, put the full command on one line or use the PowerShell backtick for line continuation. The current Supabase Flutter client accepts a publishable key (or legacy anon key) through `publishableKey`.

## Database notes

- All application tables in `public` have RLS enabled. Grants control Data API reachability; policies control permitted rows/actions.
- Students can read only their own profile, enrollments, and attendance records. Teacher access is scoped to offerings assigned to that teacher. Administrative mutations are constrained by active database profiles with role `admin`.
- Profile self-edits are limited to `full_name` and `avatar_url`; only admins can change role, employee/student identifiers, or activation state.
- `attendance_tokens` is not granted to regular clients. Its stored token value is a hash, never the QR secret. The secure session/token lifecycle and check-in RPC will be added with the attendance phase.
- `attendance_records` has a unique `(session_id, student_id)` constraint. Sessions explicitly distinguish active, completed, cancelled, and not-taken, so a scheduled time passing alone does not create absences.
- A QR scan can validate a short-lived token and enrollment, but cannot prove the student is physically in the room. Rotating short-lived QR secrets reduces screenshot reuse; in-room assurance needs additional controls.
- `app_private` is not in the Data API exposed schema list. Its narrowly scoped `SECURITY DEFINER` lookup functions pin `search_path`, use `auth.uid()`, and return only boolean authorization checks.

## Checks

Run these from the project root after setting up Flutter:

```sh
flutter analyze
flutter test
flutter build web
```

The current foundation has passed these three checks in Flutter 3.50.3. The widget test covers the Supabase setup screen; database/RLS and live sign-in still require a Supabase instance and are not verified by these checks.

## Current scope and next phases

Implemented now: project configuration, responsive Material 3 setup/login/reset surfaces, persistent Supabase Auth session integration, guarded routes, profile loading, SQL entity schema, indexes/constraints, role helper functions, and RLS foundations.

Next: verify the migration against a local Supabase stack; add admin account/course/enrollment interfaces; build student and teacher dashboards and schedules; implement server-generated expiring QR tokens, rate-limited transactional check-in and realtime monitoring; then correction review, analytics, PDF/CSV exports, notifications, and the remaining requested automated tests.
