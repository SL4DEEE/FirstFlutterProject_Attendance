-- Student Attendance Management System: academic, identity, and attendance schema.
-- Apply with Supabase CLI or the Supabase SQL editor. No service key belongs in Flutter.

create extension if not exists pgcrypto with schema extensions;
create schema if not exists app_private;
revoke all on schema app_private from public, anon;
grant usage on schema app_private to authenticated;

create type public.app_role as enum ('student', 'teacher', 'admin');
create type public.attendance_status as enum ('present', 'late', 'absent', 'excused');
create type public.session_status as enum ('active', 'completed', 'cancelled', 'not_taken');
create type public.correction_status as enum ('pending', 'approved', 'rejected');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  full_name text not null,
  role public.app_role not null default 'student',
  student_number text unique,
  employee_number text unique,
  avatar_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profile_role_number_check check (
    (role = 'student' and employee_number is null) or
    (role in ('teacher', 'admin') and student_number is null)
  )
);

create table public.academic_years (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  starts_on date not null,
  ends_on date not null,
  is_current boolean not null default false,
  created_at timestamptz not null default now(),
  constraint academic_year_dates_check check (ends_on > starts_on)
);
create unique index academic_year_one_current_idx on public.academic_years (is_current) where is_current;

create table public.semesters (
  id uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete restrict,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  is_current boolean not null default false,
  created_at timestamptz not null default now(),
  unique (academic_year_id, name),
  constraint semester_dates_check check (ends_on > starts_on)
);
create unique index semester_one_current_idx on public.semesters (is_current) where is_current;

