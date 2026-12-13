# Instalación en las cuentas de la compañía

Página estática (sin compilación) con base de datos e inicio de sesión en Supabase.

## 1. Supabase
1. Crear un proyecto nuevo.
2. En **SQL Editor**, ejecutar `sql/01_esquema.sql`.
3. Ejecutar `datos_reales.sql` (lo entrega Gerencia por separado; **no subirlo a GitHub**).
4. **Authentication → Sign In / Providers**: desactivar *Allow new users to sign up*.
5. **Authentication → Users → Add user**: crear al administrador.
6. Autorizar al primer usuario como administrador: `insert into public.autorizados (correo, nombre, es_admin) values ('correo@empresa.com', 'Nombre', true);`
7. Publicar la función `supabase/functions/usuarios` (con verificación JWT). Desde la herramienta, el administrador crea a los demás usuarios.
8. Copiar la URL del proyecto y la llave **publishable**.

## 2. Configuración
En `config.js`, cambiar `url` y `llave`. Nunca usar una llave `secret` o `service_role`.

## 3. GitHub
Subir esta carpeta a un repositorio y activar **Settings → Pages → main / (root)**.

## Pendientes antes de producción
- [ ] Permisos por usuario (hoy todos ven y modifican lo mismo; solo el administrador gestiona usuarios).
- [ ] Exigir contraseñas largas en Authentication y valorar segundo factor.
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
| `supabase/functions/usuarios/` | Alta y administración de usuarios |
| `sql/` | Tablas y reglas de acceso |

No incluye adjuntar PDF del trazo, consultar paqueterías, leer correos ni enviar avisos.

## Archivos adjuntos

Las fichas técnicas viven en Supabase Storage (espacio privado `fichas`). No viajan en el código ni en los SQL: al cambiar de cuenta hay que descargarlas y volver a subirlas.
