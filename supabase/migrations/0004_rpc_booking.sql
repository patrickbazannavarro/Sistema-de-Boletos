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