create table public.courses (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  course_id uuid references public.courses(id) on delete set null,
  code text not null unique,
  name text not null,
  description text,
  credit_hours smallint not null default 0 check (credit_hours >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.sections (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete restrict,
  name text not null,
  year_level smallint check (year_level between 1 and 12),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (course_id, name)
);

create table public.class_offerings (
  id uuid primary key default gen_random_uuid(),
  subject_id uuid not null references public.subjects(id) on delete restrict,
  section_id uuid not null references public.sections(id) on delete restrict,
  semester_id uuid not null references public.semesters(id) on delete restrict,
  teacher_id uuid not null references public.profiles(id) on delete restrict,
  capacity integer check (capacity is null or capacity > 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (subject_id, section_id, semester_id),
  unique (id, teacher_id)
);

create table public.class_schedules (
  id uuid primary key default gen_random_uuid(),
  offering_id uuid not null references public.class_offerings(id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 7), -- ISO Monday=1 ... Sunday=7
  starts_at time not null,
  ends_at time not null,
  room text not null,
  valid_from date,
  valid_until date,
  created_at timestamptz not null default now(),
  constraint class_schedule_times_check check (ends_at > starts_at),
  constraint class_schedule_dates_check check (valid_until is null or valid_from is null or valid_until >= valid_from)
);
create index class_schedules_offering_weekday_idx on public.class_schedules(offering_id, weekday);
create index class_schedules_room_idx on public.class_schedules(room, weekday, starts_at, ends_at);

create table public.enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete restrict,
  offering_id uuid not null references public.class_offerings(id) on delete restrict,
  enrolled_at timestamptz not null default now(),
  is_active boolean not null default true,
  unique (student_id, offering_id)
);
create index enrollments_student_active_idx on public.enrollments(student_id, is_active);
create index enrollments_offering_active_idx on public.enrollments(offering_id, is_active);

create table public.attendance_sessions (
  id uuid primary key default gen_random_uuid(),
  offering_id uuid not null references public.class_offerings(id) on delete restrict,
  schedule_id uuid references public.class_schedules(id) on delete set null,
  session_date date not null,
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  late_after timestamptz not null,
  status public.session_status not null default 'active',
  notes text,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint attendance_session_end_check check (ends_at is null or ends_at >= starts_at),
  constraint attendance_session_late_check check (late_after >= starts_at)
);
create unique index one_active_session_per_offering_idx
  on public.attendance_sessions(offering_id) where status = 'active';
create index attendance_sessions_offering_date_idx on public.attendance_sessions(offering_id, session_date desc);

create table public.attendance_tokens (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.attendance_sessions(id) on delete cascade,
  token_hash bytea not null unique,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  revoked_at timestamptz,
  constraint attendance_token_expiry_check check (expires_at > created_at)
);
create index attendance_tokens_session_idx on public.attendance_tokens(session_id, expires_at);

create table public.attendance_records (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.attendance_sessions(id) on delete restrict,
  student_id uuid not null references public.profiles(id) on delete restrict,
  status public.attendance_status not null,
  checked_in_at timestamptz,
  marked_by uuid references public.profiles(id) on delete set null,
  source text not null default 'qr' check (source in ('qr', 'manual', 'system', 'correction')),
  reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (session_id, student_id)
);
create index attendance_records_student_idx on public.attendance_records(student_id, created_at desc);
create index attendance_records_session_idx on public.attendance_records(session_id, status);

create table public.attendance_corrections (
  id uuid primary key default gen_random_uuid(),
  attendance_record_id uuid not null references public.attendance_records(id) on delete cascade,
  requested_by uuid not null references public.profiles(id) on delete restrict,
  requested_status public.attendance_status not null,
  request_reason text not null check (length(trim(request_reason)) >= 5),
  status public.correction_status not null default 'pending',
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  review_reason text,
  created_at timestamptz not null default now(),
  constraint correction_review_fields_check check (
    (status = 'pending' and reviewed_by is null and reviewed_at is null) or
    (status <> 'pending' and reviewed_by is not null and reviewed_at is not null)
  ),
  constraint correction_rejection_reason_check check (
    status <> 'rejected' or length(trim(coalesce(review_reason, ''))) >= 5
  )
);
create index attendance_corrections_status_idx on public.attendance_corrections(status, created_at);
create unique index one_pending_correction_per_record_idx
  on public.attendance_corrections(attendance_record_id) where status = 'pending';

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_unread_idx on public.notifications(user_id, created_at desc) where read_at is null;

create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index audit_logs_created_idx on public.audit_logs(created_at desc);

create table public.attendance_settings (
  id boolean primary key default true check (id),
  late_grace_minutes integer not null default 10 check (late_grace_minutes between 0 and 180),
  qr_ttl_seconds integer not null default 60 check (qr_ttl_seconds between 15 and 600),
  excused_counts_as_attended boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles(id) on delete set null
);
insert into public.attendance_settings(id) values (true);

-- The trigger creates a least-privileged student profile; role is never accepted from user metadata.
create or replace function app_private.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles(id, email, full_name, role)
  values (
    new.id,
    new.email,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''), split_part(new.email, '@', 1)),
    'student'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function app_private.handle_new_auth_user() from public, anon, authenticated;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function app_private.handle_new_auth_user();

-- Backfill users created before this migration was installed, including the test account.
insert into public.profiles(id, email, full_name, role)
select
  u.id,
  u.email,
  coalesce(nullif(trim(u.raw_user_meta_data ->> 'full_name'), ''), split_part(u.email, '@', 1)),
  'student'
from auth.users u
where u.email is not null
on conflict (id) do nothing;

create or replace function app_private.is_active_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.role = 'admin' and p.is_active
  );
$$;

create or replace function app_private.is_active_user()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.is_active
  );
$$;

create or replace function app_private.is_active_teacher_for(p_offering_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.class_offerings o
    join public.profiles p on p.id = o.teacher_id
    where o.id = p_offering_id and o.teacher_id = (select auth.uid())
      and o.is_active and p.role = 'teacher' and p.is_active
  );
$$;

create or replace function app_private.is_active_student_enrolled(p_offering_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.enrollments e
    join public.profiles p on p.id = e.student_id
    where e.offering_id = p_offering_id and e.student_id = (select auth.uid())
      and e.is_active and p.role = 'student' and p.is_active
  );
$$;

grant execute on function app_private.is_active_admin() to authenticated;
grant execute on function app_private.is_active_user() to authenticated;
grant execute on function app_private.is_active_teacher_for(uuid) to authenticated;
grant execute on function app_private.is_active_student_enrolled(uuid) to authenticated;
revoke all on function app_private.is_active_admin() from public, anon;
revoke all on function app_private.is_active_user() from public, anon;
revoke all on function app_private.is_active_teacher_for(uuid) from public, anon;
revoke all on function app_private.is_active_student_enrolled(uuid) from public, anon;

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
revoke all on function public.touch_updated_at() from public, anon, authenticated;
create trigger profiles_touch_updated_at before update on public.profiles
  for each row execute function public.touch_updated_at();
