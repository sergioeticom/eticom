# Instalación en las cuentas de la compañía

Página estática (sin compilación) con base de datos en Supabase.

## 1. Supabase
1. Crear un proyecto nuevo.
2. En **SQL Editor**, ejecutar `sql/01_esquema.sql` una sola vez.
3. Solo para demostración: ejecutar `sql/02_datos_ficticios.sql`.
4. Copiar la URL del proyecto y la llave **publishable** (Project Settings → API Keys).

## 2. Configuración
En `config.js`, cambiar `url` y `llave`. Nunca usar una llave `secret` o `service_role`.

## 3. GitHub
1. Subir esta carpeta a un repositorio.
2. **Settings → Pages → Deploy from a branch → main / (root)**.

## 4. Antes de usar datos reales (obligatorio)
Hoy el acceso es abierto: cualquiera puede leer, crear y modificar. La página no puede borrar.

- [ ] Agregar inicio de sesión (Supabase Auth) y desactivar el registro libre.
- [ ] Cambiar `anon` por `authenticated` en permisos y políticas, y revocar todo a `anon`.
- [ ] Definir permisos por usuario y tomar la firma del usuario autenticado.
- [ ] Hospedar de forma privada la lista real: `data/suajes.json` es un archivo de la página y, en GitHub Pages, cualquiera puede leerlo. Moverla a Supabase o usar un hospedaje con acceso controlado.
- [ ] Fijar la versión de `supabase-js` en `index.html` (hoy `@2`).
- [ ] Revisar respaldos y Supabase Advisors.

## 5. Datos reales
No están en esta carpeta. Gerencia entrega por separado la lista de suajes (`suajes.json`) y el inventario de cilindros (bloque `addC(...)` del `index.html` original). Los cambios capturados en el artefacto de Claude no se migran solos.

## Estructura
| Archivo | Contenido |
|---|---|
| `index.html` | La herramienta: diseño, secciones y lógica |
| `supabase-adapter.js` | Conexión con la base de datos y descargas |
| `config.js` | Dirección y llave pública de Supabase |
| `data/suajes.json` | Listas (inventadas en la demostración) |
| `lib/` | Exportación a Excel y PDF |
| `sql/` | Tabla, reglas y ejemplos |

No incluye adjuntar PDF del trazo, consultar paqueterías, leer correos ni enviar avisos.
