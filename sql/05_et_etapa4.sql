-- Etapa 4 de la estructura nueva: listas de suajes y placas, inventarios y cilindros magnéticos.
-- Requiere 02. No modifica las tablas actuales.
-- Consultan todos; agregan, dan de baja y cambian estatus: administrador y compras.
-- Cada lista tiene columnas distintas, por eso cada renglón guarda sus valores en el orden de los encabezados.

create table public.et_listas (
  id text primary key, tipo text not null check (tipo in ('suaje','hoja')),
  seccion text, etiqueta text, titulo text, subtitulo text, planta text, hoja text, orden integer,
  encabezados jsonb not null check (jsonb_typeof(encabezados) = 'array')
);

create table public.et_renglones (
  id bigint generated always as identity primary key,
  lista_id text not null references public.et_listas(id),
  posicion integer not null,
  numero text,  -- solo en listas de suajes y placas
  valores jsonb not null check (jsonb_typeof(valores) = 'array'),
  status text not null default 'Disponible' check (status in ('Disponible','En reposición / reparación','En tránsito','Baja')),
  eliminado boolean not null default false,
  version integer not null default 1,
  actualizado_en timestamptz not null default now()
);
create unique index et_renglones_numero on public.et_renglones (lista_id, numero) where numero is not null;
create index et_renglones_lista on public.et_renglones (lista_id, posicion);

create table public.et_cilindros (
  id bigint generated always as identity primary key,
  grupo text not null check (grupo in ('mx10','mx11','fa','mo','mty')),
  dientes integer not null check (dientes > 0),
  piezas integer not null default 0 check (piezas >= 0),
  piezas_qc integer not null default 0 check (piezas_qc >= 0),
  notas text, eliminado boolean not null default false,
  version integer not null default 1,
  actualizado_en timestamptz not null default now(),
  unique (grupo, dientes)
);

create table public.et_historial (
  id bigint generated always as identity primary key,
  renglon_id bigint references public.et_renglones(id),
  cilindro_id bigint references public.et_cilindros(id),
  usuario_id bigint references public.et_usuarios(id),
  firma text, accion text not null, nota text,
  creado_en timestamptz not null default now(),
  check (num_nonnulls(renglon_id, cilindro_id) = 1)
);
create index et_historial_renglon on public.et_historial(renglon_id);
create index et_historial_cilindro on public.et_historial(cilindro_id);

alter table public.et_listas enable row level security;
alter table public.et_renglones enable row level security;
alter table public.et_cilindros enable row level security;
alter table public.et_historial enable row level security;
revoke all on public.et_listas, public.et_renglones, public.et_cilindros, public.et_historial from anon, authenticated;

-- ---------- Consultar ----------
create function public.et_listar_listas(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(l) order by l.orden, l.id) from public.et_listas l), '[]');
end $$;

create function public.et_listar_renglones(p_token uuid, p_lista text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'numero', r.numero, 'valores', r.valores,
      'status', r.status, 'version', r.version) order by r.posicion)
    from public.et_renglones r where r.lista_id = p_lista and not r.eliminado), '[]');
end $$;

create function public.et_listar_cilindros(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(c) order by c.grupo, c.dientes) from public.et_cilindros c where not c.eliminado), '[]');
end $$;

create function public.et_ver_historial(p_token uuid, p_renglon bigint default null, p_cilindro bigint default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(h) order by h.creado_en desc, h.id desc) from public.et_historial h
    where h.renglon_id = p_renglon or h.cilindro_id = p_cilindro), '[]');
end $$;

-- ---------- Alta: el número lo asigna la base ----------
create function public.et_alta_renglon(p_token uuid, p_lista text, p_valores jsonb, p_status text default 'Disponible') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
  l public.et_listas; n integer; v_numero text; v_valores jsonb; v_id bigint; i integer; v_prod text;
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje' for update; -- un alta a la vez por lista
  if not found then raise exception 'La lista no existe.'; end if;
  if jsonb_typeof(p_valores) is distinct from 'array' or jsonb_array_length(p_valores) <> jsonb_array_length(l.encabezados) then
    raise exception 'Los datos no corresponden a las columnas de la lista.';
  end if;
  select coalesce(max(substring(numero from '^\d+')::integer), 0) + 1 into n from public.et_renglones where lista_id = p_lista;
  v_numero := case when p_lista = 'hs-mo' then lpad(n::text, greatest(2, length(n::text)), '0') || '-MO' else n::text end;
  v_valores := jsonb_set(p_valores, '{0}', to_jsonb(v_numero));
  select x.pos - 1 into i from jsonb_array_elements_text(l.encabezados) with ordinality x(h, pos) where btrim(x.h) like '#%' limit 1;
  v_prod := upper(btrim(v_valores->>i));
  if v_prod <> '' and v_prod <> 'N/A' and exists (select 1 from public.et_renglones
      where lista_id = p_lista and not eliminado and upper(btrim(valores->>i)) = v_prod) then
    raise exception 'El número % ya existe en esta lista. Usa otro.', v_prod;
  end if;
  insert into public.et_renglones(lista_id, posicion, numero, valores, status)
  values (p_lista, (select coalesce(max(posicion), 0) + 1 from public.et_renglones where lista_id = p_lista),
          v_numero, v_valores, p_status) returning id into v_id;
  insert into public.et_historial(renglon_id, usuario_id, firma, accion)
  values (v_id, v_yo.id, v_yo.nombre, 'Alta de herramienta · ' || p_status);
  return jsonb_build_object('id', v_id, 'numero', v_numero);
end $$;

-- Cambia estatus, comenta o da de baja de la lista (p_eliminar exige motivo).
create function public.et_cambiar_renglon(p_token uuid, p_id bigint, p_version integer, p_status text,
  p_nota text default null, p_eliminar boolean default false) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); r public.et_renglones;
