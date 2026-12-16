-- 37: Reposición y rechazo de placas (hot stamping, emboss, deboss). Mismas reglas que los suajes:
--  * se pide desde la ficha de la placa en su lista, con causa, si se terminó la producción, vendedor y proveedor;
--  * la placa pasa a «En reposición / reparación» o «Rechazada» y conserva su mismo número;
--  * los correos (proveedor, ventas e ingeniería) los arma la pantalla igual que en suajes;
--  * al llegar, producción solo da entrada y la misma placa vuelve a Disponible (no se crea otra);
--  * si la solicitud se cancela, la placa regresa a Disponible.

alter table public.et_reposiciones alter column suaje_id drop not null;
alter table public.et_reposiciones add column if not exists placa_id bigint references public.et_placas(id);
alter table public.et_reposiciones drop constraint if exists et_reposiciones_una_herramienta;
alter table public.et_reposiciones add constraint et_reposiciones_una_herramienta check (num_nonnulls(suaje_id, placa_id) = 1);

alter table public.et_placas drop constraint if exists et_placas_status_check;
alter table public.et_placas add constraint et_placas_status_check
  check (status = any (array['Disponible', 'En reposición / reparación', 'Rechazada', 'En tránsito', 'Baja']));

create or replace function public.et_solicitar_reposicion_placa(p_token uuid, p_lista text, p_numero text, p_causa bigint, p_terminada boolean,
  p_pedido text, p_cliente text, p_vendedor bigint, p_proveedor bigint, p_notas text default null, p_rechazo boolean default false)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
  p public.et_placas; o public.et_solicitudes; v_id bigint; v_folio text; v_causa text; v_vendedor text; v_prov text; v_que text; v_estado text; n bigint; v_mid bigint; v_omid bigint;
begin
  select * into p from public.et_placas where lista_id = p_lista and numero = p_numero and not eliminado for update;
  if not found then raise exception 'La placa no existe.'; end if;
  if p_rechazo then select nombre into v_causa from public.et_causas_rechazo c where c.id = p_causa and c.activo and exists (select 1 from public.et_causa_rechazo_herramentales h where h.causa_id = c.id and h.herramental = 'hot-stamping');
  else select nombre into v_causa from public.et_causas_reposicion c where c.id = p_causa and c.activo and exists (select 1 from public.et_causa_reposicion_herramentales h where h.causa_id = c.id and h.herramental = 'hot-stamping'); end if;
  if v_causa is null then raise exception 'Elige la causa.'; end if;
  if p_terminada is null then raise exception 'Indica si se terminó la producción.'; end if;
  if not p_terminada and (coalesce(btrim(p_pedido), '') = '' or coalesce(btrim(p_cliente), '') = '') then
    raise exception 'Escribe el número de pedido y el cliente que se estaba corriendo.'; end if;
  select nombre into v_vendedor from public.et_vendedores where id = p_vendedor;
  if v_vendedor is null and not (p_rechazo and p_terminada) then raise exception 'Elige el vendedor.'; end if;
  select nombre into v_prov from public.et_proveedores where id = p_proveedor;
  if v_prov is null then raise exception 'Elige el proveedor.'; end if;
  if exists (select 1 from public.et_reposiciones r join public.et_solicitudes x on x.id = r.solicitud_id
              where r.placa_id = p.id and x.status not in ('Disponible', 'Cancelada')) then
    raise exception 'Esta placa ya tiene una reposición o un rechazo en curso.'; end if;

  v_que := case when p_rechazo then 'Rechazo' else 'Reposición / reafilado' end;
  v_estado := case when p_rechazo then 'Rechazada' else 'En reposición / reparación' end;
  if p_rechazo then n := nextval('public.et_folio_rechazo'); else n := nextval('public.et_folio_reposicion'); end if;
  v_folio := case when p_rechazo then 'RCH-' else 'REP-' end || lpad(n::text, greatest(4, length(n::text)), '0');

  -- La solicitud con la que nació esta placa (si existe) aporta sus planos mecánicos
  select x.* into o from public.et_solicitudes x
   where x.herramental = 'placas' and x.lista = p.lista_id
     and exists (select 1 from public.et_modelos_placa m where m.solicitud_id = x.id and m.numero_placa = p.numero)
     and not exists (select 1 from public.et_reposiciones r where r.solicitud_id = x.id)
   order by x.id desc limit 1;
  if o.id is not null then
    select m.id into v_omid from public.et_modelos_placa m where m.solicitud_id = o.id and m.numero_placa = p.numero;
  end if;

  insert into public.et_solicitudes(folio, herramental, motivo, lista, cliente, vendedor_id, vendedor, notas, creado_por)
  values (v_folio, 'placas', v_que, p.lista_id, coalesce(nullif(btrim(p.cliente), ''), o.cliente),
    case when v_vendedor is not null then p_vendedor end, v_vendedor, nullif(btrim(p_notas), ''), v_yo.id)
  returning id into v_id;
  insert into public.et_solicitud_proveedores(solicitud_id, proveedor, proveedor_id) values (v_id, v_prov, p_proveedor);
  insert into public.et_reposiciones(solicitud_id, placa_id, tipo, causa_id, causa_rechazo_id, produccion_terminada,
    numero_pedido_produccion, cliente_produccion, numero_grabado_solicitado)
  values (v_id, p.id, case when p_rechazo then 'Rechazo' else 'Reposición' end,
    case when not p_rechazo then p_causa end, case when p_rechazo then p_causa end, p_terminada,
    case when not p_terminada then btrim(p_pedido) end, case when not p_terminada then btrim(p_cliente) end, p.numero);

  insert into public.et_modelos_placa(solicitud_id, orden, producto, consecutivo, numero_placa)
  values (v_id, 1, coalesce(nullif(btrim(p.producto), ''), '(sin producto)'), nullif(btrim(p.consecutivo), ''), p.numero) returning id into v_mid;
  insert into public.et_modelo_placa_tipos(modelo_id, tipo)
  select v_mid, t from (values ('hot-stamping', p.hot_stamping), ('emboss', p.emboss), ('deboss', p.deboss),
    ('hibrida', case when p.lista_id = 'hs-mo' then p.hibrida end)) x(t, marca) where btrim(coalesce(marca, '')) <> '';
  if v_omid is not null then
    insert into public.et_planos_placa(modelo_id, orden, nombre_archivo, contenido, usuario_id)
    select v_mid, orden, nombre_archivo, contenido, v_yo.id from public.et_planos_placa where modelo_id = v_omid;
  end if;

  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_nuevo)
  values (v_id, v_yo.id, v_yo.nombre, format('Solicitud de %s creada', lower(v_que)), 'En cotización');
  update public.et_placas set status = v_estado, version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p.id;
  insert into public.et_historial(placa_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (p.id, v_yo.id, v_yo.nombre, format('Solicitud de %s %s · %s', lower(v_que), v_folio, v_causa), nullif(btrim(p_notas), ''), p.status, v_estado);
  return jsonb_build_object('id', v_id, 'folio', v_folio);
end $function$;
revoke all on function public.et_solicitar_reposicion_placa(uuid, text, text, bigint, boolean, text, text, bigint, bigint, text, boolean) from public;
grant execute on function public.et_solicitar_reposicion_placa(uuid, text, text, bigint, boolean, text, text, bigint, bigint, text, boolean) to anon, authenticated, service_role;

-- Entrada: si la solicitud es una reposición o un rechazo, la misma placa vuelve a Disponible; si no, se agregan las placas nuevas.
create or replace function public.et_entrada_placas(p_token uuid, p_id bigint, p_version integer)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria','produccion']);
  s public.et_solicitudes; m record; v_nueva integer; v_pid bigint; v_planta text; v_pos integer; v_todos text; r public.et_reposiciones; pl public.et_placas;
begin
  select * into s from public.et_solicitudes where id = p_id for update;
  if not found or s.herramental <> 'placas' then raise exception 'La solicitud no es de placas.'; end if;
  if s.status <> 'En tránsito' then raise exception 'La solicitud no está En tránsito.'; end if;

  select * into r from public.et_reposiciones where solicitud_id = p_id;
  if found then
    select * into pl from public.et_placas where id = r.placa_id for update;
    update public.et_placas set status = 'Disponible', version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = pl.id;
    insert into public.et_historial(placa_id, usuario_id, firma, accion, status_anterior, status_nuevo)
    values (pl.id, v_yo.id, v_yo.nombre, format('Recibida de %s %s', case when r.tipo = 'Rechazo' then 'rechazo' else 'reposición / reafilado' end, s.folio), pl.status, 'Disponible');
    v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'Disponible', format('Entrada a Eticom: %s No. %s', s.lista, pl.numero), null);
    update public.et_solicitudes set lista_registro = s.lista, numero_registro = pl.numero, recibido_en = now() where id = p_id;
    return v_nueva;
  end if;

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

