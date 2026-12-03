-- Seed AeroPerú
begin;

insert into public.airports (code,name,city,country,timezone) values
('LIM','Aeropuerto Internacional Jorge Chávez','Lima','Perú','America/Lima'),
('CUZ','Aeropuerto Internacional Alejandro Velasco Astete','Cusco','Perú','America/Lima'),
('AQP','Aeropuerto Internacional Rodríguez Ballón','Arequipa','Perú','America/Lima'),
('PIU','Aeropuerto Internacional Capitán FAP Guillermo Concha Iberico','Piura','Perú','America/Lima'),
('IQT','Aeropuerto Internacional Coronel FAP Francisco Secada Vignetta','Iquitos','Perú','America/Lima'),
('TPP','Aeropuerto Internacional Cadete FAP Guillermo del Castillo Paredes','Tarapoto','Perú','America/Lima'),
('TRU','Aeropuerto Internacional Capitán FAP Carlos Martínez de Pinillos','Trujillo','Perú','America/Lima'),
('BOG','Aeropuerto Internacional El Dorado','Bogotá','Colombia','America/Bogota'),
('MEX','Aeropuerto Internacional Benito Juárez','Ciudad de México','México','America/Mexico_City'),
('SCL','Aeropuerto Internacional Arturo Merino Benítez','Santiago','Chile','America/Santiago'),
('EZE','Aeropuerto Internacional Ministro Pistarini','Buenos Aires','Argentina','America/Argentina/Buenos_Aires'),
('GRU','Aeropuerto Internacional de São Paulo-Guarulhos','São Paulo','Brasil','America/Sao_Paulo'),
('MIA','Aeropuerto Internacional de Miami','Miami','Estados Unidos','America/New_York'),
('MAD','Aeropuerto Adolfo Suárez Madrid-Barajas','Madrid','España','Europe/Madrid'),
('PTY','Aeropuerto Internacional de Tocumen','Ciudad de Panamá','Panamá','America/Panama'),
('UIO','Aeropuerto Internacional Mariscal Sucre','Quito','Ecuador','America/Guayaquil') on conflict (code) do update set name=excluded.name, city=excluded.city, country=excluded.country, timezone=excluded.timezone;

insert into public.airlines (code,name,logo_url) values
('LA','LATAM Airlines','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200'),
('AV','Avianca','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200'),
('H2','Sky Airline','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200'),
('IB','Iberia','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200'),
('AM','Aeroméxico','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200'),
('CM','Copa Airlines','https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=200') on conflict (code) do update set name=excluded.name, logo_url=excluded.logo_url;

insert into public.baggage_options (code,name,weight_kg,price,active) values
('CABIN','Equipaje de cabina',10,0,true),
('BAG15','Maleta 15 kg',15,25,true),
('BAG23','Maleta 23 kg',23,40,true),
('BAG32','Maleta 32 kg',32,60,true)
on conflict (code) do update set name=excluded.name, weight_kg=excluded.weight_kg, price=excluded.price, active=excluded.active;

insert into public.coupons (code,description,discount_type,discount_value,min_amount,max_uses,starts_at,expires_at,active) values
('BIENVENIDO','10% de descuento para nuevos usuarios','percent',10,100,500,now()-interval '1 day',now()+interval '180 days',true),
('PERU25','Descuento fijo de USD 25 en tu reserva','fixed',25,150,200,now()-interval '1 day',now()+interval '90 days',true),
('VERANO15','15% de descuento en vuelos nacionales','percent',15,150,300,now()-interval '1 day',now()+interval '120 days',true),
('CUSCO20','20% de descuento rumbo a Cusco','percent',20,100,150,now()-interval '1 day',now()+interval '60 days',true),
('VOLAMOS50','USD 50 de descuento en compras desde USD 400','fixed',50,400,100,now()-interval '1 day',now()+interval '90 days',true),
('INTERNACIONAL12','12% de descuento en rutas internacionales','percent',12,500,200,now()-interval '1 day',now()+interval '150 days',true),
('ULTIMOMINUTO','8% de descuento en tu próxima aventura','percent',8,120,400,now()-interval '1 day',now()+interval '45 days',true)
on conflict (code) do update set description=excluded.description, discount_type=excluded.discount_type, discount_value=excluded.discount_value, min_amount=excluded.min_amount, max_uses=excluded.max_uses, starts_at=excluded.starts_at, expires_at=excluded.expires_at, active=excluded.active;

