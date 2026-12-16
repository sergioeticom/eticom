-- Etapa 3 de la estructura nueva: solicitudes de suaje.
-- Requiere 02 y 03. No modifica las tablas actuales.
-- Crean: administrador, compras, vendedor, ingeniería. Modifican y cambian estatus: administrador y compras.
-- Consultan: todos. "version" evita que una persona pise los cambios de otra.

create table public.et_solicitudes (
  id bigint generated always as identity primary key,
  folio text not null unique default public.et_siguiente_folio(),
  status text not null default 'En cotización' check (status in ('En cotización','Cotización recibida','Pedido enviado',
    'Trabajando herramental','En tránsito','Disponible','Cancelada')),
  motivo text, lista text not null, sistema text check (sistema in ('Flexográfico','Digital')),
  eje numeric check (eje > 0), des numeric check (des > 0), forma text, esquinas text,
  flecha text check (flecha in ('7','10','11','13','14','16')), nivel text check (nivel in ('Medio','Completo')),
  material_id bigint references public.et_materiales(id), material text,
  cav_eje integer check (cav_eje > 0), cav_des integer check (cav_des > 0), dientes integer check (dientes > 0),
  sep numeric, sep_eje numeric,
  cliente text, vendedor_id bigint references public.et_vendedores(id), vendedor text,
  notas text, producto text, responsable text, suplente text, paso text, envio text, existente text, trazo jsonb,
  promesa date,
  pedido_no text, pedido_en timestamptz,
  correo_en timestamptz, correo_a text[],
  lista_registro text, numero_registro text, recibido_en timestamptz,
  version integer not null default 1,
  creado_por bigint references public.et_usuarios(id),
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.et_solicitud_proveedores (
  solicitud_id bigint not null references public.et_solicitudes(id),
  proveedor text not null,
  proveedor_id bigint references public.et_proveedores(id),
  primary key (solicitud_id, proveedor)
);

create table public.et_cotizaciones (
  id bigint generated always as identity primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  proveedor text, precio numeric check (precio > 0), moneda text not null default 'USD' check (moneda in ('USD','MXN')),
  entrega date, nota text, elegida boolean not null default false,
  creado_en timestamptz not null default now()
);
create unique index et_cotizaciones_una_elegida on public.et_cotizaciones (solicitud_id) where elegida;

create table public.et_guias (
  id bigint generated always as identity primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  numero text not null check (length(btrim(numero)) > 0), paqueteria text, tramo text, estado text,
  creado_en timestamptz not null default now(), estado_en timestamptz
);

create table public.et_archivos (
  id bigint generated always as identity primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  clase text not null check (clase in ('adjunto','correo')),
  nombre text not null, ruta text not null,
  usuario_id bigint references public.et_usuarios(id),
  creado_en timestamptz not null default now()
);

create table public.et_movimientos (
  id bigint generated always as identity primary key,
  solicitud_id bigint not null references public.et_solicitudes(id),
  usuario_id bigint references public.et_usuarios(id),
  firma text, accion text not null, nota text,
  creado_en timestamptz not null default now()
);

create index et_cotizaciones_sol on public.et_cotizaciones(solicitud_id);
create index et_guias_sol on public.et_guias(solicitud_id);
create index et_archivos_sol on public.et_archivos(solicitud_id);
create index et_movimientos_sol on public.et_movimientos(solicitud_id);

alter table public.et_solicitudes enable row level security;
alter table public.et_solicitud_proveedores enable row level security;
alter table public.et_cotizaciones enable row level security;
alter table public.et_guias enable row level security;
alter table public.et_archivos enable row level security;
alter table public.et_movimientos enable row level security;
revoke all on public.et_solicitudes, public.et_solicitud_proveedores, public.et_cotizaciones,
  public.et_guias, public.et_archivos, public.et_movimientos from anon, authenticated;

-- ---------- Interna: valida la versión, aplica el cambio de estatus y anota el movimiento ----------
create function public.et_avanzar(p_id bigint, p_version integer, p_usuario public.et_usuarios,
  p_status text, p_accion text, p_nota text) returns integer
language plpgsql security definer set search_path = '' as $$
declare v public.et_solicitudes;
begin
  select * into v from public.et_solicitudes where id = p_id for update;
  if not found then raise exception 'La solicitud no existe.'; end if;
  if v.version is distinct from p_version then
    raise exception 'Otra persona modificó esta solicitud. Vuelve a abrirla e intenta de nuevo.';
  end if;
  if v.status in ('Disponible','Cancelada') then raise exception 'La solicitud ya está cerrada.'; end if;
  update public.et_solicitudes set status = coalesce(p_status, status), version = version + 1, actualizado_en = now()
   where id = p_id;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion, nota)
  values (p_id, p_usuario.id, p_usuario.nombre, p_accion, nullif(btrim(p_nota), ''));
  return v.version + 1;
