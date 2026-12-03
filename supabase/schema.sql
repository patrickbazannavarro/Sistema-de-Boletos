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
create index if not exists idx_profiles_role on public.profiles(role);
create index if not exists idx_flights_search on public.flights(origin_airport_id, destination_airport_id, departure_at, status);
create index if not exists idx_flights_departure on public.flights(departure_at);
create index if not exists idx_flights_available on public.flights(status, available_seats);
create index if not exists idx_seats_flight_available on public.seats(flight_id, is_available, seat_class);
create index if not exists idx_bookings_user_created on public.bookings(user_id, created_at desc);
create index if not exists idx_bookings_status_expires on public.bookings(status, expires_at);
create index if not exists idx_booking_passengers_booking on public.booking_passengers(booking_id);
create index if not exists idx_booking_passengers_seat on public.booking_passengers(seat_id);
create index if not exists idx_payments_booking on public.payments(booking_id);
create index if not exists idx_payments_status on public.payments(status);
create index if not exists idx_notifications_user_read on public.notifications(user_id, read_at, created_at desc);
create index if not exists idx_conversations_customer on public.conversations(customer_id, last_message_at desc);
create index if not exists idx_conversations_admin on public.conversations(status, last_message_at desc);
create index if not exists idx_messages_conversation_created on public.messages(conversation_id, created_at);
create index if not exists idx_job_queue_claim on public.job_queue(status, run_at, created_at);
create index if not exists idx_job_queue_type_status on public.job_queue(type, status);
create index if not exists idx_favorites_user on public.favorites(user_id, created_at desc);

-- =========================
-- HELPERS
-- =========================
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin');
$$;

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
drop trigger if exists trg_flights_updated_at on public.flights;
create trigger trg_flights_updated_at before update on public.flights for each row execute function public.set_updated_at();
drop trigger if exists trg_bookings_updated_at on public.bookings;
create trigger trg_bookings_updated_at before update on public.bookings for each row execute function public.set_updated_at();
drop trigger if exists trg_payments_updated_at on public.payments;
create trigger trg_payments_updated_at before update on public.payments for each row execute function public.set_updated_at();
drop trigger if exists trg_conversations_updated_at on public.conversations;
create trigger trg_conversations_updated_at before update on public.conversations for each row execute function public.set_updated_at();
drop trigger if exists trg_job_queue_updated_at on public.job_queue;
create trigger trg_job_queue_updated_at before update on public.job_queue for each row execute function public.set_updated_at();

-- Perfil automático al registrarse
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, full_name, role)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    case when lower(coalesce(new.email,'')) = 'admin@aeroperu.com' then 'admin'::public.user_role else 'customer'::public.user_role end
  )
  on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- =========================
-- RPC: BÚSQUEDA DE VUELOS
-- =========================
-- Se elimina primero para permitir cambiar el tipo de las columnas retornadas.
drop function if exists public.search_flights(text, text, date, integer, public.seat_class, numeric, uuid, text, integer, integer);
create or replace function public.search_flights(
  p_origin text,
  p_destination text,
  p_date date,
  p_passengers integer default 1,
  p_seat_class public.seat_class default 'economy',
  p_max_price numeric default null,
  p_airline_id uuid default null,
  p_sort text default 'price_asc',
  p_limit integer default 20,
  p_offset integer default 0
)
returns table (
  flight_id uuid, flight_number varchar, airline_name text, airline_code varchar,
  origin_code char(3), origin_city text, destination_code char(3), destination_city text,
  departure_at timestamptz, arrival_at timestamptz, duration_minutes integer,
  status public.flight_status, seat_class public.seat_class, price numeric,
  available_seats bigint, total_count bigint
)
language sql stable security definer set search_path = public as $$
  with filtered as (
    select
      f.id as flight_id, f.flight_number, al.name as airline_name, al.code as airline_code,
      ao.code as origin_code, ao.city as origin_city, ad.code as destination_code, ad.city as destination_city,
      f.departure_at, f.arrival_at,
      extract(epoch from (f.arrival_at - f.departure_at))::int / 60 as duration_minutes,
      f.status, p_seat_class as seat_class,
      case p_seat_class when 'business' then f.base_price_business when 'first' then f.base_price_first else f.base_price_economy end as price,
      (select count(*) from public.seats s where s.flight_id=f.id and s.seat_class=p_seat_class and s.is_available) as available_seats
    from public.flights f
    join public.airlines al on al.id = f.airline_id
    join public.airports ao on ao.id = f.origin_airport_id
    join public.airports ad on ad.id = f.destination_airport_id
    where f.status in ('scheduled','delayed','boarding')
      and ao.code = upper(p_origin)
      and ad.code = upper(p_destination)
      and f.departure_at::date = p_date
      and (p_airline_id is null or f.airline_id = p_airline_id)
  ), priced as (
    select * from filtered
    where available_seats >= greatest(p_passengers,1)
      and (p_max_price is null or price <= p_max_price)
  ), counted as (
    select *, count(*) over() as total_count from priced
  )
  select flight_id, flight_number, airline_name, airline_code, origin_code, origin_city, destination_code, destination_city,
         departure_at, arrival_at, duration_minutes, status, seat_class, price, available_seats, total_count
  from counted
  order by
    case when p_sort = 'price_desc' then price end desc,
    case when p_sort = 'duration_asc' then duration_minutes end asc,
    case when p_sort = 'departure_asc' then departure_at end asc,
    case when p_sort = 'departure_desc' then departure_at end desc,
    price asc, departure_at asc
  limit greatest(p_limit,1) offset greatest(p_offset,0);
