-- 34: Solicitud de placas de hot stamping, emboss y deboss (proveedor: Casa Engraving).
-- Mismo flujo que suajes (cotización → pedido → confirmación → guía → entrada), con estas diferencias:
--  * una solicitud puede traer uno o varios modelos de etiqueta, cada uno con su plano en PDF y uno o varios tipos de placa;
--  * el número de placa lo asigna la base al confirmar el pedido (el siguiente de la lista);
--  * la fecha del proveedor es la promesa de ENVÍO y la captura quien confirma el pedido;
--  * al llegar, producción solo da entrada (cambia el estatus): la placa se agrega sola a su lista.

alter table public.et_solicitudes add column if not exists herramental text not null default 'suajes';
alter table public.et_solicitudes drop constraint if exists et_solicitudes_herramental_check;
alter table public.et_solicitudes add constraint et_solicitudes_herramental_check check (herramental in ('suajes', 'placas'));

create table if not exists public.et_modelos_placa (
  id bigint generated always as identity primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  orden integer not null check (orden >= 1),
  producto text not null check (btrim(producto) <> ''),
  consecutivo text,
  numero_placa text,
  unique (solicitud_id, orden)
);

create table if not exists public.et_modelo_placa_tipos (
  modelo_id bigint not null references public.et_modelos_placa(id) on delete cascade,
  tipo text not null check (tipo in ('hot-stamping', 'emboss', 'deboss', 'hibrida')),
  primary key (modelo_id, tipo)
);

-- El plano que sube el usuario se guarda tal cual (mismo archivo y mismo nombre).
create table if not exists public.et_planos_placa (
  modelo_id bigint primary key references public.et_modelos_placa(id) on delete cascade,
  nombre_archivo text not null,
  contenido bytea not null,
  usuario_id bigint references public.et_usuarios(id),
  subido_en timestamptz not null default now()
);

alter table public.et_modelos_placa enable row level security;
alter table public.et_modelo_placa_tipos enable row level security;
alter table public.et_planos_placa enable row level security;
revoke all on public.et_modelos_placa, public.et_modelo_placa_tipos, public.et_planos_placa from anon, authenticated;

-- Siguiente número de placa de una lista (la base lo asigna; nadie lo escribe).
create or replace function public.et_siguiente_numero_placa(p_lista text)
 returns text
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_n integer;
begin
  perform pg_advisory_xact_lock(hashtext('numero_placa:' || p_lista));
  if p_lista = 'hs-mo' then
    select coalesce(max(n), 0) + 1 into v_n from (
      select substring(numero from '^(\d+)-MO$')::integer n from public.et_placas where lista_id = p_lista and numero ~ '^\d+-MO$'
      union all
      select substring(m.numero_placa from '^(\d+)-MO$')::integer from public.et_modelos_placa m join public.et_solicitudes s on s.id = m.solicitud_id
       where s.lista = p_lista and m.numero_placa ~ '^\d+-MO$') x;
    return lpad(v_n::text, 2, '0') || '-MO';
  end if;
  select coalesce(max(n), 0) + 1 into v_n from (
    select numero::integer n from public.et_placas where lista_id = p_lista and numero ~ '^\d+$'
    union all
    select m.numero_placa::integer from public.et_modelos_placa m join public.et_solicitudes s on s.id = m.solicitud_id
     where s.lista = p_lista and m.numero_placa ~ '^\d+$') x;
  return v_n::text;
end $function$;
revoke all on function public.et_siguiente_numero_placa(text) from public, anon, authenticated;

create or replace function public.et_crear_solicitud_placa(p_token uuid, p_datos jsonb)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
  d jsonb := p_datos; v_id bigint; v_folio text; m jsonb; v_mid bigint; v_orden integer := 0; t text;
