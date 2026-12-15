-- 36: Un modelo de etiqueta puede llevar varios planos mecánicos (por ejemplo una placa de emboss y otra de hot stamping
-- para la misma etiqueta). Todos se mandan juntos en una sola cotización. Cada plano se guarda tal cual (mismo archivo y mismo nombre).

alter table public.et_planos_placa add column if not exists orden integer not null default 1 check (orden >= 1);
alter table public.et_planos_placa drop constraint if exists et_planos_placa_pkey;
alter table public.et_planos_placa add primary key (modelo_id, orden);

drop function if exists public.et_guardar_plano(uuid, text, integer, text, text);
create or replace function public.et_guardar_plano(p_token uuid, p_folio text, p_orden integer, p_nombre text, p_contenido text, p_plano integer default 1)
 returns void
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']); v_mid bigint; v_pdf bytea := decode(p_contenido, 'base64');
begin
  select m.id into v_mid from public.et_modelos_placa m join public.et_solicitudes s on s.id = m.solicitud_id
   where s.folio = p_folio and s.herramental = 'placas' and m.orden = p_orden;
  if v_mid is null then raise exception 'El modelo no existe.'; end if;
  if p_plano is null or p_plano < 1 then raise exception 'Número de plano no válido.'; end if;
  if substring(v_pdf from 1 for 4) <> convert_to('%PDF', 'UTF8') then raise exception 'El plano debe ser un PDF.'; end if;
  if octet_length(v_pdf) > 5242880 then raise exception 'El plano no puede pesar más de 5 MB.'; end if;
  insert into public.et_planos_placa(modelo_id, orden, nombre_archivo, contenido, usuario_id) values (v_mid, p_plano, p_nombre, v_pdf, v_yo.id)
  on conflict (modelo_id, orden) do update set nombre_archivo = excluded.nombre_archivo, contenido = excluded.contenido, usuario_id = excluded.usuario_id, subido_en = now();
end $function$;
revoke all on function public.et_guardar_plano(uuid, text, integer, text, text, integer) from public;
grant execute on function public.et_guardar_plano(uuid, text, integer, text, text, integer) to anon, authenticated, service_role;

drop function if exists public.et_leer_plano(uuid, text, integer);
create or replace function public.et_leer_plano(p_token uuid, p_folio text, p_orden integer, p_plano integer default 1)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  perform public.et_sesion(p_token, array['administrador','ingenieria']);
  return (select jsonb_build_object('nombre', p.nombre_archivo, 'contenido', translate(encode(p.contenido, 'base64'), E'\n', ''))
          from public.et_planos_placa p join public.et_modelos_placa m on m.id = p.modelo_id join public.et_solicitudes s on s.id = m.solicitud_id
          where s.folio = p_folio and m.orden = p_orden and p.orden = p_plano);
end $function$;
revoke all on function public.et_leer_plano(uuid, text, integer, integer) from public;
grant execute on function public.et_leer_plano(uuid, text, integer, integer) to anon, authenticated, service_role;

-- La lista de solicitudes trae los nombres de todos los planos de cada modelo.
create or replace function public.et_listar_solicitudes(p_token uuid)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(s) || jsonb_build_object(
    'aplicacion', (select nombre from public.et_aplicaciones where id = s.aplicacion_id),
    'acabado', (select nombre from public.et_acabados where id = s.acabado_id),
    'tipo_suaje', (select nombre from public.et_tipos_suaje where id = s.tipo_suaje_id),
    'correo_a', (select jsonb_agg(c.correo order by c.orden) from public.et_solicitud_correos c where c.solicitud_id = s.id),
    'proveedores', coalesce((select jsonb_agg(p.proveedor order by p.proveedor) from public.et_solicitud_proveedores p where p.solicitud_id = s.id), '[]'),
    'cotizaciones', coalesce((select jsonb_agg(to_jsonb(c) order by c.id) from public.et_cotizaciones c where c.solicitud_id = s.id), '[]'),
    'guias', coalesce((select jsonb_agg(to_jsonb(g) order by g.id) from public.et_guias g where g.solicitud_id = s.id), '[]'),
    'archivos', coalesce((select jsonb_agg(to_jsonb(a) order by a.id) from public.et_archivos a where a.solicitud_id = s.id), '[]'),
    'modelos', coalesce((select jsonb_agg(jsonb_build_object('orden', mp.orden, 'producto', mp.producto, 'consecutivo', mp.consecutivo, 'numero_placa', mp.numero_placa,
        'planos', coalesce((select jsonb_agg(pl.nombre_archivo order by pl.orden) from public.et_planos_placa pl where pl.modelo_id = mp.id), '[]'),
        'tipos', coalesce((select jsonb_agg(t.tipo order by t.tipo) from public.et_modelo_placa_tipos t where t.modelo_id = mp.id), '[]')) order by mp.orden)
      from public.et_modelos_placa mp where mp.solicitud_id = s.id), '[]'),
    'reposicion', (select to_jsonb(r) || jsonb_build_object('causa', coalesce(
        (select nombre from public.et_causas_reposicion where id = r.causa_id),
        (select nombre from public.et_causas_rechazo where id = r.causa_rechazo_id)))
      from public.et_reposiciones r where r.solicitud_id = s.id),
    'movimientos', coalesce((select jsonb_agg(to_jsonb(m) order by m.creado_en, m.id) from public.et_movimientos m where m.solicitud_id = s.id), '[]')
  ) order by s.id) from public.et_solicitudes s), '[]');
end $function$;
