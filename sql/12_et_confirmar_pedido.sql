-- Etapa 12: confirmar pedido en un solo paso, número de cotización del proveedor y entrega esperada a 8 días.
alter table public.et_cotizaciones add column numero_proveedor text;

-- Se vuelve a crear para recibir el número de cotización del proveedor.
do $$
declare d text; n text;
begin
  d := pg_get_functiondef('public.et_guardar_cotizacion(uuid,bigint,integer,bigint,text,numeric,text,date,text,boolean)'::regprocedure);
  n := replace(d, 'p_elegir boolean DEFAULT false)', 'p_elegir boolean DEFAULT false, p_numero text DEFAULT NULL::text)');
  n := replace(n, 'moneda, entrega, nota, elegida)', 'moneda, entrega, nota, elegida, numero_proveedor)');
  n := replace(n, 'coalesce(p_elegir, false));', 'coalesce(p_elegir, false), nullif(btrim(p_numero), ''''));');
  n := replace(n, 'elegida = coalesce(p_elegir, false)', 'elegida = coalesce(p_elegir, false), numero_proveedor = coalesce(nullif(btrim(p_numero), ''''), numero_proveedor)');
  if n = d then raise exception 'No se pudo cambiar la función'; end if;
  drop function public.et_guardar_cotizacion(uuid,bigint,integer,bigint,text,numeric,text,date,text,boolean);
  execute n;
end $$;
revoke execute on function public.et_guardar_cotizacion(uuid,bigint,integer,bigint,text,numeric,text,date,text,boolean,text) from public, anon, authenticated;
grant execute on function public.et_guardar_cotizacion(uuid,bigint,integer,bigint,text,numeric,text,date,text,boolean,text) to anon, authenticated;

create function public.et_confirmar_pedido(p_token uuid, p_id bigint, p_version integer, p_cotizacion bigint,
  p_proveedor text, p_precio numeric, p_moneda text, p_numero text default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_fecha date := (now() at time zone 'America/Mexico_City')::date + 8; v integer;
begin
  -- Las dos funciones revisan la sesión y el perfil; si una falla, no se guarda nada.
  v := public.et_guardar_cotizacion(p_token, p_id, p_version, p_cotizacion, p_proveedor, p_precio, p_moneda, v_fecha, null, true, p_numero);
  v := public.et_registrar_pedido(p_token, p_id, v, null);
  update public.et_solicitudes set promesa = v_fecha where id = p_id;
  return v;
end $$;
revoke execute on function public.et_confirmar_pedido(uuid,bigint,integer,bigint,text,numeric,text,text) from public, anon, authenticated;
grant execute on function public.et_confirmar_pedido(uuid,bigint,integer,bigint,text,numeric,text,text) to anon, authenticated;
