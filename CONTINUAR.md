# Cómo continuar el proyecto en otra computadora

Nota para retomar el trabajo con Claude Code. Responder en español; el usuario no es programador.

## Para retomar (cierre del 14 dic 2026)
- Rama `estructura-bd-etapa-1`, guardada pero **sin subir ni publicar**: solo existe en esta carpeta compartida.
- Último cambio de base: `sql/29`. Perfiles: administrador, ingeniería y producción.
- Para ver la rama hay que abrirla con un servidor local; la página publicada sigue siendo `main`.
- Los correos siguen en modo de pruebas en el navegador de Sergio (`correoPruebas`).

Pendiente del usuario:
1. Poner contraseña a `zcruz` (Catálogos → Usuarios → Editar).
2. Crear el usuario genérico `produccion` y decir qué permisos tendrá.
3. Capturar las causas de rechazo (catálogo vacío).

Sin probar: entrar a la pantalla con un usuario de Ingeniería o de Producción; guardar un usuario y un suaje láser desde el formulario.

- **Regla de correos (15 dic 2026):** ningún correo se envía solo. El sistema arma el correo (destinatarios, asunto, cuerpo y adjuntos) y abre el borrador en el Outlook de quien usa el sistema, para revisarlo y enviarlo a mano.

## Dónde está cada cosa
- Código: este repositorio (GitHub Pages publica la rama `main`; el usuario publica con *Push origin* en GitHub Desktop).
- Datos, usuarios, archivos y funciones: proyecto `eticom` en Supabase.
- Datos reales: solo en Supabase. Nunca subirlos a este repositorio, que es público.

## Reglas del proyecto
- Conservar el diseño existente; proponer el plan antes de construir cambios grandes.
- Avisar cuando un cambio modifique la base de datos y mantener `sql/01_esquema.sql` al día.
- No generar entregables hasta que el usuario lo pida.

## Estado
Fase de correcciones. Hecho: catálogos (proveedores, vendedores, materiales, ingeniería), solicitud de suaje con trazo y adjuntos, flujo por estatus con correos arrastrados y lectura de precios, envío de correo (ver `CORREO.md`).

## Estructura nueva (rama `estructura-bd-etapa-1`, sin publicar)
- Base: tablas y funciones `et_` (`sql/02` a `sql/06`), con usuarios propios (perfiles administrador, compras, vendedor, ingenieria, consulta). Las tablas anteriores siguen intactas y `main` las usa.
- La página de esta rama ya lee y guarda en `et_`.
- Suajes en `et_suajes` y placas en `et_placas`, una columna por dato (`sql/07`). `et_renglones` solo se usa para los inventarios (hojas).
- Regla del usuario: ningún dato agrupado en un solo campo (ni jsonb ni arreglos). `sql/08` lo corrige: inventarios en tablas propias, correos, surte, archivos, columnas de lista y auditoría en tablas hijas, y la medida separada. `et_renglones` ya no se usa.
- Lo anterior que quedó sin uso (`et_renglones` y las columnas agrupadas) se borró con autorización del usuario (`sql/09`).
- Falta: probarla con el usuario; Edge Functions (envío de correo y PDF) al final.
- Antes de publicar: volver a copiar lo capturado en las tablas anteriores (solicitudes, catálogos y cambios de listas), limpiar los registros de prueba en `et_` con autorización del usuario y ajustar el folio.

- Correos: solo se extraen y guardan datos; no se guarda el PDF, el correo ni imagenes. Las fichas tecnicas de Materiales SI se guardan (PDF o imagen), en almacenamiento de archivos y solo nombre y ruta en la base; pendiente de la etapa de archivos. El usuario va a mostrar sus formatos.

## Pendiente
- Sistemas: conectar Microsoft 365 según `CORREO.md` y probar un envío real.
- Ajustar la lectura de correos con ejemplos reales (fuera de este repositorio).
- Formato real de la solicitud de pedido.
- Definir qué usuario registra la entrada a Eticom (permisos).
- Solicitudes de los demás herramentales (hoy solo suaje).
- Procedimiento de reposiciones y reafilados.
- Borrar las capturas de prueba solo cuando el usuario lo pida.

## Al terminar las correcciones, recordar
El usuario pidió que se le recordara: producción debe revisar registros cuya flecha no cumple las reglas (13 digital/láser; 14 Nilpeter/FA; 16 MO; Monterrey 7 y 10; 11 solo Flexo México). Detectados: Nilpeter/FA 99 con 13, Digital México 2 con 14, Flexo México 2 con 13 y 1 con 1. No cambiar esos registros.

