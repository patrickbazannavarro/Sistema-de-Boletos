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