$$;

-- =========================
-- RPC: RESERVA ATÓMICA DE ASIENTOS
-- =========================
create or replace function public.create_booking_atomic(
  p_user_id uuid,
  p_flight_id uuid,
  p_return_flight_id uuid default null,
  p_seat_ids uuid[] default '{}',
  p_return_seat_ids uuid[] default '{}',
  p_passengers jsonb default '[]'::jsonb,
  p_contact_email text default null,
  p_contact_phone text default null,
  p_coupon_code text default null,
  p_baggage jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_booking_id uuid;
  v_booking_code text;
  v_flight public.flights%rowtype;
  v_return_flight public.flights%rowtype;
  v_now timestamptz := now();
  v_expires timestamptz := now() + interval '15 minutes';
  v_total numeric(10,2) := 0;
  v_discount numeric(10,2) := 0;
  v_coupon public.coupons%rowtype;
  v_passenger jsonb;
  v_idx integer := 0;
  v_seat public.seats%rowtype;
  v_return_seat public.seats%rowtype;
  v_passenger_id uuid;
  v_bag jsonb;
  v_bag_opt public.baggage_options%rowtype;
  v_expected_passengers integer;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if p_user_id <> auth.uid() and not public.is_admin() then raise exception 'No autorizado'; end if;
  if jsonb_typeof(p_passengers) <> 'array' or jsonb_array_length(p_passengers) = 0 then
    raise exception 'Debe incluir pasajeros';
  end if;
  v_expected_passengers := jsonb_array_length(p_passengers);
  if coalesce(array_length(p_seat_ids,1),0) <> v_expected_passengers then
    raise exception 'Cantidad de asientos no coincide con pasajeros';
  end if;
  if p_return_flight_id is not null and coalesce(array_length(p_return_seat_ids,1),0) <> v_expected_passengers then
    raise exception 'Cantidad de asientos de retorno no coincide con pasajeros';
  end if;

  select * into v_flight from public.flights where id = p_flight_id for update;
  if not found then raise exception 'Vuelo no encontrado'; end if;
  if v_flight.status not in ('scheduled','delayed','boarding') then raise exception 'Vuelo no disponible'; end if;
  if v_flight.departure_at <= v_now then raise exception 'El vuelo ya no está disponible'; end if;

  if p_return_flight_id is not null then
    select * into v_return_flight from public.flights where id = p_return_flight_id for update;
    if not found then raise exception 'Vuelo de retorno no encontrado'; end if;
    if v_return_flight.status not in ('scheduled','delayed','boarding') then raise exception 'Vuelo de retorno no disponible'; end if;
    if v_return_flight.departure_at <= v_flight.arrival_at then raise exception 'Retorno debe ser posterior a la ida'; end if;
  end if;

  -- Bloquear asientos en orden consistente para evitar deadlocks
  for v_seat in
    select * from public.seats where id = any(p_seat_ids) order by id for update
  loop
    if v_seat.flight_id <> p_flight_id then raise exception 'Asiento no pertenece al vuelo'; end if;
    if not v_seat.is_available then raise exception 'Asiento % ya no está disponible', v_seat.seat_number; end if;
    v_total := v_total + v_seat.price;
  end loop;
  if (select count(*) from public.seats where id = any(p_seat_ids)) <> v_expected_passengers then
    raise exception 'Uno o más asientos no existen';
  end if;

  if p_return_flight_id is not null then
    for v_return_seat in
      select * from public.seats where id = any(p_return_seat_ids) order by id for update
    loop
      if v_return_seat.flight_id <> p_return_flight_id then raise exception 'Asiento de retorno no pertenece al vuelo'; end if;
      if not v_return_seat.is_available then raise exception 'Asiento de retorno % ya no está disponible', v_return_seat.seat_number; end if;
      v_total := v_total + v_return_seat.price;
    end loop;
  end if;

  -- Cupón
  if coalesce(trim(p_coupon_code),'') <> '' then
    select * into v_coupon from public.coupons where upper(code)=upper(trim(p_coupon_code)) for update;
    if not found or not v_coupon.active then raise exception 'Cupón inválido'; end if;
    if v_coupon.starts_at > v_now or (v_coupon.expires_at is not null and v_coupon.expires_at < v_now) then raise exception 'Cupón vencido'; end if;
    if v_coupon.max_uses is not null and v_coupon.used_count >= v_coupon.max_uses then raise exception 'Cupón agotado'; end if;
    if v_total < v_coupon.min_amount then raise exception 'El cupón requiere un monto mínimo'; end if;
    if v_coupon.discount_type = 'percent' then
      v_discount := round(v_total * (v_coupon.discount_value / 100.0), 2);
    else
      v_discount := least(v_coupon.discount_value, v_total);
    end if;
    update public.coupons set used_count = used_count + 1 where id = v_coupon.id;
  end if;

  v_booking_code := upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  insert into public.bookings (
    booking_code, user_id, flight_id, return_flight_id, status, total_amount, currency,
    contact_email, contact_phone, coupon_id, discount_amount, expires_at
  ) values (
    v_booking_code, p_user_id, p_flight_id, p_return_flight_id, 'pending', greatest(v_total - v_discount,0), v_flight.currency,
    coalesce(p_contact_email, (select email from public.profiles where id=p_user_id)),
    p_contact_phone, v_coupon.id, v_discount, v_expires
  ) returning id into v_booking_id;

  -- Pasajeros y asignación de asientos
  for v_passenger in select * from jsonb_array_elements(p_passengers)
  loop
    v_idx := v_idx + 1;
    insert into public.booking_passengers (
      booking_id, first_name, last_name, document_type, document_number, birth_date, nationality, seat_id, return_seat_id
    ) values (
      v_booking_id,
      trim(v_passenger->>'first_name'),
      trim(v_passenger->>'last_name'),
      trim(v_passenger->>'document_type'),
      trim(v_passenger->>'document_number'),
      (v_passenger->>'birth_date')::date,
      nullif(trim(v_passenger->>'nationality'),''),
      p_seat_ids[v_idx],
      case when p_return_flight_id is not null then p_return_seat_ids[v_idx] else null end
    ) returning id into v_passenger_id;

    update public.seats set is_available = false where id = p_seat_ids[v_idx];
    if p_return_flight_id is not null then
      update public.seats set is_available = false where id = p_return_seat_ids[v_idx];
    end if;
  end loop;

  update public.flights set available_seats = (select count(*) from public.seats where flight_id=p_flight_id and is_available) where id=p_flight_id;
  if p_return_flight_id is not null then
    update public.flights set available_seats = (select count(*) from public.seats where flight_id=p_return_flight_id and is_available) where id=p_return_flight_id;
  end if;

  -- Equipaje extra
  if jsonb_typeof(p_baggage) = 'array' then
    for v_bag in select * from jsonb_array_elements(p_baggage)
    loop
      select * into v_bag_opt from public.baggage_options where id = (v_bag->>'baggage_option_id')::uuid and active;
      if found then
        insert into public.booking_baggage (booking_id, passenger_id, baggage_option_id, quantity, unit_price)
        select v_booking_id, bp.id, v_bag_opt.id, greatest(coalesce((v_bag->>'quantity')::int,1),1), v_bag_opt.price
        from public.booking_passengers bp
        where bp.booking_id = v_booking_id and bp.document_number = trim(v_bag->>'document_number')
        limit 1;
        update public.bookings set total_amount = total_amount + (v_bag_opt.price * greatest(coalesce((v_bag->>'quantity')::int,1),1)) where id=v_booking_id;
      end if;
    end loop;
  end if;

  -- Trabajos: expiración
  insert into public.job_queue (type, payload, run_at, max_attempts)
  values ('expire_booking', jsonb_build_object('booking_id', v_booking_id), v_expires, 3);

  return jsonb_build_object(
    'booking_id', v_booking_id,
    'booking_code', v_booking_code,
    'status', 'pending',
    'expires_at', v_expires,
    'total_amount', (select total_amount from public.bookings where id=v_booking_id),
    'discount_amount', v_discount,
    'currency', v_flight.currency
  );
end;
$$;

-- =========================
-- RPC: PAGO SIMULADO IDEMPOTENTE
-- =========================
create or replace function public.process_payment_simulated(
  p_booking_id uuid,
  p_user_id uuid,
  p_idempotency_key text,
  p_card_last4 text default '4242',
  p_card_brand text default 'VISA',
  p_simulate_fail boolean default false
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_booking public.bookings%rowtype;
  v_payment public.payments%rowtype;
  v_existing public.payments%rowtype;
  v_ticket_id uuid;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if p_user_id <> auth.uid() and not public.is_admin() then raise exception 'No autorizado'; end if;
  if coalesce(trim(p_idempotency_key),'') = '' then raise exception 'idempotency_key requerida'; end if;

  select * into v_existing from public.payments where idempotency_key = p_idempotency_key;
  if found then
    return jsonb_build_object('payment_id', v_existing.id, 'status', v_existing.status, 'idempotent', true);
  end if;

  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found then raise exception 'Reserva no encontrada'; end if;
  if v_booking.user_id <> p_user_id and not public.is_admin() then raise exception 'No autorizado'; end if;
  if v_booking.status = 'paid' then
    select * into v_payment from public.payments where booking_id=p_booking_id and status='paid' order by created_at desc limit 1;
    return jsonb_build_object('payment_id', v_payment.id, 'status', 'paid', 'idempotent', true);
  end if;
  if v_booking.status not in ('pending') then raise exception 'La reserva no está pendiente de pago'; end if;
  if v_booking.expires_at is not null and v_booking.expires_at < now() then
    update public.bookings set status='expired', updated_at=now() where id=v_booking.id;
    raise exception 'La reserva expiró';
  end if;

  if p_simulate_fail then
    insert into public.payments (booking_id,user_id,amount,currency,status,provider,idempotency_key,card_last4,card_brand,failure_reason)
    values (v_booking.id,p_user_id,v_booking.total_amount,v_booking.currency,'failed','simulated',p_idempotency_key,p_card_last4,p_card_brand,'Pago rechazado por simulación')
    returning * into v_payment;
    insert into public.notifications (user_id,type,title,body,data)
    values (p_user_id,'payment_failed','Pago fallido','Tu pago no pudo procesarse. Intenta nuevamente.',jsonb_build_object('booking_id',v_booking.id,'payment_id',v_payment.id));
    return jsonb_build_object('payment_id', v_payment.id, 'status', 'failed', 'idempotent', false);
  end if;

  insert into public.payments (booking_id,user_id,amount,currency,status,provider,idempotency_key,card_last4,card_brand,paid_at)
  values (v_booking.id,p_user_id,v_booking.total_amount,v_booking.currency,'paid','simulated',p_idempotency_key,p_card_last4,p_card_brand,now())
  returning * into v_payment;

  update public.bookings set status='paid', paid_at=now(), updated_at=now() where id=v_booking.id;

  insert into public.tickets (booking_id, ticket_number, qr_code)
  values (v_booking.id, 'TKT-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,12)), v_booking.booking_code)
  on conflict (booking_id) do update set qr_code = excluded.qr_code
  returning id into v_ticket_id;

  insert into public.notifications (user_id,type,title,body,data)
  values (p_user_id,'booking_confirmed','Reserva confirmada','Tu pago fue aprobado y tu boleto está listo.',jsonb_build_object('booking_id',v_booking.id,'booking_code',v_booking.booking_code));

  insert into public.job_queue (type,payload,run_at) values
    ('send_confirmation_email', jsonb_build_object('booking_id',v_booking.id,'user_id',p_user_id), now()),
    ('generate_ticket_pdf', jsonb_build_object('booking_id',v_booking.id,'ticket_id',v_ticket_id), now()),
    ('flight_reminder_24h', jsonb_build_object('booking_id',v_booking.id,'user_id',p_user_id), (select departure_at - interval '24 hours' from public.flights where id=v_booking.flight_id));

  -- Millas extra: 1 milla por USD
  update public.profiles set miles = miles + floor(v_booking.total_amount)::int where id = p_user_id;

  return jsonb_build_object('payment_id', v_payment.id, 'status', 'paid', 'idempotent', false, 'ticket_id', v_ticket_id);
end;
$$;

-- =========================
-- RPC: CANCELACIÓN Y REEMBOLSO
-- =========================
create or replace function public.cancel_booking(
  p_booking_id uuid,
  p_user_id uuid,
  p_reason text default 'Cancelado por el usuario'
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_booking public.bookings%rowtype;
  v_flight public.flights%rowtype;
  v_hours numeric;
  v_refund_pct numeric;
  v_refund_amount numeric(10,2);
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found then raise exception 'Reserva no encontrada'; end if;
  if v_booking.user_id <> p_user_id and not public.is_admin() then raise exception 'No autorizado'; end if;
  if v_booking.status in ('cancelled','refunded','expired') then
    return jsonb_build_object('status', v_booking.status, 'refund_amount', 0);
  end if;

  select * into v_flight from public.flights where id=v_booking.flight_id;
  v_hours := extract(epoch from (v_flight.departure_at - now()))/3600.0;
  if v_booking.status = 'paid' then
    v_refund_pct := case when v_hours >= 48 then 0.90 when v_hours >= 24 then 0.50 else 0 end;
  else
    v_refund_pct := 1;
  end if;
  v_refund_amount := round(v_booking.total_amount * v_refund_pct, 2);

  -- Liberar asientos
  update public.seats s set is_available = true
  from public.booking_passengers bp
  where bp.booking_id = v_booking.id and (s.id = bp.seat_id or s.id = bp.return_seat_id);

  update public.flights set available_seats = (select count(*) from public.seats where flight_id=public.flights.id and is_available)
  where id in (v_booking.flight_id, v_booking.return_flight_id);

  update public.bookings
    set status = case when v_booking.status='paid' and v_refund_amount > 0 then 'refunded'::public.booking_status else 'cancelled'::public.booking_status end,
        cancelled_at = now(), updated_at = now()
    where id = v_booking.id;

  if v_booking.status='paid' then
    update public.payments set status=case when v_refund_amount>0 then 'refunded'::public.payment_status else status end, refunded_at=case when v_refund_amount>0 then now() else refunded_at end
    where booking_id=v_booking.id and status='paid';
    if v_refund_amount > 0 then
      insert into public.job_queue (type,payload) values ('process_refund', jsonb_build_object('booking_id',v_booking.id,'amount',v_refund_amount,'reason',p_reason));
    end if;
  end if;

  insert into public.notifications(user_id,type,title,body,data)
  values (v_booking.user_id,'booking_cancelled','Reserva cancelada',
    format('Tu reserva %s fue cancelada. Reembolso: %s %s.', v_booking.booking_code, v_booking.currency, v_refund_amount),
    jsonb_build_object('booking_id',v_booking.id,'refund_amount',v_refund_amount));

  return jsonb_build_object('status', (select status from public.bookings where id=v_booking.id), 'refund_amount', v_refund_amount, 'refund_percent', v_refund_pct);
end;
$$;

-- =========================
-- RPC: EXPIRAR RESERVAS PENDIENTES
-- =========================
create or replace function public.expire_pending_bookings()
returns integer language plpgsql security definer set search_path = public as $$
declare
  r record;
  v_count integer := 0;
begin
  for r in
    select id from public.bookings
    where status='pending' and expires_at is not null and expires_at < now()
    for update skip locked
  loop
    update public.seats s set is_available=true
    from public.booking_passengers bp
    where bp.booking_id=r.id and (s.id=bp.seat_id or s.id=bp.return_seat_id);

    update public.bookings set status='expired', updated_at=now() where id=r.id;

    update public.flights f set available_seats=(select count(*) from public.seats s where s.flight_id=f.id and s.is_available)
    where f.id in (select flight_id from public.bookings where id=r.id union select return_flight_id from public.bookings where id=r.id and return_flight_id is not null);

    insert into public.notifications(user_id,type,title,body,data)
    select b.user_id,'system','Reserva expirada',format('Tu reserva %s expiró por falta de pago.',b.booking_code),jsonb_build_object('booking_id',b.id)
    from public.bookings b where b.id=r.id;

    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

-- =========================
-- RPC: COLA - RECLAMAR TRABAJOS
-- =========================
create or replace function public.claim_jobs(p_worker_id text, p_limit integer default 10)
returns setof public.job_queue
language plpgsql security definer set search_path = public as $$
begin
  return query
  update public.job_queue jq
  set status='processing', locked_at=now(), locked_by=p_worker_id, attempts=attempts+1, updated_at=now()
  where jq.id in (
    select id from public.job_queue
    where status='pending' and run_at <= now() and attempts < max_attempts
    order by run_at asc, created_at asc
    for update skip locked
    limit greatest(p_limit,1)
  )
  returning jq.*;
end;
$$;

create or replace function public.complete_job(p_job_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.job_queue set status='completed', completed_at=now(), updated_at=now(), last_error=null where id=p_job_id;
end;
$$;

create or replace function public.fail_job(p_job_id uuid, p_error text)
returns void language plpgsql security definer set search_path = public as $$
declare v_job public.job_queue%rowtype; v_delay interval;
begin
  select * into v_job from public.job_queue where id=p_job_id;
  if not found then return; end if;
  v_delay := (power(2, least(v_job.attempts,6)) * interval '5 seconds');
  if v_job.attempts >= v_job.max_attempts then
    update public.job_queue set status='failed', last_error=left(p_error,2000), updated_at=now() where id=p_job_id;
  else
    update public.job_queue set status='pending', last_error=left(p_error,2000), run_at=now()+v_delay, locked_at=null, locked_by=null, updated_at=now() where id=p_job_id;
  end if;
end;
$$;

create or replace function public.retry_job(p_job_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'No autorizado'; end if;
  update public.job_queue set status='pending', attempts=0, last_error=null, run_at=now(), locked_at=null, locked_by=null, updated_at=now() where id=p_job_id;
end;
$$;

-- =========================
-- RPC: CHECK-IN
-- =========================
create or replace function public.checkin_booking(p_booking_id uuid, p_user_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_booking public.bookings%rowtype; v_flight public.flights%rowtype; v_checkin public.checkins%rowtype; v_code text;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  select * into v_booking from public.bookings where id=p_booking_id for update;
  if not found then raise exception 'Reserva no encontrada'; end if;
  if v_booking.user_id <> p_user_id and not public.is_admin() then raise exception 'No autorizado'; end if;
  if v_booking.status <> 'paid' then raise exception 'Solo reservas pagadas pueden hacer check-in'; end if;
  select * into v_flight from public.flights where id=v_booking.flight_id;
  if v_flight.departure_at - now() > interval '24 hours' then raise exception 'Check-in disponible 24h antes del vuelo'; end if;
  if v_flight.departure_at < now() then raise exception 'El vuelo ya partió'; end if;
  select * into v_checkin from public.checkins where booking_id=p_booking_id;
  if found then return jsonb_build_object('status','already_checked_in','boarding_pass_code',v_checkin.boarding_pass_code); end if;
  v_code := 'BP-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  insert into public.checkins(booking_id,boarding_pass_code) values (p_booking_id,v_code) returning * into v_checkin;
  update public.bookings set status='checked_in', updated_at=now() where id=p_booking_id;
  return jsonb_build_object('status','checked_in','boarding_pass_code',v_code);
end;
$$;

-- =========================
-- DASHBOARD (ADMIN)
-- =========================
create or replace function public.admin_dashboard(p_days integer default 30)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'sales_by_day', (
      select coalesce(jsonb_agg(row_to_json(t) order by t.day), '[]'::jsonb) from (
        select date_trunc('day', paid_at)::date as day, count(*) as bookings, sum(total_amount)::numeric(12,2) as revenue
        from public.bookings
        where status in ('paid','checked_in','refunded') and paid_at >= now() - (p_days || ' days')::interval
        group by 1 order by 1
      ) t
    ),
    'occupancy', (
      select coalesce(jsonb_agg(row_to_json(t) order by t.occupancy_pct desc), '[]'::jsonb) from (
        select f.flight_number, ao.code||'-'||ad.code as route,
          f.total_seats, (f.total_seats - f.available_seats) as occupied,
          round(((f.total_seats - f.available_seats)::numeric / nullif(f.total_seats,0))*100,2) as occupancy_pct
        from public.flights f
        join public.airports ao on ao.id=f.origin_airport_id
        join public.airports ad on ad.id=f.destination_airport_id
        where f.departure_at >= now() - interval '1 day'
        order by occupancy_pct desc limit 10
      ) t
    ),
    'top_routes', (
      select coalesce(jsonb_agg(row_to_json(t) order by t.revenue desc), '[]'::jsonb) from (
        select ao.code||'-'||ad.code as route, ao.city||' → '||ad.city as label,
          count(b.id) as bookings, sum(b.total_amount)::numeric(12,2) as revenue
        from public.bookings b
        join public.flights f on f.id=b.flight_id
        join public.airports ao on ao.id=f.origin_airport_id
        join public.airports ad on ad.id=f.destination_airport_id
        where b.status in ('paid','checked_in','refunded')
        group by 1,2 order by revenue desc limit 10
      ) t
    ),
    'job_stats', (
      select jsonb_build_object(
        'pending', count(*) filter (where status='pending'),
        'processing', count(*) filter (where status='processing'),
        'completed', count(*) filter (where status='completed'),
        'failed', count(*) filter (where status='failed')
      ) from public.job_queue
    ),
    'totals', (
      select jsonb_build_object(
        'revenue', coalesce(sum(total_amount) filter (where status in ('paid','checked_in')),0),
        'bookings', count(*),
        'paid', count(*) filter (where status in ('paid','checked_in')),
        'pending', count(*) filter (where status='pending')
      ) from public.bookings
    )
  );
$$;


-- =========================
-- RLS
-- =========================
alter table public.profiles enable row level security;
alter table public.airports enable row level security;
alter table public.airlines enable row level security;
alter table public.flights enable row level security;
alter table public.seats enable row level security;
alter table public.coupons enable row level security;
alter table public.bookings enable row level security;
alter table public.booking_passengers enable row level security;
alter table public.payments enable row level security;
alter table public.tickets enable row level security;
alter table public.notifications enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.job_queue enable row level security;
alter table public.favorites enable row level security;
alter table public.baggage_options enable row level security;
alter table public.booking_baggage enable row level security;
alter table public.checkins enable row level security;

-- Profiles
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own on public.profiles for select using (id = auth.uid() or public.is_admin());
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles for update using (id = auth.uid() or public.is_admin()) with check (id = auth.uid() or public.is_admin());

-- Catálogos públicos de lectura
drop policy if exists airports_read on public.airports;
create policy airports_read on public.airports for select using (true);
drop policy if exists airlines_read on public.airlines;
create policy airlines_read on public.airlines for select using (true);
drop policy if exists flights_read on public.flights;
create policy flights_read on public.flights for select using (true);
drop policy if exists seats_read on public.seats;
create policy seats_read on public.seats for select using (true);
drop policy if exists coupons_read on public.coupons;
create policy coupons_read on public.coupons for select using (active = true or public.is_admin());
drop policy if exists baggage_read on public.baggage_options;
create policy baggage_read on public.baggage_options for select using (active = true or public.is_admin());

-- Escritura admin en catálogos
drop policy if exists airports_admin_write on public.airports;
create policy airports_admin_write on public.airports for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists airlines_admin_write on public.airlines;
create policy airlines_admin_write on public.airlines for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists flights_admin_write on public.flights;
create policy flights_admin_write on public.flights for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists seats_admin_write on public.seats;
create policy seats_admin_write on public.seats for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists coupons_admin_write on public.coupons;
create policy coupons_admin_write on public.coupons for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists baggage_admin_write on public.baggage_options;
create policy baggage_admin_write on public.baggage_options for all using (public.is_admin()) with check (public.is_admin());

-- Bookings
drop policy if exists bookings_select_own on public.bookings;
create policy bookings_select_own on public.bookings for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists bookings_insert_own on public.bookings;
create policy bookings_insert_own on public.bookings for insert with check (user_id = auth.uid() or public.is_admin());
drop policy if exists bookings_update_own on public.bookings;
create policy bookings_update_own on public.bookings for update using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());

-- Booking passengers
drop policy if exists booking_passengers_select on public.booking_passengers;
create policy booking_passengers_select on public.booking_passengers for select
  using (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));
drop policy if exists booking_passengers_insert on public.booking_passengers;
create policy booking_passengers_insert on public.booking_passengers for insert
  with check (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));

-- Payments
drop policy if exists payments_select_own on public.payments;
create policy payments_select_own on public.payments for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists payments_insert_own on public.payments;
create policy payments_insert_own on public.payments for insert with check (user_id = auth.uid() or public.is_admin());

-- Tickets
drop policy if exists tickets_select_own on public.tickets;
create policy tickets_select_own on public.tickets for select
  using (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));

-- Notifications
drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own on public.notifications for select using (user_id = auth.uid() or public.is_admin());
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications for update using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());

-- Conversations/messages
drop policy if exists conversations_select on public.conversations;
create policy conversations_select on public.conversations for select using (customer_id = auth.uid() or public.is_admin());
drop policy if exists conversations_insert on public.conversations;
create policy conversations_insert on public.conversations for insert with check (customer_id = auth.uid() or public.is_admin());
drop policy if exists conversations_update on public.conversations;
create policy conversations_update on public.conversations for update using (customer_id = auth.uid() or public.is_admin()) with check (customer_id = auth.uid() or public.is_admin());

drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages for select
  using (exists(select 1 from public.conversations c where c.id=conversation_id and (c.customer_id=auth.uid() or public.is_admin())));
drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages for insert
  with check (sender_id = auth.uid() and exists(select 1 from public.conversations c where c.id=conversation_id and (c.customer_id=auth.uid() or public.is_admin())));

-- Job queue solo admin por cliente (worker usa service role)
drop policy if exists job_queue_admin on public.job_queue;
create policy job_queue_admin on public.job_queue for select using (public.is_admin());
drop policy if exists job_queue_admin_update on public.job_queue;
create policy job_queue_admin_update on public.job_queue for update using (public.is_admin()) with check (public.is_admin());

-- Extras
drop policy if exists favorites_own on public.favorites;
create policy favorites_own on public.favorites for all using (user_id = auth.uid() or public.is_admin()) with check (user_id = auth.uid() or public.is_admin());
drop policy if exists booking_baggage_select on public.booking_baggage;
create policy booking_baggage_select on public.booking_baggage for select
  using (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));
