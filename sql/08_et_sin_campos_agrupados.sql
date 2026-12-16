-- Un dato por campo. Requiere 02 a 07. No borra nada: las columnas y la tabla anteriores
-- (et_renglones, correos, surte, archivos, encabezados, detalle, medida...) quedan sin uso
-- hasta que se autorice quitarlas.

-- ---------- Listas repetidas: una fila por valor ----------
create table public.et_vendedor_correos (
  vendedor_id bigint not null references public.et_vendedores(id) on delete cascade,
  orden integer not null, correo text not null, primary key (vendedor_id, orden));
create table public.et_proveedor_correos (
  proveedor_id bigint not null references public.et_proveedores(id) on delete cascade,
  orden integer not null, correo text not null, primary key (proveedor_id, orden));
create table public.et_destinatario_correos (
  destinatario_id bigint not null references public.et_destinatarios(id) on delete cascade,
  orden integer not null, correo text not null, primary key (destinatario_id, orden));
create table public.et_solicitud_correos (
  solicitud_id bigint not null references public.et_solicitudes(id) on delete cascade,
  orden integer not null, correo text not null, primary key (solicitud_id, orden));
create table public.et_proveedor_surte (
  proveedor_id bigint not null references public.et_proveedores(id) on delete cascade,
  orden integer not null,
  categoria text not null check (categoria in ('Suajes','Cilindros magnéticos','Cilindros impresores',
    'Hot stamping / embosado','Suajes folding carton','Sellos sonrisa','Serigrafía')),
  primary key (proveedor_id, categoria));
create table public.et_material_archivos (
  material_id bigint not null references public.et_materiales(id) on delete cascade,
  orden integer not null, nombre text not null, ruta text not null, primary key (material_id, orden));
create table public.et_lista_columnas (
  lista_id text not null references public.et_listas(id),
  posicion integer not null, nombre text not null, campo text not null,
  primary key (lista_id, posicion), unique (lista_id, campo));
create table public.et_auditoria_detalle (
  auditoria_id bigint not null references public.et_auditoria(id) on delete cascade,
  campo text not null, orden integer not null default 1, valor text,
  primary key (auditoria_id, campo, orden));

insert into public.et_vendedor_correos select v.id, x.o, x.c from public.et_vendedores v, unnest(v.correos) with ordinality x(c, o);
insert into public.et_proveedor_correos select v.id, x.o, x.c from public.et_proveedores v, unnest(v.correos) with ordinality x(c, o);
insert into public.et_destinatario_correos select v.id, x.o, x.c from public.et_destinatarios v, unnest(v.correos) with ordinality x(c, o);
insert into public.et_solicitud_correos select v.id, x.o, x.c from public.et_solicitudes v, unnest(v.correo_a) with ordinality x(c, o);
insert into public.et_proveedor_surte select v.id, x.o, x.c from public.et_proveedores v, unnest(v.surte) with ordinality x(c, o) on conflict do nothing;
insert into public.et_material_archivos select m.id, x.o, x.a->>'nombre', x.a->>'ruta'
  from public.et_materiales m, jsonb_array_elements(m.archivos) with ordinality x(a, o);

-- Guarda el detalle de auditoría como filas.
create function public.et_auditar(p_usuario bigint, p_accion text, p_detalle jsonb) returns void
language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  insert into public.et_auditoria(usuario_id, accion) values (p_usuario, p_accion) returning id into v_id;
  insert into public.et_auditoria_detalle(auditoria_id, campo, orden, valor)
  select v_id, d.key, x.o, x.v
    from jsonb_each(coalesce(p_detalle, '{}')) d
   cross join lateral jsonb_array_elements_text(case when jsonb_typeof(d.value) = 'array' then d.value
     else jsonb_build_array(d.value) end) with ordinality x(v, o);
end $$;

insert into public.et_auditoria_detalle(auditoria_id, campo, orden, valor)
select a.id, d.key, x.o, x.v from public.et_auditoria a, jsonb_each(a.detalle) d
 cross join lateral jsonb_array_elements_text(case when jsonb_typeof(d.value) = 'array' then d.value
   else jsonb_build_array(d.value) end) with ordinality x(v, o);

