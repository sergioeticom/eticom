-- Cancelar solicitud:
--   En cotización / Cotización recibida        -> Cancelada de inmediato.
--   Pedido enviado / Trabajando herramental    -> Cancelación pendiente, hasta que un administrador,
--                                                 con su contraseña, anote la respuesta del proveedor.
--   En tránsito / Disponible                   -> ya no se puede cancelar.
alter table public.et_solicitudes drop constraint et_solicitudes_status_check;
alter table public.et_solicitudes add constraint et_solicitudes_status_check check (status in ('En cotización','Cotización recibida',
  'Pedido enviado','Trabajando herramental','En tránsito','Disponible','Cancelación pendiente','Cancelada'));
alter table public.et_solicitudes add column status_antes_cancelar text
  check (status_antes_cancelar in ('Pedido enviado','Trabajando herramental'));

-- Mientras la cancelación está pendiente no se puede avanzar la solicitud por ningún otro camino
create or replace function public.et_avanzar(p_id bigint, p_version integer, p_usuario public.et_usuarios, p_status text, p_accion text, p_nota text)
returns integer language plpgsql security definer set search_path = '' as $$
declare v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where id = p_id for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.version is distinct from p_version then raise exception 'Otra persona modificó esta solicitud. Vuelve a abrirla e intenta de nuevo.'; end if;
  if v.status in ('Disponible','Cancelada') then raise exception 'La solicitud ya está cerrada.'; end if;
  if v.status = 'Cancelación pendiente' then raise exception 'Esta solicitud tiene una cancelación pendiente de liberar.'; end if;
  update public.et_solicitudes set status = coalesce(p_status, status), version = version + 1, actualizado_en = now() where id = p_id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (p_id, p_usuario.id, p_usuario.nombre, p_accion, nullif(btrim(p_nota), ''), v.status, coalesce(p_status, v.status));
  return v.version + 1;
end $$;

create or replace function public.et_cambiar_estatus(p_token uuid, p_id bigint, p_version integer, p_status text, p_accion text, p_nota text default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
begin
  if p_status in ('Pedido enviado','Disponible') then raise exception 'Usa el registro de pedido o de entrada.'; end if;
  if p_status in ('Cancelada','Cancelación pendiente') then raise exception 'Usa el botón de cancelar.'; end if;
  return public.et_avanzar(p_id, p_version, v_yo, p_status, coalesce(nullif(btrim(p_accion), ''), p_status, 'Comentario'), p_nota);
end $$;

create function public.et_cancelar(p_token uuid, p_id bigint, p_version integer, p_nota text default null)
returns text language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_status text;
begin
  select status into v_status from public.et_solicitudes where id = p_id for update;
  if v_status in ('En cotización','Cotización recibida') then
    perform public.et_avanzar(p_id, p_version, v_yo, 'Cancelada', 'Cancelada', p_nota);
    return 'Cancelada';
  elsif v_status in ('Pedido enviado','Trabajando herramental') then
    perform public.et_avanzar(p_id, p_version, v_yo, 'Cancelación pendiente', 'Cancelación del pedido solicitada al proveedor', p_nota);
    update public.et_solicitudes set status_antes_cancelar = v_status where id = p_id;
    return 'Cancelación pendiente';
  end if;
  raise exception 'En este estatus ya no se puede cancelar.';
end $$;

-- p_cancelada: true = el proveedor canceló sin cargos; false = no se pudo y la solicitud regresa a como estaba.
-- Con contraseña incorrecta responde sin lanzar error, para que el intento quede contado.
create function public.et_resolver_cancelacion(p_token uuid, p_id bigint, p_version integer, p_clave text, p_nota text, p_cancelada boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']); v public.et_solicitudes; v_nuevo text;
begin
  select * into v_yo from public.et_usuarios where id = v_yo.id for update;
  if v_yo.bloqueado_hasta > now() then return jsonb_build_object('ok', false, 'error', 'Cuenta bloqueada por 15 minutos.'); end if;
  if extensions.crypt(coalesce(p_clave, ''), v_yo.clave_hash) <> v_yo.clave_hash then
    update public.et_usuarios set
      intentos_fallidos = case when intentos_fallidos >= 4 then 0 else intentos_fallidos + 1 end,
      bloqueado_hasta = case when intentos_fallidos >= 4 then now() + interval '15 minutes' end
     where id = v_yo.id;
    return jsonb_build_object('ok', false, 'error', 'Contraseña incorrecta.');
  end if;
  update public.et_usuarios set intentos_fallidos = 0, bloqueado_hasta = null where id = v_yo.id;
  if p_cancelada is null or coalesce(btrim(p_nota), '') = '' then raise exception 'Escribe lo que respondió el proveedor.'; end if;
  select * into v from public.et_solicitudes where id = p_id for update;
  if v.status is distinct from 'Cancelación pendiente' then raise exception 'La solicitud no tiene una cancelación pendiente.'; end if;
  if v.version is distinct from p_version then raise exception 'Otra persona modificó esta solicitud. Vuelve a abrirla e intenta de nuevo.'; end if;
  v_nuevo := case when p_cancelada then 'Cancelada' else v.status_antes_cancelar end;
  update public.et_solicitudes set status = v_nuevo, status_antes_cancelar = null, version = version + 1, actualizado_en = now() where id = v.id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre, case when p_cancelada then 'Cancelación liberada: sin cargos' else 'No se pudo cancelar el pedido' end,
    btrim(p_nota), v.status, v_nuevo);
  return jsonb_build_object('ok', true, 'status', v_nuevo);
end $$;

revoke execute on function public.et_cancelar(uuid, bigint, integer, text), public.et_resolver_cancelacion(uuid, bigint, integer, text, text, boolean)
  from public, anon, authenticated;
grant execute on function public.et_cancelar(uuid, bigint, integer, text), public.et_resolver_cancelacion(uuid, bigint, integer, text, text, boolean)
  to anon, authenticated;