drop policy if exists booking_baggage_insert on public.booking_baggage;
create policy booking_baggage_insert on public.booking_baggage for insert
  with check (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));
drop policy if exists checkins_select on public.checkins;
create policy checkins_select on public.checkins for select
  using (exists(select 1 from public.bookings b where b.id=booking_id and (b.user_id=auth.uid() or public.is_admin())));

-- Realtime
do $$ begin
  alter publication supabase_realtime add table public.notifications;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null; when undefined_object then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.conversations;
exception when duplicate_object then null; when undefined_object then null; end $$;

-- =========================
-- GRANTS
-- Las politicas RLS filtran filas; estos GRANT habilitan el acceso a las tablas.
-- =========================
grant usage on schema public to anon, authenticated, service_role;

-- Catalogos de lectura publica
grant select on public.airports, public.airlines, public.flights, public.seats,
  public.coupons, public.baggage_options to anon, authenticated;

-- Escritura de catalogos (RLS la limita a administradores)
grant insert, update, delete on public.airports, public.airlines, public.flights,
  public.seats, public.coupons, public.baggage_options to authenticated;

-- Datos de usuario (RLS limita a filas propias o admin)
grant select, update on public.profiles to authenticated;
grant select, insert, update on public.bookings to authenticated;
grant select, insert on public.booking_passengers to authenticated;
grant select, insert on public.payments to authenticated;
grant select on public.tickets to authenticated;
grant select, update on public.notifications to authenticated;
grant select, insert, update on public.conversations to authenticated;
grant select, insert on public.messages to authenticated;
grant select, update on public.job_queue to authenticated;
grant select, insert, update, delete on public.favorites to authenticated;
grant select, insert on public.booking_baggage to authenticated;
grant select on public.checkins to authenticated;

-- Helper usado por las politicas RLS
grant execute on function public.is_admin() to anon, authenticated, service_role;

-- RPC para clientes
grant execute on function public.search_flights(text, text, date, integer, public.seat_class, numeric, uuid, text, integer, integer) to anon, authenticated;
grant execute on function public.create_booking_atomic(uuid,uuid,uuid,uuid[],uuid[],jsonb,text,text,text,jsonb) to authenticated;
grant execute on function public.process_payment_simulated(uuid,uuid,text,text,text,boolean) to authenticated;
grant execute on function public.cancel_booking(uuid,uuid,text) to authenticated;
grant execute on function public.checkin_booking(uuid,uuid) to authenticated;
grant execute on function public.admin_dashboard(integer) to authenticated;
grant execute on function public.retry_job(uuid) to authenticated;

-- Worker / tareas del servidor
grant execute on function public.expire_pending_bookings() to service_role;
grant execute on function public.claim_jobs(text, integer) to service_role;
grant execute on function public.complete_job(uuid) to service_role;
grant execute on function public.fail_job(uuid, text) to service_role;
grant all privileges on all tables in schema public to service_role;
grant all privileges on all sequences in schema public to service_role;