-- ---------- Suajes: la medida va separada; "eje" y "des" eran cavidades ----------
alter table public.et_suajes rename column eje_texto to cavidades_eje_texto;
alter table public.et_suajes rename column eje to cavidades_eje;
alter table public.et_suajes rename column desarrollo_texto to cavidades_desarrollo_texto;
alter table public.et_suajes rename column desarrollo to cavidades_desarrollo;
alter table public.et_suajes add column medida_eje_texto text, add column medida_desarrollo_texto text, add column medida_nota text;
alter table public.et_suajes
  add column medida_eje numeric generated always as (public.et_numero(medida_eje_texto)) stored,
  add column medida_desarrollo numeric generated always as (public.et_numero(medida_desarrollo_texto)) stored;

-- "50 X 60 nota" → eje, desarrollo, nota. "25 CIRCULAR" → eje 25, nota CIRCULAR. Lo demás queda como nota.
create function public.et_partir_medida(p text, out eje text, out des text, out nota text)
language plpgsql immutable set search_path = '' as $$
declare r text[];
begin
  if coalesce(btrim(p), '') = '' then return; end if;
  r := regexp_match(p, '^\s*([0-9]+(?:[.,][0-9]+)?)\s*(?:mm)?\s*(?:[xX×*]\s*|\s+)([0-9]+(?:[.,][0-9]+)?)\s*(?:mm)?\s*(.*)$', 'i');
  if r is not null then eje := r[1]; des := r[2]; nota := nullif(btrim(r[3]), ''); return; end if;
  r := regexp_match(p, '^\s*([0-9]+(?:[.,][0-9]+)?)\s*(?:mm)?(?:\s+(.*))?$', 'i');
  if r is not null then eje := r[1]; nota := nullif(btrim(r[2]), ''); return; end if;
  nota := btrim(p);
end $$;

create function public.et_medida(p_eje text, p_des text, p_nota text) returns text
language sql immutable set search_path = '' as $$
  select concat_ws(' ', case when p_des is null then p_eje else p_eje || ' X ' || p_des end, p_nota)
$$;

update public.et_suajes s set (medida_eje_texto, medida_desarrollo_texto, medida_nota) =
  (select eje, des, nota from public.et_partir_medida(s.medida))
 where btrim(coalesce(s.medida, '')) <> '';
alter index public.et_suajes_medidas rename to et_suajes_cavidades;
create index et_suajes_medidas on public.et_suajes (medida_eje, medida_desarrollo);

create or replace function public.et_campo(p text) returns text
language sql immutable set search_path = '' as $$
  select case upper(btrim(p))
    when 'NO.' then 'numero' when 'NO. DE PLACA' then 'numero' when 'MEDIDA' then 'medida'
    when 'EJE' then 'cavidades_eje_texto' when 'DES' then 'cavidades_desarrollo_texto' when 'DESARROLLO' then 'cavidades_desarrollo_texto'
    when 'DTS' then 'dientes_texto' when 'DIENTES' then 'dientes_texto' when 'TH' then 'dientes_texto'
    when 'FORMA' then 'forma' when 'ESQUINAS' then 'esquinas' when 'ÁNGULO' then 'esquinas' when 'ÁNGULO DE ESQ.' then 'esquinas'
    when 'FLECHA' then 'flecha_texto' when 'SEP EJE' then 'sep_eje_texto' when 'SEP DESARROLLO' then 'sep_desarrollo_texto'
    when '#' then 'numero_produccion' when '# PROD' then 'numero_produccion' when 'OBSERVACIONES' then 'observaciones'
    when 'CLIENTE' then 'cliente' when 'VENDEDOR' then 'vendedor' when 'TIPO DE CILINDRO' then 'tipo_cilindro'
    when 'PRODUCTO' then 'producto' when 'HOT STAMPING' then 'hot_stamping' when 'EMBOSS' then 'emboss'
    when 'DEBOSS' then 'deboss' when 'HÍBRIDA' then 'hibrida' when 'ETICOM/ DL' then 'marca' end