end $$;

-- ---------- Consultar ----------
create function public.et_listar_solicitudes(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token);
  return coalesce((select jsonb_agg(to_jsonb(s) || jsonb_build_object(
    'proveedores', coalesce((select jsonb_agg(p.proveedor order by p.proveedor) from public.et_solicitud_proveedores p where p.solicitud_id = s.id), '[]'),
    'cotizaciones', coalesce((select jsonb_agg(to_jsonb(c) order by c.id) from public.et_cotizaciones c where c.solicitud_id = s.id), '[]'),
    'guias', coalesce((select jsonb_agg(to_jsonb(g) order by g.id) from public.et_guias g where g.solicitud_id = s.id), '[]'),
    'archivos', coalesce((select jsonb_agg(to_jsonb(a) order by a.id) from public.et_archivos a where a.solicitud_id = s.id), '[]'),
    'movimientos', coalesce((select jsonb_agg(to_jsonb(m) order by m.creado_en, m.id) from public.et_movimientos m where m.solicitud_id = s.id), '[]')
  ) order by s.id) from public.et_solicitudes s), '[]');
end $$;

-- ---------- Crear ----------
create function public.et_crear_solicitud(p_token uuid, p_datos jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras','vendedor','ingenieria']);
  d jsonb := p_datos; v_id bigint; v_folio text; c text;
begin
  foreach c in array array['cat','sistema','eje','des','forma','esq','flecha','nivel','material','cavEje','cavDes','dientes','sepEje'] loop
    if coalesce(btrim(d->>c), '') = '' then raise exception 'Falta capturar: %', c; end if;
  end loop;
  if jsonb_typeof(d->'proveedores') is distinct from 'array' or jsonb_array_length(d->'proveedores') = 0 then
    raise exception 'Elige al menos un proveedor.';
  end if;
  insert into public.et_solicitudes(motivo, lista, sistema, eje, des, forma, esquinas, flecha, nivel, material_id, material,
    cav_eje, cav_des, dientes, sep, sep_eje, cliente, vendedor_id, vendedor, notas, creado_por)
  values ('Nuevo', d->>'cat', d->>'sistema', replace(d->>'eje', ',', '.')::numeric, replace(d->>'des', ',', '.')::numeric,
    d->>'forma', d->>'esq', d->>'flecha', d->>'nivel',
    (select id from public.et_materiales where lower(nombre) = lower(d->>'material')), d->>'material',
    (d->>'cavEje')::integer, (d->>'cavDes')::integer, (d->>'dientes')::integer,
    nullif(d->>'sep', '')::numeric, nullif(d->>'sepEje', '')::numeric, d->>'cliente',
    (select id from public.et_vendedores where lower(nombre) = lower(d->>'vendedor')), nullif(d->>'vendedor', ''),
    d->>'notas', v_yo.id)
  returning id, folio into v_id, v_folio;
  insert into public.et_solicitud_proveedores(solicitud_id, proveedor, proveedor_id)
  select v_id, n, (select id from public.et_proveedores where lower(nombre) = lower(n))
    from (select distinct jsonb_array_elements_text(d->'proveedores') n) x;
  insert into public.et_movimientos(solicitud_id, usuario_id, firma, accion)
  values (v_id, v_yo.id, v_yo.nombre, 'Solicitud de cotización creada');
  return jsonb_build_object('id', v_id, 'folio', v_folio, 'version', 1);
end $$;

-- ---------- Modificar (administrador y compras). Todas devuelven la versión nueva ----------
create function public.et_cambiar_estatus(p_token uuid, p_id bigint, p_version integer, p_status text, p_accion text, p_nota text default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']);
begin
  -- Pedido y entrada tienen su propia función, con sus requisitos.
  if p_status in ('Pedido enviado','Disponible') then raise exception 'Usa el registro de pedido o de entrada.'; end if;
  if p_status = 'Cancelada' and coalesce(btrim(p_nota), '') = '' then raise exception 'Escribe el motivo de la cancelación.'; end if;
  return public.et_avanzar(p_id, p_version, v_yo, p_status, coalesce(nullif(btrim(p_accion), ''), p_status, 'Comentario'), p_nota);
end $$;

-- p_cotizacion nulo agrega; con id modifica. p_elegir confirma el precio.
create function public.et_guardar_cotizacion(p_token uuid, p_id bigint, p_version integer, p_cotizacion bigint,
  p_proveedor text, p_precio numeric, p_moneda text, p_entrega date default null, p_nota text default null, p_elegir boolean default false)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_nueva integer; v_cot bigint;
begin
  if p_elegir and (coalesce(btrim(p_proveedor), '') = '' or p_precio is null) then
    raise exception 'Para confirmar captura el proveedor y el precio.';
  end if;
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'Cotización recibida',
    case when p_elegir then format('Precio confirmado: %s %s (%s)', p_precio, p_moneda, p_proveedor) else 'Cotización capturada' end, null);
  if p_elegir then update public.et_cotizaciones set elegida = false where solicitud_id = p_id; end if;
  if p_cotizacion is null then
    insert into public.et_cotizaciones(solicitud_id, proveedor, precio, moneda, entrega, nota, elegida)
    values (p_id, p_proveedor, p_precio, coalesce(p_moneda, 'USD'), p_entrega, p_nota, coalesce(p_elegir, false));
  else
    update public.et_cotizaciones set proveedor = p_proveedor, precio = p_precio, moneda = coalesce(p_moneda, 'USD'),
      entrega = p_entrega, nota = coalesce(p_nota, nota), elegida = coalesce(p_elegir, false)
     where id = p_cotizacion and solicitud_id = p_id returning id into v_cot;
    if v_cot is null then raise exception 'La cotización no existe.'; end if;
  end if;
  return v_nueva;
end $$;

-- p_guia nulo agrega; con id actualiza su estado.
create function public.et_guardar_guia(p_token uuid, p_id bigint, p_version integer, p_guia bigint,
  p_numero text default null, p_paqueteria text default null, p_tramo text default null, p_estado text default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_nueva integer; v_num text;
begin
  if p_guia is null then
    v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'En tránsito', format('Guía %s %s', p_paqueteria, p_numero), null);
    insert into public.et_guias(solicitud_id, numero, paqueteria, tramo, estado) values (p_id, btrim(p_numero), p_paqueteria, p_tramo, p_estado);
  else
    update public.et_guias set estado = p_estado, estado_en = now() where id = p_guia and solicitud_id = p_id returning numero into v_num;
    if v_num is null then raise exception 'La guía no existe.'; end if;
    v_nueva := public.et_avanzar(p_id, p_version, v_yo, null, format('Guía %s: %s', v_num, p_estado), null);
  end if;
  return v_nueva;
end $$;

create function public.et_registrar_pedido(p_token uuid, p_id bigint, p_version integer, p_nota text default null)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_nueva integer; v_prov text; v_no text;
begin
  select proveedor into v_prov from public.et_cotizaciones where solicitud_id = p_id and elegida;
  if v_prov is null then raise exception 'Primero confirma el precio de una cotización.'; end if;
  select 'PED-' || substr(folio, 5) into v_no from public.et_solicitudes where id = p_id;
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'Pedido enviado', format('Pedido %s enviado a %s', v_no, v_prov), p_nota);
  update public.et_solicitudes set pedido_no = v_no, pedido_en = now() where id = p_id;
  return v_nueva;
