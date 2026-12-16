-- Etapa 16: desglose de la cotización (herramienta, flete, vigencia) y datos del pedido del proveedor.
-- La columna et_cotizaciones.precio es el TOTAL a pagar.
alter table public.et_cotizaciones add column precio_herramienta numeric, add column flete numeric, add column vigencia date;
alter table public.et_solicitudes add column numero_pedido_proveedor text, add column numero_serie_herramienta text;

create function public.et_guardar_detalle_cotizacion(p_token uuid, p_folio text, p_precio_herramienta numeric, p_flete numeric, p_vigencia date)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where folio = p_folio for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.status not in ('En cotización','Cotización recibida') then raise exception 'El pedido ya se confirmó: la cotización no se puede cambiar.'; end if;
  update public.et_cotizaciones set precio_herramienta = p_precio_herramienta, flete = p_flete, vigencia = p_vigencia where solicitud_id = v.id;
end $$;

create function public.et_guardar_datos_pedido(p_token uuid, p_folio text, p_numero_pedido text, p_numero_serie text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where folio = p_folio for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.status not in ('Pedido enviado','Trabajando herramental','En tránsito') then raise exception 'Estos datos se registran después de confirmar el pedido.'; end if;
  update public.et_solicitudes set numero_pedido_proveedor = coalesce(nullif(btrim(p_numero_pedido), ''), numero_pedido_proveedor),
    numero_serie_herramienta = coalesce(nullif(btrim(p_numero_serie), ''), numero_serie_herramienta), actualizado_en = now() where id = v.id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre, concat_ws(' · ', 'Datos del proveedor', 'pedido ' || nullif(btrim(p_numero_pedido), ''), 'serie ' || nullif(btrim(p_numero_serie), '')), v.status, v.status);
end $$;

revoke execute on function public.et_guardar_detalle_cotizacion(uuid,text,numeric,numeric,date), public.et_guardar_datos_pedido(uuid,text,text,text) from public;
grant execute on function public.et_guardar_detalle_cotizacion(uuid,text,numeric,numeric,date), public.et_guardar_datos_pedido(uuid,text,text,text) to anon, authenticated;
