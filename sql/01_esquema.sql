-- ETICOM · Herramentales: tablas y reglas de acceso. Ejecutar una vez en un proyecto Supabase nuevo.
-- Solo entran usuarios con sesión cuyo correo esté en la tabla "autorizados".

create table public.autorizados (
  correo text primary key,
  nombre text check (char_length(nombre) <= 60),
  es_admin boolean not null default false
);
alter table public.autorizados enable row level security;
revoke all on public.autorizados from anon, authenticated;
-- Solo la función "usuarios" (en el servidor) administra esta tabla.
grant select, insert, update, delete on public.autorizados to service_role;

create schema if not exists privado;
create function privado.es_autorizado() returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.autorizados a where lower(a.correo) = lower(auth.jwt() ->> 'email'))
$$;
grant usage on schema privado to authenticated;
grant execute on function privado.es_autorizado() to authenticated;

-- Listas base (suajes, placas, cilindros). La página solo puede leerlas.
create table public.catalogos (id text primary key, datos jsonb not null);
alter table public.catalogos enable row level security;
revoke all on public.catalogos from anon, authenticated;
grant select on public.catalogos to authenticated;
create policy leer on public.catalogos for select to authenticated using (privado.es_autorizado());

-- Lo que se captura en la página: cambios, solicitudes y movimientos. No se puede borrar.
create table public.documentos (
  coleccion text not null check (coleccion in ('suajes','solicitudes','cilindros','meta','proveedores','vendedores','materiales')),
  id text not null check (char_length(id) between 1 and 120),
  datos jsonb not null check (pg_column_size(datos) < 40000),
  actualizado_en timestamptz not null default now(),
  primary key (coleccion, id)
);
alter table public.documentos enable row level security;
revoke all on public.documentos from anon, authenticated;
grant select, insert, update on public.documentos to authenticated;
create policy leer on public.documentos for select to authenticated using (privado.es_autorizado());
create policy crear on public.documentos for insert to authenticated with check (privado.es_autorizado());
create policy cambiar on public.documentos for update to authenticated using (privado.es_autorizado()) with check (privado.es_autorizado());

-- Fichas técnicas: espacio privado de archivos (máx. 10 MB), solo usuarios autorizados. No se borran.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('fichas','fichas',false,10485760,
  array['application/pdf','image/png','image/jpeg','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-excel','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet']);
create policy "fichas leer" on storage.objects for select to authenticated using (bucket_id = 'fichas' and privado.es_autorizado());
create policy "fichas subir" on storage.objects for insert to authenticated with check (bucket_id = 'fichas' and privado.es_autorizado());
