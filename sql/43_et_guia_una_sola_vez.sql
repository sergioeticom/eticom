-- Una vez reportada la guía ya no se puede sustituir ni agregar otra (sí actualizar su estado).
do $m$
declare d text; n text;
begin
  d := pg_get_functiondef('public.et_guardar_guia(uuid,bigint,integer,bigint,text,text,text,text)'::regprocedure);
  n := replace(d, $v$  if p_guia is null then$v$, $n$  if p_guia is null then
    if exists (select 1 from public.et_guias where solicitud_id = p_id) then
      raise exception 'La guía ya está reportada: no se puede sustituir ni agregar otra.';
    end if;$n$);
  if n = d then raise exception 'No se encontró la línea a cambiar'; end if;
  execute n;
end $m$;
revoke execute on function public.et_sustituir_guia(uuid,bigint,integer,bigint,text,text) from public, anon, authenticated;