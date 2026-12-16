-- Ingeniería se administra desde Usuarios: cada usuario puede tener correos (uno por renglón) y quienes
-- tienen perfil Ingeniería reciben las solicitudes. Mientras ninguno tenga correo, se sigue usando la
-- lista anterior (et_destinatarios), que no se borra.
create table public.et_usuario_correos (
  usuario_id bigint not null references public.et_usuarios(id) on delete cascade,
  orden integer not null,
  correo text not null,
  primary key (usuario_id, orden)
);
alter table public.et_usuario_correos enable row level security;
revoke all on public.et_usuario_correos from anon, authenticated;

create function public.et_guardar_usuario_con_correos(p_token uuid, p_id bigint, p_usuario text, p_nombre text, p_perfil text, p_activo boolean, p_clave text, p_correos text[])
returns bigint language plpgsql security definer set search_path to '' as $function$
declare v_id bigint; v_correos text[];
begin
  perform public.et_sesion(p_token, array['administrador']);
  v_correos := public.et_limpiar_correos(p_correos);
  v_id := public.et_guardar_usuario(p_token, p_id, p_usuario, p_nombre, p_perfil, p_activo, p_clave);
  delete from public.et_usuario_correos where usuario_id = v_id;
  insert into public.et_usuario_correos select v_id, o, c from unnest(v_correos) with ordinality x(c, o);
  return v_id;
end $function$;
revoke execute on function public.et_guardar_usuario_con_correos(uuid, bigint, text, text, text, boolean, text, text[]) from public;
grant execute on function public.et_guardar_usuario_con_correos(uuid, bigint, text, text, text, boolean, text, text[]) to anon, authenticated;

create or replace function public.et_listar_usuarios(p_token uuid)
returns jsonb language plpgsql security definer set search_path to '' as $function$
begin
  perform public.et_sesion(p_token, array['administrador']);
  return coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'usuario', u.usuario, 'nombre', u.nombre,
    'perfil', u.perfil, 'activo', u.activo,
    'correos', coalesce((select jsonb_agg(c.correo order by c.orden) from public.et_usuario_correos c where c.usuario_id = u.id), '[]')) order by u.nombre)
    from public.et_usuarios u), '[]'::jsonb);
end $function$;

do $m$
declare d text; viejo text := 'coalesce((select jsonb_agg(to_jsonb(t) || jsonb_build_object(''correos'', coalesce((select jsonb_agg(c.correo order by c.orden) from public.et_destinatario_correos c where c.destinatario_id = t.id), ''[]'')) order by t.nombre) from public.et_destinatarios t), ''[]'')';
  nuevo text := 'coalesce(
      (select jsonb_agg(jsonb_build_object(''id'', u.id, ''nombre'', u.nombre, ''activo'', true,
          ''correos'', (select jsonb_agg(c.correo order by c.orden) from public.et_usuario_correos c where c.usuario_id = u.id)) order by u.nombre)
        from public.et_usuarios u where u.perfil = ''ingenieria'' and u.activo
          and exists (select 1 from public.et_usuario_correos c where c.usuario_id = u.id)),
      (select jsonb_agg(to_jsonb(t) || jsonb_build_object(''correos'', coalesce((select jsonb_agg(c.correo order by c.orden) from public.et_destinatario_correos c where c.destinatario_id = t.id), ''[]'')) order by t.nombre) from public.et_destinatarios t),
      ''[]'')';
begin
  d := pg_get_functiondef('public.et_listar_catalogos'::regproc);
  if position(viejo in d) = 0 then raise exception 'No se encontró la parte de destinatarios.'; end if;
  execute replace(d, viejo, nuevo);
end $m$;
