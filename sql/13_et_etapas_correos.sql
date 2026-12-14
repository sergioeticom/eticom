-- Etapa 13: cada etapa acepta su correo solo cuando le toca, y se puede sustituir mientras no avance.
do $$
declare d text; n text;
begin
  -- Cotización: solo antes de confirmar el pedido; al sustituirla también se puede borrar el número.
  d := pg_get_functiondef('public.et_guardar_cotizacion(uuid,bigint,integer,bigint,text,numeric,text,date,text,boolean,text)'::regprocedure);
  n := replace(d, 'numero_proveedor = coalesce(nullif(btrim(p_numero), ''''), numero_proveedor)',
                  'numero_proveedor = case when p_numero is null then numero_proveedor else nullif(btrim(p_numero), '''') end');
  n := regexp_replace(n, '\nbegin\r?\n', E'\nbegin\n  if (select status from public.et_solicitudes where id = p_id) not in (''En cotización'', ''Cotización recibida'') then\n    raise exception ''El pedido ya se confirmó: la cotización no se puede cambiar.'';\n  end if;\n');
  if n = d then raise exception 'No se pudo cambiar la cotización'; end if;
  execute n;
  -- Guía nueva: solo después de la confirmación del proveedor.
  d := pg_get_functiondef('public.et_guardar_guia(uuid,bigint,integer,bigint,text,text,text,text)'::regprocedure);
  n := replace(d, 'if p_guia is null then', 'if p_guia is null then
    if (select status from public.et_solicitudes where id = p_id) not in (''Trabajando herramental'', ''En tránsito'') then
      raise exception ''Primero registra la confirmación del proveedor.'';
    end if;');
  if n = d then raise exception 'No se pudo cambiar la guía'; end if;
  execute n;
end $$;

create function public.et_sustituir_guia(p_token uuid, p_id bigint, p_version integer, p_guia bigint, p_numero text, p_paqueteria text)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_antes text;
begin
  if coalesce(btrim(p_numero), '') = '' then raise exception 'Escribe el número de guía.'; end if;
  select numero into v_antes from public.et_guias where id = p_guia and solicitud_id = p_id;
  if v_antes is null then raise exception 'La guía no existe.'; end if;
  update public.et_guias set numero = btrim(p_numero), paqueteria = p_paqueteria, estado = null, estado_en = null where id = p_guia;
  return public.et_avanzar(p_id, p_version, v_yo, null, format('Guía %s sustituida por %s %s', v_antes, p_paqueteria, btrim(p_numero)), null);
end $$;
revoke execute on function public.et_sustituir_guia(uuid,bigint,integer,bigint,text,text) from public, anon, authenticated;
grant execute on function public.et_sustituir_guia(uuid,bigint,integer,bigint,text,text) to anon, authenticated;