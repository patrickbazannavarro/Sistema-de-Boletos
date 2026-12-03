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