## Lectura de cotizaciones (14 dic 2026)
- Se pueden arrastrar correos .msg de Outlook (tambien .eml, .pdf, .txt). El archivo no se guarda.
- Al leer una cotizacion se toma el precio y se cruza contra lo solicitado. El cruce solo se muestra en pantalla.
- Probado con un ejemplo de Cocker (CRD Flexo) y con la cotización Q-580093 de Rotometrics. Falta uno con descuentos.
- El cruce solo muestra "Tú pediste" y "Ellos cotizan", sin marcar coincide/distinto. En Rotometrics: material = Capa 2; cavidades = "Número al Ancho" y "Número al Desarrollo"; separaciones = "Espacio al Ancho" y "Espacio al avance".
- Hecho (sql/10): catalogos de tipo de suaje, acabado y tipo de aplicacion; esquema del rollo; PDF de trazo y Excel para proveedor. Sin codigo de cliente, consecutivo, producto, disenador ni correccion; sin forma de envio.
- CRD Flexo es el distribuidor de Kocher + Beck: sus correos estan en ese proveedor.
- Falta: dar de alta los materiales, envio de correos (ultima etapa).
- Correo de cotizacion: boton 'Preparar correo' descarga un borrador de Outlook (.eml, sin enviar), uno por proveedor, con saludo segun la hora, tabla de datos y dos PDF (solicitud y diseno). Ya no va Excel. Si la forma no es rectangulo, circulo o cuadrado, el PDF de diseno es obligatorio y no se guarda. 'Numero de solicitud ETICOM' (la palabra 'referencia' se reserva para otro concepto).

