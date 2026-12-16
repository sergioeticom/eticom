-- Eliminar herramientas (suajes, placas y cilindros): solo administrador o ingeniería, con su contraseña y el motivo.
-- El borrado sigue siendo lógico: se conserva el renglón con todo su historial, se puede consultar y restaurar.

create function public.et_eliminar_herramienta(p_token uuid, p_tipo text, p_id bigint, p_version integer, p_clave text, p_motivo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']); r record; v_motivo text := nullif(btrim(p_motivo), '');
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
  if v_motivo is null then raise exception 'Escribe el motivo para eliminar.'; end if;

  if p_tipo = 'cilindro' then
    select version, piezas, piezas_qc into r from public.et_cilindros where id = p_id and not eliminado for update;
    if not found then raise exception 'El cilindro no existe.'; end if;
    if r.version is distinct from p_version then raise exception 'Otra persona modificó este cilindro. Vuelve a abrirlo.'; end if;
    update public.et_cilindros set eliminado = true, version = version + 1, actualizado_en = now() where id = p_id;
    insert into public.et_historial(cilindro_id, usuario_id, firma, accion, nota)
    values (p_id, v_yo.id, v_yo.nombre, format('Eliminado: %s piezas, %s quick change', r.piezas, r.piezas_qc), v_motivo);
  elsif exists (select 1 from public.et_suajes where id = p_id and not eliminado) then
    select version, status into r from public.et_suajes where id = p_id for update;
    if r.version is distinct from p_version then raise exception 'Otra persona modificó este registro. Vuelve a abrirlo.'; end if;
    if exists (select 1 from public.et_reposiciones x join public.et_solicitudes s on s.id = x.solicitud_id
                where x.suaje_id = p_id and s.status not in ('Disponible','Cancelada')) then
      raise exception 'Tiene una reposición o un rechazo en curso: primero termínalo o cancélalo.'; end if;
    update public.et_suajes set eliminado = true, version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
    insert into public.et_historial(suaje_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
    values (p_id, v_yo.id, v_yo.nombre, 'Eliminado de la lista', v_motivo, r.status, r.status);
  else
    select version, status into r from public.et_placas where id = p_id and not eliminado for update;
    if not found then raise exception 'El registro no existe.'; end if;
    if r.version is distinct from p_version then raise exception 'Otra persona modificó este registro. Vuelve a abrirlo.'; end if;
    update public.et_placas set eliminado = true, version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
    insert into public.et_historial(placa_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
    values (p_id, v_yo.id, v_yo.nombre, 'Eliminado de la lista', v_motivo, r.status, r.status);
  end if;
  return jsonb_build_object('ok', true);
end $$;

create function public.et_restaurar_herramienta(p_token uuid, p_tipo text, p_id bigint)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
begin
  if p_tipo = 'cilindro' then
    update public.et_cilindros set eliminado = false, version = version + 1, actualizado_en = now() where id = p_id and eliminado;
    if not found then raise exception 'Ese cilindro no está eliminado.'; end if;
    insert into public.et_historial(cilindro_id, usuario_id, firma, accion) values (p_id, v_yo.id, v_yo.nombre, 'Restaurado a la lista');
    return;
  end if;
  update public.et_suajes set eliminado = false, version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id and eliminado;
  if found then
    insert into public.et_historial(suaje_id, usuario_id, firma, accion) values (p_id, v_yo.id, v_yo.nombre, 'Restaurado a la lista');
    return;
  end if;
  update public.et_placas set eliminado = false, version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id and eliminado;
  if not found then raise exception 'Ese registro no está eliminado.'; end if;
  insert into public.et_historial(placa_id, usuario_id, firma, accion) values (p_id, v_yo.id, v_yo.nombre, 'Restaurado a la lista');
end $$;

create function public.et_listar_eliminadas(p_token uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token, array['administrador','ingenieria']);
  return jsonb_build_object(
    'herramientas', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'lista', r.lista_id, 'valores', public.et_valores(r.lista_id, r.datos),
        'historial', (select jsonb_agg(jsonb_build_object('firma', h.firma, 'accion', h.accion, 'nota', h.nota, 'creado_en', h.creado_en) order by h.creado_en, h.id)
                        from public.et_historial h where coalesce(h.suaje_id, h.placa_id) = r.id)) order by r.lista_id, r.posicion)
      from public.et_herramental() r where r.eliminado and exists (
        select 1 from public.et_suajes s where s.id = r.id union all select 1 from public.et_placas p where p.id = r.id)), '[]'),
    'cilindros', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'grupo', c.grupo, 'dientes', c.dientes, 'piezas', c.piezas,
        'historial', (select jsonb_agg(jsonb_build_object('firma', h.firma, 'accion', h.accion, 'nota', h.nota, 'creado_en', h.creado_en) order by h.creado_en, h.id)
                        from public.et_historial h where h.cilindro_id = c.id)) order by c.grupo, c.dientes)
      from public.et_cilindros c where c.eliminado), '[]'));
