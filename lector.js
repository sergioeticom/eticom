// Lee los correos de proveedores en el navegador (sin mandarlos a ningún servicio externo).
// Busca precios y guías con reglas; la persona siempre confirma lo encontrado.
(() => {
  const bytesDe = s => Uint8Array.from(s, c => c.charCodeAt(0) & 255);
  const decodificar = (bytes, charset) => {
    try { return new TextDecoder(charset || "utf-8").decode(bytes); }
    catch (e) { return new TextDecoder("utf-8").decode(bytes); }
  };
  const deCuotado = s => s.replace(/=\r?\n/g, "").replace(/=([0-9A-F]{2})/gi, (_, h) => String.fromCharCode(parseInt(h, 16)));
  const palabras = s => String(s || "").replace(/(\?=)\s+(=\?)/g, "$1$2").replace(/=\?([^?]+)\?([BQ])\?([^?]*)\?=/gi,
    (_, cs, tipo, t) => decodificar(bytesDe(tipo.toUpperCase() === "B" ? atob(t) : deCuotado(t.replace(/_/g, " "))), cs));

  function partir(crudo) {
    const i = crudo.search(/\r?\n\r?\n/);
    const cabeza = (i < 0 ? crudo : crudo.slice(0, i)).replace(/\r?\n[ \t]+/g, " ");
    const h = {};
    cabeza.split(/\r?\n/).forEach(l => { const m = l.match(/^([\w-]+):\s*(.*)$/); if (m) h[m[1].toLowerCase()] ??= m[2]; });
    return { h, cuerpo: i < 0 ? "" : crudo.slice(i).replace(/^\r?\n\r?\n/, "") };
  }

  const deHtml = html => {
    const d = new DOMParser().parseFromString(html.replace(/<(br|\/p|\/div|\/tr|\/li|\/h\d)[^>]*>/gi, "$&\n").replace(/<\/t[dh]>/gi, "$& "), "text/html");
    d.querySelectorAll("style,script").forEach(n => n.remove());
    return d.body.textContent;
  };

  function recorrer(crudo, sal, nivel = 0) {
    const { h, cuerpo } = partir(crudo), tipo = h["content-type"] || "text/plain";
    const limite = tipo.match(/boundary="?([^";]+)"?/i);
    if (/^multipart/i.test(tipo) && limite && nivel < 6) {
      cuerpo.split("--" + limite[1]).slice(1).forEach(p => { if (!p.startsWith("--")) recorrer(p.replace(/^\r?\n/, ""), sal, nivel + 1); });
      return;
    }
    const nombre = palabras((h["content-disposition"] || "").match(/filename="?([^";]+)/i)?.[1] || tipo.match(/name="?([^";]+)/i)?.[1]);
    if (nombre) {
      sal.adjuntos.push(nombre);
      if (/\.pdf$/i.test(nombre) && /base64/i.test(h["content-transfer-encoding"] || "")) {
        try { const b = bytesDe(atob(cuerpo.replace(/[^A-Za-z0-9+/=]/g, ""))); sal.pdfs.push(b); sal.archivosPdf.push({ nombre, bytes: b.slice() }); } catch (e) {}
      }
      return;
    }
    if (!/^text\//i.test(tipo)) return;
    const cod = (h["content-transfer-encoding"] || "").toLowerCase();
    const binario = cod.includes("base64") ? atob(cuerpo.replace(/[^A-Za-z0-9+/=]/g, "")) : cod.includes("quoted") ? deCuotado(cuerpo) : cuerpo;
    const texto = decodificar(bytesDe(binario), tipo.match(/charset="?([^";]+)/i)?.[1]);
    if (/html/i.test(tipo)) sal.html += deHtml(texto); else sal.plano += texto;
  }

  // Solo la parte nueva del correo: lo citado de mensajes anteriores no cuenta
  const sinHistorial = t => {
    const i = t.search(/\n\s*(-{3,}\s*(Original|Mensaje)|From:\s|De:\s|On .{5,100}wrote:|El .{5,100}escribió:)/i);
    return (i > 40 ? t.slice(0, i) : t).split("\n").filter(l => !l.trim().startsWith(">")).join("\n");
  };

  // Texto de un PDF con pdf.js (copia local en lib/). Un PDF escaneado o protegido no da texto.
  async function textoPdf(bytes) {
    try {
      const pdfjs = await import(new URL("lib/pdf.min.mjs", document.baseURI).href);
      pdfjs.GlobalWorkerOptions.workerSrc = new URL("lib/pdf.worker.min.mjs", document.baseURI).href;
      const tarea = pdfjs.getDocument({ data: bytes, isEvalSupported: false }), doc = await tarea.promise;
      let texto = "";
      for (let n = 1; n <= Math.min(doc.numPages, 10); n++) {
        const { items } = await (await doc.getPage(n)).getTextContent();
        texto += items.map(i => i.str + (i.hasEOL ? "\n" : " ")).join("") + "\n";
      }
      await tarea.destroy();
      return texto;
    } catch (e) { console.warn("No se pudo leer el PDF", e); return ""; }
  }

  // Correo de Outlook (.msg). Se abre en el navegador; el archivo no se guarda.
  const cargarCfb = () => window.XLSX?.CFB ? Promise.resolve() : new Promise((ok, mal) => { const s = document.createElement("script"); s.src = "lib/xlsx.mini.min.js"; s.onload = ok; s.onerror = () => mal(new Error("No se pudo cargar el lector de Outlook")); document.head.appendChild(s); });
  async function leerMsg(archivo) {
    await cargarCfb();
    const cfb = window.XLSX.CFB.read(new Uint8Array(await archivo.arrayBuffer()), { type: "array" });
    const raiz = cfb.FullPaths[0];
    const partes = new Map(cfb.FullPaths.map((r, i) => [r.slice(raiz.length), cfb.FileIndex[i].content]));
    const campo = (base, id) => {
      const uni = partes.get(`${base}__substg1.0_${id}001F`), ansi = partes.get(`${base}__substg1.0_${id}001E`);
      return uni ? decodificar(new Uint8Array(uni), "utf-16le") : ansi ? decodificar(new Uint8Array(ansi), "windows-1252") : "";
    };
    const adjuntos = [], pdfs = [], archivosPdf = [];
    for (const ruta of partes.keys()) {
      const base = ruta.match(/^__attach_version1\.0_#[0-9A-F]+\/(?=__substg1\.0_37010102$)/i)?.[0];
      if (!base) continue;
      const nombre = campo(base, "3707") || campo(base, "3704");
      adjuntos.push(nombre);
      if (/\.pdf$/i.test(nombre)) { pdfs.push(new Uint8Array(partes.get(ruta))); archivosPdf.push({ nombre, bytes: new Uint8Array(partes.get(ruta)).slice() }); }
    }
    const cuerpo = campo("", "1000");
    // En los reenviados, el proveedor aparece dentro del cuerpo: se conservan todos los correos que se mencionan
    const de = [campo("", "0C1A"), ...(cuerpo.match(/[\w.+-]+@[\w-]+(\.[\w-]+)+/g) || [])].join(" ");
    const deLosPdf = [];
    for (const b of pdfs.slice(0, 5)) deLosPdf.push(await textoPdf(b));
    return { de, asunto: campo("", "0037"), texto: [cuerpo, ...deLosPdf].join("\n"), adjuntos, archivosPdf };
  }

  // Dato de un formato PDF por posición: lo que está en el mismo renglón, a la derecha de «Etiqueta:».
  // (El texto corrido del PDF puede traer primero todas las etiquetas y al final los valores.)
  window.campoPdf = async (archivo, etiqueta) => {
    try {
      const pdfjs = await import(new URL("lib/pdf.min.mjs", document.baseURI).href);
      pdfjs.GlobalWorkerOptions.workerSrc = new URL("lib/pdf.worker.min.mjs", document.baseURI).href;
      const tarea = pdfjs.getDocument({ data: new Uint8Array(await archivo.arrayBuffer()), isEvalSupported: false }), doc = await tarea.promise;
      const { items } = await (await doc.getPage(1)).getTextContent();
      await tarea.destroy();
      const rotulo = items.find(i => i.str.trim().toLowerCase() === etiqueta.toLowerCase() + ":");
      if (!rotulo) return "";
      const x = rotulo.transform[4] + rotulo.width - 1, y = rotulo.transform[5];
      const fila = items.filter(i => i.str.trim() && Math.abs(i.transform[5] - y) < 3 && i.transform[4] >= x).sort((a, b) => a.transform[4] - b.transform[4]);
      const valor = [];
      for (const i of fila) { if (/:\s*$/.test(i.str)) break; valor.push(i.str.trim()); }
      return valor.join(" ");
    } catch (e) { console.warn("No se pudo leer el PDF", e); return ""; }
  };

  window.leerCorreo = async archivo => {
    if (typeof archivo === "string") return { de: "", asunto: "", texto: archivo, adjuntos: [] };
    if (/\.msg$/i.test(archivo.name)) return leerMsg(archivo);
    if (/\.txt$/i.test(archivo.name)) return { de: "", asunto: "", texto: await archivo.text(), adjuntos: [] };
    if (/\.pdf$/i.test(archivo.name)) return { de: "", asunto: "", texto: await textoPdf(new Uint8Array(await archivo.arrayBuffer())), adjuntos: [archivo.name] };
    if (!/\.eml$/i.test(archivo.name)) return { de: "", asunto: "", texto: "", adjuntos: [archivo.name] };
    const bytes = new Uint8Array(await archivo.arrayBuffer());
    let crudo = "";
    for (let i = 0; i < bytes.length; i += 32768) crudo += String.fromCharCode.apply(null, bytes.subarray(i, i + 32768));
    const sal = { plano: "", html: "", adjuntos: [], pdfs: [], archivosPdf: [] };
    recorrer(crudo, sal);
    const { h } = partir(crudo);
    const cabecera = v => palabras(decodificar(bytesDe(v || ""), "utf-8"));
    return { de: cabecera(h.from), asunto: cabecera(h.subject), texto: [sinHistorial(sal.plano.trim() ? sal.plano : sal.html), ...(await Promise.all(sal.pdfs.slice(0, 3).map(textoPdf)))].join("\n"), adjuntos: sal.adjuntos, archivosPdf: sal.archivosPdf };
  };

  const numero = s => {
    // "1.234,50" (coma decimal) y "1,234.50" (punto decimal)
    const t = /,\d{2}$/.test(s) ? s.replace(/\./g, "").replace(",", ".") : s.replace(/,/g, "");
    return parseFloat(t);
  };
  window.buscarPrecios = texto => {
    const re = /(USD|US\$|MXN|MX\$|\$)\s?(\d[\d.,]*\d|\d)(?:\s?(USD|MXN|M\.N\.|dlls?|dollars|d[oó]lares|pesos))?|(\d[\d.,]*\d|\d)\s?(USD|MXN|M\.N\.|dlls?|dollars|d[oó]lares|pesos)\b/gi;
    const hallados = [];
    for (const m of texto.matchAll(re)) {
      const precio = numero(m[2] || m[4]);
      if (!(precio > 0)) continue;
      const marcas = `${m[1] || ""} ${m[3] || ""} ${m[5] || ""}`;
      const antes = (texto.slice(Math.max(0, m.index - 60), m.index).split("\n").filter(x => x.trim()).pop() || "").toLowerCase();
      let puntos = 1;
      if (/total|precio final|neto/.test(antes)) puntos += 4;
      if (/pric|precio|cost|quot|cotiz|importe|amount/.test(antes)) puntos += 3;
      if (/ship|freight|env[ií]o|flete|tax|iva|discount|descuento/.test(antes)) puntos -= 4;
      if (/subtotal|sub total/.test(antes)) puntos -= 2;
      hallados.push({ precio, moneda: /MX|M\.N|pesos/i.test(marcas) ? "MXN" : "USD", puntos });
    }
    return hallados.reverse().sort((a, b) => b.puntos - a.puntos);
  };

  // Compara lo cotizado con lo que se pidió. Las medidas en pulgadas se pasan a milímetros.
  window.cotejarCotizacion = (texto, r) => {
    const t = texto.replace(/\s+/g, " "); // en el PDF cada celda puede venir en su propio renglón
    const dato = re => t.match(re)?.slice(1);
    const aMm = v => { if (!v) return null; const n = numero(v[0]); return /"|”|in|pulg/i.test(v[1] || "") ? n * 25.4 : n; };
    const medida = etiqueta => aMm(dato(new RegExp(etiqueta + "\\s*:?\\s*([\\d.,]+)\\s*(\"|”|mm|in|pulg)?", "i")));
    const mm = v => `${Math.round(v * 100) / 100} mm`, filas = [];
    // Solo se muestran los dos datos, sin calificarlos: la persona decide si la diferencia importa
    const fila = (nombre, pedido, cotizado) => { if (pedido !== "" && pedido != null) filas.push({ nombre, pedido, cotizado: cotizado ?? "No viene" }); };
    const num = (nombre, pedido, v) => fila(nombre, pedido == null || pedido === "" ? "" : mm(+pedido), v == null ? null : mm(v));
    let eje = medida("medida al eje"), des = medida("medida al desarrollo");
    if (eje == null && des == null) { // Rotometrics escribe la medida como "181.2 X 184.6"
      const pares = [...t.matchAll(/(\d+(?:\.\d+)?)\s*[x×]\s*(\d+(?:\.\d+)?)/gi)].map(m => [+m[1], +m[2]]);
      const par = pares.find(p => Math.abs(p[0] - +r.eje) <= 0.1 && Math.abs(p[1] - +r.des) <= 0.1) || pares.find(p => /\./.test(p.join(" ")));
      if (par) [eje, des] = par;
    }
    num("Medida al eje", r.eje, eje);
    num("Medida al desarrollo", r.des, des);
    // Rotometrics llama "ancho" al eje y "avance" al desarrollo
    num("Separación al eje", r.sepEje, medida("(?:espacio|separaci[oó]n) al (?:eje|ancho)"));
    num("Separación al desarrollo", r.sep, medida("(?:espacio|separaci[oó]n) al (?:desarrollo|avance)"));
    const alAncho = dato(/(?:N[uú]mero al Ancho|Number Across)\s*:?\s*(\d+)/i);
    const alDesarrollo = dato(/(?:N[uú]mero al (?:Desarrollo|Avance)|Number Around)\s*:?\s*(\d+)/i);
    const cav = alAncho && alDesarrollo ? [alAncho[0], alDesarrollo[0]] : dato(/cavidades[^:\n]*:\s*(\d+)\s*[x×]\s*(\d+)/i);
    fila("Cavidades (eje × desarrollo)", r.cavEje && `${r.cavEje} × ${r.cavDes}`, cav && `${cav[0]} × ${cav[1]}`);
    const dts = dato(/Dientes\s+Desarrollo[\s\S]{0,80}?\s(\d{2,3})\s+\d{3}\.\d{3}/i) || dato(/engrane:\s*(\d+)/i) || dato(/(\d+)\s*(?:dientes|dts|teeth)/i);
    fila("Dientes", r.dientes, dts?.[0]);
    const plano = s => s.toUpperCase().replace(/[^A-Z0-9]/g, "");
    // En Rotometrics el material de la etiqueta es siempre la capa 2 ("Capa 2 0.066 White BOPP"); se muestra con su nombre
    const capa2 = t.match(/(?:Capa|Layer) 2 [\d.]+ (.+?) ?(?=Posici[oó]n|Position|N[uú]mero al|Number (?:Across|Around)|(?:Capa|Layer) 3)/i)?.[1];
    fila("Material", r.material, capa2 || (r.material && plano(t).includes(plano(r.material)) ? r.material : null));
    const corte = /kiss\s*cut|medio corte|to liner/i.test(t) ? "Medio" : /through\s*cut|thru\s*cut|corte completo/i.test(t) ? "Completo" : null;
    fila("Nivel de corte", r.nivel, corte);
    // Nota que Rotometrics agrega a la cotización (puede venir vacía); se muestra tal cual, sin traducir
    filas.nota = t.match(/(?:Notas Adicionales|Additional Notes):? ?(.*?) ?(?=Env[ií]o de:|Ship(?:ped)? From|Precio de Unidad|Unit List)/i)?.[1].slice(0, 600) || "";
    return filas;
  };

  // "19-Nov-26" → "2026-11-19"
  const fechaCorta = s => {
    const [d, m, a] = String(s || "").split("-");
    const mes = { jan: 1, ene: 1, feb: 2, mar: 3, apr: 4, abr: 4, may: 5, jun: 6, jul: 7, aug: 8, ago: 8, sep: 9, oct: 10, nov: 11, dec: 12, dic: 12 }[(m || "").toLowerCase()];
    return mes ? `20${a}-${String(mes).padStart(2, "0")}-${d.padStart(2, "0")}` : "";
  };

  // Datos con el formato formal de Rotometrics; lo que un proveedor no escriba queda vacío
  window.buscarDatosProveedor = (texto, archivos = "") => {
    const t = texto.replace(/\s+/g, " ");
    const uno = re => t.match(re)?.[1] || "";
    const sumas = t.match(/Flete (?:Impuesto|Tax) Total (?:del )?Pedido \$? ?(\d[\d.,]*) ?\$? ?(\d[\d.,]*) ?\$? ?(\d[\d.,]*)/i);
    const herramienta = uno(/Subtotal(?: Pedido)? \$? ?(\d[\d.,]*\d)/i);
    return {
      numero: (archivos + " " + t).match(/\bQ-\d{5,}\b/i)?.[0].toUpperCase() || "",
      herramienta: herramienta ? numero(herramienta) : null,
      flete: sumas ? numero(sumas[1]) : null,
      total: sumas ? numero(sumas[3]) : null,
      moneda: /\bMXN\b/.test(t) ? "MXN" : "USD",
      vigencia: fechaCorta(uno(/(?:Expira|V[aá]lid[ao] hasta) (\d{1,2}-[A-Za-z]{3}-\d{2})/i)),
      pedido: uno(/Pedido Rotometrics:? ?(\d{5,})/i) || uno(/Confirmaci[oó]n de Pedido (\d{6,})/i),
      serie: uno(/\b(MOD\d{2}-\d{2}-\d{3,})\b/i)
    };
  };

  window.buscarGuia = texto => {
    const ups = texto.match(/\b1Z[0-9A-Z]{16}\b/i);
    if (ups) return { num: ups[0].toUpperCase(), carrier: "UPS" };
    const paqueteria = [["FedEx", /fed\s?ex/i, /\b(\d{12}|\d{15}|\d{20})\b/], ["DHL", /\bDHL\b/i, /\b(\d{10})\b/], ["USPS", /\bUSPS\b/i, /\b(9\d{21})\b/],
      ["Estafeta", /estafeta/i, /\b([0-9A-Z]{22}|\d{10})\b/], ["Paquetexpress", /paquetexpress/i, /\b(\d{12,14})\b/]];
    for (const [carrier, quien, patron] of paqueteria) {
      if (!quien.test(texto)) continue;
      const cerca = texto.match(new RegExp("(?:track\\w*|gu[ií]a|rastreo|awb|waybill)[^\\n]{0,40}?" + patron.source, "i"));
      const n = cerca?.[1] || texto.match(patron)?.[1];
      if (n) return { num: n, carrier };
    }
    return null;
  };
})();