## Confirmar pedido (14 dic 2026)
- La solicitud nueva exige todos los campos menos Notas (sql/11); el trazo PDF solo si la forma no es rectángulo, círculo o cuadrado.
- El botón «Confirmar pedido» (sql/12, et_confirmar_pedido) guarda precio y número de cotización, pone entrega esperada = hoy + 8 días, pasa a «Pedido enviado» y descarga el borrador .eml para Outlook.
- Pendiente: leer la confirmación del proveedor (fecha de salida de planta).
- Ficha: tres casillas de arrastre (Cotización, Confirmación, Guía). Se sustituye mientras la etapa no avance; las anteriores quedan bloqueadas; la guía también se captura a mano (sql/13).
- Una sola cotización por solicitud; número de cotización obligatorio; la confirmación adjunta el trazo (se guarda en et_trazos, sql/14).
- Pruebas: localStorage «correoPruebas» en el navegador dirige todos los borradores solo a ese correo. Los correos de proveedor los captura Sergio en Catálogos.
- En la ficha ya no se adjuntan trazos (solo al capturar). Cancelar solicitud no pide motivo y descarga el aviso de cancelación por proveedor.
- La solicitud cancelada tiene «Copiar a una solicitud nueva»; conserva el trazo si no cambian medida ni forma.
- Regla: los trazos que sube el usuario son intocables (mismo archivo y mismo nombre). Solo se generan o modifican los trazos que crea el sistema.
- Fecha de salida de fábrica del proveedor (sql/15): se lee de la confirmación o se escribe en la ficha. Las guías llegan por WhatsApp y se capturan a mano (no se leen mensajes).
- Pendiente: Sergio enviará el proceso de Rotometrics; ambos proveedores usan las mismas tres etapas. Una guía puede cubrir varias cotizaciones.
- Rotometrics (sql/16): el precio es el TOTAL; herramienta, flete y vigencia aparte; de la confirmación se leen pedido, serie y fecha de despacho; el aviso de despacho trae la guía. CRD y Rotometrics usan las mismas tres etapas.
- Sergio pidió quitar la «salida de fábrica»: ya no se muestra ni se lee. La columna y la función de sql/15 siguen en la base sin usarse (borrarlas solo si él lo autoriza).
- sql/17: borradas de la base la columna y la función de la salida de fábrica (autorizado por Sergio).
- Entrada de suajes (sql/18): en una solicitud En tránsito, "Registrar entrada" solo pide el número en producción; la herramienta se agrega a la lista con los datos de la solicitud y queda Disponible.
- Cancelaciones (sql/19): en cotización se cancela directo; con pedido confirmado queda "Cancelación pendiente" hasta que un administrador, con su contraseña, anote la respuesta del proveedor. En tránsito ya no se cancela. Los correos adjuntan solicitud y trazo.
- Registrar entrada también verifica el número grabado: con Rotometrics muestra el de su pedido y hay que confirmar que coincide; con los demás proveedores se escribe. Si no coincide, el botón "No coincide" permite escribir el que sí trae; se guardan los dos (sql/20).
- Listas de herramientas: en pantalla se ordenan por medida (eje y luego desarrollo) y no muestran la columna "No." (consecutivo interno) ni la etiqueta NUEVO. En Excel y PDF la columna "No." se numera 1, 2, 3... en el orden en que sale.
- Reposición / reafilado (sql/21): botón en la ficha de cada suaje; pide número grabado, causa (catálogo), si se terminó la producción (si no, pedido y cliente), vendedor, proveedor y notas. Crea una solicitud En cotización sin duplicar la herramienta y arma dos correos: solicitud a proveedor + Ingeniería y aviso a ventas + Ingeniería (si la producción sí se terminó, el aviso va solo a Ingeniería). Al proveedor no le llegan causa, notas ni datos de producción. Al llegar, Registrar entrada solo pide el número grabado.
- Pendiente: registrar a las personas de Ingeniería en Catálogos (hoy no hay nadie).
- Rechazo de herramienta (sql/22): botón junto al de reposición, catálogo "Causas de rechazo" (vacío: capturarlo en Catálogos). Mismo flujo que la reposición; la herramienta queda Rechazada (rojo) hasta registrar la entrada. Al crearlo no se escribe al proveedor: aviso a Ingeniería, y a ventas solo si la producción no se terminó. Folios: SOL nuevas, REP reposiciones, RCH rechazos; filtros en Solicitudes por tipo. SOL-0020 y SOL-0021 son reposiciones de prueba anteriores a los folios REP.
- Eliminar herramientas (sql/23): solo administrador o ingeniería, con motivo y contraseña. Catálogos → Herramientas eliminadas muestra quién, cuándo, por qué y el historial, y permite restaurar. Falta crear usuarios con perfil Ingeniería.
- Listas compactas: letra y espacios más chicos, sin desplazamiento lateral (revisado a 956 px de ancho).
- Cotizaciones y compras: solo quedan los filtros por tipo. La columna Alertas marca lo que lleva 24 horas hábiles (sin sábado ni domingo) sin avanzar, hasta antes de En tránsito. La alerta es roja y solo en pantalla: se decidió no enviar correos de recordatorio.
- Suajes Láser Digital (sql/24): se hacen en casa. Se registran con «+ Generar nuevo» en su lista; no salen en cotizaciones ni llevan reposición o rechazo.
- sql/25: Ingeniería puede generar suajes láser (solo en listas que se hacen en casa).
- sql/26: perfiles solo administrador, ingeniería y producción. Producción: un usuario genérico, solo ve (permisos por definir). Ingeniería hace lo que iba a hacer Compras (sql/27, reemplaza la restricción de sql/25).
- sql/28: el catálogo Ingeniería salió del menú; los correos se capturan en Usuarios (perfil Ingeniería). Usuario zcruz creado; falta que el administrador le ponga contraseña desde Usuarios.
- sql/29: borradas et_destinatarios, et_destinatario_correos y et_guardar_destinatario. Los correos de Ingeniería salen solo de Usuarios.
- Trazo de suaje: ahora lleva acotaciones: medida de la etiqueta al eje y al desarrollo, separaciones, y rótulo de la esquina, tanto en la etiqueta grande como en la formación.
- Reposiciones (15 dic): la solicitud va solo al proveedor e Ingeniería. Ventas recibe únicamente el aviso (con pedido y cliente, sin proveedor ni sus correos) y solo si la producción NO se terminó. Rechazos sin cambio.
- Asuntos de reposición y rechazo revisados por Sergio (15 dic): solicitud «SOLICITUD DE REPOSICIÓN / REAFILADO · PLACA…»; aviso «AVISO · Producción NO terminada · …» (reposición y rechazo); rechazo con producción terminada solo «RECHAZO de herramienta · placa…». Correos aprobados.
- Causas de reposición y de rechazo (sql/30): cada causa marca a qué tipos de herramental aplica (tablas et_causa_reposicion_herramentales / et_causa_rechazo_herramentales, función et_guardar_causa). Las 7 causas que ya existían quedaron aplicando a todos; Sergio debe ajustarlas en Catálogos. Hoy el formulario de reposición/rechazo (solo suajes) muestra las causas que aplican a «Suajes». Pendiente: cuando haya reposición en otros herramentales, filtrar por su tipo.
- Cilindros magnéticos ajustados con la lista física (sql/31, 15 dic 2026): FA6 (grupo fa) todos regulares y solo 144 y 148 con Quick Change; FA10 nuevo (grupo fa10), 15 dientes, todos Quick Change; México 10" el 80 = 2 piezas. PENDIENTE (Sergio lo revisa): cilindros impresores. La base los tiene mezclados en «FA10/FA6»; el PDF separa Nilpeter FA6 (20 dientes x 6 piezas) y FA10 (113:10,115:10,120:4,122:10,124:10,126:10,130:4,138:4,141:10,146:10,148:4,156:4,176:10); en la base sobran 102 y 106 y falta 146. Aquaflex, Gallus, Monterrey y Mark Andy ya coinciden con el PDF. Celdas cortadas por el escaneo (última columna de 10" y Monterrey) no se tocaron.

