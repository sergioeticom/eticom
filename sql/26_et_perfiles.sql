-- Perfiles del negocio: administrador, ingeniería y producción (se quitan compras, vendedor y consulta).
-- Producción todavía no tiene permisos definidos: solo puede ver.
do $m$
declare c text;
begin
  if exists (select 1 from public.et_usuarios where perfil not in ('administrador','ingenieria','produccion')) then
    raise exception 'Hay usuarios con un perfil que se va a quitar.';
  end if;
  select conname into c from pg_constraint where conrelid = 'public.et_usuarios'::regclass and contype = 'c' and pg_get_constraintdef(oid) ilike '%perfil%';
  execute format('alter table public.et_usuarios drop constraint %I', c);
  alter table public.et_usuarios add constraint et_usuarios_perfil_check check (perfil in ('administrador','ingenieria','produccion'));
  if exists (select 1 from information_schema.columns where table_schema='public' and table_name='et_usuarios' and column_name='perfil' and column_default is not null) then
    alter table public.et_usuarios alter column perfil set default 'produccion';
  end if;
end $m$;