create trigger attendance_records_touch_updated_at before update on public.attendance_records
  for each row execute function public.touch_updated_at();

-- Column grants are coarse for all authenticated users, so this trigger prevents
-- a regular user from changing their own protected role/activation identifiers.
create or replace function app_private.guard_profile_privileged_fields()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is not null
     and not (select app_private.is_active_admin())
     and (new.role is distinct from old.role
       or new.student_number is distinct from old.student_number
       or new.employee_number is distinct from old.employee_number
       or new.is_active is distinct from old.is_active) then
    raise exception 'Only an active administrator can change protected profile fields'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke all on function app_private.guard_profile_privileged_fields() from public, anon, authenticated;
create trigger profiles_guard_privileged_fields before update on public.profiles
  for each row execute function app_private.guard_profile_privileged_fields();

alter table public.profiles enable row level security;
alter table public.academic_years enable row level security;
alter table public.semesters enable row level security;
alter table public.courses enable row level security;
alter table public.subjects enable row level security;
alter table public.sections enable row level security;
alter table public.class_offerings enable row level security;
alter table public.class_schedules enable row level security;
alter table public.enrollments enable row level security;
alter table public.attendance_sessions enable row level security;
alter table public.attendance_tokens enable row level security;
alter table public.attendance_records enable row level security;
alter table public.attendance_corrections enable row level security;
alter table public.notifications enable row level security;
alter table public.audit_logs enable row level security;
alter table public.attendance_settings enable row level security;

-- Table access plus row grants are both needed for Supabase's Data API.
grant select, update on public.profiles to authenticated;
grant select on public.academic_years, public.semesters, public.courses, public.subjects,
  public.sections, public.class_offerings, public.class_schedules, public.enrollments,
  public.attendance_sessions, public.attendance_records, public.attendance_corrections,
  public.notifications, public.attendance_settings to authenticated;
grant select on public.audit_logs to authenticated;
grant usage, select on sequence public.audit_logs_id_seq to authenticated;
grant insert, update, delete on public.academic_years, public.semesters, public.courses,
  public.subjects, public.sections, public.class_offerings, public.class_schedules,
  public.enrollments, public.attendance_sessions, public.attendance_records,
  public.attendance_corrections, public.notifications, public.attendance_settings
  to authenticated;

-- Profiles: self can read and edit only safe profile fields; admins manage account roles/state.
create policy profiles_read on public.profiles for select to authenticated
  using ((id = (select auth.uid()) and is_active)
    or (select app_private.is_active_admin()));
revoke update on public.profiles from authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;
grant update (role, student_number, employee_number, is_active) on public.profiles to authenticated;
create policy profiles_update_self on public.profiles for update to authenticated
  using (id = (select auth.uid()) and is_active)
  with check (id = (select auth.uid()) and is_active);
create policy profiles_admin_update on public.profiles for update to authenticated
  using ((select app_private.is_active_admin()))
  with check ((select app_private.is_active_admin()));

create policy academic_years_read on public.academic_years for select to authenticated
  using ((select app_private.is_active_user()));
create policy academic_years_admin_all on public.academic_years for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));
create policy semesters_read on public.semesters for select to authenticated
  using ((select app_private.is_active_user()));
create policy semesters_admin_all on public.semesters for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));
create policy courses_read on public.courses for select to authenticated
  using ((select app_private.is_active_user()));
create policy courses_admin_all on public.courses for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));
create policy subjects_read on public.subjects for select to authenticated
  using ((select app_private.is_active_user()));
create policy subjects_admin_all on public.subjects for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));
create policy sections_read on public.sections for select to authenticated
  using ((select app_private.is_active_user()));
create policy sections_admin_all on public.sections for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

create policy offerings_read on public.class_offerings for select to authenticated
  using ((select app_private.is_active_admin())
    or (select app_private.is_active_teacher_for(id))
    or (select app_private.is_active_student_enrolled(id)));