- Placas (sql/33, 15 dic 2026): el consecutivo del plano ("AAMMDD NN") salió del producto y vive en `et_placas.consecutivo` (450 placas lo traen, 550 quedan vacías); en el historial queda el texto anterior. 9 casos con otro formato se separaron a mano (316, 564, 605, 624, 657, 678, 918, 922, 952 de la lista Emboss / HS Digital). Las listas de placas muestran la columna CONSECUTIVO.
- Solicitud de placas (EN DISEÑO, sin construir): proveedor Casa Engraving; mismas 3 etapas que suajes. Cambios de Sergio: la fecha del proveedor es de promesa de ENVÍO; el cliente lo elige o escribe Zeltzin (no sale del plano); producto y consecutivo van separados; el número de placa lo asigna la base (siguiente número) al convertir la cotización en pedido; al llegar, producción solo da entrada (cambia estatus, sin asignar número); mismo flujo para las placas MO. Cada etiqueta puede tener varios tipos de placa (hot stamping, emboss, deboss, híbrida) y una solicitud puede traer dos modelos.
- Rotometrics (15 dic 2026): el precio que se toma de su cotización es SIN envío (el subtotal de herramienta); el flete se sigue mostrando aparte. Antes se tomaba el total con envío.

- Solicitud de placas (sql/34, 15 dic 2026, CONSTRUIDA): botón «Hot stamping / embosado» al crear una solicitud. Usa `et_solicitudes` con `herramental='placas'`; modelos en `et_modelos_placa` (producto, consecutivo, número de placa), tipos en `et_modelo_placa_tipos` y planos PDF en `et_planos_placa` (intocables). Cliente: se elige de los que ya hay en las listas o se escribe. Correos: cotización (solo al proveedor, con los planos), pedido (sin adjuntos, con el ID de cotización) y cancelación. La promesa de envío la captura quien confirma el pedido; en ese momento la base asigna el número de placa (siguiente de la lista; MO usa NN-MO). «Registrar entrada» (producción también puede) agrega las placas a su lista como Disponibles (`et_entrada_placas`). Se lee del plano: consecutivo y tipo (del nombre del archivo y del texto); el producto no se adivina. Cotización de Casa Engraving: se toma el TOTAL con IVA y el ID de cotización. Probado en la base con transacción deshecha; en pantalla solo se probó abrir el formulario y leer un plano. SIN PROBAR en pantalla: guardar una solicitud, cotización, confirmar pedido, entrada y cancelación (para no dejar registros de prueba).
- Prueba de placas en pantalla (15 dic 2026): se recorrió completo con SOL-0025 (cliente «CLIENTE DE PRUEBA», placa 1001 «TIO DILO BLANCO (PRUEBA)», consecutivo 171126 11, Emboss): solicitud, correo de cotización, lectura de la cotización de Casa Engraving (ID 18403, total con IVA; moneda MXN siempre en placas), confirmar pedido (asignó la placa 1001), confirmación, guía a mano, entrada y la placa apareció en la lista. QUEDAN registros de prueba hasta que Sergio autorice borrarlos: SOL-0025 (con su modelo y plano) y la placa 1001 de Emboss / HS Digital (al borrarla el siguiente número vuelve a ser 1001). No probado: cancelar una solicitud de placas, perfil producción dando la entrada, solicitud con dos modelos y lista MO.
- Registros de prueba de placas (SOL-0025 y placa 1001) BORRADOS con autorización de Sergio (15 dic 2026). La base quedó con 1000 placas y el siguiente número de placa es 1001. Los folios SOL-0024 y SOL-0025 quedaron saltados; ajustar el folio antes de publicar.

