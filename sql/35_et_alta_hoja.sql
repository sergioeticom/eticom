-- 35: Alta manual de herramienta en las listas de consulta: cilindros impresores, suajes folding carton,
-- sellos sonrisa y herramental de serigrafía. Sin cotización ni flujo: solo se captura el renglón nuevo,
-- igual que en los suajes láser. Cada dato va en su propio campo con su tipo.
-- Los cilindros magnéticos ya se agregan desde su propia pantalla (et_guardar_cilindro).

create or replace function public.et_alta_hoja(p_token uuid, p_lista text, p_valores jsonb)
 returns bigint
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
  v jsonb := p_valores; v_id bigint; v_pos integer; v_num text; v_dientes integer; v_cant integer; v_off integer; v_maq text;
begin
  perform 1 from public.et_listas where id = p_lista and tipo = 'hoja' for update;
  if not found then raise exception 'La lista no existe.'; end if;
  if jsonb_typeof(v) is distinct from 'array' or jsonb_array_length(v) <> (select count(*) from public.et_lista_columnas where lista_id = p_lista) then
    raise exception 'Los datos no corresponden a las columnas de la lista.';
  end if;
  v_id := nextval('public.et_herramental_id');

  if p_lista = 'folding' then
    v_num := btrim(coalesce(v->>0, ''));
    if v_num = '' then raise exception 'Falta capturar: ID'; end if;
    select coalesce(max(posicion), 0) + 1 into v_pos from public.et_suajes_folding;
    insert into public.et_suajes_folding(id, lista_id, posicion, numero, tipo_pegado, largo, ancho, alto, nesting, calibre, status, version)
    values (v_id, p_lista, v_pos, v_num, nullif(btrim(v->>1), ''), nullif(btrim(v->>2), '')::numeric, nullif(btrim(v->>3), '')::numeric,
      nullif(btrim(v->>4), '')::numeric, nullif(btrim(v->>5), '')::integer, nullif(btrim(v->>6), '')::numeric, 'Disponible', 1);
  elsif p_lista = 'sellos' then
    v_num := btrim(coalesce(v->>0, ''));
    if v_num = '' then raise exception 'Falta capturar: No.'; end if;
    select coalesce(max(posicion), 0) + 1 into v_pos from public.et_sellos_sonrisa;
    insert into public.et_sellos_sonrisa(id, lista_id, posicion, numero, ancho, fuelle, numero_produccion, observaciones, status, version)
    values (v_id, p_lista, v_pos, v_num, nullif(btrim(v->>1), '')::numeric, nullif(btrim(v->>2), '')::numeric,
      nullif(btrim(v->>3), ''), nullif(btrim(v->>4), ''), 'Disponible', 1);
  elsif p_lista = 'serigrafia' then
    v_dientes := nullif(btrim(v->>0), '')::integer; v_cant := nullif(btrim(v->>1), '')::integer;
    if v_dientes is null or v_dientes <= 0 then raise exception 'Falta capturar: dientes'; end if;
    if v_cant is null or v_cant < 0 then raise exception 'Falta capturar: cantidad'; end if;
    select coalesce(max(posicion), 0) + 1 into v_pos from public.et_serigrafia;
    insert into public.et_serigrafia(id, lista_id, posicion, dientes, cantidad, status, version)
    values (v_id, p_lista, v_pos, v_dientes, v_cant, 'Disponible', 1);
  elsif p_lista = 'cilimp' then
    v_maq := btrim(coalesce(v->>0, ''));
    v_dientes := nullif(btrim(v->>1), '')::integer; v_cant := nullif(btrim(v->>2), '')::integer; v_off := nullif(btrim(v->>3), '')::integer;
    if v_maq not in ('Aquaflex México', 'FA10 y FA6', 'Gallus', 'Mark Andy 830', 'Monterrey (M.A 2200)', 'Nilpeter MO') then
      raise exception 'Elige la máquina.';
    end if;
    if v_dientes is null or v_dientes <= 0 then raise exception 'Falta capturar: dientes'; end if;
    if v_cant is null or v_cant < 0 then raise exception 'Falta capturar: cantidad'; end if;
    if v_off is not null and v_maq <> 'Nilpeter MO' then raise exception 'La cantidad offset solo aplica a Nilpeter MO.'; end if;
    select coalesce(max(posicion), 0) + 1 into v_pos from public.et_cilindros_impresores where lista_id = p_lista;
    insert into public.et_cilindros_impresores(id, lista_id, posicion, dientes, cantidad, cantidad_offset, status, version)
    values (v_id, p_lista, v_pos, v_dientes, v_cant, v_off, 'Disponible', 1);
    insert into public.et_cilindro_impresor_maquinas(cilindro_impresor_id, orden, maquina)
    select v_id, row_number() over (), m from unnest(case when v_maq = 'FA10 y FA6' then array['FA10', 'FA6'] else array[v_maq] end) m;
  else
    raise exception 'Esta lista no admite alta manual aquí.';
  end if;

  insert into public.et_historial(renglon_id, usuario_id, firma, accion, status_nuevo)
  values (v_id, v_yo.id, v_yo.nombre, 'Alta de herramienta · Disponible', 'Disponible');
  return v_id;
exception
  when unique_violation then raise exception 'Ese número ya existe en la lista. Usa otro.';
  when invalid_text_representation or numeric_value_out_of_range then raise exception 'Revisa los números capturados.';
end $function$;
revoke all on function public.et_alta_hoja(uuid, text, jsonb) from public;
grant execute on function public.et_alta_hoja(uuid, text, jsonb) to anon, authenticated, service_role;
