-- ETICOM · Herramentales: tabla y reglas de acceso. Ejecutar una vez en un proyecto Supabase.
-- Cada registro que captura la página es un documento JSON dentro de una colección.
create table public.documentos (
  coleccion text not null check (coleccion in ('suajes','solicitudes','cilindros','meta')),
  id text not null check (char_length(id) between 1 and 120),
  datos jsonb not null check (pg_column_size(datos) < 40000),
  actualizado_en timestamptz not null default now(),
  primary key (coleccion, id)
);

-- ACCESO ABIERTO, SOLO PARA LA DEMOSTRACIÓN CON DATOS INVENTADOS.
-- Antes de usar datos reales: agregar inicio de sesión y cambiar "anon" por "authenticated".
-- La página no puede borrar registros.
alter table public.documentos enable row level security;
revoke all on public.documentos from anon, authenticated;
grant select, insert, update on public.documentos to anon;
create policy demo_leer on public.documentos for select to anon using (true);
create policy demo_crear on public.documentos for insert to anon with check (true);
create policy demo_cambiar on public.documentos for update to anon using (true) with check (true);