- DECISIÓN 15 dic 2026: cilindros magnéticos, cilindros impresores, suajes folding carton, sellos sonrisa y herramental de serigrafía NO llevan flujo de cotización (se canceló el plan de solicitudes de cilindros). Se agregan a mano, como los suajes láser: botón «+ Agregar herramienta» en las listas de consulta (cilindros impresores, folding carton, sellos y serigrafía) con la función `et_alta_hoja` (sql/35, probada con transacción deshecha y aplicada). Los cilindros magnéticos ya tenían su botón «+ Agregar cilindro». En «Nueva solicitud de cotización» solo quedan Suaje y Hot stamping / embosado. No probado en pantalla: guardar un renglón desde el formulario (solo se vio que cada formulario abre con sus campos).
- Placas con varios planos (sql/36, 15 dic 2026): cada etiqueta (modelo) acepta de 1 a 3 planos (uno por placa) y una solicitud puede traer varias etiquetas. Todo va en una sola cotización; el correo divide por etiqueta (una tabla por etiqueta, con su tipo de placa y sus planos) y adjunta todos los planos. Se sigue asignando un solo número de placa por etiqueta. Probado en la base con transacción deshecha (2 planos en una etiqueta, 1 en otra) y el formulario en pantalla (2 planos, quitar). SIN PROBAR en pantalla: guardar la solicitud y bajar el correo con varios planos.
- Vista previa del correo de placas (15 dic 2026): al pulsar «Enviar a cotización» se muestra la vista previa (Para, Asunto, adjuntos y cuerpo) ANTES de guardar; «Volver y corregir» regresa al formulario y «Guardar y preparar correo» guarda la solicitud y descarga el borrador para Outlook. Probado en pantalla hasta la vista previa y el regreso; NO se probó confirmar y guardar con el correo. Pendiente de decidir: poner la misma vista previa en suajes y en los correos de pedido/cancelación.
- Vista previa en todos los correos (15 dic 2026): además de placas, ahora muestran vista previa (Para, Asunto, adjuntos, cuerpo) con «Cancelar» / confirmar antes de descargar o de guardar: cotización de suajes y placas («Preparar correo»), confirmación de pedido (la vista previa sale ANTES de confirmar el pedido en la base), correo de confirmación, cancelación (antes de cancelar) y correo de cancelación, y los correos de reposición / rechazo. Probado en pantalla: cotización de un suaje (vista previa y cancelar sin descargar). SIN PROBAR en pantalla: pedido, cancelación y reposición con vista previa.

## Reposición y rechazo de placas (15 dic 2026)
- Las placas (Hot Stamping / Embosado) tienen el mismo flujo que los suajes: desde la ficha de la placa, botones «Rechazar placa» y «Solicitar reposición / reafilado» (sql/37_et_reposicion_placas.sql, ya aplicado).
- La placa conserva su mismo número; pasa a «En reposición / reparación» o «Rechazada» y al dar entrada (producción también) vuelve a Disponible sin agregar otra. Si se cancela la solicitud, vuelve a Disponible.
- Correos (igual que suajes): reposición → al proveedor (con plano, copia a Ingeniería) + aviso a ventas e Ingeniería si la producción no terminó; rechazo → solo aviso (ventas e Ingeniería, o solo Ingeniería si terminó), nada al proveedor. Pedido y cancelación como los de placas nuevas, con «Trabajo» y número de placa.
- La placa que ya existe en la lista no tiene plano: en el formulario se puede subir uno (opcional) para adjuntarlo al proveedor.
- Probado en pantalla (placas 3 a 7 de Emboss / HS Digital): reposición completa hasta la entrada, reposición con producción terminada + cancelar pedido, cancelar solicitud, rechazo con y sin producción terminada. No probado: lista HS MO, perfil producción dando la entrada.
- Registros de PRUEBA que hay que limpiar antes de publicar: SOL-0026, SOL-0027, SOL-0028, REP-0002, REP-0003 (en «Cancelación pendiente»: la placa 4 sigue «En reposición» hasta liberarla o limpiarla), REP-0004, RCH-0002, RCH-0003. Folios usados: no regresan.
- (15 dic, correcciones) En placas el concepto es solo «Reposición» (sin reafilado; sql/38). Todos los correos de placas (cotización, reposición, pedido, cancelación) llevan adjunta la «Solicitud de cotización» que arma el sistema (Solicitud_<folio>.pdf) + los planos de cada etiqueta; el pedido y la cancelación repiten esos mismos archivos. La cotización/confirmación del proveedor no se guarda, por eso no se adjunta. Registros de PRUEBA a limpiar: SOL-0029, REP-0005 (placa 3 en reposición, cancelación pendiente).

## 16 dic 2026
- Todas las zonas de adjuntar aceptan arrastrar y soltar. En placas se pueden soltar varios planos a la vez.
- El producto se lee del plano por posición (lector.js, campoPdf) y se toma del primer archivo. Si otro plano de la misma etiqueta no cuadra en consecutivo o producto, sale un aviso (no bloquea). PENDIENTE: el usuario va a confirmar si esa regla siempre aplica y si el producto viene siempre igual en los planos.
- Cliente y vendedor NO se llenan desde el plano (catálogo o teclado).

