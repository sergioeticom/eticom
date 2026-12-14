-- Etapa 2 de la estructura nueva: vendedores, proveedores, materiales e ingeniería.
-- Requiere 02_et_etapa1.sql. No modifica las tablas actuales.
-- Consultan todos los perfiles. Guardan: proveedores y materiales, administrador y compras;
-- vendedores e ingeniería (destinatarios), solo administrador.

create function public.et_limpiar_correos(p text[]) returns text[]
language plpgsql immutable set search_path = '' as $$
declare r text[]; malo text;
begin
  select coalesce(array_agg(btrim(c) order by n), '{}') into r
    from unnest(coalesce(p, '{}')) with ordinality as x(c, n) where btrim(c) <> '';
  select c into malo from unnest(r) c where c !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' limit 1;
  if malo is not null then raise exception 'Este correo no está completo: %', malo; end if;
  return r;
end $$;

create table public.et_vendedores (
  id bigint generated always as identity primary key,
  nombre text not null check (length(btrim(nombre)) between 2 and 80),
  correos text[] not null default '{}',
  activo boolean not null default true,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.et_proveedores (
  id bigint generated always as identity primary key,
  nombre text not null check (length(btrim(nombre)) between 2 and 80),
  surte text[] not null default '{}' check (surte <@ array['Suajes','Cilindros magnéticos','Cilindros impresores',
    'Hot stamping / embosado','Suajes folding carton','Sellos sonrisa','Serigrafía']),
  correos text[] not null default '{}',
  activo boolean not null default true,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.et_materiales (
  id bigint generated always as identity primary key,
  nombre text not null check (length(btrim(nombre)) between 2 and 80),
  archivos jsonb not null default '[]'::jsonb check (jsonb_typeof(archivos) = 'array'),
  activo boolean not null default true,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.et_destinatarios (
  id bigint generated always as identity primary key,
  nombre text not null check (length(btrim(nombre)) between 2 and 80),
  correos text[] not null default '{}',
  activo boolean not null default true,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create unique index et_vendedores_nombre on public.et_vendedores (lower(btrim(nombre)));
create unique index et_proveedores_nombre on public.et_proveedores (lower(btrim(nombre)));
create unique index et_materiales_nombre on public.et_materiales (lower(btrim(nombre)));
create unique index et_destinatarios_nombre on public.et_destinatarios (lower(btrim(nombre)));

alter table public.et_vendedores enable row level security;
alter table public.et_proveedores enable row level security;
alter table public.et_materiales enable row level security;
alter table public.et_destinatarios enable row level security;
revoke all on public.et_vendedores, public.et_proveedores, public.et_materiales, public.et_destinatarios from anon, authenticated;

-- ---------- Consultar ----------
create function public.et_listar_catalogos(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'vendedores', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_vendedores t), '[]'),
    'proveedores', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_proveedores t), '[]'),
    'materiales', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_materiales t), '[]'),
    'destinatarios', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_destinatarios t), '[]'));
end $$;