begin
  if coalesce(d->>'lista', '') not in ('emboss-hs-dig', 'hs-mo') then raise exception 'Elige la lista donde se registrarán las placas.'; end if;
  if coalesce(btrim(d->>'cliente'), '') = '' then raise exception 'Falta capturar: cliente'; end if;
  if coalesce(btrim(d->>'vendedor'), '') = '' then raise exception 'Falta capturar: vendedor'; end if;
  if jsonb_typeof(d->'proveedores') is distinct from 'array' or jsonb_array_length(d->'proveedores') = 0 then
    raise exception 'Elige al menos un proveedor.';
  end if;
  if jsonb_typeof(d->'modelos') is distinct from 'array' or jsonb_array_length(d->'modelos') = 0 then
    raise exception 'Agrega al menos un modelo de etiqueta.';
  end if;
  for m in select * from jsonb_array_elements(d->'modelos') loop
    if coalesce(btrim(m->>'producto'), '') = '' then raise exception 'Falta el producto de un modelo.'; end if;
    if jsonb_typeof(m->'tipos') is distinct from 'array' or jsonb_array_length(m->'tipos') = 0 then
      raise exception 'Elige el tipo de placa de cada modelo.';
    end if;
    for t in select jsonb_array_elements_text(m->'tipos') loop
      if t not in ('hot-stamping', 'emboss', 'deboss', 'hibrida') then raise exception 'Tipo de placa no válido.'; end if;
      if t = 'hibrida' and d->>'lista' <> 'hs-mo' then raise exception 'La placa híbrida solo se registra en Hot Stamping MO.'; end if;
    end loop;
  end loop;
  insert into public.et_solicitudes(herramental, motivo, lista, cliente, vendedor_id, vendedor, notas, creado_por)
  values ('placas', 'Nuevo', d->>'lista', btrim(d->>'cliente'),
    (select id from public.et_vendedores where lower(nombre) = lower(btrim(d->>'vendedor'))), btrim(d->>'vendedor'),
    nullif(btrim(d->>'notas'), ''), v_yo.id)
  returning id, folio into v_id, v_folio;
  insert into public.et_solicitud_proveedores(solicitud_id, proveedor, proveedor_id)
  select v_id, n, (select id from public.et_proveedores where lower(nombre) = lower(n))
    from (select distinct jsonb_array_elements_text(d->'proveedores') n) x;
  for m in select * from jsonb_array_elements(d->'modelos') loop
    v_orden := v_orden + 1;
    insert into public.et_modelos_placa(solicitud_id, orden, producto, consecutivo)
    values (v_id, v_orden, btrim(m->>'producto'), nullif(btrim(m->>'consecutivo'), '')) returning id into v_mid;
    insert into public.et_modelo_placa_tipos(modelo_id, tipo)
    select v_mid, x from (select distinct jsonb_array_elements_text(m->'tipos') x) y;
  end loop;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion)
  values (v_id, v_yo.id, v_yo.nombre, 'Solicitud de cotización de placas creada');
  return jsonb_build_object('id', v_id, 'folio', v_folio, 'version', 1);
end $function$;
revoke all on function public.et_crear_solicitud_placa(uuid, jsonb) from public;
grant execute on function public.et_crear_solicitud_placa(uuid, jsonb) to anon, authenticated, service_role;

create or replace function public.et_guardar_plano(p_token uuid, p_folio text, p_orden integer, p_nombre text, p_contenido text)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']); v_mid bigint; v_pdf bytea := decode(p_contenido, 'base64');
begin
  select m.id into v_mid from public.et_modelos_placa m join public.et_solicitudes s on s.id = m.solicitud_id
   where s.folio = p_folio and s.herramental = 'placas' and m.orden = p_orden;
  if v_mid is null then raise exception 'El modelo no existe.'; end if;
  if substring(v_pdf from 1 for 4) <> convert_to('%PDF', 'UTF8') then raise exception 'El plano debe ser un PDF.'; end if;
  if octet_length(v_pdf) > 5242880 then raise exception 'El plano no puede pesar más de 5 MB.'; end if;
  insert into public.et_planos_placa(modelo_id, nombre_archivo, contenido, usuario_id) values (v_mid, p_nombre, v_pdf, v_yo.id)
  on conflict (modelo_id) do update set nombre_archivo = excluded.nombre_archivo, contenido = excluded.contenido, usuario_id = excluded.usuario_id, subido_en = now();
end $function$;
revoke all on function public.et_guardar_plano(uuid, text, integer, text, text) from public;
grant execute on function public.et_guardar_plano(uuid, text, integer, text, text) to anon, authenticated, service_role;