- (16 dic) Correo de PEDIDO: solo trazo (suajes) o planos mecánicos (placas) y el texto. Sin solicitud de cotización y sin la cotización del proveedor (esa no se guarda).

- (16 dic) Planos de placas y trazos de suaje: se siguen guardando en la base hasta nuevo aviso. PENDIENTE a futuro: borrarlos un tiempo después de que entra el material (antes definir el plazo, por rechazos y reposiciones tardías).

- (16 dic) Cotización de placas: si el PDF del proveedor no menciona algún consecutivo/producto o tipo de placa pedido, avisa (no bloquea) y el aviso queda en la nota de la cotización. Una placa puede venir en 2 o 3 partidas. Probado solo con la cotización de Casa Engraving; falta probar con otros proveedores.

- (16 dic) Cancelar cotización cargada (sql/39): antes de confirmar el pedido, la casilla verde se vuelve roja y pide '¿Estás seguro?'. La cotización pasa a et_cotizaciones_canceladas. Arrastrar otro archivo encima sigue sustituyendo. Probado: base (deshecho) y pantalla presionando 'No'; falta probar 'Sí' en pantalla.

- (16 dic) La confirmación del proveedor ya no se puede sustituir una vez recibida (sql/40).

- (16 dic) Guía: se reporta una sola vez (sql/43). Después se oculta la captura a mano y no se puede arrastrar ni sustituir; solo actualizar estado. Consecuencia: no se puede agregar el tramo Local ni corregir un número mal tecleado.

- (16 dic) Suajes: al guardar la solicitud se descarga el borrador, como en placas. El usuario quiere que abra directo en Outlook como mensaje nuevo: hoy se logra marcando en Chrome 'Abrir siempre archivos de este tipo' para .eml. Crear el borrador directo en el buzón requeriría conectar Microsoft 365 (etapa de Edge Functions).

## 16 dic 2026: base vaciada para entregar a Sistemas
- Borrado (autorizado): solicitudes y todo lo suyo, historial, auditoria y TODAS las listas de herramientas (suajes, placas, cilindros magneticos e impresores, sellos sonrisa, folding carton, serigrafia). Folios reiniciados.
- Se conservan: usuarios, vendedores, proveedores, correos, materiales, acabados, aplicaciones, tipos de suaje, causas, definicion de listas. Las tablas autorizados/catalogos/documentos no se tocaron.
- Respaldo de todas las tablas et_ de antes del borrado: esquema respaldo_20261216 en la base (la pagina no lo ve). Borrarlo cuando ya no haga falta.
- Falta: cargar de nuevo las listas de herramientas; quitar el modo de pruebas (localStorage correoPruebas) en los navegadores; subir la rama a GitHub (pendiente de autorizacion).
- Los pendientes anteriores sobre datos (consecutivos a confirmar, impresores FA6/FA10) aplican al volver a cargar las listas.

## 2026-12-21 - Datos de prueba restaurados (a peticion de Sergio)
- Se copiaron de vuelta, desde el respaldo `respaldo_20261216`, las 22 tablas que se habian vaciado (solicitudes, cotizaciones, guias, movimientos, historial, auditoria, suajes, placas, cilindros, sellos, serigrafia, folding, trazos, reposiciones, modelos y planos de placa). Los catalogos y usuarios no se tocaron.
- Conteos verificados: iguales al respaldo en todas las tablas. Triggers de nuevo habilitados.
- Folios ajustados para que no choquen: la siguiente solicitud sera SOL-0035 y la siguiente reposicion la 7.
- Es informacion de PRUEBA, no de produccion. El respaldo sigue intacto en `respaldo_20261216`.
- Servidor local de consulta: http://localhost:8766/index.html (se levanta con ver.ps1 de la carpeta temporal de la sesion; si se reinicia la computadora hay que volver a iniciarlo).


