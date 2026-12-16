-- 38: En las placas de hot stamping el concepto es solo «Reposición» (no se reafilan).
-- Cambia el texto que guardan el motivo de la solicitud y el historial de la placa. Los suajes no cambian.
do $m$
declare v_def text; v_viejo text;
begin
  v_def := pg_get_functiondef('public.et_solicitar_reposicion_placa(uuid,text,text,bigint,boolean,text,text,bigint,bigint,text,boolean)'::regprocedure);
  if position('Reposición / reafilado' in v_def) = 0 then raise exception 'No se encontró el texto en et_solicitar_reposicion_placa'; end if;
  execute replace(v_def, 'Reposición / reafilado', 'Reposición');

  v_def := pg_get_functiondef('public.et_entrada_placas(uuid,bigint,integer)'::regprocedure);
  if position('reposición / reafilado' in v_def) = 0 then raise exception 'No se encontró el texto en et_entrada_placas'; end if;
  execute replace(v_def, 'reposición / reafilado', 'reposición');

  -- Solo el bloque de placas del disparador (el de suajes se queda igual)
  v_def := pg_get_functiondef('public.et_reposicion_cancelada()'::regprocedure);
  v_viejo := E'else ''Reposición / reafilado'' end, new.folio), v_antes, ''Disponible'');\n  end if;\n  return new;';
  if position(v_viejo in v_def) = 0 then raise exception 'No se encontró el bloque de placas en et_reposicion_cancelada'; end if;
  execute replace(v_def, v_viejo, replace(v_viejo, 'Reposición / reafilado', 'Reposición'));
end $m$;
