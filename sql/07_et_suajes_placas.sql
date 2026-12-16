-- Suajes y placas con una columna por dato. Requiere 02 a 06.
-- Las columnas *_texto guardan lo capturado tal cual ("3MM"); las numéricas se calculan solas
-- y quedan vacías cuando el texto no es un número, para corregirlo.
-- et_renglones conserva los inventarios (hojas) y, como respaldo, los renglones anteriores.

create function public.et_numero(p text) returns numeric
language sql immutable set search_path = '' as $$
  select case when btrim(p) ~* '^[0-9]+([.,][0-9]+)?[[:space:]]*(mm)?$'
    then replace(regexp_replace(btrim(p), '[[:space:]]*mm$', '', 'i'), ',', '.')::numeric end
$$;

-- Encabezado de la lista → columna de la tabla.
create function public.et_campo(p text) returns text
language sql immutable set search_path = '' as $$
  select case upper(btrim(p))
    when 'NO.' then 'numero' when 'NO. DE PLACA' then 'numero' when 'MEDIDA' then 'medida'
    when 'EJE' then 'eje_texto' when 'DES' then 'desarrollo_texto' when 'DESARROLLO' then 'desarrollo_texto'
    when 'DTS' then 'dientes_texto' when 'DIENTES' then 'dientes_texto' when 'TH' then 'dientes_texto'
    when 'FORMA' then 'forma' when 'ESQUINAS' then 'esquinas' when 'ÁNGULO' then 'esquinas' when 'ÁNGULO DE ESQ.' then 'esquinas'
    when 'FLECHA' then 'flecha_texto' when 'SEP EJE' then 'sep_eje_texto' when 'SEP DESARROLLO' then 'sep_desarrollo_texto'
    when '#' then 'numero_produccion' when '# PROD' then 'numero_produccion' when 'OBSERVACIONES' then 'observaciones'
    when 'CLIENTE' then 'cliente' when 'VENDEDOR' then 'vendedor' when 'TIPO DE CILINDRO' then 'tipo_cilindro'
    when 'PRODUCTO' then 'producto' when 'HOT STAMPING' then 'hot_stamping' when 'EMBOSS' then 'emboss'
    when 'DEBOSS' then 'deboss' when 'HÍBRIDA' then 'hibrida' when 'ETICOM/ DL' then 'marca' end
$$;

-- Un solo contador para suajes y placas: el id nunca se repite entre las dos.
create sequence public.et_herramental_id;

create table public.et_suajes (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null references public.et_listas(id),
  planta text,
  posicion integer not null,
  numero text not null,
  numero_produccion text,
  medida text,
  eje_texto text, desarrollo_texto text, dientes_texto text, flecha_texto text,
  eje numeric generated always as (public.et_numero(eje_texto)) stored,
  desarrollo numeric generated always as (public.et_numero(desarrollo_texto)) stored,
  dientes numeric generated always as (public.et_numero(dientes_texto)) stored,
  flecha numeric generated always as (public.et_numero(flecha_texto)) stored,
  forma text, esquinas text,
  sep_eje_texto text, sep_desarrollo_texto text,
  sep_eje numeric generated always as (public.et_numero(sep_eje_texto)) stored,
  sep_desarrollo numeric generated always as (public.et_numero(sep_desarrollo_texto)) stored,
  cliente text, vendedor text, tipo_cilindro text, observaciones text,
  es_nota boolean not null default false,  -- renglón que es un aviso, no un suaje
  status text not null default 'Disponible' check (status in ('Disponible','En reposición / reparación','En tránsito','Baja')),
  eliminado boolean not null default false,
  version integer not null default 1,
  actualizado_por bigint references public.et_usuarios(id),
  actualizado_en timestamptz not null default now(),
  unique (lista_id, numero)
);