$$;

-- ---------- Inventarios ----------
create table public.et_cilindros_impresores (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null default 'cilimp' references public.et_listas(id),
  posicion integer not null, dientes integer, cantidad integer, cantidad_offset integer,
  status text not null default 'Disponible', eliminado boolean not null default false,
  version integer not null default 1, actualizado_en timestamptz not null default now());
-- Un juego puede servir a dos máquinas: una fila por máquina, sin duplicar la cantidad.
create table public.et_cilindro_impresor_maquinas (
  cilindro_impresor_id bigint not null references public.et_cilindros_impresores(id) on delete cascade,
  orden integer not null, maquina text not null, primary key (cilindro_impresor_id, maquina));
create table public.et_suajes_folding (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null default 'folding' references public.et_listas(id),
  posicion integer not null, numero text not null unique, tipo_pegado text,
  largo numeric, ancho numeric, alto numeric, nesting integer, calibre numeric,
  status text not null default 'Disponible', eliminado boolean not null default false,
  version integer not null default 1, actualizado_en timestamptz not null default now());
create table public.et_sellos_sonrisa (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null default 'sellos' references public.et_listas(id),
  posicion integer not null, numero text not null, ancho numeric, fuelle numeric, numero_produccion text, observaciones text,
  status text not null default 'Disponible', eliminado boolean not null default false,
  version integer not null default 1, actualizado_en timestamptz not null default now());
create table public.et_serigrafia (
  id bigint primary key default nextval('public.et_herramental_id'),
  lista_id text not null default 'serigrafia' references public.et_listas(id),
  posicion integer not null, dientes integer, cantidad integer,
  status text not null default 'Disponible', eliminado boolean not null default false,
  version integer not null default 1, actualizado_en timestamptz not null default now());

insert into public.et_cilindros_impresores(id, posicion, dientes, cantidad, cantidad_offset, status, eliminado, version)
select id, posicion, nullif(btrim(valores->>1), '')::integer, nullif(btrim(valores->>2), '')::integer,
  nullif(btrim(valores->>3), '')::integer, status, eliminado, version
  from public.et_renglones where lista_id = 'cilimp';
insert into public.et_cilindro_impresor_maquinas
select r.id, x.o, btrim(x.m) from public.et_renglones r,
  regexp_split_to_table(r.valores->>0, '\s+[yY]\s+') with ordinality x(m, o)
 where r.lista_id = 'cilimp' and btrim(x.m) <> '';
insert into public.et_suajes_folding(id, posicion, numero, tipo_pegado, largo, ancho, alto, nesting, calibre, status, eliminado, version)
select id, posicion, valores->>0, valores->>1, nullif(valores->>2, '')::numeric, nullif(valores->>3, '')::numeric,
  nullif(valores->>4, '')::numeric, nullif(valores->>5, '')::integer, nullif(valores->>6, '')::numeric, status, eliminado, version
  from public.et_renglones where lista_id = 'folding';
insert into public.et_sellos_sonrisa(id, posicion, numero, ancho, fuelle, numero_produccion, observaciones, status, eliminado, version)
select id, posicion, valores->>0, nullif(valores->>1, '')::numeric, nullif(valores->>2, '')::numeric, valores->>3, valores->>4,
  status, eliminado, version from public.et_renglones where lista_id = 'sellos';
insert into public.et_serigrafia(id, posicion, dientes, cantidad, status, eliminado, version)
select id, posicion, nullif(btrim(valores->>0), '')::integer, nullif(btrim(valores->>1), '')::integer, status, eliminado, version
  from public.et_renglones where lista_id = 'serigrafia';

