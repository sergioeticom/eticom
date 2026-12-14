-- Etapa 15: fecha en que el proveedor dice que el suaje sale de su fábrica (distinta de la entrega esperada).
alter table public.et_solicitudes add column fecha_salida_proveedor date;

create function public.et_guardar_salida_proveedor(p_token uuid, p_folio text, p_fecha date)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where folio = p_folio for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.status not in ('Pedido enviado','Trabajando herramental','En tránsito') then raise exception 'La fecha de salida se registra después de confirmar el pedido.'; end if;
  if v.fecha_salida_proveedor is not distinct from p_fecha then return; end if;
  update public.et_solicitudes set fecha_salida_proveedor = p_fecha, actualizado_en = now() where id = v.id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre, coalesce('Salida de fábrica según el proveedor: ' || to_char(p_fecha, 'DD/MM/YYYY'), 'Se borró la fecha de salida de fábrica'), v.status, v.status);
end $$;
revoke execute on function public.et_guardar_salida_proveedor(uuid,text,date) from public;
grant execute on function public.et_guardar_salida_proveedor(uuid,text,date) to anon, authenticated;
