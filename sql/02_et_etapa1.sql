-- Etapa 1 de la estructura nueva: usuarios, perfiles, sesiones, bitácora y folio.
-- Acceso propio (sin Supabase Authentication). No modifica las tablas actuales.
-- La página nunca lee estas tablas: todo pasa por las funciones de abajo.

create table public.et_usuarios (
  id bigint generated always as identity primary key,
  usuario text not null unique check (usuario ~ '^[a-z0-9]{3,40}$'),
  nombre text not null check (length(btrim(nombre)) between 3 and 80),
  perfil text not null check (perfil in ('administrador','compras','vendedor','ingenieria','consulta')),
  clave_hash text not null,
  activo boolean not null default true,
  intentos_fallidos integer not null default 0,
  bloqueado_hasta timestamptz,
  creado_en timestamptz not null default now(),
  actualizado_en timestamptz not null default now()
);

create table public.et_sesiones (
  token_hash bytea primary key,  -- nunca se guarda el token tal cual
  usuario_id bigint not null references public.et_usuarios(id) on delete cascade,
  expira_en timestamptz not null,
  creado_en timestamptz not null default now()
);
create index et_sesiones_usuario on public.et_sesiones(usuario_id);

create table public.et_auditoria (
  id bigint generated always as identity primary key,
  usuario_id bigint references public.et_usuarios(id),
  accion text not null,
  detalle jsonb not null default '{}'::jsonb,
  creado_en timestamptz not null default now()
);
create index et_auditoria_usuario on public.et_auditoria(usuario_id);

-- El folio lo entrega la base: dos personas nunca reciben el mismo.
create sequence public.et_folio_solicitud;

alter table public.et_usuarios enable row level security;
alter table public.et_sesiones enable row level security;
alter table public.et_auditoria enable row level security;
revoke all on public.et_usuarios, public.et_sesiones, public.et_auditoria from anon, authenticated;
revoke all on sequence public.et_folio_solicitud from anon, authenticated;

-- ---------- Funciones internas (la página no puede llamarlas) ----------

