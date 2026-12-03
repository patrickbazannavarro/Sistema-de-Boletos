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