create or replace function public.et_leer_plano(p_token uuid, p_folio text, p_orden integer)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  perform public.et_sesion(p_token, array['administrador','ingenieria']);
  return (select jsonb_build_object('nombre', p.nombre_archivo, 'contenido', translate(encode(p.contenido, 'base64'), E'\n', ''))
          from public.et_planos_placa p join public.et_modelos_placa m on m.id = p.modelo_id join public.et_solicitudes s on s.id = m.solicitud_id
          where s.folio = p_folio and m.orden = p_orden);
end $function$;
revoke all on function public.et_leer_plano(uuid, text, integer) from public;
grant execute on function public.et_leer_plano(uuid, text, integer) to anon, authenticated, service_role;

-- Confirmar pedido: en placas se captura la promesa de envío y se asignan los números de placa.
drop function if exists public.et_confirmar_pedido(uuid, bigint, integer, bigint, text, numeric, text, text);
create or replace function public.et_confirmar_pedido(p_token uuid, p_id bigint, p_version integer, p_cotizacion bigint, p_proveedor text, p_precio numeric, p_moneda text, p_numero text default null::text, p_promesa date default null::date)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_fecha date; v integer; v_herr text; v_lista text; v_yo public.et_usuarios; m record; v_n text; v_todos text;
begin
  select herramental, lista into v_herr, v_lista from public.et_solicitudes where id = p_id;
  if v_herr = 'placas' then
    if p_promesa is null then raise exception 'Captura la promesa de envío del proveedor.'; end if;
    v_fecha := p_promesa;
  else
    v_fecha := (now() at time zone 'America/Mexico_City')::date + 8;
  end if;
  v := public.et_guardar_cotizacion(p_token, p_id, p_version, p_cotizacion, p_proveedor, p_precio, p_moneda, v_fecha, null, true, p_numero);
  v := public.et_registrar_pedido(p_token, p_id, v, null);
  update public.et_solicitudes set promesa = v_fecha where id = p_id;
  if v_herr = 'placas' then
    for m in select id from public.et_modelos_placa where solicitud_id = p_id and numero_placa is null order by orden loop
      v_n := public.et_siguiente_numero_placa(v_lista);
      update public.et_modelos_placa set numero_placa = v_n where id = m.id;
    end loop;
    select string_agg(numero_placa, ', ' order by orden) into v_todos from public.et_modelos_placa where solicitud_id = p_id;
    v_yo := public.et_sesion(p_token, array['administrador','ingenieria']);
    insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_anterior, status_nuevo)
    values (p_id, v_yo.id, v_yo.nombre, 'Número de placa asignado: ' || v_todos, 'Pedido enviado', 'Pedido enviado');
  end if;
  return v;
end $function$;
revoke all on function public.et_confirmar_pedido(uuid, bigint, integer, bigint, text, numeric, text, text, date) from public;
grant execute on function public.et_confirmar_pedido(uuid, bigint, integer, bigint, text, numeric, text, text, date) to anon, authenticated, service_role;

