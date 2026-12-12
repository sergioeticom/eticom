# Instalación en las cuentas de la compañía

Página estática (sin compilación) con base de datos e inicio de sesión en Supabase.

## 1. Supabase
1. Crear un proyecto nuevo.
2. En **SQL Editor**, ejecutar `sql/01_esquema.sql`.
3. Ejecutar `datos_reales.sql` (lo entrega Gerencia por separado; **no subirlo a GitHub**).
4. **Authentication → Sign In / Providers**: desactivar *Allow new users to sign up*.
5. **Authentication → Users → Add user**: crear cada usuario.
6. Autorizarlos en SQL Editor: `insert into public.autorizados values ('correo@empresa.com');`
7. Copiar la URL del proyecto y la llave **publishable**.

## 2. Configuración
En `config.js`, cambiar `url` y `llave`. Nunca usar una llave `secret` o `service_role`.

## 3. GitHub
Subir esta carpeta a un repositorio y activar **Settings → Pages → main / (root)**.

## Pendientes antes de producción
- [ ] Permisos por área (hoy todo usuario autorizado puede ver y modificar).
- [ ] Tomar la firma del usuario autenticado (hoy se escribe a mano).
- [ ] Fijar la versión de `supabase-js` en `index.html` (hoy `@2`).
- [ ] Respaldos y revisión de Supabase Advisors.

## Estructura
| Archivo | Contenido |
|---|---|
| `index.html` | La herramienta: diseño, secciones y lógica |
| `supabase-adapter.js` | Acceso, base de datos y descargas |
| `config.js` | Dirección y llave pública de Supabase |
| `lib/` | Exportación a Excel y PDF |
| `sql/` | Tablas y reglas de acceso |

No incluye adjuntar PDF del trazo, consultar paqueterías, leer correos ni enviar avisos.