create table public.et_placas (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null references public.et_listas(id),
  planta text,
  posicion integer not null,
  numero text not null,
  cliente text, producto text,
  hot_stamping text, emboss text, deboss text, hibrida text,
  marca text, observaciones text,
  status text not null default 'Disponible' check (status in ('Disponible','En reposición / reparación','En tránsito','Baja')),
  eliminado boolean not null default false,
  version integer not null default 1,
  actualizado_por bigint references public.et_usuarios(id),
  actualizado_en timestamptz not null default now(),
  unique (lista_id, numero)
);

create index et_suajes_medidas on public.et_suajes (eje, desarrollo);
create index et_suajes_dientes on public.et_suajes (dientes);
create index et_suajes_produccion on public.et_suajes (upper(btrim(numero_produccion)));
create index et_suajes_actualizado_por on public.et_suajes (actualizado_por);
create index et_placas_actualizado_por on public.et_placas (actualizado_por);

alter table public.et_suajes enable row level security;
alter table public.et_placas enable row level security;
revoke all on public.et_suajes, public.et_placas from anon, authenticated;
revoke all on sequence public.et_herramental_id from anon, authenticated;

-- Vista interna que junta las dos tablas. security_invoker y sin permisos: la página no puede leerla.
create view public.et_herramental with (security_invoker = true) as
  select s.id, s.lista_id, s.posicion, s.numero, s.status, s.version, s.eliminado, to_jsonb(s) as datos from public.et_suajes s
  union all
  select p.id, p.lista_id, p.posicion, p.numero, p.status, p.version, p.eliminado, to_jsonb(p) from public.et_placas p;
revoke all on public.et_herramental from anon, authenticated;

-- Reconstruye los valores en el orden de las columnas de la lista (lo que dibuja la página).
create function public.et_valores(p_encabezados jsonb, p_datos jsonb) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_agg(coalesce(p_datos->>public.et_campo(h), '') order by o)
    from jsonb_array_elements_text(p_encabezados) with ordinality x(h, o)
$$;

-- Guarda un renglón capturado (lista de valores) en la tabla que le toca.
create function public.et_insertar_herramental(p_lista text, p_valores jsonb, p_status text, p_posicion integer,
  p_usuario bigint default null, p_id bigint default null, p_version integer default 1, p_eliminado boolean default false)
returns bigint language plpgsql security definer set search_path = '' as $$
declare l public.et_listas; d jsonb; v_id bigint := coalesce(p_id, nextval('public.et_herramental_id'));
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje';
  if not found then raise exception 'La lista no existe.'; end if;
  if exists (select 1 from jsonb_array_elements_text(l.encabezados) h where public.et_campo(h) is null) then
    raise exception 'La lista tiene una columna sin destino.';
  end if;
  select jsonb_object_agg(public.et_campo(h), p_valores->>(o::integer - 1)) into d
    from jsonb_array_elements_text(l.encabezados) with ordinality x(h, o);
  if l.seccion = 'suajes' then
    insert into public.et_suajes(id, lista_id, planta, posicion, numero, numero_produccion, medida, eje_texto, desarrollo_texto,
      dientes_texto, flecha_texto, forma, esquinas, sep_eje_texto, sep_desarrollo_texto, cliente, vendedor, tipo_cilindro,
      observaciones, es_nota, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'numero_produccion', d->>'medida', d->>'eje_texto',
      d->>'desarrollo_texto', d->>'dientes_texto', d->>'flecha_texto', d->>'forma', d->>'esquinas', d->>'sep_eje_texto',
      d->>'sep_desarrollo_texto', d->>'cliente', d->>'vendedor', d->>'tipo_cilindro', d->>'observaciones',
      length(coalesce(d->>'medida', '')) > 25 and not exists (select 1 from jsonb_array_elements_text(p_valores) with ordinality v(x, o) where o > 2 and x <> ''),
      p_status, p_eliminado, p_version, p_usuario);
  else
    insert into public.et_placas(id, lista_id, planta, posicion, numero, cliente, producto, hot_stamping, emboss, deboss,
      hibrida, marca, observaciones, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'cliente', d->>'producto', d->>'hot_stamping', d->>'emboss',
      d->>'deboss', d->>'hibrida', d->>'marca', d->>'observaciones', p_status, p_eliminado, p_version, p_usuario);
  end if;
  return v_id;
