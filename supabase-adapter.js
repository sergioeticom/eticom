// Conecta la herramienta con Supabase. Imita las funciones que usaba el artefacto
// (base de datos y descargas) para no tener que cambiar la pantalla.
{
  const cfg = window.ETICOM_CONFIG;
  const sb = window.supabase?.createClient(cfg.url, cfg.llave);

  // ---------- Inicio de sesión ----------
  // La pantalla de acceso solo oculta la herramienta; quien protege los datos son las reglas de Supabase.
  let entrar;
  const sesion = new Promise(ok => (entrar = ok));
  const caja = document.createElement("div");
  caja.style.cssText = "position:fixed;inset:0;z-index:20;background:var(--surface);display:flex;align-items:center;justify-content:center;padding:16px";
  caja.innerHTML = `<form class="form" style="width:min(360px,100%);grid-template-columns:1fr">
    <div class="brand"><h1>ETICOM <span>·</span> Herramentales</h1><p>Acceso con usuario autorizado</p></div>
    <label>Correo<input name="correo" type="email" autocomplete="username" required></label>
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
    document.querySelector("header.top").appendChild(salir);
    entrar();
  }
  forma.onsubmit = async e => {
    e.preventDefault();
    aviso.textContent = "";
    const { error } = await sb.auth.signInWithPassword({ email: forma.correo.value.trim(), password: forma.clave.value });
    if (error) aviso.textContent = "Correo o contraseña incorrectos.";
    else await admitir();
  };
  sb.auth.getSession().then(({ data }) => { if (data.session) admitir(); });

  window.eticomCatalogos = async () => {
    await sesion;
    const { data, error } = await sb.from("catalogos").select("id,datos");
    if (error) throw error;
    const listas = data.filter(f => f.id.startsWith("cat:")).map(f => f.datos).sort((a, b) => a.orden - b.orden);
    return { listas, cilindros: data.find(f => f.id === "cilindros")?.datos || [] };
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
