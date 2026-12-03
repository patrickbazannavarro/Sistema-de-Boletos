create or replace function public.search_flights(
-- =========================
-- RPC: BÚSQUEDA DE VUELOS
-- =========================

  for each row execute function public.handle_new_user();
  after insert on auth.users
create trigger on_auth_user_created
drop trigger if exists on_auth_user_created on auth.users;

$$;
end;
  return new;
  on conflict (id) do update set email = excluded.email;
  )
    case when lower(coalesce(new.email,'')) = 'admin@aeroperu.com' then 'admin'::public.user_role else 'customer'::public.user_role end
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.email, ''),
    new.id,
  values (
  insert into public.profiles (id, email, full_name, role)
begin
returns trigger language plpgsql security definer set search_path = public as $$
create or replace function public.handle_new_user()
-- Perfil automático al registrarse

create trigger trg_job_queue_updated_at before update on public.job_queue for each row execute function public.set_updated_at();
drop trigger if exists trg_job_queue_updated_at on public.job_queue;
create trigger trg_conversations_updated_at before update on public.conversations for each row execute function public.set_updated_at();
drop trigger if exists trg_conversations_updated_at on public.conversations;
create trigger trg_payments_updated_at before update on public.payments for each row execute function public.set_updated_at();
drop trigger if exists trg_payments_updated_at on public.payments;
create trigger trg_bookings_updated_at before update on public.bookings for each row execute function public.set_updated_at();
drop trigger if exists trg_bookings_updated_at on public.bookings;
create trigger trg_flights_updated_at before update on public.flights for each row execute function public.set_updated_at();
drop trigger if exists trg_flights_updated_at on public.flights;
create trigger trg_profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
drop trigger if exists trg_profiles_updated_at on public.profiles;

$$;
end;
  return new;
  new.updated_at = now();
begin
returns trigger language plpgsql as $$
create or replace function public.set_updated_at()

$$;
  select exists(select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin');
returns boolean language sql stable security definer set search_path = public as $$
create or replace function public.is_admin()
-- =========================
-- HELPERS
-- =========================

create index if not exists idx_favorites_user on public.favorites(user_id, created_at desc);
create index if not exists idx_job_queue_type_status on public.job_queue(type, status);
create index if not exists idx_job_queue_claim on public.job_queue(status, run_at, created_at);
create index if not exists idx_messages_conversation_created on public.messages(conversation_id, created_at);
create index if not exists idx_conversations_admin on public.conversations(status, last_message_at desc);
create index if not exists idx_conversations_customer on public.conversations(customer_id, last_message_at desc);
create index if not exists idx_notifications_user_read on public.notifications(user_id, read_at, created_at desc);
create index if not exists idx_payments_status on public.payments(status);
create index if not exists idx_payments_booking on public.payments(booking_id);
create index if not exists idx_booking_passengers_seat on public.booking_passengers(seat_id);
create index if not exists idx_booking_passengers_booking on public.booking_passengers(booking_id);
create index if not exists idx_bookings_status_expires on public.bookings(status, expires_at);
create index if not exists idx_bookings_user_created on public.bookings(user_id, created_at desc);
create index if not exists idx_seats_flight_available on public.seats(flight_id, is_available, seat_class);
create index if not exists idx_flights_available on public.flights(status, available_seats);
create index if not exists idx_flights_departure on public.flights(departure_at);
create index if not exists idx_flights_search on public.flights(origin_airport_id, destination_airport_id, departure_at, status);
create index if not exists idx_profiles_role on public.profiles(role);
-- =========================
-- ÍNDICES
-- =========================

);
  boarding_pass_code varchar(20) not null unique
  checked_in_at timestamptz not null default now(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.checkins (

);
  created_at timestamptz not null default now()
  unit_price numeric(10,2) not null check (unit_price >= 0),
  quantity integer not null default 1 check (quantity > 0),
  baggage_option_id uuid not null references public.baggage_options(id),
  passenger_id uuid not null references public.booking_passengers(id) on delete cascade,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.booking_baggage (

);
  active boolean not null default true
  price numeric(10,2) not null check (price >= 0),
  weight_kg integer not null check (weight_kg > 0),
  name text not null,
  code varchar(30) not null unique,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.baggage_options (

);
  unique(user_id, flight_id)
  created_at timestamptz not null default now(),
  flight_id uuid not null references public.flights(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.favorites (
-- Extras

);
  updated_at timestamptz not null default now()
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  locked_by text,
  locked_at timestamptz,
  last_error text,
  run_at timestamptz not null default now(),
  max_attempts integer not null default 5 check (max_attempts > 0),
  attempts integer not null default 0 check (attempts >= 0),
  status public.job_status not null default 'pending',
  payload jsonb not null default '{}'::jsonb,
  type text not null,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.job_queue (

);
  created_at timestamptz not null default now()
  body text not null check (length(trim(body)) > 0),
  sender_role public.user_role not null,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.messages (

);
  updated_at timestamptz not null default now()
  created_at timestamptz not null default now(),
  last_message_at timestamptz not null default now(),
  status text not null default 'open' check (status in ('open','closed')),
  subject text not null default 'Soporte',
  admin_id uuid references public.profiles(id),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.conversations (

);
  created_at timestamptz not null default now()
  read_at timestamptz,
  data jsonb not null default '{}'::jsonb,
  body text not null,
  title text not null,
  type public.notification_type not null default 'system',
  user_id uuid not null references public.profiles(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.notifications (

);
  created_at timestamptz not null default now()
  issued_at timestamptz not null default now(),
  pdf_url text,
  qr_code text not null,
  ticket_number varchar(20) not null unique,
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.tickets (

);
  updated_at timestamptz not null default now()
  created_at timestamptz not null default now(),
  refunded_at timestamptz,
  paid_at timestamptz,
  failure_reason text,
  card_brand text,
  card_last4 char(4),
  idempotency_key text not null unique,
  provider text not null default 'simulated',
  status public.payment_status not null default 'pending',
  currency char(3) not null default 'USD',
  amount numeric(10,2) not null check (amount > 0),
  user_id uuid not null references public.profiles(id),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.payments (

);
  constraint passenger_birth_check check (birth_date <= current_date)
  created_at timestamptz not null default now(),
  return_seat_id uuid references public.seats(id),
  seat_id uuid references public.seats(id),
  nationality text,
  birth_date date not null,
  document_number text not null,
  document_type text not null,
  last_name text not null,
  first_name text not null,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.booking_passengers (

);
  updated_at timestamptz not null default now()
  created_at timestamptz not null default now(),
  cancelled_at timestamptz,
  paid_at timestamptz,
  expires_at timestamptz,
  discount_amount numeric(10,2) not null default 0 check (discount_amount >= 0),
  coupon_id uuid references public.coupons(id),
  contact_phone text,
  contact_email citext not null,
  currency char(3) not null default 'USD',
  total_amount numeric(10,2) not null default 0 check (total_amount >= 0),
  status public.booking_status not null default 'pending',
  return_flight_id uuid references public.flights(id),
  flight_id uuid not null references public.flights(id),
  user_id uuid not null references public.profiles(id),
  booking_code varchar(12) not null unique,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.bookings (

);
  constraint coupons_dates_check check (expires_at is null or expires_at > starts_at)
  constraint coupons_used_check check (max_uses is null or used_count <= max_uses),
  created_at timestamptz not null default now(),
  active boolean not null default true,
  expires_at timestamptz,
  starts_at timestamptz not null default now(),
  used_count integer not null default 0 check (used_count >= 0),
  max_uses integer check (max_uses is null or max_uses > 0),
  min_amount numeric(10,2) not null default 0 check (min_amount >= 0),
  discount_value numeric(10,2) not null check (discount_value > 0),
  discount_type text not null check (discount_type in ('percent','fixed')),
  description text,
  code varchar(30) not null unique,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.coupons (

);
  unique(flight_id, seat_number)
  created_at timestamptz not null default now(),
  is_available boolean not null default true,
  price numeric(10,2) not null check (price > 0),
  seat_class public.seat_class not null default 'economy',
  seat_number varchar(5) not null,
  flight_id uuid not null references public.flights(id) on delete cascade,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.seats (

);
  unique(airline_id, flight_number, departure_at)
  constraint flights_available_check check (available_seats <= total_seats),
  constraint flights_dates_check check (arrival_at > departure_at),
  constraint flights_airports_diff check (origin_airport_id <> destination_airport_id),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  available_seats integer not null check (available_seats >= 0),
  total_seats integer not null check (total_seats > 0),
  aircraft_model text not null default 'Airbus A320',
  currency char(3) not null default 'USD',
  base_price_first numeric(10,2) not null check (base_price_first > 0),
  base_price_business numeric(10,2) not null check (base_price_business > 0),
  base_price_economy numeric(10,2) not null check (base_price_economy > 0),
  status public.flight_status not null default 'scheduled',
  arrival_at timestamptz not null,
  departure_at timestamptz not null,
  destination_airport_id uuid not null references public.airports(id),
  origin_airport_id uuid not null references public.airports(id),
  flight_number varchar(20) not null,
  airline_id uuid not null references public.airlines(id),
  id uuid primary key default gen_random_uuid(),
create table if not exists public.flights (

);
  created_at timestamptz not null default now()
  logo_url text,
  name text not null,
  code varchar(10) not null unique,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.airlines (

);
  created_at timestamptz not null default now()
  timezone text not null default 'UTC',
  country text not null,
  city text not null,
  name text not null,
  code char(3) not null unique,
  id uuid primary key default gen_random_uuid(),
create table if not exists public.airports (

);
  updated_at timestamptz not null default now()
  created_at timestamptz not null default now(),
  miles integer not null default 0 check (miles >= 0),
  dark_mode boolean not null default false,
  locale text not null default 'es',
  role public.user_role not null default 'customer',
  document_number text,
  document_type text,
  phone text,
  full_name text not null default '',
  email citext not null unique,
  id uuid primary key references auth.users(id) on delete cascade,
create table if not exists public.profiles (
-- =========================
-- TABLAS BASE
-- =========================

do $$ begin create type public.notification_type as enum ('booking_confirmed','booking_cancelled','payment_failed','refund_processed','flight_reminder','checkin_open','support_message','system'); exception when duplicate_object then null; end $$;
do $$ begin create type public.job_status as enum ('pending','processing','completed','failed'); exception when duplicate_object then null; end $$;
do $$ begin create type public.payment_status as enum ('pending','paid','failed','refunded'); exception when duplicate_object then null; end $$;
do $$ begin create type public.booking_status as enum ('pending','paid','cancelled','refunded','expired','checked_in'); exception when duplicate_object then null; end $$;
do $$ begin create type public.seat_class as enum ('economy','business','first'); exception when duplicate_object then null; end $$;
do $$ begin create type public.flight_status as enum ('scheduled','delayed','cancelled','boarding','departed','arrived'); exception when duplicate_object then null; end $$;
do $$ begin create type public.user_role as enum ('customer','admin'); exception when duplicate_object then null; end $$;
-- =========================
-- TIPOS ENUM
-- =========================

create extension if not exists citext;
create extension if not exists pgcrypto;

-- Idempotente: se puede ejecutar varias veces sin errores.
-- AeroPerú - Esquema completo de base de datos para Supabase/Postgres
grant execute on function public.retry_job(uuid) to authenticated;
grant execute on function public.admin_dashboard(integer) to authenticated;
grant execute on function public.checkin_booking(uuid,uuid) to authenticated;
grant execute on function public.cancel_booking(uuid,uuid,text) to authenticated;