-- Si se cancela una reposición o un rechazo, la herramienta (suaje o placa) vuelve a Disponible.
create or replace function public.et_reposicion_cancelada()
 returns trigger
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_suaje bigint; v_placa bigint; v_antes text; v_tipo text;
begin
  select s.id, s.status, r.tipo into v_suaje, v_antes, v_tipo from public.et_reposiciones r join public.et_suajes s on s.id = r.suaje_id where r.solicitud_id = new.id;
  if v_suaje is not null then
    update public.et_suajes set status = 'Disponible', version = version + 1, actualizado_en = now() where id = v_suaje;
    insert into public.et_historial(suaje_id, accion, status_anterior, status_nuevo)
    values (v_suaje, format('%s %s: solicitud cancelada', case when v_tipo = 'Rechazo' then 'Rechazo' else 'Reposición / reafilado' end, new.folio), v_antes, 'Disponible');
  end if;
  select p.id, p.status, r.tipo into v_placa, v_antes, v_tipo from public.et_reposiciones r join public.et_placas p on p.id = r.placa_id where r.solicitud_id = new.id;
  if v_placa is not null then
    update public.et_placas set status = 'Disponible', version = version + 1, actualizado_en = now() where id = v_placa;
    insert into public.et_historial(placa_id, accion, status_anterior, status_nuevo)
    values (v_placa, format('%s %s: solicitud cancelada', case when v_tipo = 'Rechazo' then 'Rechazo' else 'Reposición / reafilado' end, new.folio), v_antes, 'Disponible');
  end if;
  return new;
end $function$;

-- No se puede eliminar una placa que tiene una reposición o un rechazo en curso (igual que los suajes).
do $m$
declare v_def text := pg_get_functiondef('public.et_eliminar_herramienta(uuid,text,bigint,integer,text,text)'::regprocedure);
  v_viejo text := E'    select version, status into r from public.et_placas where id = p_id and not eliminado for update;\n    if not found then raise exception ''El registro no existe.''; end if;\n';
  v_nuevo text := v_viejo || E'    if exists (select 1 from public.et_reposiciones x join public.et_solicitudes s on s.id = x.solicitud_id\n                where x.placa_id = p_id and s.status not in (''Disponible'',''Cancelada'')) then\n      raise exception ''Tiene una reposición o un rechazo en curso: primero termínalo o cancélalo.''; end if;\n';
begin
  if position(v_viejo in v_def) = 0 then raise exception 'No se encontró el bloque de placas en et_eliminar_herramienta'; end if;
  execute replace(v_def, v_viejo, v_nuevo);
end $m$;