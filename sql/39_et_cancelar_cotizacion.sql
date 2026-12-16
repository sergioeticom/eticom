-- Cancelar una cotización cargada por error, solo mientras no se haya confirmado el pedido.
-- Borrado lógico: la cotización pasa a su propia tabla con quién, cuándo y por qué.
create table public.et_cotizaciones_canceladas (
  id bigint primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  proveedor text,
  precio numeric,
  moneda text not null,
  entrega date,
  nota text,
  elegida boolean not null,
  creado_en timestamptz not null,
  numero_proveedor text,
  precio_herramienta numeric,
  flete numeric,
  vigencia date,
  cancelada_en timestamptz not null default now(),
  cancelada_por bigint not null references public.et_usuarios(id),
  motivo text not null
);
create index et_cotizaciones_canceladas_solicitud on public.et_cotizaciones_canceladas(solicitud_id);
alter table public.et_cotizaciones_canceladas enable row level security;
revoke all on public.et_cotizaciones_canceladas from public, anon, authenticated;

create function public.et_cancelar_cotizacion(p_token uuid, p_id bigint, p_version integer)
returns integer language plpgsql security definer set search_path to '' as $f$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']); v_nueva integer;
begin
  if (select status from public.et_solicitudes where id = p_id for update) is distinct from 'Cotización recibida' then
    raise exception 'La cotización solo se puede cancelar antes de confirmar el pedido.';
  end if;
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'En cotización', 'Cotización cancelada', 'Archivo cargado por error');
  insert into public.et_cotizaciones_canceladas(id, solicitud_id, proveedor, precio, moneda, entrega, nota, elegida, creado_en,
      numero_proveedor, precio_herramienta, flete, vigencia, cancelada_por, motivo)
    select id, solicitud_id, proveedor, precio, moneda, entrega, nota, elegida, creado_en,
      numero_proveedor, precio_herramienta, flete, vigencia, v_yo.id, 'Archivo cargado por error'
      from public.et_cotizaciones where solicitud_id = p_id;
  delete from public.et_cotizaciones where solicitud_id = p_id;
  return v_nueva;
end $f$;
revoke execute on function public.et_cancelar_cotizacion(uuid, bigint, integer) from public, anon, authenticated;
grant execute on function public.et_cancelar_cotizacion(uuid, bigint, integer) to anon, authenticated;
