-- Los correos de Ingeniería ya salen solo de Usuarios (sql/28). Se borra la lista anterior.
do $m$
declare d text; i integer; j integer;
begin
  d := pg_get_functiondef('public.et_listar_catalogos'::regproc);
  i := position('''destinatarios'', coalesce(' in d);
  j := position('''[]''));' in substring(d from i));
  if i = 0 or j = 0 then raise exception 'No se encontró la parte de destinatarios.'; end if;
  d := substring(d for i - 1) || '''destinatarios'', coalesce(
      (select jsonb_agg(jsonb_build_object(''id'', u.id, ''nombre'', u.nombre, ''activo'', true,
          ''correos'', (select jsonb_agg(c.correo order by c.orden) from public.et_usuario_correos c where c.usuario_id = u.id)) order by u.nombre)
        from public.et_usuarios u where u.perfil = ''ingenieria'' and u.activo
          and exists (select 1 from public.et_usuario_correos c where c.usuario_id = u.id)),
      ' || substring(d from i + j - 1);
  execute d;
end $m$;

drop function public.et_guardar_destinatario(uuid, bigint, text, text[], boolean);
drop table public.et_destinatario_correos;
drop table public.et_destinatarios;
