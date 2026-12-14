-- Entrada de un suaje en tránsito: la pantalla solo pide el número de producción (consecutivo de almacén).
-- En una sola operación se da de alta en la lista de suajes y la solicitud queda Disponible;
-- si cualquiera de los dos pasos falla, no se guarda nada.
create or replace function public.et_entrada_suaje(p_token uuid, p_id bigint, p_version integer, p_lista text, p_valores jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_status text; i integer; r jsonb;
begin
  select status into v_status from public.et_solicitudes where id = p_id for update;
  if v_status is distinct from 'En tránsito' then raise exception 'La solicitud no está en tránsito.'; end if;
  select posicion - 1 into i from public.et_lista_columnas where lista_id = p_lista and campo = 'numero_produccion';
  if i is null or coalesce(btrim(p_valores->>i), '') = '' then raise exception 'Falta el número de producción.'; end if;
  r := public.et_alta_renglon(p_token, p_lista, p_valores, 'Disponible');
  perform public.et_registrar_entrada(p_token, p_id, p_version, p_lista, r->>'numero');
  return r;
end $$;

revoke execute on function public.et_entrada_suaje(uuid, bigint, integer, text, jsonb) from public, anon, authenticated;
grant execute on function public.et_entrada_suaje(uuid, bigint, integer, text, jsonb) to anon, authenticated;
