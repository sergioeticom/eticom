-- Etapa 10: catálogos de tipo de aplicación, acabado y tipo de suaje para la solicitud de cotización.
create table public.et_aplicaciones (
  id bigint generated always as identity primary key,
  nombre text not null check (btrim(nombre) <> ''),
  activo boolean not null default true,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);
create table public.et_acabados (like public.et_aplicaciones including all);
create table public.et_tipos_suaje (like public.et_aplicaciones including all);
create unique index et_aplicaciones_nombre on public.et_aplicaciones (lower(nombre));
create unique index et_acabados_nombre on public.et_acabados (lower(nombre));
create unique index et_tipos_suaje_nombre on public.et_tipos_suaje (lower(nombre));
alter table public.et_aplicaciones enable row level security;
alter table public.et_acabados enable row level security;
alter table public.et_tipos_suaje enable row level security;
revoke all on public.et_aplicaciones, public.et_acabados, public.et_tipos_suaje from anon, authenticated;

alter table public.et_solicitudes
  add column aplicacion_id bigint references public.et_aplicaciones(id),
  add column acabado_id bigint references public.et_acabados(id),
  add column tipo_suaje_id bigint references public.et_tipos_suaje(id);
create index et_solicitudes_aplicacion on public.et_solicitudes (aplicacion_id);
create index et_solicitudes_acabado on public.et_solicitudes (acabado_id);
create index et_solicitudes_tipo_suaje on public.et_solicitudes (tipo_suaje_id);

-- Valores que vienen en el Excel de solicitud que se usa hoy.
insert into public.et_aplicaciones (nombre) values ('AUTOMATICA');
insert into public.et_acabados (nombre) values ('BARNIZ UV MATE');
insert into public.et_tipos_suaje (nombre) values ('SUAJE MAGNETICO');

create function public.et_guardar_opcion(p_token uuid, p_catalogo text, p_id bigint, p_nombre text, p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_tabla text; v_id bigint;
begin
  v_tabla := case p_catalogo when 'aplicaciones' then 'et_aplicaciones' when 'acabados' then 'et_acabados' when 'tipos_suaje' then 'et_tipos_suaje' end;
  if v_tabla is null then raise exception 'Catálogo no válido.'; end if;
  if coalesce(btrim(p_nombre), '') = '' then raise exception 'Escribe el nombre.'; end if;
  if p_id is null then
    execute format('insert into public.%I(nombre, activo) values ($1, $2) returning id', v_tabla) into v_id using btrim(p_nombre), coalesce(p_activo, true);
  else
    execute format('update public.%I set nombre = $1, activo = $2, actualizado_en = now() where id = $3 returning id', v_tabla) into v_id using btrim(p_nombre), coalesce(p_activo, true), p_id;
    if v_id is null then raise exception 'Ese registro no existe.'; end if;
  end if;
  perform public.et_auditar(v_yo.id, 'guardar_' || p_catalogo, jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre), 'activo', coalesce(p_activo, true)));
  return v_id;
exception when unique_violation then raise exception 'Ese nombre ya está en el catálogo.';
end $$;
revoke execute on function public.et_guardar_opcion(uuid, text, bigint, text, boolean) from public, anon, authenticated;
grant execute on function public.et_guardar_opcion(uuid, text, bigint, text, boolean) to anon, authenticated;

-- Las funciones que ya existen se vuelven a crear agregando los tres datos.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.et_listar_catalogos(uuid)'::regprocedure);
  d := replace(d, '''vendedores'', coalesce(', '''aplicaciones'', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_aplicaciones t), ''[]''),
    ''acabados'', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_acabados t), ''[]''),
    ''tipos_suaje'', coalesce((select jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_tipos_suaje t), ''[]''),
    ''vendedores'', coalesce(');
  execute d;

  d := pg_get_functiondef('public.et_listar_solicitudes(uuid)'::regprocedure);
  d := replace(d, '''correo_a'', (', '''aplicacion'', (select nombre from public.et_aplicaciones where id = s.aplicacion_id),
    ''acabado'', (select nombre from public.et_acabados where id = s.acabado_id),
    ''tipo_suaje'', (select nombre from public.et_tipos_suaje where id = s.tipo_suaje_id),
    ''correo_a'', (');
  execute d;

  d := pg_get_functiondef('public.et_crear_solicitud(uuid,jsonb)'::regprocedure);
  d := replace(d, 'vendedor_id, vendedor, notas, creado_por)', 'vendedor_id, vendedor, notas, creado_por, aplicacion_id, acabado_id, tipo_suaje_id)');
  d := replace(d, 'd->>''notas'', v_yo.id)', 'd->>''notas'', v_yo.id,
    (select id from public.et_aplicaciones where lower(nombre) = lower(d->>''aplicacion'')),
    (select id from public.et_acabados where lower(nombre) = lower(d->>''acabado'')),
    (select id from public.et_tipos_suaje where lower(nombre) = lower(d->>''tipoSuaje'')))');
  execute d;
end $$;