-- Vuelos: al menos 3 por día por ruta, en 3 aerolíneas distintas y a distintas horas.
-- Se generan 14 días de vuelos futuros de forma determinista (idempotente).
do $$
declare
  r record;
  v_airline uuid;
  v_origin uuid;
  v_dest uuid;
  v_dep timestamptz;
  v_arr timestamptz;
  v_base_eco numeric(10,2);
  v_base_bus numeric(10,2);
  v_base_first numeric(10,2);
  v_num text;
  v_airline_code text;
  v_hour integer;
  v_slot integer;
  v_day integer;
  v_price_mult numeric(10,4);
  v_days constant integer := 14;
  v_hours constant integer[] := array[6,11,16];
  v_hour_mult constant numeric[] := array[0.82,1.00,1.20];
begin
  for r in
    select origin, dest, duration_min, eco, model, airlines, rn
    from (
      select *, row_number() over () as rn
      from (values
        ('LIM','CUZ',90,120.00,'Airbus A320',array['LA','H2','AV']),
        ('CUZ','LIM',90,125.00,'Airbus A320',array['LA','H2','AV']),
        ('LIM','AQP',95,110.00,'Airbus A320',array['H2','LA','AV']),
        ('AQP','LIM',95,115.00,'Airbus A320',array['H2','LA','AV']),
        ('LIM','PIU',105,130.00,'Airbus A320',array['LA','H2','AV']),
        ('PIU','LIM',105,135.00,'Airbus A320',array['LA','H2','AV']),
        ('LIM','IQT',110,145.00,'Airbus A320',array['LA','H2','AV']),
        ('IQT','LIM',110,149.00,'Airbus A320',array['LA','H2','AV']),
        ('LIM','TRU',75,95.00,'Airbus A320',array['H2','LA','AV']),
        ('TRU','LIM',75,99.00,'Airbus A320',array['H2','LA','AV']),
        ('LIM','TPP',85,105.00,'Airbus A320',array['H2','LA','AV']),
        ('TPP','LIM',85,109.00,'Airbus A320',array['H2','LA','AV']),
        ('LIM','BOG',180,220.00,'Airbus A320',array['AV','LA','CM']),
        ('BOG','LIM',180,225.00,'Airbus A320',array['AV','LA','CM']),
        ('LIM','SCL',210,260.00,'Airbus A321',array['LA','AV','CM']),
        ('SCL','LIM',210,265.00,'Airbus A321',array['LA','AV','CM']),
        ('LIM','MEX',360,420.00,'Boeing 737 MAX',array['AM','LA','AV']),
        ('MEX','LIM',360,430.00,'Boeing 737 MAX',array['AM','LA','AV']),
        ('LIM','PTY',300,350.00,'Boeing 737-800',array['CM','AV','LA']),
        ('PTY','LIM',300,355.00,'Boeing 737-800',array['CM','AV','LA']),
        ('LIM','MAD',690,780.00,'Airbus A350',array['IB','LA','AV']),
        ('MAD','LIM',690,790.00,'Airbus A350',array['IB','LA','AV']),
        ('LIM','MIA',330,460.00,'Boeing 787',array['LA','AV','CM']),
        ('MIA','LIM',330,470.00,'Boeing 787',array['LA','AV','CM']),
        ('LIM','GRU',300,390.00,'Airbus A321',array['LA','AV','CM']),
        ('GRU','LIM',300,395.00,'Airbus A321',array['LA','AV','CM']),
        ('LIM','EZE',250,360.00,'Airbus A320',array['LA','AV','CM']),
        ('EZE','LIM',250,365.00,'Airbus A320',array['LA','AV','CM']),
        ('LIM','UIO',135,190.00,'Airbus A320',array['AV','LA','CM']),
        ('UIO','LIM',135,195.00,'Airbus A320',array['AV','LA','CM'])
      ) as v(origin,dest,duration_min,eco,model,airlines)
    ) q
  loop
    select id into v_airline from public.airlines where code = r.airlines[1];
    select id into v_origin from public.airports where code = r.origin;
    select id into v_dest from public.airports where code = r.dest;

    for v_day in 1..v_days loop
      for v_slot in 1..3 loop
        v_airline_code := r.airlines[v_slot];
        select id into v_airline from public.airlines where code = v_airline_code;
        v_hour := v_hours[v_slot] + (r.rn::int % 3);

        -- Precio segun la hora: temprano mas barato, tarde mas caro.
        -- Multiplicador por aerolinea para simular competencia sin romper el orden por horario.
        v_price_mult := v_hour_mult[v_slot] *
          case v_airline_code
            when 'H2' then 0.94
            when 'AV' then 0.97
            when 'LA' then 1.00
            when 'AM' then 1.01
            when 'CM' then 1.03
            when 'IB' then 1.06
            else 1.00 end;

        v_base_eco := round(r.eco * v_price_mult, 2);
        v_base_bus := round(v_base_eco * 1.8, 2);
        v_base_first := round(v_base_eco * 2.6, 2);

        v_dep := date_trunc('day', now())
          + (v_day || ' days')::interval
          + (v_hour || ' hours')::interval;
        v_arr := v_dep + (r.duration_min || ' minutes')::interval;
        v_num := v_airline_code || (1000 + (r.rn::int * 10) + v_slot)::text;

        insert into public.flights (
          airline_id, flight_number, origin_airport_id, destination_airport_id,
          departure_at, arrival_at, status, base_price_economy, base_price_business, base_price_first,
          currency, aircraft_model, total_seats, available_seats
        ) values (
          v_airline, v_num, v_origin, v_dest, v_dep, v_arr, 'scheduled',
          v_base_eco, v_base_bus, v_base_first, 'USD', r.model, 36, 36
        )
        on conflict (airline_id, flight_number, departure_at) do update
          set base_price_economy = excluded.base_price_economy,
              base_price_business = excluded.base_price_business,
              base_price_first = excluded.base_price_first,
              aircraft_model = excluded.aircraft_model;
      end loop;
    end loop;
  end loop;