-- Entrada de placas: producción solo da entrada; las placas se agregan solas a su lista como Disponibles.
create or replace function public.et_entrada_placas(p_token uuid, p_id bigint, p_version integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria','produccion']);
  s public.et_solicitudes; m record; v_nueva integer; v_pid bigint; v_planta text; v_pos integer; v_todos text;
begin
  select * into s from public.et_solicitudes where id = p_id for update;
  if not found or s.herramental <> 'placas' then raise exception 'La solicitud no es de placas.'; end if;
  if s.status <> 'En tránsito' then raise exception 'La solicitud no está En tránsito.'; end if;
  if exists (select 1 from public.et_modelos_placa where solicitud_id = p_id and numero_placa is null) then
    raise exception 'Faltan números de placa: confirma primero el pedido.';
  end if;
  select planta into v_planta from public.et_listas where id = s.lista;
  select coalesce(max(posicion), 0) into v_pos from public.et_placas where lista_id = s.lista;
  for m in select * from public.et_modelos_placa where solicitud_id = p_id order by orden loop
    v_pos := v_pos + 1; v_pid := nextval('public.et_herramental_id');
    insert into public.et_placas(id, lista_id, planta, posicion, numero, cliente, producto, consecutivo, hot_stamping, emboss, deboss, hibrida, status, eliminado, version, actualizado_por)
    values (v_pid, s.lista, v_planta, v_pos, m.numero_placa, s.cliente, m.producto, m.consecutivo,
      case when exists (select 1 from public.et_modelo_placa_tipos t where t.modelo_id = m.id and t.tipo = 'hot-stamping') then 'x' else '' end,
      case when exists (select 1 from public.et_modelo_placa_tipos t where t.modelo_id = m.id and t.tipo = 'emboss') then 'x' else '' end,
      case when exists (select 1 from public.et_modelo_placa_tipos t where t.modelo_id = m.id and t.tipo = 'deboss') then 'x' else '' end,
      case when s.lista = 'hs-mo' and exists (select 1 from public.et_modelo_placa_tipos t where t.modelo_id = m.id and t.tipo = 'hibrida') then 'x' else null end,
      'Disponible', false, 1, v_yo.id);
    insert into public.et_historial(placa_id, usuario_id, firma, accion, nota, status_nuevo)
    values (v_pid, v_yo.id, v_yo.nombre, 'Alta por la solicitud ' || s.folio, null, 'Disponible');
  end loop;
  select string_agg(numero_placa, ',' order by orden) into v_todos from public.et_modelos_placa where solicitud_id = p_id;
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'Disponible', format('Entrada a Eticom: %s No. %s', s.lista, v_todos), null);
  update public.et_solicitudes set lista_registro = s.lista, numero_registro = (select numero_placa from public.et_modelos_placa where solicitud_id = p_id order by orden limit 1), recibido_en = now() where id = p_id;
  return v_nueva;
end $function$;
revoke all on function public.et_entrada_placas(uuid, bigint, integer) from public;
grant execute on function public.et_entrada_placas(uuid, bigint, integer) to anon, authenticated, service_role;

-- La lista de solicitudes trae también los modelos de las placas.
create or replace function public.et_listar_solicitudes(p_token uuid)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(s) || jsonb_build_object(
    'aplicacion', (select nombre from public.et_aplicaciones where id = s.aplicacion_id),
    'acabado', (select nombre from public.et_acabados where id = s.acabado_id),
    'tipo_suaje', (select nombre from public.et_tipos_suaje where id = s.tipo_suaje_id),
    'correo_a', (select jsonb_agg(c.correo order by c.orden) from public.et_solicitud_correos c where c.solicitud_id = s.id),
    'proveedores', coalesce((select jsonb_agg(p.proveedor order by p.proveedor) from public.et_solicitud_proveedores p where p.solicitud_id = s.id), '[]'),
    'cotizaciones', coalesce((select jsonb_agg(to_jsonb(c) order by c.id) from public.et_cotizaciones c where c.solicitud_id = s.id), '[]'),
    'guias', coalesce((select jsonb_agg(to_jsonb(g) order by g.id) from public.et_guias g where g.solicitud_id = s.id), '[]'),
    'archivos', coalesce((select jsonb_agg(to_jsonb(a) order by a.id) from public.et_archivos a where a.solicitud_id = s.id), '[]'),
    'modelos', coalesce((select jsonb_agg(jsonb_build_object('orden', mp.orden, 'producto', mp.producto, 'consecutivo', mp.consecutivo, 'numero_placa', mp.numero_placa,
        'plano', (select pl.nombre_archivo from public.et_planos_placa pl where pl.modelo_id = mp.id),
        'tipos', coalesce((select jsonb_agg(t.tipo order by t.tipo) from public.et_modelo_placa_tipos t where t.modelo_id = mp.id), '[]')) order by mp.orden)
      from public.et_modelos_placa mp where mp.solicitud_id = s.id), '[]'),
    'reposicion', (select to_jsonb(r) || jsonb_build_object('causa', coalesce(
        (select nombre from public.et_causas_reposicion where id = r.causa_id),
        (select nombre from public.et_causas_rechazo where id = r.causa_rechazo_id)))
      from public.et_reposiciones r where r.solicitud_id = s.id),
    'movimientos', coalesce((select jsonb_agg(to_jsonb(m) order by m.creado_en, m.id) from public.et_movimientos m where m.solicitud_id = s.id), '[]')
  ) order by s.id) from public.et_solicitudes s), '[]');
end $function$;
