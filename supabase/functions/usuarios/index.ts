// Administración de usuarios. La llave service_role solo existe aquí, en el servidor.
import { createClient } from "npm:@supabase/supabase-js@2";

const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const responder = (cuerpo: unknown, status = 200) => new Response(JSON.stringify(cuerpo), { status, headers: { ...CORS, "Content-Type": "application/json" } });
const DOMINIO = "@usuarios.eticom.invalid";
const correoDe = (nombre: string) => nombre.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]/g, "") + DOMINIO;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const token = (req.headers.get("Authorization") || "").replace("Bearer ", "");
  const { data: { user } } = await sb.auth.getUser(token);
  if (!user?.email) return responder({ error: "Sesión no válida." }, 401);
  const { data: yo } = await sb.from("autorizados").select("*").eq("correo", user.email).maybeSingle();
  if (!yo) return responder({ error: "Cuenta no autorizada." }, 403);

  const b = await req.json().catch(() => ({}));
  const nombre = String(b.nombre || "").trim().slice(0, 60);
  const clave = String(b.clave || "");

  if (b.accion === "yo") return responder({ nombre: yo.nombre, es_admin: yo.es_admin });

  if (b.accion === "cambiar_usuario") {
    const correo = correoDe(nombre);
    if (correo.startsWith("@")) return responder({ error: "Escribe un nombre de usuario." }, 400);
    if (correo !== user.email) {
      const { error } = await sb.auth.admin.updateUserById(user.id, { email: correo, email_confirm: true });
      if (error) return responder({ error: "Ese usuario ya existe o no se puede usar." }, 400);
    }
    const { error } = await sb.from("autorizados").update({ correo, nombre }).eq("correo", user.email);
    if (error) return responder({ error: error.message }, 500);
    return responder({ ok: true, correo });
  }

  if (!yo.es_admin) return responder({ error: "Solo el administrador puede hacer esto." }, 403);

  if (b.accion === "listar") {
    const { data } = await sb.from("autorizados").select("correo,nombre,es_admin").order("nombre");
    return responder({ usuarios: data });
  }
  if (b.accion === "crear") {
    const correo = correoDe(nombre);
    if (correo.startsWith("@") || clave.length < 6) return responder({ error: "Falta el usuario o la contraseña tiene menos de 6 caracteres." }, 400);
    const { error } = await sb.auth.admin.createUser({ email: correo, password: clave, email_confirm: true });
    if (error) return responder({ error: "No se pudo crear: el usuario ya existe o la contraseña no es válida." }, 400);
    const { error: e2 } = await sb.from("autorizados").insert({ correo, nombre });
    if (e2) return responder({ error: e2.message }, 500);
    return responder({ ok: true });
  }

  // Acciones sobre otra persona (nunca sobre un administrador).
  const { data: otro } = await sb.from("autorizados").select("*").eq("correo", String(b.correo || "")).maybeSingle();
  if (!otro || otro.es_admin) return responder({ error: "Usuario no válido." }, 400);
  if (b.accion === "quitar") {
    await sb.from("autorizados").delete().eq("correo", otro.correo);
    return responder({ ok: true });
  }
  if (b.accion === "restablecer") {
    if (clave.length < 6) return responder({ error: "La contraseña necesita al menos 6 caracteres." }, 400);
    const { data } = await sb.auth.admin.listUsers({ perPage: 1000 });
    const u = data.users.find((x) => x.email === otro.correo);
    const { error } = u ? await sb.auth.admin.updateUserById(u.id, { password: clave }) : { error: true };
    return error ? responder({ error: "No se pudo cambiar la contraseña." }, 400) : responder({ ok: true });
  }
  return responder({ error: "Acción desconocida." }, 400);
});