end $$;

-- Asientos para todos los vuelos futuros que aún no tengan asientos (6 filas x 6 columnas = 36).
insert into public.seats (flight_id, seat_number, seat_class, price, is_available)
select
  f.id,
  row_i::text || col,
  case when row_i <= 1 then 'first'::public.seat_class
       when row_i <= 2 then 'business'::public.seat_class
       else 'economy'::public.seat_class end,
  case when row_i <= 1 then f.base_price_first
       when row_i <= 2 then f.base_price_business
       else f.base_price_economy end,
  true
from public.flights f
cross join generate_series(1, 6) as row_i
cross join unnest(array['A','B','C','D','E','F']) as col
where f.departure_at >= date_trunc('day', now())
  and not exists (select 1 from public.seats s where s.flight_id = f.id);

-- Sincroniza el precio de los asientos con el precio base del vuelo (aplica nuevos precios por horario).
update public.seats s
set price = case s.seat_class
  when 'first' then f.base_price_first
  when 'business' then f.base_price_business
  else f.base_price_economy end
from public.flights f
where s.flight_id = f.id
  and f.departure_at >= date_trunc('day', now());

update public.flights f
set total_seats = 36,
    available_seats = (select count(*) from public.seats s where s.flight_id = f.id and s.is_available)
where f.departure_at >= date_trunc('day', now());

-- Usuario admin de prueba (crear primero en Supabase Auth con este email)
-- Email: admin@aeroperu.com  Password: Admin123!
-- El trigger handle_new_user lo promueve a rol admin automáticamente.
-- Si ya existe en auth.users, forzamos el rol en profiles:
update public.profiles set role='admin', full_name='Administrador AeroPerú'
where email='admin@aeroperu.com';

-- Perfil cliente demo (si se crea el usuario demo@aeroperu.com)
update public.profiles set full_name='Cliente Demo', miles=250
where email='demo@aeroperu.com';

commit;