end $$;

create function public.et_registrar_entrada(p_token uuid, p_id bigint, p_version integer, p_lista text, p_numero text)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_nueva integer;
begin
  if coalesce(btrim(p_lista), '') = '' or coalesce(btrim(p_numero), '') = '' then raise exception 'Falta la lista o el número.'; end if;
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, 'Disponible', format('Entrada a Eticom: %s No. %s', p_lista, p_numero), null);
  update public.et_solicitudes set lista_registro = p_lista, numero_registro = p_numero, recibido_en = now() where id = p_id;
  return v_nueva;
end $$;

create function public.et_agregar_archivo(p_token uuid, p_id bigint, p_version integer, p_clase text, p_nombre text, p_ruta text)
returns integer language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador','compras']); v_nueva integer;
begin
  v_nueva := public.et_avanzar(p_id, p_version, v_yo, null, 'Documento adjunto: ' || p_nombre, null);
  insert into public.et_archivos(solicitud_id, clase, nombre, ruta, usuario_id) values (p_id, p_clase, p_nombre, p_ruta, v_yo.id);
  return v_nueva;
end $$;

-- ---------- Permisos ----------
revoke execute on function
  public.et_avanzar(bigint, integer, public.et_usuarios, text, text, text),
  public.et_listar_solicitudes(uuid), public.et_crear_solicitud(uuid, jsonb),
  public.et_cambiar_estatus(uuid, bigint, integer, text, text, text),
  public.et_guardar_cotizacion(uuid, bigint, integer, bigint, text, numeric, text, date, text, boolean),
  public.et_guardar_guia(uuid, bigint, integer, bigint, text, text, text, text),
  public.et_registrar_pedido(uuid, bigint, integer, text),
  public.et_registrar_entrada(uuid, bigint, integer, text, text),
  public.et_agregar_archivo(uuid, bigint, integer, text, text, text)
