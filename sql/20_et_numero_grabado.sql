-- Número grabado en la herramienta, verificado al recibirla. Es un dato distinto del número de serie que
-- informa el proveedor (numero_serie_herramienta): si no coinciden, se conservan los dos y queda en el historial.
alter table public.et_solicitudes add column numero_grabado_herramienta text;

create function public.et_guardar_numero_grabado(p_token uuid, p_id bigint, p_numero text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes;
  v_num text := nullif(btrim(p_numero), ''); v_distinto boolean;
begin
  if v_num is null then raise exception 'Escribe el número grabado en la herramienta.'; end if;
  select * into v from public.et_solicitudes where id = p_id for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.status <> 'En tránsito' then raise exception 'El número grabado se registra al recibir la herramienta.'; end if;
  v_distinto := v.numero_serie_herramienta is not null and upper(v_num) <> upper(btrim(v.numero_serie_herramienta));
  update public.et_solicitudes set numero_grabado_herramienta = v_num, actualizado_en = now() where id = v.id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre,
    case when v_distinto then 'El número grabado NO coincide con el del proveedor' else 'Número grabado verificado' end,
    case when v_distinto then format('El proveedor informó %s y la herramienta trae %s', v.numero_serie_herramienta, v_num) else v_num end,
    v.status, v.status);
end $$;

revoke execute on function public.et_guardar_numero_grabado(uuid, bigint, text) from public, anon, authenticated;
grant execute on function public.et_guardar_numero_grabado(uuid, bigint, text) to anon, authenticated;
