-- Una vez recibida la confirmación del proveedor, ya no se puede sustituir.
do $m$
declare d text; n text;
begin
  d := pg_get_functiondef('public.et_guardar_datos_pedido(uuid,text,text,text)'::regprocedure);
  n := replace(d, $v$if v.status not in ('Pedido enviado','Trabajando herramental','En tránsito') then raise exception 'Estos datos se registran después de confirmar el pedido.'; end if;$v$,
    $n$if v.status <> 'Pedido enviado' then raise exception 'La confirmación del proveedor ya no se puede sustituir.'; end if;$n$);
  if n = d then raise exception 'No se encontró la línea a cambiar'; end if;
  execute n;
end $m$;