end $$;

-- ---------- Copia (conserva los mismos id) ----------
select public.et_insertar_herramental(r.lista_id, r.valores, r.status, r.posicion, null, r.id, r.version, r.eliminado)
  from public.et_renglones r join public.et_listas l on l.id = r.lista_id and l.tipo = 'suaje';
select setval('public.et_herramental_id', (select max(id) from public.et_renglones), true);

-- El historial apunta ahora al suaje o a la placa.
alter table public.et_historial add column suaje_id bigint references public.et_suajes(id),
  add column placa_id bigint references public.et_placas(id);
alter table public.et_historial drop constraint et_historial_check;
update public.et_historial h set suaje_id = renglon_id, renglon_id = null where renglon_id in (select id from public.et_suajes);
update public.et_historial h set placa_id = renglon_id, renglon_id = null where renglon_id in (select id from public.et_placas);
alter table public.et_historial add constraint et_historial_check check (num_nonnulls(renglon_id, suaje_id, placa_id, cilindro_id) = 1);
create index et_historial_suaje on public.et_historial(suaje_id);
create index et_historial_placa on public.et_historial(placa_id);

-- ---------- Funciones de la página, ahora sobre las tablas nuevas ----------
-- Los nombres de columna se calculan una vez por lista (la carga completa debe quedar muy por debajo de 3 s).
create or replace function public.et_cargar_listas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'listas', coalesce((select jsonb_agg(to_jsonb(l) || jsonb_build_object('renglones', case when l.tipo = 'suaje' then
        coalesce((select jsonb_agg(jsonb_build_array(h.id, h.version,
            (select jsonb_agg(coalesce(h.datos->>u.c, '') order by u.o) from unnest(k.columnas) with ordinality u(c, o))) order by h.posicion)
          from public.et_herramental h where h.lista_id = l.id and not h.eliminado), '[]')
      else
        coalesce((select jsonb_agg(jsonb_build_array(r.id, r.version, r.valores) order by r.posicion)
          from public.et_renglones r where r.lista_id = l.id and not r.eliminado), '[]') end) order by l.orden, l.id)
      from public.et_listas l
      cross join lateral (select array(select public.et_campo(e.h) from jsonb_array_elements_text(l.encabezados)
          with ordinality e(h, o) order by e.o) as columnas offset 0) k), '[]'),
    'cilindros', coalesce((select jsonb_agg(to_jsonb(c) order by c.grupo, c.dientes) from public.et_cilindros c), '[]'));
end $$;

create or replace function public.et_listar_renglones(p_token uuid, p_lista text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'numero', h.numero,
      'valores', public.et_valores(l.encabezados, h.datos), 'status', h.status, 'version', h.version) order by h.posicion)
    from public.et_herramental h join public.et_listas l on l.id = h.lista_id
   where h.lista_id = p_lista and not h.eliminado), '[]');
end $$;