## 2026-12-21 - Nueva sección "Armados" (herramienta de ChatGPT integrada)
- Botón nuevo **Armados** junto a "Distorsión suajes flexografía" (`index.html`: SECS, TOP, sección `#armSec`, función `montarArmados`). Usa la sesión y los usuarios que ya existen; cualquier usuario con sesión la ve.
- La herramienta vive en `armados.js` (se carga solo al abrir la sección). Es la lógica de `Eticom_Armados_Sistemas.html` sin cambiar sus reglas de cálculo; solo se cambió el diseño (sistema ETICOM) y se aisló para que no choque con el resto de la página.
- Cambio de funcionamiento: en cada grupo de medida hay una columna **No. de suaje**. Al escribir, ofrece los suajes de **Digital México, Digital MTY y Suajes Láser Digital** (se leen de las listas ya cargadas, `window.eticomSuajesArmados`, sin función nueva en la base) con su medida, forma y cavidades al eje. Al elegir uno se llenan las cavidades al eje (se pueden corregir a mano). Si la medida del suaje no coincide con la del grupo, avisa en rojo pero no bloquea.
- El pedido sigue en memoria y se guarda/abre como archivo JSON. El JSON ahora trae, por grupo, `suajeLista` y `suajeNumero` (cada dato en su campo); los JSON anteriores siguen abriendo.
- **No hay cambios en la base de datos** (no hay script nuevo en `sql/`). Tampoco se guarda nada de Armados en la base todavía.
- Probado: pantalla con suajes de ejemplo y con las listas reales (2,794 suajes de las tres listas), elegir suaje, aviso de medida distinta, suaje sin cavidades, cálculo de armados, guardar y volver a abrir el JSON. No probado: imprimir / PDF, importar un Word real de pedido, pantalla de celular.
- Pendiente (cuando Sergio lo pida): guardar pedidos y armados en la base (tablas `et_` con historial), conectar más datos, definir si un suaje "no disponible" debe advertirse.


## 2026-12-21 - Armados: tres opciones cuando el excedente pasa del 10%
- El 10% se mide sobre **todo el pedido** (como ya estaba). En la hoja 03 aparecen tres pestañas:
  1. **Opción 1 · Con excedentes**: el cálculo original. Si pasa del 10% sugiere la Opción 2.
  2. **Opción 2 · Quitando cavidades**: quita cavidades de las medidas donde más excedente se quita por cada metro impreso extra, hasta quedar dentro del 10%. Muestra cuántos metros y armados cuesta de más. Si logra el 10% sugiere la Opción 3.
  3. **Opción 3 · Armados + SKU solos**: mantiene todas las cavidades y saca de los armados los SKU que más excedente causan; cada uno corre solo, uno tras otro. (El criterio de qué SKU separar lo decidí yo; Sergio pidió revisarlo.)
- Si ninguna opción logra el 10% lo dice. Las opciones se reinician cuando cambia el pedido. La hoja impresa muestra qué opción se usó.
- Es solo cálculo en pantalla; no hay cambios en la base. Probado con un pedido de prueba que daba 24.4% (Opción 1), 9.8% (Opción 2, +25 m) y 9.8% (Opción 3). Pendiente revisar con pedidos reales y decidir si la Opción 3 también debe poder separar medidas completas.
- Tablas de Grupos/SKU/Armados más compactas, y se quitó el botón "Casos especiales" de las hojas 01 y 03.

- Opción 2 corregida (Sergio): solo quita cavidades en medidas con varios SKU; las medidas de un solo SKU conservan todas las cavidades del suaje aunque corran más metros. Si así no llega al 10%, lo avisa y sugiere la Opción 3.

- Opción 2 (ajuste 2, con el pedido de prueba 150863): la reducción de cavidades se aplica por armado, no por medida completa. Solo bajan los armados con varios SKU (5 a 4 cavidades); un armado de un solo SKU (SOPES) conserva las 5 cavidades del suaje.

- Opción 3 corregida: va sacando SKU del armado compartido (el que deja menos excedente en cada paso) hasta quedar dentro del 10%, sin quitar cavidades. Pedido 150863: 5 armados individuales con 5 cavidades, 0 extra.

- Hoja 03 más resumida: el cuadro verde/rojo ahora es una tabla corta (etiquetas extra, máximo 10%, armados, metros; entre paréntesis lo de la Opción 1) y se quitaron los textos largos de explicación.

- Armados con diseño de tiras de etiquetas (una tira por armado, color por SKU, tabla plegada en 'Ver detalle'). Nuevo botón 'Editar armados' por medida: se mueve un SKU a otro armado (arrastrando o con la lista 'Mover a…'); las cavidades y piezas se recalculan solas y los totales y el 10% se actualizan en vivo. 'Volver al cálculo automático' deshace. Se guarda en el JSON del pedido (armadosManuales: una fila por SKU con su armado). Cambiar de opción 1/2/3 borra los armados a mano. Pendiente: probar con Word real, impresión y arrastrar con el mouse (probado con las funciones, no con el arrastre físico).

- Editar armados ahora es solo por intercambio: se arrastra un SKU sobre otro (o sobre el riel de otro armado, que escoge el mejor SKU para cambiar) y se cambian de armado entre si. Solo dentro de la misma medida, acabado, suaje y material; si no coincide, avisa y no deja. Nunca se duplica ni se pierde un SKU. Alternativa sin mouse: lista 'Cambiar con...' en cada etiqueta.