create function public.et_normalizar_usuario(p text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(translate(lower(coalesce(p,'')), 'áéíóúüñ', 'aeiouun'), '[^a-z0-9]', '', 'g')
$$;

-- Devuelve el usuario de la sesión; si se pasan perfiles, exige uno de ellos.
create function public.et_sesion(p_token uuid, p_perfiles text[] default null) returns public.et_usuarios
language plpgsql security definer set search_path = '' as $$
declare v public.et_usuarios;
begin
  select u.* into v from public.et_sesiones s join public.et_usuarios u on u.id = s.usuario_id
   where s.token_hash = extensions.digest(p_token::text, 'sha256') and s.expira_en > now() and u.activo;
  if not found then raise exception 'Sesión caducada. Inicia sesión nuevamente.'; end if;
  if p_perfiles is not null and not (v.perfil = any(p_perfiles)) then
    raise exception 'Tu perfil no permite esta operación.';
  end if;
  return v;
end $$;

create function public.et_validar_clave(p_clave text) returns void
language plpgsql immutable set search_path = '' as $$
begin
  if length(coalesce(p_clave,'')) < 4 or octet_length(p_clave) > 72 then
    raise exception 'La contraseña debe tener de 4 a 72 caracteres.';
  end if;
end $$;

create function public.et_siguiente_folio() returns text
language sql security definer set search_path = '' as $$
  select 'SOL-' || lpad(n::text, greatest(4, length(n::text)), '0')
    from (select nextval('public.et_folio_solicitud') n) s
$$;

-- Solo para crear al primer administrador, desde el SQL Editor.
create function public.et_crear_primer_admin(p_usuario text, p_nombre text, p_clave text) returns text
language plpgsql security definer set search_path = '' as $$
begin
  lock table public.et_usuarios in exclusive mode;
  if exists (select 1 from public.et_usuarios) then raise exception 'Ya existen usuarios; créalos desde la página.'; end if;
  perform public.et_validar_clave(p_clave);
  insert into public.et_usuarios(usuario, nombre, perfil, clave_hash)
  values (public.et_normalizar_usuario(p_usuario), btrim(p_nombre), 'administrador',
          extensions.crypt(p_clave, extensions.gen_salt('bf', 10)));
  return 'Administrador creado: ' || public.et_normalizar_usuario(p_usuario);
end $$;

-- ---------- Funciones que usa la página ----------

-- Los errores de acceso se devuelven (no se lanzan) para que el conteo de intentos se guarde.
create function public.et_login(p_usuario text, p_clave text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v public.et_usuarios; v_token uuid; v_ok boolean;
  v_error constant jsonb := jsonb_build_object('ok', false, 'error', 'Usuario o contraseña incorrectos, o cuenta bloqueada por 15 minutos.');
begin
  select * into v from public.et_usuarios
   where usuario = public.et_normalizar_usuario(p_usuario) and activo for update;
  if not found then
    perform extensions.crypt(coalesce(p_clave,''), extensions.gen_salt('bf', 10)); -- mismo tiempo de respuesta
    return v_error;
  end if;
  if v.bloqueado_hasta > now() then return v_error; end if;
  v_ok := extensions.crypt(coalesce(p_clave,''), v.clave_hash) = v.clave_hash;
  if not v_ok then
    update public.et_usuarios set
      intentos_fallidos = case when intentos_fallidos >= 4 then 0 else intentos_fallidos + 1 end,
      bloqueado_hasta = case when intentos_fallidos >= 4 then now() + interval '15 minutes' end
     where id = v.id;
    return v_error;
  end if;
  update public.et_usuarios set intentos_fallidos = 0, bloqueado_hasta = null where id = v.id;
  delete from public.et_sesiones where expira_en < now();
  v_token := gen_random_uuid();
  insert into public.et_sesiones(token_hash, usuario_id, expira_en)
  values (extensions.digest(v_token::text, 'sha256'), v.id, now() + interval '8 hours');
  return jsonb_build_object('ok', true, 'token', v_token,
    'usuario', jsonb_build_object('id', v.id, 'usuario', v.usuario, 'nombre', v.nombre, 'perfil', v.perfil));
end $$;

create function public.et_yo(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v public.et_usuarios := public.et_sesion(p_token);
begin
  return jsonb_build_object('id', v.id, 'usuario', v.usuario, 'nombre', v.nombre, 'perfil', v.perfil);
end $$;

create function public.et_cerrar_sesion(p_token uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.et_sesiones where token_hash = extensions.digest(p_token::text, 'sha256')
$$;

create function public.et_cambiar_clave(p_token uuid, p_actual text, p_nueva text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v public.et_usuarios := public.et_sesion(p_token);
begin
  if extensions.crypt(coalesce(p_actual,''), v.clave_hash) <> v.clave_hash then
    return jsonb_build_object('ok', false, 'error', 'La contraseña actual no es correcta.');
  end if;
  perform public.et_validar_clave(p_nueva);
  update public.et_usuarios set clave_hash = extensions.crypt(p_nueva, extensions.gen_salt('bf', 10)),
    actualizado_en = now() where id = v.id;
  delete from public.et_sesiones where usuario_id = v.id and token_hash <> extensions.digest(p_token::text, 'sha256');
  insert into public.et_auditoria(usuario_id, accion) values (v.id, 'cambiar_clave');
  return jsonb_build_object('ok', true);
end $$;

create function public.et_listar_usuarios(p_token uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.et_sesion(p_token, array['administrador']);
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'usuario', usuario, 'nombre', nombre,
    'perfil', perfil, 'activo', activo) order by nombre) from public.et_usuarios), '[]'::jsonb);
end $$;

-- p_id nulo crea; con id modifica. p_clave nula conserva la contraseña.
create function public.et_guardar_usuario(p_token uuid, p_id bigint, p_usuario text, p_nombre text,
  p_perfil text, p_activo boolean default true, p_clave text default null) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_yo public.et_usuarios := public.et_sesion(p_token, array['administrador']);
  v_usuario text := public.et_normalizar_usuario(p_usuario); v_id bigint;
begin
  -- Un solo cambio de usuarios a la vez: así nunca se queda sin administrador.
  perform pg_advisory_xact_lock(hashtext('et_usuarios'));
  perform public.et_sesion(p_token, array['administrador']);
  if p_clave is not null then perform public.et_validar_clave(p_clave); end if;
  if p_id is null then
    if p_clave is null then raise exception 'Escribe una contraseña para el usuario nuevo.'; end if;
    insert into public.et_usuarios(usuario, nombre, perfil, activo, clave_hash)
    values (v_usuario, btrim(p_nombre), p_perfil, coalesce(p_activo, true),
            extensions.crypt(p_clave, extensions.gen_salt('bf', 10)))
    returning id into v_id;
  else
    update public.et_usuarios set usuario = v_usuario, nombre = btrim(p_nombre), perfil = p_perfil,
      activo = coalesce(p_activo, true),
      clave_hash = case when p_clave is null then clave_hash else extensions.crypt(p_clave, extensions.gen_salt('bf', 10)) end,
      intentos_fallidos = 0, bloqueado_hasta = null, actualizado_en = now()
     where id = p_id returning id into v_id;
    if v_id is null then raise exception 'El usuario no existe.'; end if;
    if not exists (select 1 from public.et_usuarios where perfil = 'administrador' and activo) then
      raise exception 'Debe quedar al menos un administrador activo.';
    end if;
    if p_clave is not null or not coalesce(p_activo, true) then
      delete from public.et_sesiones where usuario_id = v_id;
    end if;
  end if;
  insert into public.et_auditoria(usuario_id, accion, detalle)
  values (v_yo.id, case when p_id is null then 'crear_usuario' else 'modificar_usuario' end,
    jsonb_build_object('id', v_id, 'usuario', v_usuario, 'perfil', p_perfil, 'activo', coalesce(p_activo, true),
      'cambio_clave', p_clave is not null));
  return v_id;
exception when unique_violation then raise exception 'Ya existe ese nombre de usuario.';
end $$;

-- ---------- Permisos ----------
revoke execute on function
  public.et_normalizar_usuario(text), public.et_sesion(uuid, text[]), public.et_validar_clave(text),
  public.et_siguiente_folio(), public.et_crear_primer_admin(text, text, text),
  public.et_login(text, text), public.et_yo(uuid), public.et_cerrar_sesion(uuid),
  public.et_cambiar_clave(uuid, text, text), public.et_listar_usuarios(uuid),
  public.et_guardar_usuario(uuid, bigint, text, text, text, boolean, text)
from public, anon, authenticated;

grant execute on function
  public.et_login(text, text), public.et_yo(uuid), public.et_cerrar_sesion(uuid),
  public.et_cambiar_clave(uuid, text, text), public.et_listar_usuarios(uuid),
  public.et_guardar_usuario(uuid, bigint, text, text, text, boolean, text)
to anon, authenticated;
