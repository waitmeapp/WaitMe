# WaitMe (pruebas)

Una copia de WaitMe con gente inventada pidiendo y cogiendo WaitMes, para enseñarla y probarla sin tocar
datos reales. Es un proyecto de Supabase aparte; la app real no cambia.

## Qué hay en la base de pruebas (`seed_pruebas.sql`)

24 personas de mentira en Oviedo (`personaNN@pruebas.waitme.invalid`, contraseña `pruebas1234`), cada una con coche y matrícula
inventados:

- 9 WaitMes activos en el mapa, con sus minutos y su precio.
- 3 reservados ahora mismo, con chat y aviso.
- 2 terminados (historial y cobros), 1 cancelado y 1 caducado.
- Personas 1 a 16 ofrecen sitio; 17 a 24 son las que lo piden (las 17 a 22 ya tienen alguna reserva).

Se puede volver a ejecutar las veces que haga falta: borra lo inventado y lo deja con horas «de ahora».
Nunca ejecutarlo en el Supabase de producción.

## Montarlo

1. Crear un proyecto nuevo en Supabase (p. ej. `waitme-pruebas`).
2. Aplicar las migraciones (`supabase link` + `supabase db push`, o pegar cada fichero de `supabase/migrations/` en el SQL Editor).
3. Pegar `seed_pruebas.sql` en el SQL Editor y ejecutar. Al final devuelve el recuento: 24 personas, 9 activos, 3 reservados.
4. Authentication → Providers → Email activado (sin confirmación de correo).
5. Compilar la app con `.env` apuntando a ese proyecto y `VITE_ENTORNO=pruebas`: en el login salen botones para entrar como Sofía,
   Hugo, Jorge o Lucía (el resto, con el correo de arriba).

La edge function `release-payment` y Stripe no se despliegan en pruebas: los cobros del seed son solo datos.
