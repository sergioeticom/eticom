-- Quita lo que dejó de usarse con 08. Autorizado por el usuario el 2026-12-14. Permanente.
alter table public.et_historial drop constraint et_historial_renglon_id_fkey;
drop table public.et_renglones;
alter table public.et_vendedores drop column correos;
alter table public.et_proveedores drop column correos, drop column surte;
alter table public.et_destinatarios drop column correos;
alter table public.et_materiales drop column archivos;
alter table public.et_listas drop column encabezados;
alter table public.et_auditoria drop column detalle;
alter table public.et_solicitudes drop column correo_a, drop column trazo;
alter table public.et_suajes drop column medida;