-- ---------- Guardar (p_id nulo crea; con id modifica) ----------
create function public.et_guardar_vendedor(p_token uuid, p_id bigint, p_nombre text, p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_vendedores(nombre, correos, activo)
    values (btrim(p_nombre), public.et_limpiar_correos(p_correos), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_vendedores set nombre = btrim(p_nombre), correos = public.et_limpiar_correos(p_correos),
      activo = coalesce(p_activo, true), actualizado_en = now() where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El vendedor no existe.'; end if;
  end if;
  insert into public.et_auditoria(usuario_id, accion, detalle)
  select v_yo.id, 'guardar_vendedor', to_jsonb(t) from public.et_vendedores t where t.id = v_id;
  return v_id;
exception when unique_violation then raise exception 'Ese vendedor ya está en el catálogo.';
end $$;

create function public.et_guardar_proveedor(p_token uuid, p_id bigint, p_nombre text, p_surte text[], p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_proveedores(nombre, surte, correos, activo)
    values (btrim(p_nombre), coalesce(p_surte, '{}'), public.et_limpiar_correos(p_correos), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_proveedores set nombre = btrim(p_nombre), surte = coalesce(p_surte, '{}'),
      correos = public.et_limpiar_correos(p_correos), activo = coalesce(p_activo, true), actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El proveedor no existe.'; end if;
  end if;
  insert into public.et_auditoria(usuario_id, accion, detalle)
  select v_yo.id, 'guardar_proveedor', to_jsonb(t) from public.et_proveedores t where t.id = v_id;
  return v_id;
exception when unique_violation then raise exception 'Ese proveedor ya está en el catálogo.';
end $$;

-- p_archivos nulo conserva los archivos que ya tiene.
create function public.et_guardar_material(p_token uuid, p_id bigint, p_nombre text, p_activo boolean default true, p_archivos jsonb default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_materiales(nombre, activo, archivos)
    values (btrim(p_nombre), coalesce(p_activo, true), coalesce(p_archivos, '[]')) returning id into v_id;
  else
    update public.et_materiales set nombre = btrim(p_nombre), activo = coalesce(p_activo, true),
      archivos = coalesce(p_archivos, archivos), actualizado_en = now() where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El material no existe.'; end if;
  end if;
  insert into public.et_auditoria(usuario_id, accion, detalle)
  select v_yo.id, 'guardar_material', to_jsonb(t) from public.et_materiales t where t.id = v_id;
  return v_id;
exception when unique_violation then raise exception 'Ese material ya está en el catálogo.';
end $$;

create function public.et_guardar_destinatario(p_token uuid, p_id bigint, p_nombre text, p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_destinatarios(nombre, correos, activo)
    values (btrim(p_nombre), public.et_limpiar_correos(p_correos), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_destinatarios set nombre = btrim(p_nombre), correos = public.et_limpiar_correos(p_correos),
      activo = coalesce(p_activo, true), actualizado_en = now() where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El destinatario no existe.'; end if;
  end if;
  insert into public.et_auditoria(usuario_id, accion, detalle)
  select v_yo.id, 'guardar_destinatario', to_jsonb(t) from public.et_destinatarios t where t.id = v_id;
  return v_id;
exception when unique_violation then raise exception 'Ese destinatario ya está en el catálogo.';
end $$;

-- ---------- Permisos ----------
revoke execute on function
  public.et_limpiar_correos(text[]), public.et_listar_catalogos(uuid),
  public.et_guardar_vendedor(uuid, bigint, text, text[], boolean),
  public.et_guardar_proveedor(uuid, bigint, text, text[], text[], boolean),
  public.et_guardar_material(uuid, bigint, text, boolean, jsonb),
  public.et_guardar_destinatario(uuid, bigint, text, text[], boolean)
from public, anon, authenticated;
grant execute on function
  public.et_listar_catalogos(uuid),
  public.et_guardar_vendedor(uuid, bigint, text, text[], boolean),
  public.et_guardar_proveedor(uuid, bigint, text, text[], text[], boolean),
  public.et_guardar_material(uuid, bigint, text, boolean, jsonb),
  public.et_guardar_destinatario(uuid, bigint, text, text[], boolean)
to anon, authenticated;

-- ---------- Copia de lo capturado (no borra nada; se puede repetir) ----------
insert into public.et_vendedores(nombre, correos, activo, actualizado_en)
select datos->>'nombre', array(select jsonb_array_elements_text(coalesce(datos->'correos','[]'))),
       coalesce((datos->>'activo')::boolean, true), actualizado_en
  from public.documentos where coleccion = 'vendedores' on conflict do nothing;

insert into public.et_proveedores(nombre, surte, correos, activo, actualizado_en)
select datos->>'nombre', array(select jsonb_array_elements_text(coalesce(datos->'surte','[]'))),
       array(select jsonb_array_elements_text(coalesce(datos->'correos','[]'))),
       coalesce((datos->>'activo')::boolean, true), actualizado_en
  from public.documentos where coleccion = 'proveedores' on conflict do nothing;

insert into public.et_materiales(nombre, archivos, activo, actualizado_en)
select datos->>'nombre', coalesce(datos->'archivos','[]'), coalesce((datos->>'activo')::boolean, true), actualizado_en
  from public.documentos where coleccion = 'materiales' on conflict do nothing;

insert into public.et_destinatarios(nombre, correos, activo, actualizado_en)
select datos->>'nombre', array(select jsonb_array_elements_text(coalesce(datos->'correos','[]'))),
       coalesce((datos->>'activo')::boolean, true), actualizado_en
  from public.documentos where coleccion = 'destinatarios' on conflict do nothing;
