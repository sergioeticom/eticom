-- El tramo 'Origen' se llama 'Origen (extranjero)'.
update public.et_guias set tramo = 'Origen (extranjero)' where tramo = 'Origen';