from public, anon, authenticated;
grant execute on function
  public.et_listar_solicitudes(uuid), public.et_crear_solicitud(uuid, jsonb),
  public.et_cambiar_estatus(uuid, bigint, integer, text, text, text),
  public.et_guardar_cotizacion(uuid, bigint, integer, bigint, text, numeric, text, date, text, boolean),
  public.et_guardar_guia(uuid, bigint, integer, bigint, text, text, text, text),
  public.et_registrar_pedido(uuid, bigint, integer, text),
  public.et_registrar_entrada(uuid, bigint, integer, text, text),
  public.et_agregar_archivo(uuid, bigint, integer, text, text, text)
to anon, authenticated;

-- ---------- Copia de las solicitudes actuales (no borra nada; no duplica folios) ----------
do $$
declare r record; d jsonb; v_id bigint;
begin
  for r in select id, datos from public.documentos where coleccion = 'solicitudes' order by id loop
    d := r.datos;
    insert into public.et_solicitudes(folio, status, motivo, lista, sistema, eje, des, forma, esquinas, flecha, nivel,
      material_id, material, cav_eje, cav_des, dientes, sep, sep_eje, cliente, vendedor_id, vendedor, notas, producto,
      responsable, suplente, paso, envio, existente, trazo, promesa, creado_en, actualizado_en)
    values (r.id,
      case d->>'status' when 'Cotizada' then 'Cotización recibida' when 'Compra aprobada' then 'Pedido enviado'
        when 'Recibida' then 'En tránsito' when 'Registrada en lista' then 'Disponible' else d->>'status' end,
      d->>'motivo', d->>'cat', nullif(d->>'sistema',''), nullif(d->>'eje','')::numeric, nullif(d->>'des','')::numeric,
      d->>'forma', d->>'esq', nullif(d->>'flecha',''), nullif(d->>'nivel',''),
      (select id from public.et_materiales where lower(nombre) = lower(d->>'material')), d->>'material',
      nullif(d->>'cavEje','')::integer, nullif(d->>'cavDes','')::integer, nullif(d->>'dientes','')::integer,
      nullif(d->>'sep','')::numeric, nullif(d->>'sepEje','')::numeric, d->>'cliente',
      (select id from public.et_vendedores where lower(nombre) = lower(d->>'vendedor')), d->>'vendedor',
      d->>'notas', d->>'producto', d->>'responsable', d->>'suplente', d->>'paso', d->>'envio', d->>'existente',
      nullif(d->'trazo', 'null'::jsonb), nullif(d->>'promesa','')::date,
      to_timestamp((d->>'created')::numeric / 1000), now())
    on conflict (folio) do nothing returning id into v_id;
    continue when v_id is null;

    insert into public.et_solicitud_proveedores(solicitud_id, proveedor, proveedor_id)
    select v_id, n, (select id from public.et_proveedores where lower(nombre) = lower(n))
      from (select distinct jsonb_array_elements_text(
        coalesce(d->'proveedores', jsonb_build_array(d->>'proveedor'))) n) x where n <> '';
    insert into public.et_cotizaciones(solicitud_id, proveedor, precio, moneda, entrega, nota)
    select v_id, c->>'prov', nullif(replace(c->>'precio', ',', ''),'')::numeric, coalesce(c->>'moneda','USD'),
      nullif(c->>'entrega','')::date, c->>'nota' from jsonb_array_elements(coalesce(d->'cots','[]')) c;
    insert into public.et_guias(solicitud_id, numero, paqueteria, tramo, estado, creado_en)
    select v_id, g->>'num', g->>'carrier', g->>'tramo', g->>'estado', to_timestamp((g->>'t')::numeric / 1000)
      from jsonb_array_elements(coalesce(d->'guias','[]')) g;
    insert into public.et_archivos(solicitud_id, clase, nombre, ruta)
    select v_id, 'adjunto', a->>'nombre', a->>'ruta' from jsonb_array_elements(coalesce(d->'archivos','[]')) a
    union all
    select v_id, 'correo', a->>'nombre', a->>'ruta' from jsonb_array_elements(coalesce(d->'correos','[]')) a;
    insert into public.et_movimientos(solicitud_id, firma, accion, nota, creado_en)
    select v_id, l->>'firma', l->>'a', nullif(l->>'n',''), to_timestamp((l->>'t')::numeric / 1000)
      from jsonb_array_elements(coalesce(d->'log','[]')) l;
  end loop;

  perform setval('public.et_folio_solicitud',
    greatest(1, coalesce((select max(substr(folio, 5)::bigint) from public.et_solicitudes), 0)),
    exists (select 1 from public.et_solicitudes));
end $$;