create policy offerings_admin_all on public.class_offerings for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

create policy schedules_read on public.class_schedules for select to authenticated
  using ((select app_private.is_active_admin())
    or (select app_private.is_active_teacher_for(offering_id))
    or (select app_private.is_active_student_enrolled(offering_id)));
create policy schedules_admin_all on public.class_schedules for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

create policy enrollments_read on public.enrollments for select to authenticated
  using ((student_id = (select auth.uid()) and (select app_private.is_active_user()))
    or (select app_private.is_active_teacher_for(offering_id))
    or (select app_private.is_active_admin()));
create policy enrollments_admin_all on public.enrollments for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

create policy sessions_read on public.attendance_sessions for select to authenticated
  using ((select app_private.is_active_admin())
    or (select app_private.is_active_teacher_for(offering_id))
    or (select app_private.is_active_student_enrolled(offering_id)));
create policy sessions_teacher_insert on public.attendance_sessions for insert to authenticated
  with check (created_by = (select auth.uid()) and (select app_private.is_active_teacher_for(offering_id)));
create policy sessions_teacher_update on public.attendance_sessions for update to authenticated
  using ((select app_private.is_active_admin()) or (select app_private.is_active_teacher_for(offering_id)))
  with check ((select app_private.is_active_admin()) or (select app_private.is_active_teacher_for(offering_id)));

-- Token hashes are not exposed to authenticated clients. Future QR lifecycle RPCs own these writes.
revoke all on public.attendance_tokens from anon, authenticated;

create policy records_read on public.attendance_records for select to authenticated
  using ((student_id = (select auth.uid()) and (select app_private.is_active_user()))
    or exists (
      select 1 from public.attendance_sessions s
      where s.id = attendance_records.session_id
        and ((select app_private.is_active_admin())
          or (select app_private.is_active_teacher_for(s.offering_id)))
    ));
create policy records_admin_all on public.attendance_records for all to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

create policy corrections_read on public.attendance_corrections for select to authenticated
  using ((requested_by = (select auth.uid()) and (select app_private.is_active_user()))
    or (select app_private.is_active_admin())
    or exists (
      select 1 from public.attendance_records r
      join public.attendance_sessions s on s.id = r.session_id
      where r.id = attendance_record_id
        and (select app_private.is_active_teacher_for(s.offering_id))
    ));
create policy corrections_student_insert on public.attendance_corrections for insert to authenticated
  with check (requested_by = (select auth.uid()) and status = 'pending'
    and exists (
      select 1 from public.attendance_records r
      join public.attendance_sessions s on s.id = r.session_id
      where r.id = attendance_record_id and r.student_id = (select auth.uid())
    ));
create policy corrections_admin_update on public.attendance_corrections for update to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));
create policy corrections_teacher_review on public.attendance_corrections for update to authenticated
  using (exists (
    select 1 from public.attendance_records r
    join public.attendance_sessions s on s.id = r.session_id
    where r.id = attendance_record_id
      and (select app_private.is_active_teacher_for(s.offering_id))
  ))
  with check (reviewed_by = (select auth.uid()) and status in ('approved', 'rejected'));
revoke update on public.attendance_corrections from authenticated;
grant update (status, reviewed_by, reviewed_at, review_reason)
  on public.attendance_corrections to authenticated;

create policy notifications_read_self on public.notifications for select to authenticated
  using ((user_id = (select auth.uid()) and (select app_private.is_active_user()))
    or (select app_private.is_active_admin()));
revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;
create policy notifications_update_self on public.notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy notifications_admin_insert on public.notifications for insert to authenticated
  with check ((select app_private.is_active_admin()));

create policy audit_logs_admin_read on public.audit_logs for select to authenticated
  using ((select app_private.is_active_admin()));

create policy attendance_settings_read on public.attendance_settings for select to authenticated
  using ((select app_private.is_active_user()));
create policy attendance_settings_admin_update on public.attendance_settings for update to authenticated
  using ((select app_private.is_active_admin())) with check ((select app_private.is_active_admin()));

-- No anonymous Data API access. Mutations remain restricted to the policies above.
revoke all on all tables in schema public from anon;
grant usage on schema public to authenticated;