-- Columnas de cada lista, una fila por columna.
insert into public.et_lista_columnas(lista_id, posicion, nombre, campo)
select l.id, x.o, x.h, case
    when l.tipo = 'suaje' then public.et_campo(x.h)
    when l.id = 'cilimp' then (array['maquina','dientes','cantidad','cantidad_offset'])[x.o]
    when l.id = 'folding' then (array['numero','tipo_pegado','largo','ancho','alto','nesting','calibre'])[x.o]
    when l.id = 'sellos' then (array['numero','ancho','fuelle','numero_produccion','observaciones'])[x.o]
    when l.id = 'serigrafia' then (array['dientes','cantidad'])[x.o] end
  from public.et_listas l, jsonb_array_elements_text(l.encabezados) with ordinality x(h, o);

-- ---------- Historial y movimientos: estatus anterior y nuevo en columnas ----------
alter table public.et_historial add column status_anterior text, add column status_nuevo text;
alter table public.et_movimientos add column status_anterior text, add column status_nuevo text;
update public.et_historial set status_anterior = split_part(accion, ' → ', 1), status_nuevo = split_part(accion, ' → ', 2)
 where accion like '% → %';

do $$
declare t text;
begin
  foreach t in array array['et_vendedor_correos','et_proveedor_correos','et_destinatario_correos','et_solicitud_correos',
    'et_proveedor_surte','et_material_archivos','et_lista_columnas','et_auditoria_detalle','et_cilindros_impresores',
    'et_cilindro_impresor_maquinas','et_suajes_folding','et_sellos_sonrisa','et_serigrafia'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- ---------- Todo el herramental junto, solo para armar las pantallas ----------
drop view public.et_herramental;
create function public.et_herramental()
returns table(id bigint, lista_id text, posicion integer, numero text, status text, version integer, eliminado boolean, datos jsonb)
language sql stable set search_path = '' as $$
  select s.id, s.lista_id, s.posicion, s.numero, s.status, s.version, s.eliminado,
    to_jsonb(s) || jsonb_build_object('medida', public.et_medida(s.medida_eje_texto, s.medida_desarrollo_texto, s.medida_nota))
    from public.et_suajes s
  union all select p.id, p.lista_id, p.posicion, p.numero, p.status, p.version, p.eliminado, to_jsonb(p) from public.et_placas p
  union all select c.id, c.lista_id, c.posicion, c.id::text, c.status, c.version, c.eliminado,
    to_jsonb(c) || jsonb_build_object('maquina', (select string_agg(m.maquina, ' y ' order by m.orden)
      from public.et_cilindro_impresor_maquinas m where m.cilindro_impresor_id = c.id)) from public.et_cilindros_impresores c
  union all select f.id, f.lista_id, f.posicion, f.numero, f.status, f.version, f.eliminado, to_jsonb(f) from public.et_suajes_folding f
  union all select e.id, e.lista_id, e.posicion, e.numero, e.status, e.version, e.eliminado, to_jsonb(e) from public.et_sellos_sonrisa e
  union all select g.id, g.lista_id, g.posicion, g.id::text, g.status, g.version, g.eliminado, to_jsonb(g) from public.et_serigrafia g
$$;

-- Valores de un renglón en el orden de las columnas de su lista.
drop function public.et_valores(jsonb, jsonb);
create function public.et_valores(p_lista text, p_datos jsonb) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_agg(coalesce(p_datos->>c.campo, '') order by c.posicion) from public.et_lista_columnas c where c.lista_id = p_lista
$$;

create or replace function public.et_insertar_herramental(p_lista text, p_valores jsonb, p_status text, p_posicion integer,
  p_usuario bigint default null, p_id bigint default null, p_version integer default 1, p_eliminado boolean default false)
returns bigint language plpgsql security definer set search_path = '' as $$
declare l public.et_listas; d jsonb; m record; v_id bigint := coalesce(p_id, nextval('public.et_herramental_id'));
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje';
  if not found then raise exception 'La lista no existe.'; end if;
  select jsonb_object_agg(c.campo, p_valores->>(c.posicion - 1)) into d from public.et_lista_columnas c where c.lista_id = p_lista;
  if l.seccion = 'suajes' then
    select * into m from public.et_partir_medida(d->>'medida');
    insert into public.et_suajes(id, lista_id, planta, posicion, numero, numero_produccion, medida_eje_texto,
      medida_desarrollo_texto, medida_nota, cavidades_eje_texto, cavidades_desarrollo_texto, dientes_texto, flecha_texto,
      forma, esquinas, sep_eje_texto, sep_desarrollo_texto, cliente, vendedor, tipo_cilindro, observaciones,
      es_nota, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'numero_produccion', m.eje, m.des, m.nota,
      d->>'cavidades_eje_texto', d->>'cavidades_desarrollo_texto', d->>'dientes_texto', d->>'flecha_texto',
      d->>'forma', d->>'esquinas', d->>'sep_eje_texto', d->>'sep_desarrollo_texto', d->>'cliente', d->>'vendedor',
      d->>'tipo_cilindro', d->>'observaciones', false, p_status, p_eliminado, p_version, p_usuario);
  else
    insert into public.et_placas(id, lista_id, planta, posicion, numero, cliente, producto, hot_stamping, emboss, deboss,
      hibrida, marca, observaciones, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'cliente', d->>'producto', d->>'hot_stamping', d->>'emboss',
      d->>'deboss', d->>'hibrida', d->>'marca', d->>'observaciones', p_status, p_eliminado, p_version, p_usuario);
  end if;
  return v_id;
end $$;

-- ---------- Lectura para la página ----------
create or replace function public.et_cargar_listas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return (
    with cols as (select c.lista_id, array_agg(c.campo order by c.posicion) campos, jsonb_agg(c.nombre order by c.posicion) nombres
                    from public.et_lista_columnas c group by c.lista_id),
    filas as (select h.lista_id, jsonb_agg(jsonb_build_array(h.id, h.version,
        (select jsonb_agg(coalesce(h.datos->>u.c, '') order by u.o) from unnest(k.campos) with ordinality u(c, o))) order by h.posicion) r
      from public.et_herramental() h join cols k on k.lista_id = h.lista_id where not h.eliminado group by h.lista_id)
    select jsonb_build_object(
      'listas', coalesce((select jsonb_agg(to_jsonb(l) || jsonb_build_object('encabezados', k.nombres, 'renglones',
          coalesce(f.r, '[]')) order by l.orden, l.id)
        from public.et_listas l join cols k on k.lista_id = l.id left join filas f on f.lista_id = l.id), '[]'),
      'cilindros', coalesce((select jsonb_agg(to_jsonb(c) order by c.grupo, c.dientes) from public.et_cilindros c), '[]')));
end $$;

create or replace function public.et_listar_listas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(l) || jsonb_build_object('encabezados',
      (select jsonb_agg(c.nombre order by c.posicion) from public.et_lista_columnas c where c.lista_id = l.id))
    order by l.orden, l.id) from public.et_listas l), '[]');
