-- Ingeniería hace lo que iba a hacer Compras. Se quitan 'compras' y 'vendedor' de los permisos.
do $m$
declare f record; d text;
begin
  for f in select oid from pg_proc where pronamespace = 'public'::regnamespace and prokind = 'f'
      and proname <> 'et_alta_renglon' and prosrc ~ 'et_sesion\(p_token, *array\[[^\]]*''compras''' loop
    d := pg_get_functiondef(f.oid);
    d := regexp_replace(d, 'array\[''administrador'',''compras''(,''vendedor'')?(,''ingenieria'')?\]', 'array[''administrador'',''ingenieria'']', 'g');
    execute d;
  end loop;
end $m$;

-- El alta de herramientas se escribe completa, ya sin la restricción de sql/25.
create or replace function public.et_alta_renglon(p_token uuid, p_lista text, p_valores jsonb, p_status text default 'Disponible')
returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
  l public.et_listas; n integer; v_numero text; v_valores jsonb; v_id bigint; i integer; v_prod text; v_pos integer;
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje' for update;
  if not found then raise exception 'La lista no existe.'; end if;
  if jsonb_typeof(p_valores) is distinct from 'array' or jsonb_array_length(p_valores) <> (select count(*) from public.et_lista_columnas where lista_id = p_lista) then
    raise exception 'Los datos no corresponden a las columnas de la lista.';
  end if;
  select coalesce(max(substring(h.numero from '^\d+')::integer), 0) + 1, coalesce(max(h.posicion), 0) + 1 into n, v_pos from public.et_herramental() h where h.lista_id = p_lista;
  v_numero := case when p_lista = 'hs-mo' then lpad(n::text, greatest(2, length(n::text)), '0') || '-MO' else n::text end;
  v_valores := jsonb_set(p_valores, '{0}', to_jsonb(v_numero));
  select posicion - 1 into i from public.et_lista_columnas where lista_id = p_lista and campo = 'numero_produccion';
  v_prod := upper(btrim(v_valores->>i));
  if v_prod <> '' and v_prod <> 'N/A' and exists (select 1 from public.et_suajes where lista_id = p_lista and not eliminado and upper(btrim(numero_produccion)) = v_prod) then
    raise exception 'El número % ya existe en esta lista. Usa otro.', v_prod;
  end if;
  v_id := public.et_insertar_herramental(p_lista, v_valores, p_status, v_pos, v_yo.id);
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion, status_nuevo)
  values (case when l.seccion = 'suajes' then v_id end, case when l.seccion <> 'suajes' then v_id end, v_yo.id, v_yo.nombre, 'Alta de herramienta · ' || p_status, p_status);
  return jsonb_build_object('id', v_id, 'numero', v_numero);
end $function$;
