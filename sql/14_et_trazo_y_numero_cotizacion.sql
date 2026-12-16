-- Etapa 14: una sola cotización por solicitud, trazo de suaje guardado y número de cotización del proveedor.
create unique index et_cotizaciones_una_por_solicitud on public.et_cotizaciones (solicitud_id);

create table public.et_trazos (
  solicitud_id bigint primary key references public.et_solicitudes(id) on delete cascade,
  nombre_archivo text not null,
  contenido bytea not null check (octet_length(contenido) between 5 and 5242880),
  usuario_id bigint not null references public.et_usuarios(id),
  subido_en timestamptz not null default now()
);
alter table public.et_trazos enable row level security;
revoke all on public.et_trazos from anon, authenticated;

create function public.et_guardar_trazo(p_token uuid, p_folio text, p_nombre text, p_contenido text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes; v_pdf bytea := decode(p_contenido, 'base64');
begin
  select * into v from public.et_solicitudes where folio = p_folio;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if substring(v_pdf from 1 for 4) <> convert_to('%PDF', 'UTF8') then raise exception 'El trazo debe ser un PDF.'; end if;
  if octet_length(v_pdf) > 5242880 then raise exception 'El trazo no puede pesar más de 5 MB.'; end if;
  insert into public.et_trazos(solicitud_id, nombre_archivo, contenido, usuario_id) values (v.id, p_nombre, v_pdf, v_yo.id)
  on conflict (solicitud_id) do update set nombre_archivo = excluded.nombre_archivo, contenido = excluded.contenido, usuario_id = excluded.usuario_id, subido_en = now();
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre, 'Trazo de suaje adjuntado', v.status, v.status);
end $$;

create function public.et_leer_trazo(p_token uuid, p_folio text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token, array['administrador','compras']);
  return (select jsonb_build_object('nombre', t.nombre_archivo, 'contenido', translate(encode(t.contenido, 'base64'), E'\n', ''))
          from public.et_trazos t join public.et_solicitudes s on s.id = t.solicitud_id where s.folio = p_folio);
end $$;

create function public.et_guardar_numero_cotizacion(p_token uuid, p_folio text, p_numero text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v public.et_solicitudes;
begin
  if coalesce(btrim(p_numero), '') = '' then raise exception 'Captura el número de cotización.'; end if;
  select * into v from public.et_solicitudes where folio = p_folio;
  update public.et_cotizaciones set numero_proveedor = btrim(p_numero) where solicitud_id = v.id and elegida;
  if not found then raise exception 'No hay una cotización confirmada.'; end if;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, status_anterior, status_nuevo)
  values (v.id, v_yo.id, v_yo.nombre, 'Número de cotización del proveedor: ' || btrim(p_numero), v.status, v.status);
end $$;

revoke execute on function public.et_guardar_trazo(uuid,text,text,text), public.et_leer_trazo(uuid,text), public.et_guardar_numero_cotizacion(uuid,text,text) from public;
grant execute on function public.et_guardar_trazo(uuid,text,text,text), public.et_leer_trazo(uuid,text), public.et_guardar_numero_cotizacion(uuid,text,text) to anon, authenticated;