end $$;

create or replace function public.et_listar_renglones(p_token uuid, p_lista text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', h.id, 'numero', h.numero,
      'valores', public.et_valores(h.lista_id, h.datos), 'status', h.status, 'version', h.version) order by h.posicion)
    from public.et_herramental() h where h.lista_id = p_lista and not h.eliminado), '[]');
end $$;

create or replace function public.et_listar_cambios(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'renglones', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'lista', r.lista_id, 'numero', r.numero,
        'valores', public.et_valores(r.lista_id, r.datos), 'status', r.status, 'version', r.version,
        'eliminado', r.eliminado, 'historial', h.lista))
      from (select coalesce(suaje_id, placa_id) herramental_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion,
              'nota', nota, 'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where coalesce(suaje_id, placa_id) is not null group by 1) h
      join public.et_herramental() r on r.id = h.herramental_id), '[]'),
    'cilindros', coalesce((select jsonb_agg(to_jsonb(c) || jsonb_build_object('historial', h.lista))
      from public.et_cilindros c
      join (select cilindro_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion, 'nota', nota,
              'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where cilindro_id is not null group by cilindro_id) h on h.cilindro_id = c.id), '[]'));
end $$;

create or replace function public.et_listar_catalogos(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'vendedores', coalesce((select jsonb_agg(to_jsonb(t) || jsonb_build_object('correos', coalesce((select jsonb_agg(c.correo order by c.orden)
        from public.et_vendedor_correos c where c.vendedor_id = t.id), '[]')) order by t.nombre) from public.et_vendedores t), '[]'),
    'proveedores', coalesce((select jsonb_agg(to_jsonb(t) || jsonb_build_object(
        'correos', coalesce((select jsonb_agg(c.correo order by c.orden) from public.et_proveedor_correos c where c.proveedor_id = t.id), '[]'),
        'surte', coalesce((select jsonb_agg(s.categoria order by s.orden) from public.et_proveedor_surte s where s.proveedor_id = t.id), '[]'))
      order by t.nombre) from public.et_proveedores t), '[]'),
    'materiales', coalesce((select jsonb_agg(to_jsonb(t) || jsonb_build_object('archivos', coalesce((select
        jsonb_agg(jsonb_build_object('nombre', a.nombre, 'ruta', a.ruta) order by a.orden)
        from public.et_material_archivos a where a.material_id = t.id), '[]')) order by t.nombre) from public.et_materiales t), '[]'),
    'destinatarios', coalesce((select jsonb_agg(to_jsonb(t) || jsonb_build_object('correos', coalesce((select jsonb_agg(c.correo order by c.orden)
        from public.et_destinatario_correos c where c.destinatario_id = t.id), '[]')) order by t.nombre) from public.et_destinatarios t), '[]'));
end $$;

create or replace function public.et_listar_solicitudes(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(s) || jsonb_build_object(
    'correo_a', (select jsonb_agg(c.correo order by c.orden) from public.et_solicitud_correos c where c.solicitud_id = s.id),
    'proveedores', coalesce((select jsonb_agg(p.proveedor order by p.proveedor) from public.et_solicitud_proveedores p where p.solicitud_id = s.id), '[]'),
    'cotizaciones', coalesce((select jsonb_agg(to_jsonb(c) order by c.id) from public.et_cotizaciones c where c.solicitud_id = s.id), '[]'),
    'guias', coalesce((select jsonb_agg(to_jsonb(g) order by g.id) from public.et_guias g where g.solicitud_id = s.id), '[]'),
    'archivos', coalesce((select jsonb_agg(to_jsonb(a) order by a.id) from public.et_archivos a where a.solicitud_id = s.id), '[]'),
    'movimientos', coalesce((select jsonb_agg(to_jsonb(m) order by m.creado_en, m.id) from public.et_movimientos m where m.solicitud_id = s.id), '[]')
  ) order by s.id) from public.et_solicitudes s), '[]');
end $$;

-- ---------- Escritura ----------
create or replace function public.et_avanzar(p_id bigint, p_version integer, p_usuario public.et_usuarios,
  p_status text, p_accion text, p_nota text) returns integer
language plpgsql security definer set search_path = '' as $$
declare v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where id = p_id for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.version is distinct from p_version then
    raise exception 'Otra persona modificó esta solicitud. Vuelve a abrirla e intenta de nuevo.';
  end if;
  if v.status in ('Disponible','Cancelada') then raise exception 'La solicitud ya está cerrada.'; end if;
  update public.et_solicitudes set status = coalesce(p_status, status), version = version + 1, actualizado_en = now()
   where id = p_id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (p_id, p_usuario.id, p_usuario.nombre, p_accion, nullif(btrim(p_nota), ''), v.status, coalesce(p_status, v.status));
  return v.version + 1;
end $$;

create or replace function public.et_alta_renglon(p_token uuid, p_lista text, p_valores jsonb, p_status text default 'Disponible') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
  l public.et_listas; n integer; v_numero text; v_valores jsonb; v_id bigint; i integer; v_prod text; v_pos integer;
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje' for update;
  if not found then raise exception 'La lista no existe.'; end if;
  if jsonb_typeof(p_valores) is distinct from 'array'
     or jsonb_array_length(p_valores) <> (select count(*) from public.et_lista_columnas where lista_id = p_lista) then
    raise exception 'Los datos no corresponden a las columnas de la lista.';
  end if;
  select coalesce(max(substring(h.numero from '^\d+')::integer), 0) + 1, coalesce(max(h.posicion), 0) + 1 into n, v_pos
    from public.et_herramental() h where h.lista_id = p_lista;
  v_numero := case when p_lista = 'hs-mo' then lpad(n::text, greatest(2, length(n::text)), '0') || '-MO' else n::text end;
  v_valores := jsonb_set(p_valores, '{0}', to_jsonb(v_numero));
  select posicion - 1 into i from public.et_lista_columnas where lista_id = p_lista and campo = 'numero_produccion';
  v_prod := upper(btrim(v_valores->>i));
  if v_prod <> '' and v_prod <> 'N/A' and exists (select 1 from public.et_suajes
      where lista_id = p_lista and not eliminado and upper(btrim(numero_produccion)) = v_prod) then
    raise exception 'El número % ya existe en esta lista. Usa otro.', v_prod;
  end if;
  v_id := public.et_insertar_herramental(p_lista, v_valores, p_status, v_pos, v_yo.id);
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion, status_nuevo)
  values (case when l.seccion = 'suajes' then v_id end, case when l.seccion <> 'suajes' then v_id end,
          v_yo.id, v_yo.nombre, 'Alta de herramienta · ' || p_status, p_status);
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
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (case when v_es_suaje then p_id end, case when not v_es_suaje then p_id end, v_yo.id, v_yo.nombre,
    case when p_eliminar then 'Eliminado de la lista' when p_status is null or p_status = r.status then 'Comentario'
      else r.status || ' → ' || p_status end, nullif(btrim(p_nota), ''), r.status, coalesce(p_status, r.status));
  return r.version + 1;
