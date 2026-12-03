-- AeroPerú - Esquema completo de base de datos para Supabase/Postgres
-- Idempotente: se puede ejecutar varias veces sin errores.

create extension if not exists pgcrypto;
create extension if not exists citext;

-- =========================
-- TIPOS ENUM
-- =========================
do $$ begin create type public.user_role as enum ('customer','admin'); exception when duplicate_object then null; end $$;
do $$ begin create type public.flight_status as enum ('scheduled','delayed','cancelled','boarding','departed','arrived'); exception when duplicate_object then null; end $$;
do $$ begin create type public.seat_class as enum ('economy','business','first'); exception when duplicate_object then null; end $$;
do $$ begin create type public.booking_status as enum ('pending','paid','cancelled','refunded','expired','checked_in'); exception when duplicate_object then null; end $$;
do $$ begin create type public.payment_status as enum ('pending','paid','failed','refunded'); exception when duplicate_object then null; end $$;
do $$ begin create type public.job_status as enum ('pending','processing','completed','failed'); exception when duplicate_object then null; end $$;
do $$ begin create type public.notification_type as enum ('booking_confirmed','booking_cancelled','payment_failed','refund_processed','flight_reminder','checkin_open','support_message','system'); exception when duplicate_object then null; end $$;

-- =========================
-- TABLAS BASE
-- =========================
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email citext not null unique,
  full_name text not null default '',
  phone text,
  document_type text,
  document_number text,
  role public.user_role not null default 'customer',
  locale text not null default 'es',
  dark_mode boolean not null default false,
  miles integer not null default 0 check (miles >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.airports (
  id uuid primary key default gen_random_uuid(),
  code char(3) not null unique,
  name text not null,
  city text not null,
  country text not null,
  timezone text not null default 'UTC',
  created_at timestamptz not null default now()
);

create table if not exists public.airlines (
  id uuid primary key default gen_random_uuid(),
  code varchar(10) not null unique,
  name text not null,
  logo_url text,
  created_at timestamptz not null default now()
);

create table if not exists public.flights (
  id uuid primary key default gen_random_uuid(),
  airline_id uuid not null references public.airlines(id),
  flight_number varchar(20) not null,
  origin_airport_id uuid not null references public.airports(id),
  destination_airport_id uuid not null references public.airports(id),
  departure_at timestamptz not null,
  arrival_at timestamptz not null,
  status public.flight_status not null default 'scheduled',
  base_price_economy numeric(10,2) not null check (base_price_economy > 0),
  base_price_business numeric(10,2) not null check (base_price_business > 0),
  base_price_first numeric(10,2) not null check (base_price_first > 0),
  currency char(3) not null default 'USD',
  aircraft_model text not null default 'Airbus A320',
  total_seats integer not null check (total_seats > 0),
  available_seats integer not null check (available_seats >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint flights_airports_diff check (origin_airport_id <> destination_airport_id),
  constraint flights_dates_check check (arrival_at > departure_at),
  constraint flights_available_check check (available_seats <= total_seats),
  unique(airline_id, flight_number, departure_at)
);

create table if not exists public.seats (
  id uuid primary key default gen_random_uuid(),
  flight_id uuid not null references public.flights(id) on delete cascade,
  seat_number varchar(5) not null,
  seat_class public.seat_class not null default 'economy',
  price numeric(10,2) not null check (price > 0),
  is_available boolean not null default true,
  created_at timestamptz not null default now(),
  unique(flight_id, seat_number)
);

create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  code varchar(30) not null unique,
  description text,
  discount_type text not null check (discount_type in ('percent','fixed')),
  discount_value numeric(10,2) not null check (discount_value > 0),
  min_amount numeric(10,2) not null default 0 check (min_amount >= 0),
  max_uses integer check (max_uses is null or max_uses > 0),
  used_count integer not null default 0 check (used_count >= 0),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint coupons_used_check check (max_uses is null or used_count <= max_uses),
  constraint coupons_dates_check check (expires_at is null or expires_at > starts_at)
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  booking_code varchar(12) not null unique,
  user_id uuid not null references public.profiles(id),
  flight_id uuid not null references public.flights(id),
  return_flight_id uuid references public.flights(id),
  status public.booking_status not null default 'pending',
  total_amount numeric(10,2) not null default 0 check (total_amount >= 0),
  currency char(3) not null default 'USD',
  contact_email citext not null,
  contact_phone text,
  coupon_id uuid references public.coupons(id),
  discount_amount numeric(10,2) not null default 0 check (discount_amount >= 0),
  expires_at timestamptz,
  paid_at timestamptz,
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.booking_passengers (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  first_name text not null,
  last_name text not null,
  document_type text not null,
  document_number text not null,
  birth_date date not null,
  nationality text,
  seat_id uuid references public.seats(id),
  return_seat_id uuid references public.seats(id),
  created_at timestamptz not null default now(),
  constraint passenger_birth_check check (birth_date <= current_date)
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  user_id uuid not null references public.profiles(id),
  amount numeric(10,2) not null check (amount > 0),
  currency char(3) not null default 'USD',
  status public.payment_status not null default 'pending',
  provider text not null default 'simulated',
  idempotency_key text not null unique,
  card_last4 char(4),
  card_brand text,
  failure_reason text,
  paid_at timestamptz,
  refunded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tickets (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  ticket_number varchar(20) not null unique,
  qr_code text not null,
  pdf_url text,
  issued_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type public.notification_type not null default 'system',
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  admin_id uuid references public.profiles(id),
  subject text not null default 'Soporte',
  status text not null default 'open' check (status in ('open','closed')),
  last_message_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  sender_role public.user_role not null,
  body text not null check (length(trim(body)) > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.job_queue (
  id uuid primary key default gen_random_uuid(),
  type text not null,
  payload jsonb not null default '{}'::jsonb,
  status public.job_status not null default 'pending',
  attempts integer not null default 0 check (attempts >= 0),
  max_attempts integer not null default 5 check (max_attempts > 0),
  run_at timestamptz not null default now(),
  last_error text,
  locked_at timestamptz,
  locked_by text,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Extras
create table if not exists public.favorites (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  flight_id uuid not null references public.flights(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(user_id, flight_id)
);

create table if not exists public.baggage_options (
  id uuid primary key default gen_random_uuid(),
  code varchar(30) not null unique,
  name text not null,
  weight_kg integer not null check (weight_kg > 0),
  price numeric(10,2) not null check (price >= 0),
  active boolean not null default true
);

create table if not exists public.booking_baggage (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  passenger_id uuid not null references public.booking_passengers(id) on delete cascade,
  baggage_option_id uuid not null references public.baggage_options(id),
  quantity integer not null default 1 check (quantity > 0),
  unit_price numeric(10,2) not null check (unit_price >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.checkins (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique references public.bookings(id) on delete cascade,
  checked_in_at timestamptz not null default now(),
  boarding_pass_code varchar(20) not null unique
);

-- =========================
-- ÍNDICES
-- =========================
