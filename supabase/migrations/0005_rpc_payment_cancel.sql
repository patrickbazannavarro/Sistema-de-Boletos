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