end $$;

revoke execute on function public.et_eliminar_herramienta(uuid, text, bigint, integer, text, text), public.et_restaurar_herramienta(uuid, text, bigint),
  public.et_listar_eliminadas(uuid) from public, anon, authenticated;
grant execute on function public.et_eliminar_herramienta(uuid, text, bigint, integer, text, text), public.et_restaurar_herramienta(uuid, text, bigint),
  public.et_listar_eliminadas(uuid) to anon, authenticated;

-- Las funciones anteriores ya no sirven para eliminar (así no se brinca la contraseña)
create or replace function public.et_cambiar_renglon(p_token uuid, p_id bigint, p_version integer, p_status text, p_nota text default null, p_eliminar boolean default false)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); r record; v_es_suaje boolean := true;
begin
  if p_eliminar then raise exception 'Para eliminar usa el botón Eliminar, con tu contraseña.'; end if;
  select status, version into r from public.et_suajes where id = p_id and not eliminado for update;
  if not found then
    v_es_suaje := false;
    select status, version into r from public.et_placas where id = p_id and not eliminado for update;
    if not found then raise exception 'El registro no existe.'; end if;
  end if;
  if r.version is distinct from p_version then raise exception 'Otra persona modificó este registro. Vuelve a abrirlo.'; end if;
  if v_es_suaje then
    update public.et_suajes set status = coalesce(p_status, status), version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
  else
    update public.et_placas set status = coalesce(p_status, status), version = version + 1, actualizado_por = v_yo.id, actualizado_en = now() where id = p_id;
  end if;
  insert into public.et_historial(suaje_id, placa_id, usuario_id, firma, accion, nota, status_anterior, status_nuevo)
  values (case when v_es_suaje then p_id end, case when not v_es_suaje then p_id end, v_yo.id, v_yo.nombre,
    case when p_status is null or p_status = r.status then 'Comentario' else r.status || ' → ' || p_status end,
    nullif(btrim(p_nota), ''), r.status, coalesce(p_status, r.status));
  return r.version + 1;
end $$;

create or replace function public.et_guardar_cilindro(p_token uuid, p_id bigint, p_version integer, p_grupo text, p_dientes integer, p_piezas integer, p_piezas_qc integer default 0, p_notas text default null, p_eliminar boolean default false, p_comentario text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
begin
  if p_eliminar then raise exception 'Para eliminar usa el botón Eliminar, con tu contraseña.'; end if;
  if p_id is null then
    insert into public.et_cilindros(grupo, dientes, piezas, piezas_qc, notas)
    values (p_grupo, p_dientes, p_piezas, coalesce(p_piezas_qc, 0), p_notas) returning id into v_id;
  else
    update public.et_cilindros set grupo = p_grupo, dientes = p_dientes, piezas = p_piezas, piezas_qc = coalesce(p_piezas_qc, 0),
      notas = p_notas, version = version + 1, actualizado_en = now()
     where id = p_id and version = p_version and not eliminado returning id into v_id;
    if v_id is null then
      if exists (select 1 from public.et_cilindros where id = p_id and eliminado) then
        raise exception 'Ese cilindro está eliminado: restáuralo en Catálogos → Herramientas eliminadas.'; end if;
      raise exception 'Otra persona modificó este cilindro. Vuelve a abrirlo.';
    end if;
  end if;
  insert into public.et_historial(cilindro_id, usuario_id, firma, accion, nota)
  values (v_id, v_yo.id, v_yo.nombre, format('%s: %s piezas, %s quick change', case when p_id is null then 'Alta' else 'Cambio' end, p_piezas, coalesce(p_piezas_qc, 0)),
    nullif(btrim(p_comentario), ''));
  return v_id;
exception when unique_violation then raise exception 'Ya existe un cilindro con esos dientes en ese grupo (puede estar en Herramientas eliminadas).';
end $$;