- Regla del 10% corregida (Sergio): se aplica por FAMILIA (misma medida, acabado, suaje y material); ya no hay un 10% global del pedido. El cuadro de opciones tiene una fila por familia y las Opciones 2 y 3 se calculan por separado en cada una.
- Arrastrar etiquetas: se cambio el arrastre nativo del navegador (fallaba) por arrastre con el puntero (mouse o dedo); probado con arrastre real. Ya no hace falta pulsar 'Editar armados' antes. Si el cambio no cabe en las cavidades, avisa en rojo.

- Hoja 03 sin scroll: una pestaña por medida (familia), los armados se reparten en hojas con flechas ◄ ► (la cantidad por hoja se ajusta a la altura de la pantalla), encabezado compacto en una sola fila y tabla de diferencias plegada. Al imprimir salen todos los armados de todas las medidas.

- Armados: se quito el boton 'Editar armados'. Solo se pueden intercambiar (arrastrando) etiquetas identicas (mismas piezas pedidas, mismas cavidades y mismas piezas por cavidad) dentro de la misma medida/acabado/suaje/material, asi la produccion no cambia. Cada hoja (flechas) junta todos los armados que son intercambiables entre si; los que no, van juntos en una sola hoja (con scroll si hace falta).

- Armados, etapa 1 (pantalla unica): se quitaron las pantallas 01/02/03, los botones de calcular, los KPI, textos de ayuda y los dialogos 'Casos especiales' y 'Borrar datos'. Ahora hay una tabla con una fila por medida (suaje, cavidades y resultado con semaforo del 10%) y debajo las tiras de la medida elegida. Si la Opcion 1 pasa del 10%, se propone sola la mejor opcion (la que cumple con menos metros) y las 3 quedan en un selector. Barra: Nuevo pedido, Imprimir/PDF, Guardar pedido. 'ver / editar SKU' esta junto al folio. Pendiente: etapa 2 (catalogos de suajes a tablas de la base) y etapa 3 (documento de datos para Sistemas). Al imprimir no sale la tabla de medidas.

- Armados, impresion: ya no se deja una hoja en blanco al inicio (la medida puede partirse entre hojas, pero cada armado va completo) y las tiras salen mas bajas. Pedido de prueba de 49 armados y 4 medidas: de 11 a 8 hojas.

- Armados, lectura del pedido: ya no se rechaza todo el pedido por una partida. Cada partida queda como entra / descartada (suajes, envios, grabados, bolsas, cajas, rollos) / error (no se entiende o no hay datos para pasar a piezas) / aviso, y se muestra en un cuadro 'Revision del pedido' (se guarda en el JSON como revision). Millares de juegos SECUENCIALES: una sola partida por juego (frente y dorso), tipoCorrida='JUEGO SECUENCIAL' separa el grupo y los metros cuentan el doble por cavidad. Juegos 'juntos' (frente y dorso en cavidades distintas) o sin decir cual: error, pendiente de programar. Se avisa si falta una comilla en el nombre, si frente y dorso traen el mismo nombre o si el consecutivo se repite. Pendiente: juegos juntos, pedidos con cuello/frente/dorso de medidas distintas, probar impresion.

- Armados, juegos juntos: un juego que no dice 'secuencial' se toma como frente y dorso juntos (tipoCorrida='JUEGO JUNTO') con aviso; se confirma con las Observaciones del suaje elegido (deben decir frente y dorso / fte y dso / fte y rev). Cada par frente+dorso usa 2 cavidades (cavidades pares); los metros no se duplican. Se pasa la columna Observaciones de las listas de suajes a Armados (index.html, obs) y se muestra en el buscador. Cuello/frente/dorso de medidas distintas: se separan por medida (cada medida es su propio grupo). Interpretacion de pedidos cerrada por el usuario.

- Armados: todas las cavidades van en una sola fila al eje. Se ven 12 y el resto con barra de desplazamiento lateral. Al imprimir se acomodan en filas de 12.

- Armados: corregido que la sección se quedaba visible debajo de Suajes y otras pestañas (una regla de estilo anulaba el atributo oculto). Armados es pestaña aparte y solo se ve cuando se abre.

- Armados manual (mientras Sistemas migra): artefacto privado https://claude.ai/artifact/L2qZQEZfa7MhN9hJCiYDbk con las cavidades capturadas a mano, sin buscador de suajes. Copia local: armados-manual.html (no se sube a GitHub).
