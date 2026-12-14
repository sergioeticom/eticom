-- Consultas que usa la versión nueva de la página. Requiere 02 a 05.

-- Listas completas y cilindros, para la carga inicial.
create function public.et_cargar_listas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'listas', coalesce((select jsonb_agg(to_jsonb(l) || jsonb_build_object('renglones',
        coalesce((select jsonb_agg(jsonb_build_array(r.id, r.version, r.valores) order by r.posicion)
          from public.et_renglones r where r.lista_id = l.id and not r.eliminado), '[]')) order by l.orden, l.id)
      from public.et_listas l), '[]'),
    'cilindros', coalesce((select jsonb_agg(to_jsonb(c) order by c.grupo, c.dientes) from public.et_cilindros c), '[]'));
end $$;

-- Solo lo que se ha movido (tiene historial): se consulta cada pocos segundos.
create function public.et_listar_cambios(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return jsonb_build_object(
    'renglones', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'lista', r.lista_id, 'numero', r.numero,
        'valores', r.valores, 'status', r.status, 'version', r.version, 'eliminado', r.eliminado, 'historial', h.lista))
      from public.et_renglones r
      join (select renglon_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion, 'nota', nota,
              'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where renglon_id is not null group by renglon_id) h on h.renglon_id = r.id), '[]'),
    'cilindros', coalesce((select jsonb_agg(to_jsonb(c) || jsonb_build_object('historial', h.lista))
      from public.et_cilindros c
      join (select cilindro_id, jsonb_agg(jsonb_build_object('firma', firma, 'accion', accion, 'nota', nota,
              'creado_en', creado_en) order by creado_en, id) lista
            from public.et_historial where cilindro_id is not null group by cilindro_id) h on h.cilindro_id = c.id), '[]'));
end $$;

revoke execute on function public.et_cargar_listas(uuid), public.et_listar_cambios(uuid) from public, anon, authenticated;
grant execute on function public.et_cargar_listas(uuid), public.et_listar_cambios(uuid) to anon, authenticated;
