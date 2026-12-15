// Conecta la herramienta con las tablas et_ de Supabase (usuarios propios, sin Supabase Authentication).
// La página no lee tablas: todo pasa por funciones de la base que revisan la sesión.
{
  const cfg = window.ETICOM_CONFIG;
  const sb = window.supabase?.createClient(cfg.url, cfg.llave, { auth: { persistSession: false } });
  const LLAVE = "eticom_sesion";
  let token = null;
  try { token = localStorage.getItem(LLAVE); } catch (e) {}
  const guardarToken = t => { token = t; try { t ? localStorage.setItem(LLAVE, t) : localStorage.removeItem(LLAVE); } catch (e) {} };
  const caducada = m => /Sesi[oó]n caducada/.test(m || "");

  // Llama una función de la base con la sesión actual.
  async function rpc(funcion, args = {}) {
    const { data, error } = await sb.rpc(funcion, { p_token: token, ...args });
    if (error) {
      if (caducada(error.message)) { guardarToken(null); location.reload(); }
      throw new Error(error.message);
    }
    return data;
  }

  // ---------- Inicio de sesión ----------
  // La pantalla de acceso solo oculta la herramienta; quien protege los datos son las funciones de la base.
  let entrar;
  const sesion = new Promise(ok => (entrar = ok));
  const caja = document.createElement("div");
  caja.style.cssText = "position:fixed;inset:0;z-index:20;background:var(--surface);display:flex;align-items:center;justify-content:center;padding:16px";
  caja.innerHTML = `<form class="form" style="width:min(360px,100%);grid-template-columns:1fr">
    <div class="brand"><h1><img src="img/logo-eticom.jpg" alt="ETICOM S.A. de C.V. · Etiquetas y Empaque Flexible" style="display:block;width:330px;max-width:100%;height:auto;background:#fff"></h1><p>Acceso con usuario autorizado</p></div>
    <label>Usuario<input name="usuario" autocomplete="username" required></label>
    <label>Contraseña<input name="clave" type="password" autocomplete="current-password" required></label>
    <button class="btn p">Entrar</button><p class="err"></p></form>`;
  document.body.appendChild(caja);
  const forma = caja.querySelector("form"), aviso = caja.querySelector(".err");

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
  const campoClave = (nombre, texto, obligatorio = true) =>
    `<label>${texto}<input name="${nombre}" type="password" autocomplete="new-password" minlength="4" ${obligatorio ? "required" : ""}></label>`;
  const PERFILES = { administrador: "Administrador", ingenieria: "Ingeniería", produccion: "Producción" };

  // Catálogos de un solo dato (nombre) que usa la solicitud de cotización.
  const OPCIONES = { tipos_suaje: "Tipos de suaje", acabados: "Acabados", aplicaciones: "Tipos de aplicación" };
  function abrirOpciones(catalogo) {
    const d = ventana(OPCIONES[catalogo], `<div data-lista></div>
      <form class="form" autocomplete="off" style="margin-top:18px"><div class="sec-t" data-titulo>Agregar</div>
        <label>Nombre<input name="nombre" maxlength="80" required></label>
        <label>Estado<select name="activo"><option value="1">Activo</option><option value="">Inactivo</option></select></label>
        <div style="display:flex;gap:8px"><button class="btn p">Guardar</button><button type="button" class="btn s" data-nuevo>Limpiar</button></div></form>`);
    const lista = d.querySelector("[data-lista]"), form = d.querySelector("form"), titulo = d.querySelector("[data-titulo]");
    let filas = [], editando = null;
    const nuevo = () => { editando = null; form.reset(); titulo.textContent = "Agregar"; };
    const pintar = async () => {
      filas = (await rpc("et_listar_catalogos"))[catalogo];
      (window.eticomOpciones ||= {})[catalogo] = filas;
      lista.innerHTML = filas.map(x => `<div class="guia"><b style="margin-right:auto">${h(x.nombre)}</b>${x.activo ? "" : "<small>Inactivo</small>"}<button type="button" class="btn s" data-id="${x.id}">Editar</button></div>`).join("") || "<p>Todavía no hay registros.</p>";
    };
    lista.onclick = e => {
      const x = filas.find(f => String(f.id) === e.target.closest("[data-id]")?.dataset.id);
      if (!x) return;
      editando = x.id; form.elements.nombre.value = x.nombre; form.elements.activo.value = x.activo ? "1" : ""; titulo.textContent = "Editar";
    };
    d.querySelector("[data-nuevo]").onclick = nuevo;
    form.onsubmit = e => {
      e.preventDefault();
      intentar(d, async () => {
        await rpc("et_guardar_opcion", { p_catalogo: catalogo, p_id: editando, p_nombre: form.elements.nombre.value, p_activo: !!form.elements.activo.value });
        nuevo(); await pintar();
        return "Guardado.";
      });
    };
    intentar(d, pintar);
  }

  // Causas de reposición y de rechazo: cada causa indica a qué tipos de herramental aplica.
  const CAUSAS = { causas_reposicion: ["reposicion", "Causas de reposición"], causas_rechazo: ["rechazo", "Causas de rechazo"] };
  const HERRAMENTALES = [["suajes", "Suajes"], ["hot-stamping", "Hot Stamping / Embosado"], ["folding", "Suajes Folding Carton"], ["sellos", "Sellos Sonrisa"], ["cil-magneticos", "Cilindros Magnéticos"], ["cil-impresores", "Cilindros Impresores"], ["serigrafia", "Herramental Serigrafía"]];
  function abrirCausas(catalogo) {
    const [tipo, titulo0] = CAUSAS[catalogo];
    const d = ventana(titulo0, `<div data-lista></div>
      <form class="form" autocomplete="off" style="margin-top:18px"><div class="sec-t" data-titulo>Agregar</div>
        <label>Nombre<input name="nombre" maxlength="80" required></label>
        <label>Estado<select name="activo"><option value="1">Activo</option><option value="">Inactivo</option></select></label>
        <fieldset class="w" style="border:1px solid #dde0e7;border-radius:8px;padding:8px 12px;margin:0"><legend style="font-size:13px;padding:0 6px">Esta causa aplica a</legend>
          ${HERRAMENTALES.map(([k, l]) => `<label style="display:flex;align-items:center;gap:8px;margin:4px 0"><input type="checkbox" name="herr" value="${k}" checked style="width:auto"> ${l}</label>`).join("")}
        </fieldset>
        <div style="display:flex;gap:8px"><button class="btn p">Guardar</button><button type="button" class="btn s" data-nuevo>Limpiar</button></div></form>`);
    const lista = d.querySelector("[data-lista]"), form = d.querySelector("form"), titulo = d.querySelector("[data-titulo]");
    const marcar = v => form.querySelectorAll("[name=herr]").forEach(c => { c.checked = v.includes(c.value); });
    const etiqueta = v => v.length === HERRAMENTALES.length ? "Todos los herramentales" : HERRAMENTALES.filter(([k]) => v.includes(k)).map(([, l]) => l).join(", ");
    let filas = [], editando = null;
    const nuevo = () => { editando = null; form.reset(); marcar(HERRAMENTALES.map(([k]) => k)); titulo.textContent = "Agregar"; };
    const pintar = async () => {
      filas = (await rpc("et_listar_catalogos"))[catalogo];
      lista.innerHTML = filas.map(x => `<div class="guia"><span style="margin-right:auto"><b>${h(x.nombre)}</b><br><small>${h(etiqueta(x.herramentales || []))}</small></span>${x.activo ? "" : "<small>Inactivo</small>"}<button type="button" class="btn s" data-id="${x.id}">Editar</button></div>`).join("") || "<p>Todavía no hay registros.</p>";
    };
    lista.onclick = e => {
      const x = filas.find(f => String(f.id) === e.target.closest("[data-id]")?.dataset.id);
      if (!x) return;
      editando = x.id; form.elements.nombre.value = x.nombre; form.elements.activo.value = x.activo ? "1" : ""; marcar(x.herramentales || []); titulo.textContent = "Editar";
    };
    d.querySelector("[data-nuevo]").onclick = nuevo;
    form.onsubmit = e => {
      e.preventDefault();
      intentar(d, async () => {
        const herr = [...form.querySelectorAll("[name=herr]:checked")].map(c => c.value);
        await rpc("et_guardar_causa", { p_tipo: tipo, p_id: editando, p_nombre: form.elements.nombre.value, p_activo: !!form.elements.activo.value, p_herramentales: herr });
        nuevo(); await pintar();
        return "Guardado.";
      });
    };
    intentar(d, pintar);
  }
  // Botón "Catálogos": reúne usuarios, proveedores, vendedores, materiales, ingeniería y las opciones del suaje.
  function catalogos(donde, yo) {
    const caja = document.createElement("div");
    caja.style.position = "relative";
    caja.innerHTML = `<button type="button" class="btn s" id="catBtn" aria-haspopup="true" aria-expanded="false">Catálogos ▾</button>
      <div hidden style="position:absolute;right:0;top:calc(100% + 6px);z-index:20;display:none;flex-direction:column;gap:6px;min-width:190px;padding:8px;background:#fff;border:1px solid #dde0e7;border-radius:10px;box-shadow:0 8px 24px rgba(0,0,0,.14)">
        ${yo.perfil === "administrador" ? '<button type="button" class="btn s" data-usuarios>Usuarios</button>' : ""}
        ${[["proveedores", "Proveedores"], ["vendedores", "Vendedores"], ["materiales", "Materiales"]]
          .map(([k, l]) => `<button type="button" class="btn s" data-sec="${k}">${l}</button>`).join("")}
        ${Object.entries(OPCIONES).map(([k, l]) => `<button type="button" class="btn s" data-opcion="${k}">${l}</button>`).join("")}
        ${Object.entries(CAUSAS).map(([k, [, l]]) => `<button type="button" class="btn s" data-causa="${k}">${l}</button>`).join("")}
        ${["administrador", "ingenieria"].includes(yo.perfil) ? '<button type="button" class="btn s" data-eliminadas>Herramientas eliminadas</button>' : ""}
      </div>`;
    const boton = caja.querySelector("#catBtn"), lista = boton.nextElementSibling;
    const mostrar = si => { lista.hidden = !si; lista.style.display = si ? "flex" : "none"; boton.setAttribute("aria-expanded", si); };
    boton.onclick = () => mostrar(lista.hidden);
    lista.addEventListener("click", e => { if (e.target.closest("[data-usuarios]")) abrirUsuarios(); const o = e.target.closest("[data-opcion]"); if (o) abrirOpciones(o.dataset.opcion); const ca = e.target.closest("[data-causa]"); if (ca) abrirCausas(ca.dataset.causa); if (e.target.closest("[data-eliminadas]")) abrirEliminadas(); });
    // Se cierra al elegir una opción, al hacer clic fuera o con Escape.
    document.addEventListener("click", e => { if (e.target !== boton) mostrar(false); });
    document.addEventListener("keydown", e => { if (e.key === "Escape") mostrar(false); });
    donde.appendChild(caja);
  }
  // Lo eliminado no se borra de la base: aquí se consulta con su historial y se puede restaurar.
  function abrirEliminadas() {
    const d = ventana("Herramientas eliminadas", `<input type="search" data-buscar placeholder="Buscar por medida, número, cliente, motivo…" aria-label="Buscar" style="width:100%;margin-bottom:10px"><div data-lista></div>`);
    const lista = d.querySelector("[data-lista]"), buscar = d.querySelector("[data-buscar]");
    let filas = [];
    const cuando = t => new Date(t).toLocaleString("es-MX", { dateStyle: "medium", timeStyle: "short" });
    const pintar = () => {
      const q = buscar.value.trim().toLowerCase();
      lista.innerHTML = filas.map((x, i) => [x, i]).filter(([x]) => !q || x.texto.includes(q)).map(([x, i]) => `<div style="border:1px solid #dde0e7;border-radius:10px;padding:10px;margin-bottom:8px">
        <b>${h(x.titulo)}</b><br><small>${x.baja ? `Eliminó ${h(x.baja.firma)} · ${h(cuando(x.baja.creado_en))} · Motivo: ${h(x.baja.nota)}` : "Sin registro de quién la eliminó"}</small>
        <details style="margin:6px 0"><summary style="cursor:pointer;font-size:13px">Datos e historial completo</summary>
          <p style="margin:6px 0;font-size:13px">${x.datos.map(([k, v]) => `${h(k)}: <b>${h(v)}</b>`).join(" · ")}</p>
          <ul class="log">${x.historial.map(m => `<li>${h(cuando(m.creado_en))} · ${h(m.accion)}${m.nota ? " — " + h(m.nota) : ""} · ${h(m.firma || "")}</li>`).join("")}</ul></details>
        <button type="button" class="btn s" data-restaurar="${i}">Restaurar a la lista</button></div>`).join("") || `<p>${filas.length ? "Nada coincide con la búsqueda." : "No hay herramientas eliminadas."}</p>`;
    };
    const leer = async () => {
      const x = await rpc("et_listar_eliminadas");
      const armar = (tipo, r, titulo, datos) => {
        const historial = r.historial || [], baja = [...historial].reverse().find(m => /^Eliminado/.test(m.accion));
        return { tipo, id: r.id, titulo, datos, historial, baja, texto: [titulo, ...datos.map(v => v[1]), baja?.firma, baja?.nota].join(" ").toLowerCase() };
      };
      filas = [
        ...x.herramientas.map(r => {
          const datos = (encabezados[r.lista] || []).map((e, i) => [e, r.valores[i]]).filter(([e, v]) => v && e !== "No.");
          return armar("herramienta", r, `${etiquetas[r.lista] || r.lista} · ${datos[0]?.[1] || ""}${datos.some(v => v[0] === "#") ? " · # " + datos.find(v => v[0] === "#")[1] : ""}`, datos);
        }),
        ...x.cilindros.map(r => armar("cilindro", r, `Cilindro magnético ${window.eticomGrupos?.[r.grupo] || r.grupo} · ${r.dientes} dientes`, [["Piezas", r.piezas]]))];
      pintar();
    };
    buscar.oninput = pintar;
    lista.onclick = e => {
      const x = filas[e.target.closest("[data-restaurar]")?.dataset.restaurar];
      if (!x || !confirm(`¿Restaurar ${x.titulo} a la lista?`)) return;
      intentar(d, async () => {
        await window.eticomSol("et_restaurar_herramienta", { p_tipo: x.tipo, p_id: x.id });
        await leer();
        return "Restaurada: ya aparece en su lista.";
      });
    };
    intentar(d, leer);
  }

  function abrirUsuarios() {
    const d = ventana("Usuarios", `
      <div data-lista></div>
      <form class="form" autocomplete="off" style="margin-top:18px"><div class="sec-t" data-titulo>Nuevo usuario</div>
        <label>Usuario<input name="usuario" maxlength="40" required placeholder="Ej. mlopez"></label>
        <label>Nombre<input name="nombre" maxlength="80" required placeholder="Ej. M. López"></label>
        <label>Perfil<select name="perfil">${Object.entries(PERFILES).map(([k, v]) => `<option value="${k}" ${k === "produccion" ? "selected" : ""}>${v}</option>`).join("")}</select></label>
        <label class="w">Correo (uno por renglón) · quienes son de Ingeniería reciben las solicitudes<textarea name="correos" rows="2" placeholder="nombre@eticom.com.mx"></textarea></label>
        <label>Estado<select name="activo"><option value="1">Activo</option><option value="">Inactivo</option></select></label>
        ${campoClave("clave", "Contraseña o PIN (mínimo 4)", false)}
        <div style="display:flex;gap:8px"><button class="btn p">Guardar usuario</button><button type="button" class="btn s" data-nuevo>Limpiar</button></div></form>`);
    const lista = d.querySelector("[data-lista]"), form = d.querySelector("form"), titulo = d.querySelector("[data-titulo]");
    let usuarios = [], editando = null;
    const nuevo = () => { editando = null; form.reset(); titulo.textContent = "Nuevo usuario"; };
    const pintar = async () => {
      usuarios = await rpc("et_listar_usuarios");
      lista.innerHTML = usuarios.map(u => `<div class="guia"><b>${h(u.nombre)}</b><small style="margin-right:auto">${h(u.usuario)} · ${h(PERFILES[u.perfil])}${(u.correos || []).length ? " · " + h(u.correos.join(", ")) : ""}${u.activo ? "" : " · Inactivo"}</small><button type="button" class="btn s" data-id="${u.id}">Editar</button></div>`).join("");
    };
    lista.onclick = e => {
      const b = e.target.closest("[data-id]");
      if (!b) return;
      const u = usuarios.find(x => String(x.id) === b.dataset.id);
      editando = u.id;
      form.elements.usuario.value = u.usuario;
      form.elements.nombre.value = u.nombre;
      form.elements.perfil.value = u.perfil;
      form.elements.activo.value = u.activo ? "1" : "";
      form.elements.clave.value = "";
      form.elements.correos.value = (u.correos || []).join("\n");
      titulo.textContent = `Editar a ${u.nombre} (deja la contraseña vacía para no cambiarla)`;
    };
    d.querySelector("[data-nuevo]").onclick = nuevo;
    form.onsubmit = e => {
      e.preventDefault();
      intentar(d, async () => {
        const c = form.elements;
        await rpc("et_guardar_usuario_con_correos", { p_id: editando, p_usuario: c.usuario.value, p_nombre: c.nombre.value,
          p_perfil: c.perfil.value, p_activo: !!c.activo.value, p_clave: c.clave.value || null,
          p_correos: c.correos.value.split(/[\s,;]+/).filter(Boolean) });
        nuevo();
        await pintar();
        return "Usuario guardado.";
      });
    };
    intentar(d, pintar);
  }

  function admitir(yo) {
    window.eticomUsuario = yo.nombre; window.eticomPerfil = yo.perfil;
    caja.remove();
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
    catalogos(acciones, yo);
    boton("Salir", async () => {
      try { await sb.rpc("et_cerrar_sesion", { p_token: token }); } catch (e) {}
      guardarToken(null);
      location.reload();
    });
    entrar();
  }

  forma.onsubmit = async e => {
    e.preventDefault();
    aviso.textContent = "";
    const { data, error } = await sb.rpc("et_login", { p_usuario: forma.usuario.value, p_clave: forma.clave.value });
    if (error) aviso.textContent = "No hay conexión con la base. Intenta de nuevo.";
    else if (!data.ok) aviso.textContent = data.error;
    else { guardarToken(data.token); admitir(data.usuario); }
  };
  if (token) sb?.rpc("et_yo", { p_token: token }).then(({ data, error }) => {
    if (data) admitir(data);
    else if (caducada(error?.message)) guardarToken(null);
  });

  // ---------- Listas base ----------
  const fila = new Map();       // "lista__numero" → { id, version }
  const cilindro = new Map();   // "grupo-dientes" → { id, version }
  const encabezados = {}, etiquetas = {};

  window.eticomCatalogos = async () => {
    await sesion;
    const x = await rpc("et_cargar_listas");
    const listas = [], hojas = {};
    for (const l of x.listas) {
      encabezados[l.id] = l.encabezados; etiquetas[l.id] = l.etiqueta;
      const rows = l.renglones.map(r => r[2]);
      if (l.tipo === "hoja") { hojas[l.id] = { titulo: l.titulo, sub: l.subtitulo, headers: l.encabezados, rows }; continue; }
      for (const [id, version, valores] of l.renglones) fila.set(`${l.id}__${valores[0]}`, { id, version });
      listas.push({ id: l.id, sec: l.seccion, label: l.etiqueta, title: l.titulo, plant: l.planta, interna: l.fabricacion_interna, sheet: l.hoja, orden: l.orden, headers: [...l.encabezados], rows });
    }
    for (const c of x.cilindros) cilindro.set(`${c.grupo}-${c.dientes}`, { id: c.id, version: c.version });
    const cilindros = x.cilindros.filter(c => !c.eliminado).map(c => [c.grupo, c.dientes, c.piezas, c.notas || "", c.piezas_qc]);
    return { listas, hojas, cilindros };
  };

  // ---------- Datos compartidos: se consultan cada 15 segundos ----------
  const ms = t => (t ? new Date(t).getTime() : 0);
  const bitacora = l => l.map(x => ({ t: ms(x.creado_en), firma: x.firma, a: x.accion, n: x.nota || "" }));
  const CATALOGOS = ["proveedores", "vendedores", "materiales", "destinatarios"];
  const conocidos = Object.fromEntries(CATALOGOS.map(c => [c, new Set()]));

  function solicitud(s, porId) {
    const elegida = s.cotizaciones.find(c => c.elegida);
    const texto = v => (v == null ? "" : String(v));
    const log = bitacora(s.movimientos.map(m => ({ ...m })));
    return {
      _id: s.id, _version: s.version, folio: s.folio, status: s.status, motivo: s.motivo, cat: s.lista, sistema: s.sistema || "",
      rep: s.reposicion ? { tipo: s.reposicion.tipo, causa: s.reposicion.causa, terminada: s.reposicion.produccion_terminada, pedido: s.reposicion.numero_pedido_produccion || "", cliente: s.reposicion.cliente_produccion || "",
        grabado: s.reposicion.numero_grabado_solicitado, herramienta: porId.get(s.reposicion.suaje_id ?? s.reposicion.placa_id) || "" } : undefined,
      eje: texto(s.eje), des: texto(s.des), forma: s.forma || "", esq: s.esquinas || "", flecha: s.flecha || "", nivel: s.nivel || "", material: s.material || "",
      cavEje: texto(s.cav_eje), cavDes: texto(s.cav_des), dientes: texto(s.dientes), sep: s.sep, sepEje: s.sep_eje,
      aplicacion: s.aplicacion || "", acabado: s.acabado || "", tipoSuaje: s.tipo_suaje || "",
      cliente: s.cliente || "", vendedor: s.vendedor || "", notas: s.notas || "", producto: s.producto, promesa: s.promesa || "", pedidoProv: s.numero_pedido_proveedor || "", serie: s.numero_serie_herramienta || "", grabado: s.numero_grabado_herramienta || "",
      proveedores: s.proveedores, proveedor: elegida?.proveedor || s.proveedores.join(", "),
      cots: s.cotizaciones.map(c => ({ id: c.id, prov: c.proveedor || "", precio: texto(c.precio), moneda: c.moneda, entrega: c.entrega || "", nota: c.nota, elegida: c.elegida, numero: c.numero_proveedor || "", herramienta: c.precio_herramienta, flete: c.flete, vigencia: c.vigencia || "" })),
      cot: elegida && { precio: texto(elegida.precio), moneda: elegida.moneda, entrega: elegida.entrega || "" },
      pedido: s.pedido_no ? { no: s.pedido_no } : undefined,
      guias: s.guias.map(g => ({ id: g.id, num: g.numero, carrier: g.paqueteria || "Otra", tramo: g.tramo, estado: g.estado, t: ms(g.creado_en) })),
      archivos: s.archivos.filter(a => a.clase === "adjunto"), correos: s.archivos.filter(a => a.clase === "correo"),
      toolNo: s.numero_registro, toolRef: s.numero_registro ? `${s.lista_registro}__${s.numero_registro}` : undefined,
      created: ms(s.creado_en), log,
      herr: s.herramental, modelos: (s.modelos || []).map(m => ({ orden: m.orden, producto: m.producto, consecutivo: m.consecutivo || "", numero: m.numero_placa || "", planos: m.planos || [], tipos: m.tipos }))
    };
  }

  async function leerTodo() {
    const [sol, cat, cambios] = await Promise.all([rpc("et_listar_solicitudes"), rpc("et_listar_catalogos"), rpc("et_listar_cambios")]);
    const meta = {};
    const marcar = (clave, m) => { if (m && (!meta[clave] || meta[clave].t < m.t)) meta[clave] = { t: m.t, firma: m.firma, a: m.a }; };
    const solicitudes = {};
    const porId = new Map(cambios.renglones.map(r => [r.id, `${r.lista}__${r.numero}`]));
    for (const s of sol) { const d = solicitud(s, porId); solicitudes[d.folio] = d; marcar("compras", d.log.at(-1)); }

    window.eticomOpciones = Object.fromEntries(Object.keys(OPCIONES).map(k => [k, cat[k] || []]));
    const catalogos = {};
    for (const c of CATALOGOS) {
      catalogos[c] = {};
      conocidos[c].clear();
      for (const x of cat[c]) {
        conocidos[c].add(String(x.id));
        catalogos[c][x.id] = { nombre: x.nombre, activo: x.activo,
          ...(c === "materiales" ? { archivos: x.archivos } : { correos: x.correos }),
          ...(c === "proveedores" ? { surte: x.surte } : {}) };
      }
    }

    const suajes = {};
    for (const r of cambios.renglones) {
      const clave = `${r.lista}__${r.numero}`, log = bitacora(r.historial), alta = /^Alta/.test(log[0]?.a);
      fila.set(clave, { id: r.id, version: r.version });
      suajes[clave] = { cat: r.lista, no: r.numero, status: r.status, deleted: r.eliminado || undefined, log, _version: r.version, grabado: r.grabado || "",
        ...(alta ? { created: true, vals: Object.fromEntries((encabezados[r.lista] || []).map((e, i) => [e, r.valores[i]])) } : {}) };
      marcar(r.lista, log.at(-1) && { ...log.at(-1), a: (encabezados[r.lista]?.[0] === "No." ? "" : `No. ${r.numero}: `) + log.at(-1).a });
    }
    const cilindros = {};
    for (const c of cambios.cilindros) {
      const clave = `${c.grupo}-${c.dientes}`, log = bitacora(c.historial);
      cilindro.set(clave, { id: c.id, version: c.version });
      cilindros[clave] = { g: c.grupo, t: c.dientes, q: c.piezas, qc: c.piezas_qc, nt: c.notas || "", deleted: c.eliminado || undefined,
        created: /^Alta/.test(log[0]?.a) || undefined, log, _version: c.version };
      marcar("cilindros", log.at(-1));
    }
    return { meta, solicitudes, ...catalogos, cilindros, suajes };
  }

  const oyentes = {};
  let cola = Promise.resolve(), iniciado = false;
  async function revisar() {
    await sesion;
    let todo;
    try { todo = await leerTodo(); }
    catch (e) { for (const o of Object.values(oyentes)) o.alFallar?.(e); return; }
    for (const [coleccion, o] of Object.entries(oyentes)) {
      const filas = Object.entries(todo[coleccion] || {}), firma = JSON.stringify(filas);
      if (firma === o.previo) continue;
      o.previo = firma;
      o.alCambiar({ docs: filas.map(([id, datos]) => ({ id, data: () => structuredClone(datos) })) });
    }
  }
  // Vuelve a leer en cuanto se guarda algo, sin encimar consultas.
  const refrescar = () => (cola = cola.then(revisar, revisar));

  // ---------- Guardar ----------
  async function guardar(coleccion, clave, d) {
    if (CATALOGOS.includes(coleccion)) {
      const p_id = conocidos[coleccion].has(clave) ? Number(clave) : null;
      if (coleccion === "proveedores") await rpc("et_guardar_proveedor", { p_id, p_nombre: d.nombre, p_surte: d.surte, p_correos: d.correos, p_activo: d.activo });
      else if (coleccion === "materiales") await rpc("et_guardar_material", { p_id, p_nombre: d.nombre, p_activo: d.activo, p_archivos: d.archivos });
      else await rpc("et_guardar_vendedor", { p_id, p_nombre: d.nombre, p_correos: d.correos, p_activo: d.activo });
    } else if (coleccion === "suajes") {
      const x = fila.get(clave), ultimo = d.log?.at(-1);
      if (!x) {
        const r = await rpc("et_alta_renglon", { p_lista: d.cat, p_valores: encabezados[d.cat].map(e => d.vals[e] ?? ""), p_status: d.status });
        d.no = r.numero;  // el número lo asigna la base
        fila.set(`${d.cat}__${r.numero}`, { id: r.id, version: 1 });
      } else {
        x.version = await rpc("et_cambiar_renglon", { p_id: x.id, p_version: d._version ?? x.version,
          p_status: d.deleted ? null : d.status, p_nota: ultimo?.n || null, p_eliminar: !!d.deleted });
      }
    } else if (coleccion === "cilindros") {
      const x = cilindro.get(clave);
      await rpc("et_guardar_cilindro", { p_id: x?.id ?? null, p_version: x ? d._version ?? x.version : null, p_grupo: d.g, p_dientes: Number(d.t),
        p_piezas: d.q, p_piezas_qc: d.qc || 0, p_notas: d.nt || null, p_eliminar: !!d.deleted, p_comentario: d.log?.at(-1)?.n || null });
    } else return;  // "meta" se calcula sola a partir de los historiales
  }

  const db = {
    doc: ruta => ({
      async set(datos) {
        const i = ruta.indexOf("/"), coleccion = ruta.slice(0, i);
        if (coleccion === "meta") return;
        try { await guardar(coleccion, ruta.slice(i + 1), datos); }
        // Si no se guardó, la pantalla vuelve a lo que hay en la base.
        catch (e) { if (oyentes[coleccion]) oyentes[coleccion].previo = null; throw e; }
        finally { await refrescar(); }
      }
    }),
    collection: coleccion => ({
      onSnapshot(alCambiar, alFallar) {
        oyentes[coleccion] = { alCambiar, alFallar, previo: null };
        if (!iniciado) { iniciado = true; setTimeout(refrescar); setInterval(refrescar, 15000); }
      }
    })
  };

  // Solicitudes: cada acción llama a su función de la base.
  window.eticomLeer = rpc; // consultas que no cambian nada
  window.eticomRenglon = clave => fila.get(clave);
  window.eticomCilindro = clave => cilindro.get(clave);
  window.eticomSol = async (funcion, args) => {
    try { return await rpc(funcion, args); }
    finally { await refrescar(); }
  };

  // ---------- Pendiente para la etapa de Edge Functions ----------
  window.eticomArchivos = {
    async subir() { throw new Error("Los archivos adjuntos estarán disponibles en una etapa posterior."); },
    async enlace() { throw new Error("Los archivos adjuntos estarán disponibles en una etapa posterior."); }
  };
  window.eticomCorreo = async () => ({ configurado: false, enviados: [], sinCorreo: [], errores: [] });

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
