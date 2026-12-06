-- =============================================================================
-- WaitMe (pruebas): datos inventados para enseñar la app con actividad real.
--
-- SOLO para un proyecto de Supabase de PRUEBAS (nunca el de producción):
-- borra y recrea a las 24 personas de mentira (correo *@pruebas.waitme.invalid)
-- y todo lo que cuelga de ellas. Se puede volver a ejecutar cuando quieras:
-- deja las horas «de ahora» otra vez (alertas activas, reservas en curso...).
--
-- Cómo: Supabase → SQL Editor → pegar todo esto → Run.
-- Todas las personas entran con la contraseña  pruebas1234
-- (ver supabase/pruebas/README.md).
--
-- Nada de esto es gente real: nombres, coches, matrículas y mensajes son inventados.
-- =============================================================================

create extension if not exists pgcrypto;

-- 0) Limpiar lo inventado de otras veces (cascada: perfiles, alertas, chats...)
delete from public.notifications  where user_id in (select id from auth.users where email like '%@pruebas.waitme.invalid');
delete from public.transactions   where buyer_id in (select id from auth.users where email like '%@pruebas.waitme.invalid')
                                      or seller_id in (select id from auth.users where email like '%@pruebas.waitme.invalid');
delete from auth.users where email like '%@pruebas.waitme.invalid';

select setseed(0.42);  -- mismo reparto cada vez

-- 1) Personas inventadas ------------------------------------------------------
create temp table _gente (
  n int primary key, nombre text, marca text, modelo text, color text, color_en text,
  tipo text, matricula text, id uuid default gen_random_uuid()
);

insert into _gente (n, nombre, marca, modelo, color, color_en, tipo, matricula) values
  ( 1,'Sofía Menéndez','Seat','Ibiza','blanco','white','car','1234 KLM'),
  ( 2,'Hugo Fernández','Volkswagen','Golf','negro','black','car','2345 LNP'),
  ( 3,'Nuria Álvarez','Renault','Clio','azul','blue','car','3456 MRS'),
  ( 4,'Iván Suárez','Ford','Transit Connect','gris','gray','van','4567 NTV'),
  ( 5,'Marco Rodríguez','Toyota','RAV4','rojo','red','suv','5678 PBC'),
  ( 6,'Laura García','Peugeot','208','verde','green','car','6789 RDF'),
  ( 7,'Dani Pérez','Citroën','C3','amarillo','yellow','car','7890 SGH'),
  ( 8,'Paula Rubio','Hyundai','Tucson','gris','gray','suv','8901 TJK'),
  ( 9,'Álvaro Cueto','Opel','Corsa','blanco','white','car','9012 VLM'),
  (10,'Claudia Fidalgo','Kia','Sportage','azul','blue','suv','0123 WNP'),
  (11,'Carlos Blanco','Seat','León','negro','black','car','1357 XRS'),
  (12,'Elena Vigil','Mini','Cooper','rojo','red','car','2468 YTV'),
  (13,'Miguel Ardura','Dacia','Duster','gris','gray','suv','3579 ZBC'),
  (14,'Ana Llano','Fiat','500','blanco','white','car','4680 BDF'),
  (15,'Pablo Cuervo','Renault','Kangoo','blanco','white','van','5791 CGH'),
  (16,'Marta Sierra','Mazda','CX-5','rojo','red','suv','6802 DJK'),
  (17,'Jorge Valdés','Skoda','Octavia','negro','black','car','7913 FLM'),
  (18,'Lucía Granda','Nissan','Qashqai','azul','blue','suv','8024 GNP'),
  (19,'Rubén Posada','Toyota','Yaris','verde','green','car','9135 HRS'),
  (20,'Inés Collar','Volkswagen','Polo','naranja','orange','car','0246 JTV'),
  (21,'Samuel Bango','Ford','Focus','gris','gray','car','1470 KBC'),
  (22,'Noelia Cabal','Seat','Arona','morado','purple','suv','2581 LDF'),
  (23,'Adrián Mier','Peugeot','Partner','blanco','white','van','3692 MGH'),
  (24,'Vera Alonso','Honda','Civic','negro','black','car','4703 NJK');

-- auth.users (con contraseña) + identidad de correo, como lo haría Supabase
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated',
  'persona' || lpad(n::text, 2, '0') || '@pruebas.waitme.invalid',
  crypt('pruebas1234', gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}'::jsonb,
  jsonb_build_object('full_name', nombre),
  now() - (n || ' days')::interval, now(),
  '', '', '', ''
from _gente;

insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), g.id, g.id::text, 'email',
       jsonb_build_object('sub', g.id::text, 'email', u.email, 'email_verified', true),
       now(), now(), now()