end $$;

create or replace function public.et_guardar_vendedor(p_token uuid, p_id bigint, p_nombre text, p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']); v_id bigint;
  v_correos text[] := public.et_limpiar_correos(p_correos);
begin
  if p_id is null then
    insert into public.et_vendedores(nombre, activo) values (btrim(p_nombre), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_vendedores set nombre = btrim(p_nombre), activo = coalesce(p_activo, true), actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El vendedor no existe.'; end if;
  end if;
  delete from public.et_vendedor_correos where vendedor_id = v_id;
  insert into public.et_vendedor_correos select v_id, o, c from unnest(v_correos) with ordinality x(c, o);
  perform public.et_auditar(v_yo.id, 'guardar_vendedor', jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre),
    'activo', coalesce(p_activo, true), 'correos', to_jsonb(v_correos)));
  return v_id;
exception when unique_violation then raise exception 'Ese vendedor ya está en el catálogo.';
end $$;

create or replace function public.et_guardar_proveedor(p_token uuid, p_id bigint, p_nombre text, p_surte text[], p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
  v_correos text[] := public.et_limpiar_correos(p_correos);
begin
  if p_id is null then
    insert into public.et_proveedores(nombre, activo) values (btrim(p_nombre), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_proveedores set nombre = btrim(p_nombre), activo = coalesce(p_activo, true), actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El proveedor no existe.'; end if;
  end if;
  delete from public.et_proveedor_correos where proveedor_id = v_id;
  insert into public.et_proveedor_correos select v_id, o, c from unnest(v_correos) with ordinality x(c, o);
  delete from public.et_proveedor_surte where proveedor_id = v_id;
  insert into public.et_proveedor_surte select v_id, min(o), c from unnest(coalesce(p_surte, '{}')) with ordinality x(c, o) group by c;
  perform public.et_auditar(v_yo.id, 'guardar_proveedor', jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre),
    'activo', coalesce(p_activo, true), 'correos', to_jsonb(v_correos), 'surte', to_jsonb(coalesce(p_surte, '{}'))));
  return v_id;
