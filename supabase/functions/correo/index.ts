// Envía por Microsoft 365 la solicitud de cotización. Las credenciales solo existen como secretos en el servidor.
// Los destinatarios salen de los catálogos guardados, nunca de lo que mande el navegador.
import { createClient } from "npm:@supabase/supabase-js@2";
import { encodeBase64 } from "jsr:@std/encoding/base64";

const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const responder = (cuerpo: unknown, status = 200) => new Response(JSON.stringify(cuerpo), { status, headers: { ...CORS, "Content-Type": "application/json" } });
const esc = (t: unknown) => String(t ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
// Microsoft acepta adjuntos directos hasta unos 3 MB; lo que pase de ahí va como enlace temporal
const LIMITE = 2_500_000;
const LISTAS: Record<string, string> = { "flexo-mx": "Flexo México", "flexo-mty": "Flexo MTY", "nilpeter-fa": "Nilpeter / FA", "mo": "MO" };

type Doc = Record<string, any>;
type Adjunto = { nombre: string; base64: string };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const token = (req.headers.get("Authorization") || "").replace("Bearer ", "");
  const { data: { user } } = await sb.auth.getUser(token);
  if (!user?.email) return responder({ error: "Sesión no válida." }, 401);
  const { data: yo } = await sb.from("autorizados").select("correo").eq("correo", user.email).maybeSingle();
  if (!yo) return responder({ error: "Cuenta no autorizada." }, 403);

  const tenant = Deno.env.get("MS_TENANT_ID"), app = Deno.env.get("MS_CLIENT_ID"), secreto = Deno.env.get("MS_CLIENT_SECRET"), remitente = Deno.env.get("MS_REMITENTE");
  if (!tenant || !app || !secreto || !remitente) return responder({ configurado: false });

  const b = await req.json().catch(() => ({}));
  const folio = String(b.folio || "");
  if (!/^SOL-\d+$/.test(folio)) return responder({ error: "Solicitud no válida." }, 400);
  const { data: fila } = await sb.from("documentos").select("datos").eq("coleccion", "solicitudes").eq("id", folio).maybeSingle();
  const r = fila?.datos as Doc | undefined;
  const esPedido = b.tipo === "pedido";
  if (!r || r.status !== (esPedido ? "Cotización recibida" : "En cotización")) return responder({ error: "La solicitud no está en el paso que permite este envío." }, 400);

  const catalogo = async (coleccion: string) => {
    const { data } = await sb.from("documentos").select("datos").eq("coleccion", coleccion);
    return (data || []).map((x) => x.datos as Doc).filter((x) => x.activo !== false);
  };
  const [ingenieria, proveedores, vendedores] = await Promise.all([catalogo("destinatarios"), catalogo("proveedores"), catalogo("vendedores")]);

  // Solicitud de pedido: solo al proveedor cuya cotización se confirmó
  if (esPedido) {
    const elegida = ((r.cots || []) as Doc[]).find((c) => c.elegida);
    if (!elegida || elegida.prov !== b.prov || typeof b.pedido !== "string" || b.pedido.length > 1_000_000) return responder({ error: "Falta confirmar el precio." }, 400);
  }

  // Adjuntos: el trazo que dibuja la página y los documentos de esta solicitud
  const adjuntos: Adjunto[] = [], enlaces: { nombre: string; url: string }[] = [];
  let peso = 0;
  if (typeof b.trazo === "string" && b.trazo.length < 1_000_000) {
    adjuntos.push({ nombre: `ETICOM_Trazo_${folio}.pdf`, base64: b.trazo });
    peso += b.trazo.length * 0.75;
  }
  for (const a of (r.archivos || []) as Doc[]) {
    if (!String(a.ruta).startsWith(`solicitudes/${folio}/`)) continue;
    const { data: archivo, error } = await sb.storage.from("fichas").download(a.ruta);
    if (error || !archivo) return responder({ error: `No se pudo leer el adjunto ${a.nombre}.` }, 500);
    if (peso + archivo.size <= LIMITE) {
      adjuntos.push({ nombre: a.nombre, base64: encodeBase64(new Uint8Array(await archivo.arrayBuffer())) });
      peso += archivo.size;
    } else {
      const { data } = await sb.storage.from("fichas").createSignedUrl(a.ruta, 7 * 86400, { download: a.nombre });
      if (!data) return responder({ error: `No se pudo crear el enlace de ${a.nombre}.` }, 500);
      enlaces.push({ nombre: a.nombre, url: data.signedUrl });
    }
  }

  // Especificaciones técnicas: sin cliente ni vendedor
  const filas: [string, unknown][] = [["Folio", folio], ["Lista", LISTAS[r.cat] || r.cat], ["Sistema", r.sistema], ["Medida (eje x desarrollo)", `${r.eje} x ${r.des} mm`], ["Forma", r.forma], ["Esquinas", r.esq], ["Flecha", r.flecha],
    ["Nivel de corte", r.nivel], ["Material", r.material], ["Cavidades eje x desarrollo", `${r.cavEje} x ${r.cavDes}`], ["Dientes", r.dientes], ["Separación al eje", r.sepEje != null ? `${r.sepEje} mm` : ""], ["Separación al desarrollo", r.sep != null ? `${r.sep} mm` : ""], ["Notas", r.notas]];
  const html = `<p>Buen día:</p><p>Solicitamos la cotización del siguiente suaje.</p>
<table cellpadding="6" style="border-collapse:collapse;font-family:Arial,sans-serif;font-size:14px">${filas.filter(([, v]) => v).map(([k, v]) => `<tr><td style="border:1px solid #ccc"><b>${esc(k)}</b></td><td style="border:1px solid #ccc">${esc(v)}</td></tr>`).join("")}</table>
${enlaces.length ? `<p>Documentos (los enlaces caducan en 7 días):</p><ul>${enlaces.map((e) => `<li><a href="${esc(e.url)}">${esc(e.nombre)}</a></li>`).join("")}</ul>` : ""}
<p>Gracias.<br>ETICOM S.A. de C.V.</p>`;

  const rt = await fetch(`https://login.microsoftonline.com/${tenant}/oauth2/v2.0/token`, { method: "POST", body: new URLSearchParams({ client_id: app, client_secret: secreto, scope: "https://graph.microsoft.com/.default", grant_type: "client_credentials" }) });
  const acceso = (await rt.json().catch(() => ({}))).access_token;
  if (!acceso) return responder({ error: "Microsoft 365 rechazó las credenciales. Avisa a Sistemas." }, 502);

  const enviados: string[] = [], sinCorreo: string[] = [], errores: string[] = [];
  const enviar = async (quien: string, correos: string[], asunto: string, cuerpo: string, archivos: Adjunto[]) => {
    if (!correos.length) { sinCorreo.push(quien); return; }
    const res = await fetch(`https://graph.microsoft.com/v1.0/users/${encodeURIComponent(remitente)}/sendMail`, {
      method: "POST",
      headers: { Authorization: `Bearer ${acceso}`, "Content-Type": "application/json" },
      body: JSON.stringify({ saveToSentItems: true, message: { subject: asunto, body: { contentType: "HTML", content: cuerpo },
        toRecipients: correos.map((address) => ({ emailAddress: { address } })),
        attachments: archivos.map((a) => ({ "@odata.type": "#microsoft.graph.fileAttachment", name: a.nombre, contentBytes: a.base64 })) } }),
    });
    (res.ok ? enviados : errores).push(quien);
  };

  if (esPedido) {
    const c = ((r.cots || []) as Doc[]).find((x) => x.elegida)!, no = "PED-" + folio.slice(4);
    await enviar(c.prov, proveedores.find((p) => p.nombre === c.prov)?.correos || [], `Solicitud de pedido ${no} · Suaje ${r.eje} x ${r.des} mm`,
      `<p>Buen día:</p><p>Adjuntamos la solicitud de pedido ${esc(no)} (${esc(folio)}) por ${esc(c.precio)} ${esc(c.moneda)}. Favor de confirmar de recibido.</p>${enlaces.map((e) => `<p><a href="${esc(e.url)}">${esc(e.nombre)}</a></p>`).join("")}<p>Gracias.<br>ETICOM S.A. de C.V.</p>`,
      [{ nombre: `ETICOM_Solicitud_de_pedido_${no}.pdf`, base64: b.pedido }, ...adjuntos]);
    return responder({ configurado: true, enviados, sinCorreo, errores });
  }

  const asunto = `Solicitud de cotización ${folio} · Suaje ${r.eje} x ${r.des} mm`;
  await enviar("Ingeniería", [...new Set(ingenieria.flatMap((p) => p.correos || []))] as string[], asunto, html, adjuntos);
  // Un correo por proveedor para que no se vean entre ellos
  for (const nombre of (r.proveedores || []) as string[]) await enviar(nombre, proveedores.find((p) => p.nombre === nombre)?.correos || [], asunto, html, adjuntos);
  if (r.vendedor) await enviar(r.vendedor, vendedores.find((p) => p.nombre === r.vendedor)?.correos || [], "Cotización de tu suaje solicitada", "<p>Se ha solicitado la cotización de tu suaje.</p>", []);

  return responder({ configurado: true, enviados, sinCorreo, errores });
});