from _gente g join auth.users u on u.id = g.id;

-- El disparador ya creó los perfiles: les ponemos coche y nombre.
update public.profiles p set
  full_name = g.nombre, display_name = split_part(g.nombre, ' ', 1),
  brand = g.marca, model = g.modelo, color = g.color,
  vehicle_type = g.tipo, plate = g.matricula,
  phone = '600000' || lpad(g.n::text, 3, '0'),   -- teléfono de mentira
  allow_phone_calls = (g.n % 3 = 0)
from _gente g where p.id = g.id;

-- Dónde están ahora (centro de Oviedo, unos 600 m a la redonda)
insert into public.user_locations (user_id, lat, lng, accuracy_m, updated_at)
select id, 43.3619 + (random()*2-1)*0.005, -5.8494 + (random()*2-1)*0.007, 8, now() - (random()*3 || ' minutes')::interval
from _gente;

-- 2) WaitMes (parking_alerts) ------------------------------------------------
-- Calles reales de Oviedo para que el mapa se vea creíble; las personas no existen.
create temp table _calles (i int, calle text, lat double precision, lng double precision);
insert into _calles values
  (0,'Calle Uría',43.3633,-5.8506),(1,'Calle Cervantes',43.3625,-5.8528),
  (2,'Calle Campoamor',43.3655,-5.8497),(3,'Calle Rosal',43.3610,-5.8449),
  (4,'Calle Jovellanos',43.3645,-5.8460),(5,'Avenida de Galicia',43.3601,-5.8537),
  (6,'Calle Milicias Nacionales',43.3664,-5.8523),(7,'Calle San Francisco',43.3612,-5.8443),
  (8,'Calle Martínez Marina',43.3635,-5.8561),(9,'Calle Independencia',43.3592,-5.8508),
  (10,'Calle Fruela',43.3627,-5.8446),(11,'Calle Gil de Jaz',43.3671,-5.8480),
  (12,'Calle Palacio Valdés',43.3616,-5.8571),(13,'Calle Magdalena',43.3606,-5.8477),
  (14,'Calle Posada Herrera',43.3640,-5.8541),(15,'Calle Santa Cruz',43.3649,-5.8434);

-- Una alerta por vendedor (1..16). Estado según el número:
--   1-9  activas (se ven en el mapa, cada una con sus minutos)
--   10-12 reservadas ahora mismo por alguien (chat en curso)
--   13-14 terminadas hace un rato (historial y cobros)
--   15    cancelada
--   16    caducada
create temp table _alertas as
select
  gen_random_uuid() as id, g.n, g.id as vendedor,
  case when g.n <= 9 then 'active'
       when g.n <= 12 then 'reserved'
       when g.n <= 14 then 'completed'
       when g.n = 15 then 'cancelled'
       else 'expired' end as estado,
  c.calle,
  c.lat + (random()*2-1)*0.0008 as lat,
  c.lng + (random()*2-1)*0.0008 as lng,
  (array[200,250,300,350,400,500,600,800,1000,300,400,500,300,250,200,300])[g.n] as precio_cents,
  (array[5,10,15,20,25,30,5,10,15,10,10,10,10,10,10,10])[g.n] as minutos,
  -- comprador (17..24 piden): reparte compradores entre las reservadas/terminadas
  case when g.n between 10 and 14 then (g.n + 7)  -- 17..21
       when g.n = 15 then 22 else null end as comprador_n
from _gente g join _calles c on c.i = g.n - 1
where g.n <= 16;

insert into public.parking_alerts (
  id, user_id, seller_id, lat, lng, price, price_cents, currency, vehicle_type, vehicle_color,
  status, reserved_by, reserved_until, address_text, geohash, metadata, created_at, expires_at
)
select
  a.id, a.vendedor, a.vendedor, a.lat, a.lng, a.precio_cents / 100.0, a.precio_cents, 'EUR', g.tipo, g.color_en,
  a.estado,
  case when a.estado in ('reserved','completed') then b.id end,
  case when a.estado = 'reserved' then now() + (a.n - 5 || ' minutes')::interval end,
  a.calle,
  null,
  jsonb_build_object(
    'user_name', g.nombre, 'brand', g.marca, 'model', g.modelo, 'plate', g.matricula,
    'color', g.color, 'vehicle_type', g.tipo, 'vehicle_color', g.color_en,
    'available_in_minutes', a.minutos, 'address', a.calle
  ) || case when a.estado in ('reserved','completed') then jsonb_build_object(
    'reserved_by_id', b.id, 'reserved_by_name', b.nombre,
    'reserved_by_car', b.marca || ' ' || b.modelo, 'reserved_by_car_color', b.color,
    'reserved_by_plate', b.matricula) else '{}'::jsonb end
  || case when a.estado = 'cancelled' then jsonb_build_object('cancel_reason', 'me_fui') else '{}'::jsonb end,
  case a.estado
    when 'active'    then now() - ((a.n * 40) || ' seconds')::interval
    when 'reserved'  then now() - ((a.n * 90) || ' seconds')::interval
    when 'completed' then now() - ((a.n * 25) || ' minutes')::interval
    when 'cancelled' then now() - interval '2 hours'
    else now() - interval '3 hours' end,
  case a.estado
    when 'active'   then now() + (a.minutos || ' minutes')::interval
    when 'reserved' then now() + interval '15 minutes'
    when 'expired'  then now() - interval '2 hours'
    else now() - interval '10 minutes' end