exception when unique_violation then raise exception 'Ese proveedor ya está en el catálogo.';
end $$;

create or replace function public.et_guardar_material(p_token uuid, p_id bigint, p_nombre text, p_activo boolean default true, p_archivos jsonb default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_materiales(nombre, activo) values (btrim(p_nombre), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_materiales set nombre = btrim(p_nombre), activo = coalesce(p_activo, true), actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El material no existe.'; end if;
  end if;
  if p_archivos is not null then
    delete from public.et_material_archivos where material_id = v_id;
    insert into public.et_material_archivos select v_id, o, a->>'nombre', a->>'ruta'
      from jsonb_array_elements(p_archivos) with ordinality x(a, o);
  end if;
  perform public.et_auditar(v_yo.id, 'guardar_material', jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre),
    'activo', coalesce(p_activo, true)));
  return v_id;
exception when unique_violation then raise exception 'Ese material ya está en el catálogo.';
end $$;

create or replace function public.et_guardar_destinatario(p_token uuid, p_id bigint, p_nombre text, p_correos text[], p_activo boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']); v_id bigint;
  v_correos text[] := public.et_limpiar_correos(p_correos);
begin
  if p_id is null then
    insert into public.et_destinatarios(nombre, activo) values (btrim(p_nombre), coalesce(p_activo, true)) returning id into v_id;
  else
    update public.et_destinatarios set nombre = btrim(p_nombre), activo = coalesce(p_activo, true), actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El destinatario no existe.'; end if;
  end if;
  delete from public.et_destinatario_correos where destinatario_id = v_id;
  insert into public.et_destinatario_correos select v_id, o, c from unnest(v_correos) with ordinality x(c, o);
  perform public.et_auditar(v_yo.id, 'guardar_destinatario', jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre),
    'activo', coalesce(p_activo, true), 'correos', to_jsonb(v_correos)));
  return v_id;