create or replace function public.et_listar_cambios(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'renglones', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'lista', r.lista_id, 'numero', r.numero,
        'valores', public.et_valores(l.encabezados, r.datos), 'status', r.status, 'version', r.version,
        'eliminado', r.eliminado, 'historial', h.lista))
      from (select coalesce(suaje_id, placa_id) herramental_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion,
              'nota', nota, 'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where coalesce(suaje_id, placa_id) is not null group by 1) h
      join public.et_herramental r on r.id = h.herramental_id
      join public.et_listas l on l.id = r.lista_id), '[]'),
    'cilindros', coalesce((select jsonb_agg(to_jsonb(c) || jsonb_build_object('historial', h.lista))
      from public.et_cilindros c
      join (select cilindro_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion, 'nota', nota,
              'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where cilindro_id is not null group by cilindro_id) h on h.cilindro_id = c.id), '[]'));
end $$;

create or replace function public.et_ver_historial(p_token uuid, p_renglon bigint default null, p_cilindro bigint default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(h) order by h.creado_en desc, h.id desc) from public.et_historial h
    where h.suaje_id = p_renglon or h.placa_id = p_renglon or h.cilindro_id = p_cilindro), '[]');
end $$;

create or replace function public.et_alta_renglon(p_token uuid, p_lista text, p_valores jsonb, p_status text default 'Disponible') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
  l public.et_listas; n integer; v_numero text; v_valores jsonb; v_id bigint; i integer; v_prod text; v_pos integer;
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje' for update; -- un alta a la vez por lista
  if not found then raise exception 'La lista no existe.'; end if;
  if jsonb_typeof(p_valores) is distinct from 'array' or jsonb_array_length(p_valores) <> jsonb_array_length(l.encabezados) then
    raise exception 'Los datos no corresponden a las columnas de la lista.';
  end if;
  select coalesce(max(substring(numero from '^\d+')::integer), 0) + 1, coalesce(max(posicion), 0) + 1 into n, v_pos
    from public.et_herramental where lista_id = p_lista;
  v_numero := case when p_lista = 'hs-mo' then lpad(n::text, greatest(2, length(n::text)), '0') || '-MO' else n::text end;
  v_valores := jsonb_set(p_valores, '{0}', to_jsonb(v_numero));
  select x.pos - 1 into i from jsonb_array_elements_text(l.encabezados) with ordinality x(h, pos) where btrim(x.h) like '#%' limit 1;
  v_prod := upper(btrim(v_valores->>i));
  if v_prod <> '' and v_prod <> 'N/A' and exists (select 1 from public.et_suajes
      where lista_id = p_lista and not eliminado and upper(btrim(numero_produccion)) = v_prod) then
    raise exception 'El número % ya existe en esta lista. Usa otro.', v_prod;
  end if;
  v_id := public.et_insertar_herramental(p_lista, v_valores, p_status, v_pos, v_yo.id);
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion)
  values (case when l.seccion = 'suajes' then v_id end, case when l.seccion <> 'suajes' then v_id end,
          v_yo.id, v_yo.nombre, 'Alta de herramienta · ' || p_status);
  return jsonb_build_object('id', v_id, 'numero', v_numero);
end $$;

create or replace function public.et_cambiar_renglon(p_token uuid, p_id bigint, p_version integer, p_status text,
  p_nota text default null, p_eliminar boolean default false) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
  r record; v_es_suaje boolean := true;
begin
  select status, version into r from public.et_suajes where id = p_id and not eliminado for update;
  if not found then
    v_es_suaje := false;
    select status, version into r from public.et_placas where id = p_id and not eliminado for update;
    if not found then raise exception 'El registro no existe.'; end if;
  end if;
  if r.version is distinct from p_version then raise exception 'Otra persona modificó este registro. Vuelve a abrirlo.'; end if;
  if p_eliminar and coalesce(btrim(p_nota), '') = '' then raise exception 'Escribe el motivo para eliminar.'; end if;
  if v_es_suaje then
    update public.et_suajes set status = coalesce(p_status, status), eliminado = coalesce(p_eliminar, false),
      version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
  else
    update public.et_placas set status = coalesce(p_status, status), eliminado = coalesce(p_eliminar, false),
      version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
  end if;
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion, nota)
  values (case when v_es_suaje then p_id end, case when not v_es_suaje then p_id end, v_yo.id, v_yo.nombre,
    case when p_eliminar then 'Eliminado de la lista' when p_status is null or p_status = r.status then 'Comentario'
      else r.status || ' → ' || p_status end, nullif(btrim(p_nota), ''));
  return r.version + 1;
end $$;

revoke execute on function public.et_numero(text), public.et_campo(text), public.et_valores(jsonb, jsonb),
  public.et_insertar_herramental(text, jsonb, text, integer, bigint, bigint, integer, boolean)
from public, anon, authenticated;