from _alertas a
join _gente g on g.id = a.vendedor
left join _gente b on b.n = a.comprador_n;

-- 3) Quién las coge: reservas, cobros y chats ---------------------------------
insert into public.alert_reservations (alert_id, buyer_id, status, started_at, expires_at, created_at)
select a.id, b.id,
       case a.estado when 'reserved' then 'active' when 'completed' then 'completed' else 'cancelled' end,
       now() - interval '8 minutes', now() + interval '10 minutes',
       now() - ((a.n * 12) || ' minutes')::interval
from _alertas a join _gente b on b.n = a.comprador_n;

insert into public.transactions (buyer_id, seller_id, alert_id, amount, status, seller_earnings, platform_fee, address, metadata, created_at)
select b.id, a.vendedor, a.id, a.precio_cents / 100.0,
       case a.estado when 'completed' then 'completed' when 'cancelled' then 'refunded' else 'pending' end,
       round(a.precio_cents * 0.8) / 100.0, round(a.precio_cents * 0.2) / 100.0,
       a.calle, '{"pruebas":true}'::jsonb,
       now() - ((a.n * 20) || ' minutes')::interval
from _alertas a join _gente b on b.n = a.comprador_n;

insert into public.conversations (alert_id, buyer_id, seller_id, created_at)
select a.id, b.id, a.vendedor, now() - ((a.n * 10) || ' minutes')::interval
from _alertas a join _gente b on b.n = a.comprador_n;

-- Mensajes: tres por conversación, de ida y vuelta
insert into public.messages (conversation_id, sender_id, body, created_at)
select c.id,
       case m.k when 2 then c.seller_id else c.buyer_id end,
       (array[
         ['Hola, voy para allá, llego en unos 5 minutos','Perfecto, te espero. Estoy en el coche gris','Gracias, ya me ves, tengo los warnings puestos'],
         ['Buenas, ¿sigues ahí?','Sí, aquí estoy, tengo el coche con las luces puestas','Genial, llego ya'],
         ['Ya estoy en la esquina','Te veo, ya me voy','Mil gracias, buen día']
       ])[(extract(epoch from c.created_at)::int % 3) + 1][m.k],
       c.created_at + (m.k * 2 || ' minutes')::interval
from public.conversations c
cross join (values (1),(2),(3)) as m(k)
where c.buyer_id in (select id from _gente);

-- 4) Avisos que verías en la campana -----------------------------------------
insert into public.notifications (user_id, type, title, message, metadata, is_read, created_at)
select a.vendedor, 'reservation_request', 'Alguien quiere tu WaitMe',
       b.nombre || ' viene a por tu sitio en ' || a.calle,
       jsonb_build_object('alert_id', a.id), (a.estado <> 'reserved'), now() - ((a.n * 3) || ' minutes')::interval
from _alertas a join _gente b on b.n = a.comprador_n;

insert into public.notifications (user_id, type, title, message, metadata, is_read, created_at)
select b.id, 'status_update', 'Tu WaitMe está en marcha',
       s.nombre || ' te espera en ' || a.calle,
       jsonb_build_object('alert_id', a.id), false, now() - ((a.n * 2) || ' minutes')::interval
from _alertas a join _gente b on b.n = a.comprador_n join _gente s on s.id = a.vendedor
where a.estado = 'reserved';

drop table _alertas; drop table _calles; drop table _gente;

-- Resumen para comprobar que ha ido bien
select
  (select count(*) from auth.users where email like '%@pruebas.waitme.invalid') as personas,
  (select count(*) from public.parking_alerts where seller_id in (select id from auth.users where email like '%@pruebas.waitme.invalid') and status = 'active') as waitme_activos,
  (select count(*) from public.parking_alerts where status = 'reserved' and seller_id in (select id from auth.users where email like '%@pruebas.waitme.invalid')) as reservados,
  (select count(*) from public.transactions where metadata->>'pruebas' = 'true') as cobros;
