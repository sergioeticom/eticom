-- Listas cuyas herramientas se hacen en casa (archivos, no herramienta física): solo registro y control,
-- sin proveedor, cotización, reposición ni rechazo.
alter table public.et_listas add column fabricacion_interna boolean not null default false;
update public.et_listas set fabricacion_interna = true where id = 'laser-dig';

create function public.et_solicitud_no_interna() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.et_listas where id = new.lista and fabricacion_interna) then
    raise exception 'Los suajes de esta lista se hacen en casa: no llevan cotización, reposición ni rechazo.';
  end if;
  return new;
end $$;
revoke execute on function public.et_solicitud_no_interna() from public, anon, authenticated;
create trigger et_solicitudes_no_interna before insert on public.et_solicitudes
  for each row execute function public.et_solicitud_no_interna();
