-- Nombres de los tramos de guia: 'Origen' y 'Local (México)'.
update public.et_guias set tramo = 'Origen' where tramo = 'Origen EE. UU.';
update public.et_guias set tramo = 'Local (México)' where tramo = 'Local (distribuidor Querétaro)';
