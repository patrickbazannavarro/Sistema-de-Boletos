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
('PERU25','Descuento fijo S/.25 equivalente USD','fixed',25,150,200,now()-interval '1 day',now()+interval '90 days',true)
on conflict (code) do update set description=excluded.description, active=excluded.active;

-- Vuelos de ejemplo (50+), futuros, con asientos
-- Se generan de forma determinista para que seed.sql sea idempotente.
do $$
declare
  r record;
  v_flight_id uuid;
  v_airline uuid;
  v_origin uuid;
  v_dest uuid;
  v_dep timestamptz;
  v_arr timestamptz;
  v_base_eco numeric(10,2);
  v_base_bus numeric(10,2);
  v_base_first numeric(10,2);
  v_num text;
  v_model text;
  i integer;
  seat_i integer;
  row_i integer;
  col text;
  cols text[] := array['A','B','C','D','E','F'];
  v_seat_class public.seat_class;
  v_price numeric(10,2);
begin
  for r in
    select * from (values
      ('LA','LIM','CUZ',1,8,90,120.00,'Airbus A320'),
      ('LA','CUZ','LIM',1,10,90,125.00,'Airbus A320'),
      ('H2','LIM','AQP',1,7,95,110.00,'Airbus A320'),
      ('H2','AQP','LIM',1,12,95,115.00,'Airbus A320'),
      ('LA','LIM','PIU',1,9,105,130.00,'Airbus A320'),
      ('LA','PIU','LIM',1,14,105,135.00,'Airbus A320'),
      ('AV','LIM','BOG',1,6,180,220.00,'Airbus A320'),
      ('AV','BOG','LIM',1,13,180,225.00,'Airbus A320'),
      ('LA','LIM','SCL',1,23,210,260.00,'Airbus A321'),
      ('LA','SCL','LIM',2,8,210,265.00,'Airbus A321'),
      ('AM','LIM','MEX',2,7,360,420.00,'Boeing 737 MAX'),
      ('AM','MEX','LIM',2,15,360,430.00,'Boeing 737 MAX'),
      ('CM','LIM','PTY',2,9,300,350.00,'Boeing 737-800'),
      ('CM','PTY','LIM',2,16,300,355.00,'Boeing 737-800'),
      ('IB','LIM','MAD',3,20,690,780.00,'Airbus A350'),
      ('IB','MAD','LIM',4,11,690,790.00,'Airbus A350'),
      ('LA','LIM','MIA',3,22,330,460.00,'Boeing 787'),
      ('LA','MIA','LIM',4,10,330,470.00,'Boeing 787'),
      ('AV','LIM','UIO',3,6,135,190.00,'Airbus A320'),
      ('AV','UIO','LIM',3,12,135,195.00,'Airbus A320'),
      ('LA','LIM','GRU',4,8,300,390.00,'Airbus A321'),
      ('LA','GRU','LIM',4,14,300,395.00,'Airbus A321'),
      ('LA','LIM','EZE',5,9,250,360.00,'Airbus A320'),
      ('LA','EZE','LIM',5,15,250,365.00,'Airbus A320'),
      ('H2','LIM','TRU',5,7,75,95.00,'Airbus A320'),
      ('H2','TRU','LIM',5,11,75,99.00,'Airbus A320'),
      ('LA','LIM','IQT',6,6,110,145.00,'Airbus A320'),
      ('LA','IQT','LIM',6,13,110,149.00,'Airbus A320'),
      ('H2','LIM','TPP',6,8,85,105.00,'Airbus A320'),
      ('H2','TPP','LIM',6,12,85,109.00,'Airbus A320'),
      ('LA','LIM','CUZ',7,6,90,119.00,'Airbus A320'),
      ('LA','CUZ','LIM',7,18,90,124.00,'Airbus A320'),
      ('AV','LIM','BOG',7,21,180,230.00,'Airbus A320'),
      ('AV','BOG','LIM',8,7,180,235.00,'Airbus A320'),
      ('LA','LIM','SCL',8,10,210,270.00,'Airbus A321'),
      ('LA','SCL','LIM',8,19,210,275.00,'Airbus A321'),
      ('CM','LIM','PTY',9,5,300,345.00,'Boeing 737-800'),
      ('CM','PTY','LIM',9,13,300,349.00,'Boeing 737-800'),
      ('AM','LIM','MEX',10,8,360,415.00,'Boeing 737 MAX'),
      ('AM','MEX','LIM',10,17,360,425.00,'Boeing 737 MAX'),
      ('LA','LIM','MIA',11,21,330,455.00,'Boeing 787'),
      ('LA','MIA','LIM',12,9,330,465.00,'Boeing 787'),
      ('IB','LIM','MAD',12,20,690,775.00,'Airbus A350'),
      ('IB','MAD','LIM',13,12,690,785.00,'Airbus A350'),
      ('LA','LIM','GRU',13,7,300,385.00,'Airbus A321'),
      ('LA','GRU','LIM',13,16,300,392.00,'Airbus A321'),
      ('LA','LIM','EZE',14,8,250,358.00,'Airbus A320'),
      ('LA','EZE','LIM',14,17,250,362.00,'Airbus A320'),
      ('H2','LIM','AQP',15,9,95,112.00,'Airbus A320'),
      ('H2','AQP','LIM',15,20,95,118.00,'Airbus A320'),
      ('LA','LIM','PIU',16,6,105,132.00,'Airbus A320'),
      ('LA','PIU','LIM',16,15,105,138.00,'Airbus A320'),
      ('AV','LIM','UIO',17,10,135,188.00,'Airbus A320'),
      ('AV','UIO','LIM',17,18,135,193.00,'Airbus A320'),
      ('LA','LIM','CUZ',18,5,90,121.00,'Airbus A320'),
      ('LA','CUZ','LIM',18,20,90,126.00,'Airbus A320')
    ) as t(airline_code,origin,dest,day_off,hour_off,duration_min,eco,model)
  loop
    select id into v_airline from public.airlines where code=r.airline_code;
    select id into v_origin from public.airports where code=r.origin;
    select id into v_dest from public.airports where code=r.dest;
    v_dep := date_trunc('day', now()) + (r.day_off || ' days')::interval + (r.hour_off || ' hours')::interval;
    v_arr := v_dep + (r.duration_min || ' minutes')::interval;
    v_base_eco := r.eco;
    v_base_bus := round(r.eco * 1.8, 2);
    v_base_first := round(r.eco * 2.6, 2);
    v_num := r.airline_code || (100 + r.day_off*3 + r.hour_off)::text;
    v_model := r.model;

    insert into public.flights (
      airline_id, flight_number, origin_airport_id, destination_airport_id,
      departure_at, arrival_at, status, base_price_economy, base_price_business, base_price_first,
      currency, aircraft_model, total_seats, available_seats
    ) values (
      v_airline, v_num, v_origin, v_dest, v_dep, v_arr, 'scheduled',
      v_base_eco, v_base_bus, v_base_first, 'USD', v_model, 36, 36
    )
    on conflict (airline_id, flight_number, departure_at) do nothing;

    select id into v_flight_id from public.flights
      where airline_id=v_airline and flight_number=v_num and departure_at=v_dep;

    if v_flight_id is not null and not exists (select 1 from public.seats where flight_id=v_flight_id) then
      for row_i in 1..6 loop
        foreach col in array cols loop
          if row_i <= 1 then v_seat_class := 'first'; v_price := v_base_first;
          elsif row_i <= 2 then v_seat_class := 'business'; v_price := v_base_bus;
          else v_seat_class := 'economy'; v_price := v_base_eco;
          end if;
          insert into public.seats(flight_id, seat_number, seat_class, price, is_available)
          values (v_flight_id, row_i::text || col, v_seat_class, v_price, true);
        end loop;
      end loop;
      update public.flights set total_seats=36, available_seats=36 where id=v_flight_id;
    end if;
  end loop;
end $$;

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