begin
  select * into r from public.et_renglones where id = p_id and not eliminado for update;
  if not found or r.numero is null then raise exception 'El registro no existe.'; end if;
  if r.version is distinct from p_version then raise exception 'Otra persona modificó este registro. Vuelve a abrirlo.'; end if;
  if p_eliminar and coalesce(btrim(p_nota), '') = '' then raise exception 'Escribe el motivo para eliminar.'; end if;
  update public.et_renglones set status = coalesce(p_status, status), eliminado = coalesce(p_eliminar, false),
    version = version + 1, actualizado_en = now() where id = p_id;
  insert into public.et_historial(renglon_id, usuario_id, firma, accion, nota)
  values (p_id, v_yo.id, v_yo.nombre, case when p_eliminar then 'Eliminado de la lista'
      when p_status is null or p_status = r.status then 'Comentario' else r.status || ' → ' || p_status end, nullif(btrim(p_nota), ''));
  return r.version + 1;
end $$;

-- p_id nulo crea un cilindro; con id modifica.
create function public.et_guardar_cilindro(p_token uuid, p_id bigint, p_version integer, p_grupo text, p_dientes integer,
  p_piezas integer, p_piezas_qc integer default 0, p_notas text default null, p_eliminar boolean default false, p_comentario text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_id bigint;
begin
  if p_id is null then
    insert into public.et_cilindros(grupo, dientes, piezas, piezas_qc, notas)
    values (p_grupo, p_dientes, p_piezas, coalesce(p_piezas_qc, 0), p_notas) returning id into v_id;
  else
    update public.et_cilindros set grupo = p_grupo, dientes = p_dientes, piezas = p_piezas, piezas_qc = coalesce(p_piezas_qc, 0),
      notas = p_notas, eliminado = coalesce(p_eliminar, false), version = version + 1, actualizado_en = now()
     where id = p_id and version = p_version returning id into v_id;
    if v_id is null then raise exception 'Otra persona modificó este cilindro. Vuelve a abrirlo.'; end if;
  end if;
  insert into public.et_historial(cilindro_id, usuario_id, firma, accion, nota)
  values (v_id, v_yo.id, v_yo.nombre, format('%s: %s piezas, %s quick change',
    case when p_id is null then 'Alta' when p_eliminar then 'Eliminado' else 'Cambio' end, p_piezas, coalesce(p_piezas_qc, 0)),
    nullif(btrim(p_comentario), ''));
  return v_id;
exception when unique_violation then raise exception 'Ya existe un cilindro con esos dientes en ese grupo.';
end $$;

-- ---------- Permisos ----------
revoke execute on function
  public.et_listar_listas(uuid), public.et_listar_renglones(uuid, text), public.et_listar_cilindros(uuid),
  public.et_ver_historial(uuid, bigint, bigint), public.et_alta_renglon(uuid, text, jsonb, text),
  public.et_cambiar_renglon(uuid, bigint, integer, text, text, boolean),
  public.et_guardar_cilindro(uuid, bigint, integer, text, integer, integer, integer, text, boolean, text)
from public, anon, authenticated;
grant execute on function
  public.et_listar_listas(uuid), public.et_listar_renglones(uuid, text), public.et_listar_cilindros(uuid),
  public.et_ver_historial(uuid, bigint, bigint), public.et_alta_renglon(uuid, text, jsonb, text),
  public.et_cambiar_renglon(uuid, bigint, integer, text, text, boolean),
  public.et_guardar_cilindro(uuid, bigint, integer, text, integer, integer, integer, text, boolean, text)
to anon, authenticated;

-- ---------- Copia desde "catalogos" (no borra nada) ----------
insert into public.et_listas(id, tipo, seccion, etiqueta, titulo, subtitulo, planta, hoja, orden, encabezados)
select split_part(id, ':', 2), case when id like 'cat:%' then 'suaje' else 'hoja' end,
  case when id like 'cat:%' then coalesce(datos->>'sec', 'suajes') end,
  datos->>'label', coalesce(datos->>'title', datos->>'titulo'), datos->>'sub', datos->>'plant', datos->>'sheet',
  (datos->>'orden')::integer, datos->'headers'
from public.catalogos where id like 'cat:%' or id like 'hoja:%';

insert into public.et_renglones(lista_id, posicion, numero, valores)
select split_part(c.id, ':', 2), x.pos, case when c.id like 'cat:%' then x.fila->>0 end, x.fila
from public.catalogos c, jsonb_array_elements(c.datos->'rows') with ordinality x(fila, pos)
where c.id like 'cat:%' or c.id like 'hoja:%';

-- La página agrega la columna "Tipo de cilindro" a Nilpeter/FA antes de "Observaciones".
do $$
declare i integer;
begin
  select x.pos - 1 into i from public.et_listas l, jsonb_array_elements_text(l.encabezados) with ordinality x(h, pos)
   where l.id = 'nilpeter-fa' and x.h = 'Observaciones'
     and not l.encabezados ? 'Tipo de cilindro';
  if i is not null then
    update public.et_listas set encabezados = jsonb_insert(encabezados, array[i::text], '"Tipo de cilindro"') where id = 'nilpeter-fa';
    update public.et_renglones set valores = jsonb_insert(valores, array[i::text], '""') where lista_id = 'nilpeter-fa';
  end if;
end $$;

insert into public.et_cilindros(grupo, dientes, piezas, notas, piezas_qc)
select x->>0, (x->>1)::integer, coalesce(nullif(x->>2,'')::integer, 0), x->>3, coalesce(nullif(x->>4,'')::integer, 0)
from public.catalogos c, jsonb_array_elements(c.datos) x where c.id = 'cilindros';