exception when unique_violation then raise exception 'Ese destinatario ya está en el catálogo.';
end $$;

create or replace function public.et_guardar_usuario(p_token uuid, p_id bigint, p_usuario text, p_nombre text,
  p_perfil text, p_activo boolean default true, p_clave text default null) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']);
  v_usuario text := public.et_normalizar_usuario(p_usuario); v_id bigint;
begin
  perform pg_advisory_xact_lock(hashtext('et_usuarios'));
  perform public.et_sesion(p_token, array['administrador']);
  if p_clave is not null then perform public.et_validar_clave(p_clave); end if;
  if p_id is null then
    if p_clave is null then raise exception 'Escribe una contraseña para el usuario nuevo.'; end if;
    insert into public.et_usuarios(usuario, nombre, perfil, activo, clave_hash)
    values (v_usuario, btrim(p_nombre), p_perfil, coalesce(p_activo, true),
            extensions.crypt(p_clave, extensions.gen_salt('bf', 10)))
    returning id into v_id;
  else
    update public.et_usuarios set usuario = v_usuario, nombre = btrim(p_nombre), perfil = p_perfil,
      activo = coalesce(p_activo, true),
      clave_hash = case when p_clave is null then clave_hash else extensions.crypt(p_clave, extensions.gen_salt('bf', 10)) end,
      intentos_fallidos = 0, bloqueado_hasta = null, actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El usuario no existe.'; end if;
    if not exists (select 1 from public.et_usuarios where perfil = 'administrador' and activo) then
      raise exception 'Debe quedar al menos un administrador activo.';
    end if;
    if p_clave is not null or not coalesce(p_activo, true) then
      delete from public.et_sesiones where usuario_id = v_id;
    end if;
  end if;
  perform public.et_auditar(v_yo.id, case when p_id is null then 'crear_usuario' else 'modificar_usuario' end,
    jsonb_build_object('id', v_id, 'usuario', v_usuario, 'perfil', p_perfil, 'activo', coalesce(p_activo, true),
      'cambio_clave', p_clave is not null));
  return v_id;
exception when unique_violation then raise exception 'Ya existe ese nombre de usuario.';
end $$;

revoke execute on function public.et_auditar(bigint, text, jsonb), public.et_partir_medida(text),
  public.et_medida(text, text, text), public.et_herramental(), public.et_valores(text, jsonb)
from public, anon, authenticated;
