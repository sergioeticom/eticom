-- Etapa 17: se elimina la fecha de salida de fabrica (sql/15), que no se usa.
drop function public.et_guardar_salida_proveedor(uuid,text,date);
alter table public.et_solicitudes drop column fecha_salida_proveedor;
