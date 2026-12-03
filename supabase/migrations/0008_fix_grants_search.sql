-- =========================
-- 0008: Correcciones para una base de datos ya creada
--   1. Otorga los GRANT de tablas que faltaban (causa "permission denied", error 42501).
--   2. Recrea search_flights con los codigos IATA como char(3) (antes char(1)).
-- Idempotente: se puede ejecutar varias veces.
-- =========================

-- ---------- search_flights con codigos de 3 letras ----------
-- Se elimina primero para poder cambiar el tipo de columnas retornadas.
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

-- ---------- GRANTS ----------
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
