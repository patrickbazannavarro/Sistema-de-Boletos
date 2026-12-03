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
    select b.user_id,'system','Reserva expirada',format('Tu reserva %s expir? por falta de pago.',b.booking_code),jsonb_build_object('booking_id',b.id)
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
  if v_flight.departure_at < now() then raise exception 'El vuelo ya parti?'; end if;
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
        select ao.code||'-'||ad.code as route, ao.city||' ? '||ad.city as label,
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
