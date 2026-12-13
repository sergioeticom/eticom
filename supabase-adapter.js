// Conecta la herramienta con Supabase. Imita las funciones que usaba el artefacto
// (base de datos y descargas) para no tener que cambiar la pantalla.
{
  const cfg = window.ETICOM_CONFIG;
  const sb = window.supabase?.createClient(cfg.url, cfg.llave);

  // El usuario se escribe como nombre ("S. Ramírez"); por dentro Supabase necesita un correo.
  // Misma regla que en supabase/functions/usuarios.
  const correoDe = t => t.includes("@") ? t.trim() : t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]/g, "") + "@usuarios.eticom.invalid";

  // ---------- Inicio de sesión ----------
  // La pantalla de acceso solo oculta la herramienta; quien protege los datos son las reglas de Supabase.
  let entrar;
  const sesion = new Promise(ok => (entrar = ok));
  const caja = document.createElement("div");
  caja.style.cssText = "position:fixed;inset:0;z-index:20;background:var(--surface);display:flex;align-items:center;justify-content:center;padding:16px";
  caja.innerHTML = `<form class="form" style="width:min(360px,100%);grid-template-columns:1fr">
    <div class="brand"><h1><img src="img/logo-eticom.jpg" alt="ETICOM S.A. de C.V. · Etiquetas y Empaque Flexible" style="display:block;width:330px;max-width:100%;height:auto;background:#fff"></h1><p>Acceso con usuario autorizado</p></div>
    <label>Usuario<input name="correo" autocomplete="username" required></label>
    <label>Contraseña<input name="clave" type="password" autocomplete="current-password" required></label>
    <button class="btn p">Entrar</button><p class="err"></p></form>`;
  document.body.appendChild(caja);
  const forma = caja.querySelector("form"), aviso = caja.querySelector(".err");

  async function admitir() {
    const { data, error } = await sb.from("catalogos").select("id").limit(1);
    if (error || !data.length) {
      await sb.auth.signOut();
      aviso.textContent = "Esta cuenta no está autorizada.";
      return;
    }
    caja.remove();
    const salir = document.createElement("button");
    salir.className = "btn s";
    salir.textContent = "Salir";
    salir.onclick = async () => { await sb.auth.signOut(); location.reload(); };
    const acciones = document.createElement("div");
    acciones.style.cssText = "display:flex;gap:8px;flex-wrap:wrap";
    document.querySelector("header.top").appendChild(acciones);
    const boton = (texto, alClic) => {
      const b = document.createElement("button");
      b.className = "btn s";
      b.textContent = texto;
      b.onclick = alClic;
      acciones.appendChild(b);
    };
    let yo = null;
    try { yo = await funcion({ accion: "yo" }); } catch (e) { console.warn(e.message); }
    if (yo?.nombre) window.eticomUsuario = yo.nombre;
    if (yo?.es_admin) boton("Usuarios", abrirUsuarios);
    if (yo) boton("Mi cuenta", () => abrirCuenta(yo));
    acciones.appendChild(salir);
    entrar();
  }
  // ---------- Mi cuenta y usuarios ----------
  async function funcion(cuerpo) {
    const { data, error } = await sb.functions.invoke("usuarios", { body: cuerpo });
    if (error) {
      const detalle = await error.context?.json?.().catch(() => null);
      throw new Error(detalle?.error || "No se pudo completar la operación.");
    }
    return data;
  }
  const h = t => String(t ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  function ventana(titulo, html) {
    const d = document.createElement("dialog");
    d.innerHTML = `<div class="dh"><h3>${h(titulo)}</h3><button aria-label="Cerrar">×</button></div><div class="db">${html}<p class="err"></p></div>`;
    document.body.appendChild(d);
    d.querySelector(".dh button").onclick = () => d.close();
    d.onclose = () => d.remove();
    d.showModal();
    return d;
  }
  // Ejecuta una operación y muestra el resultado o el error dentro de la ventana.
  async function intentar(d, tarea) {
    const p = d.querySelector(".err");
    p.textContent = "Un momento…";
    try { p.textContent = (await tarea()) || ""; }
    catch (e) { p.textContent = e.message; }
  }
  const campoClave = (nombre, texto) => `<label>${texto}<input name="${nombre}" type="password" autocomplete="new-password" minlength="6" required></label>`;

  function abrirCuenta(yo) {
    const d = ventana("Mi cuenta", `
      <form class="form" data-f="usuario"><div class="sec-t">Nombre de usuario</div>
        <label class="w">Usuario<input name="nombre" maxlength="60" value="${h(yo.nombre)}" required></label>
        <button class="btn p">Cambiar usuario</button></form>
      <form class="form" data-f="clave" style="margin-top:18px"><div class="sec-t">Contraseña</div>
        ${campoClave("a", "Nueva contraseña (mínimo 6)")}${campoClave("b", "Repetir contraseña")}
        <button class="btn p">Cambiar contraseña</button></form>`);
    d.querySelector('[data-f="usuario"]').onsubmit = e => {
      e.preventDefault();
      intentar(d, async () => {
        const nombre = e.target.nombre.value.trim();
        await funcion({ accion: "cambiar_usuario", nombre });
        await sb.auth.refreshSession();
        yo.nombre = nombre;
        window.eticomUsuario = nombre;
        return `Listo. Desde ahora entras como "${nombre}".`;
      });
    };
    d.querySelector('[data-f="clave"]').onsubmit = e => {
      e.preventDefault();
      const f = e.target;
      intentar(d, async () => {
        if (f.a.value !== f.b.value) return "Las contraseñas no coinciden.";
        const { error } = await sb.auth.updateUser({ password: f.a.value });
        if (error) return "No se pudo cambiar. Usa una contraseña distinta, de 6 caracteres o más.";
        f.reset();
        return "Contraseña actualizada.";
      });
    };
  }

  function abrirUsuarios() {
    const d = ventana("Usuarios", `
      <div data-lista></div>
      <form class="form" style="margin-top:18px"><div class="sec-t">Nuevo usuario</div>
        <label>Usuario<input name="nombre" maxlength="60" autocomplete="off" required placeholder="Ej. M. López"></label>
        ${campoClave("clave", "Contraseña temporal (mínimo 6)")}
        <button class="btn p">Crear usuario</button></form>`);
    const lista = d.querySelector("[data-lista]");
    const pintar = async () => {
      const { usuarios } = await funcion({ accion: "listar" });
      lista.innerHTML = usuarios.map(u => `<div class="guia"><b>${h(u.nombre || u.correo)}</b><small style="margin-right:auto">${u.es_admin ? "Administrador" : "Usuario"}</small>${u.es_admin ? "" : `<button type="button" class="btn s" data-acc="restablecer" data-correo="${h(u.correo)}">Nueva contraseña</button><button type="button" class="btn s" data-acc="quitar" data-correo="${h(u.correo)}">Quitar acceso</button>`}</div>`).join("");
    };
    const form = d.querySelector("form");
    form.onsubmit = e => {
      e.preventDefault();
      intentar(d, async () => {
        await funcion({ accion: "crear", nombre: form.nombre.value, clave: form.clave.value });
        form.reset();
        await pintar();
        return "Usuario creado.";
      });
    };
    lista.onclick = e => {
      const b = e.target.closest("[data-acc]");
      if (!b) return;
      const { acc, correo } = b.dataset;
      // Se confirma con un segundo clic en el mismo botón.
      if (acc === "quitar" && !b.dataset.ok) { b.dataset.ok = 1; b.textContent = "¿Confirmar?"; return; }
      if (acc === "restablecer" && !b.previousElementSibling?.matches("input")) {
        b.insertAdjacentHTML("beforebegin", `<input type="password" autocomplete="new-password" placeholder="Nueva contraseña" aria-label="Nueva contraseña">`);
        return;
      }
      intentar(d, async () => {
        await funcion({ accion: acc, correo, clave: b.previousElementSibling?.value });
        await pintar();
        return "Listo.";
      });
    };
    intentar(d, pintar);
  }

  forma.onsubmit = async e => {
    e.preventDefault();
    aviso.textContent = "";
    const { error } = await sb.auth.signInWithPassword({ email: correoDe(forma.correo.value), password: forma.clave.value });
    if (error) aviso.textContent = "Usuario o contraseña incorrectos.";
    else await admitir();
  };
  sb.auth.getSession().then(({ data }) => { if (data.session) admitir(); });

  window.eticomCatalogos = async () => {
    await sesion;
    const { data, error } = await sb.from("catalogos").select("id,datos");
    if (error) throw error;
    const listas = data.filter(f => f.id.startsWith("cat:")).map(f => f.datos).sort((a, b) => a.orden - b.orden);
    const hojas = Object.fromEntries(data.filter(f => f.id.startsWith("hoja:")).map(f => [f.id.slice(5), f.datos]));
    return { listas, hojas, cilindros: data.find(f => f.id === "cilindros")?.datos || [] };
  };

  async function leer(coleccion) {
    await sesion;
    const todo = [];
    for (let i = 0; ; i += 1000) {
      const { data, error } = await sb.from("documentos").select("id,datos").eq("coleccion", coleccion).order("id").range(i, i + 999);
      if (error) throw error;
      todo.push(...data);
      if (data.length < 1000) return todo;
    }
  }

  const db = {
    doc: ruta => ({
      async set(datos) {
        const i = ruta.indexOf("/");
        const { error } = await sb.from("documentos").upsert({ coleccion: ruta.slice(0, i), id: ruta.slice(i + 1), datos, actualizado_en: new Date().toISOString() });
        if (error) throw error;
      }
    }),
    collection: coleccion => ({
      // Consulta cada 15 segundos y avisa solo si algo cambió.
      onSnapshot(alCambiar, alFallar) {
        let previo = "";
        const revisar = async () => {
          try {
            const filas = await leer(coleccion), firma = JSON.stringify(filas);
            if (firma === previo) return;
            previo = firma;
            alCambiar({ docs: filas.map(f => ({ id: f.id, data: () => structuredClone(f.datos) })) });
          } catch (e) { alFallar?.(e); }
        };
        revisar();
        setInterval(revisar, 15000);
      }
    })
  };

  // Archivos en un espacio privado: solo usuarios autorizados, con enlaces que caducan en 5 minutos
  window.eticomArchivos = {
    async subir(ruta, archivo) {
      const { error } = await sb.storage.from("fichas").upload(ruta, archivo, { contentType: archivo.type });
      if (error) throw error;
    },
    async enlace(ruta) {
      const { data, error } = await sb.storage.from("fichas").createSignedUrl(ruta, 300);
      if (error) throw error;
      return data.signedUrl;
    }
  };

  // Envío de la solicitud por correo (función "correo" del servidor)
  window.eticomCorreo = async cuerpo => {
    const { data, error } = await sb.functions.invoke("correo", { body: cuerpo });
    if (error) {
      const detalle = await error.context?.json?.().catch(() => null);
      throw new Error(detalle?.error || "no respondió el servicio de correo");
    }
    return data;
  };

  const downloads = {
    async save({ filename, data }) {
      const a = document.createElement("a");
      a.href = URL.createObjectURL(data);
      a.download = filename;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    }
  };

  window.claude = { use: async nombre => nombre === "db" ? (sb ? db : null) : nombre === "downloads" ? downloads : null };
}
