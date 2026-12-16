-- Etapa 11: en la solicitud de cotización todo es obligatorio menos las notas.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.et_crear_solicitud(uuid,jsonb)'::regprocedure);
  d := replace(d, '''dientes'',''sepEje'']', '''dientes'',''sepEje'',''sep'',''cliente'',''vendedor'',''acabado'',''aplicacion'',''tipoSuaje'']');
  execute d;
end $$;