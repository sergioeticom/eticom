-- Cada causa (de reposición y de rechazo) indica a qué tipos de herramental aplica: una fila por tipo.
-- Las causas que ya existían quedan aplicando a todos los tipos; después se ajustan en Catálogos.
create table public.et_causa_reposicion_herramentales (
  causa_id bigint not null references public.et_causas_reposicion(id) on delete cascade,
  herramental text not null check (herramental in ('suajes','hot-stamping','folding','sellos','cil-magneticos','cil-impresores','serigrafia')),
  primary key (causa_id, herramental)
);
create table public.et_causa_rechazo_herramentales (
  causa_id bigint not null references public.et_causas_rechazo(id) on delete cascade,
  herramental text not null check (herramental in ('suajes','hot-stamping','folding','sellos','cil-magneticos','cil-impresores','serigrafia')),
  primary key (causa_id, herramental)
);
alter table public.et_causa_reposicion_herramentales enable row level security;
alter table public.et_causa_rechazo_herramentales enable row level security;
revoke all on public.et_causa_reposicion_herramentales, public.et_causa_rechazo_herramentales from anon, authenticated;

insert into public.et_causa_reposicion_herramentales
  select c.id, h from public.et_causas_reposicion c, unnest(array['suajes','hot-stamping','folding','sellos','cil-magneticos','cil-impresores','serigrafia']) h;
insert into public.et_causa_rechazo_herramentales
  select c.id, h from public.et_causas_rechazo c, unnest(array['suajes','hot-stamping','folding','sellos','cil-magneticos','cil-impresores','serigrafia']) h;

create function public.et_guardar_causa(p_token uuid, p_tipo text, p_id bigint, p_nombre text, p_activo boolean, p_herramentales text[])
returns bigint language plpgsql security definer set search_path to '' as $function$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','ingenieria']);
  v_tabla text; v_hija text; v_id bigint; v_tipos text[];
begin
  if p_tipo not in ('reposicion', 'rechazo') then raise exception 'Catálogo no válido.'; end if;
  if coalesce(btrim(p_nombre), '') = '' then raise exception 'Escribe el nombre.'; end if;
  select coalesce(array_agg(distinct t), '{}') into v_tipos from unnest(coalesce(p_herramentales, '{}')) t;
  if cardinality(v_tipos) = 0 then raise exception 'Elige al menos un tipo de herramental.'; end if;
  if exists (select 1 from unnest(v_tipos) t where t not in ('suajes','hot-stamping','folding','sellos','cil-magneticos','cil-impresores','serigrafia')) then
    raise exception 'Tipo de herramental no válido.';
  end if;
  v_tabla := 'et_causas_' || p_tipo; v_hija := 'et_causa_' || p_tipo || '_herramentales';
  if p_id is null then
    execute format('insert into public.%I(nombre, activo) values ($1, $2) returning id', v_tabla) into v_id using btrim(p_nombre), coalesce(p_activo, true);
  else
    execute format('update public.%I set nombre = $1, activo = $2, actualizado_en = now() where id = $3 returning id', v_tabla) into v_id using btrim(p_nombre), coalesce(p_activo, true), p_id;
    if v_id is null then raise exception 'Ese registro no existe.'; end if;
  end if;
  execute format('delete from public.%I where causa_id = $1', v_hija) using v_id;
  execute format('insert into public.%I(causa_id, herramental) select $1, unnest($2::text[])', v_hija) using v_id, v_tipos;
  perform public.et_auditar(v_yo.id, 'guardar_causas_' || p_tipo, jsonb_build_object('id', v_id, 'nombre', btrim(p_nombre), 'activo', coalesce(p_activo, true), 'herramentales', to_jsonb(v_tipos)));
  return v_id;
exception when unique_violation then raise exception 'Ese nombre ya está en el catálogo.';
end $function$;
revoke execute on function public.et_guardar_causa(uuid, text, bigint, text, boolean, text[]) from public;
grant execute on function public.et_guardar_causa(uuid, text, bigint, text, boolean, text[]) to anon, authenticated;

do $m$
declare d text; n text; v text;
begin
  -- Las causas ya no se guardan con la función de opciones simples
  d := pg_get_functiondef('public.et_guardar_opcion'::regproc);
  n := replace(d, E'\n    when ''causas_reposicion'' then ''et_causas_reposicion'' when ''causas_rechazo'' then ''et_causas_rechazo'' end;', E' end;');
  if position('causas_' in n) > 0 then raise exception 'No se pudo quitar las causas de et_guardar_opcion'; end if;
  execute n;

  -- El listado trae, por cada causa, los tipos de herramental a los que aplica
  d := pg_get_functiondef('public.et_listar_catalogos'::regproc);
  n := d;
  foreach v in array array['reposicion', 'rechazo'] loop
    n := replace(n, 'jsonb_agg(to_jsonb(t) order by t.nombre) from public.et_causas_' || v || ' t',
      'jsonb_agg(to_jsonb(t) || jsonb_build_object(''herramentales'', coalesce((select jsonb_agg(h.herramental order by h.herramental) from public.et_causa_' || v || '_herramentales h where h.causa_id = t.id), ''[]'')) order by t.nombre) from public.et_causas_' || v || ' t');
  end loop;
  if n = d or position('et_causa_reposicion_herramentales' in n) = 0 or position('et_causa_rechazo_herramentales' in n) = 0 then raise exception 'No se pudo cambiar et_listar_catalogos'; end if;
  execute n;

  -- Al pedir una reposición o un rechazo, la causa debe aplicar a suajes
  d := pg_get_functiondef('public.et_solicitar_reposicion'::regproc);
  n := replace(d, 'select nombre into v_causa from public.et_causas_rechazo where id = p_causa and activo;',
    'select nombre into v_causa from public.et_causas_rechazo c where c.id = p_causa and c.activo and exists (select 1 from public.et_causa_rechazo_herramentales h where h.causa_id = c.id and h.herramental = ''suajes'');');
  n := replace(n, 'select nombre into v_causa from public.et_causas_reposicion where id = p_causa and activo;',
    'select nombre into v_causa from public.et_causas_reposicion c where c.id = p_causa and c.activo and exists (select 1 from public.et_causa_reposicion_herramentales h where h.causa_id = c.id and h.herramental = ''suajes'');');
  if n = d or position('et_causa_rechazo_herramentales' in n) = 0 or position('et_causa_reposicion_herramentales' in n) = 0 then raise exception 'No se pudo cambiar et_solicitar_reposicion'; end if;
  execute n;
end $m$;
