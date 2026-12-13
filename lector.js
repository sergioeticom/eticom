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
        try { sal.pdfs.push(bytesDe(atob(cuerpo.replace(/[^A-Za-z0-9+/=]/g, "")))); } catch (e) {}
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

  window.leerCorreo = async archivo => {
    if (typeof archivo === "string") return { de: "", asunto: "", texto: archivo, adjuntos: [] };
    if (/\.txt$/i.test(archivo.name)) return { de: "", asunto: "", texto: await archivo.text(), adjuntos: [] };
    if (/\.pdf$/i.test(archivo.name)) return { de: "", asunto: "", texto: await textoPdf(new Uint8Array(await archivo.arrayBuffer())), adjuntos: [archivo.name] };
    if (!/\.eml$/i.test(archivo.name)) return { de: "", asunto: "", texto: "", adjuntos: [archivo.name] };
    const bytes = new Uint8Array(await archivo.arrayBuffer());
    let crudo = "";
    for (let i = 0; i < bytes.length; i += 32768) crudo += String.fromCharCode.apply(null, bytes.subarray(i, i + 32768));
    const sal = { plano: "", html: "", adjuntos: [], pdfs: [] };
    recorrer(crudo, sal);
    const { h } = partir(crudo);
    const cabecera = v => palabras(decodificar(bytesDe(v || ""), "utf-8"));
    return { de: cabecera(h.from), asunto: cabecera(h.subject), texto: [sinHistorial(sal.plano.trim() ? sal.plano : sal.html), ...(await Promise.all(sal.pdfs.slice(0, 3).map(textoPdf)))].join("\n"), adjuntos: sal.adjuntos };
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
      const antes = texto.slice(Math.max(0, m.index - 60), m.index).split("\n").pop().toLowerCase();
      let puntos = 1;
      if (/total/.test(antes)) puntos += 4;
      if (/pric|precio|cost|quot|cotiz|importe|amount/.test(antes)) puntos += 3;
      if (/ship|freight|env[ií]o|flete|tax|iva|discount|descuento/.test(antes)) puntos -= 4;
      if (/subtotal|sub total/.test(antes)) puntos -= 2;
      hallados.push({ precio, moneda: /MX|M\.N|pesos/i.test(marcas) ? "MXN" : "USD", puntos });
    }
    return hallados.sort((a, b) => b.puntos - a.puntos);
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
