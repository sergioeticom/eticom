// Conecta la herramienta con Supabase. Imita las funciones que usaba el artefacto
// (base de datos y descargas) para no tener que cambiar la pantalla.
{
  const cfg = window.ETICOM_CONFIG;
  const sb = window.supabase?.createClient(cfg.url, cfg.llave);

  async function leer(coleccion) {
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
