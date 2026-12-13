# Envío de correos con Microsoft 365 (para Sistemas)

Al enviar una solicitud de cotización, la función `correo` de Supabase manda los correos desde un buzón de Eticom con Microsoft Graph. Mientras no existan los cuatro secretos, no se envía nada y la página lo avisa.

## 1. Buzón remitente
Crear o elegir un buzón compartido, por ejemplo `herramentales@<dominio>`.

## 2. Registrar la aplicación (Microsoft Entra)
1. Registros de aplicaciones → Nuevo registro → solo este directorio. Nombre: `ETICOM Herramentales`.
2. Certificados y secretos → Nuevo secreto de cliente. Anotar su fecha de caducidad: al vencer, el envío se detiene.
3. **No** agregar el permiso `Mail.Send` en Entra: daría acceso a enviar como cualquier buzón de la empresa.

## 3. Autorizar solo ese buzón (Exchange Online PowerShell)
El `ObjectId` es el de **Aplicaciones empresariales**, no el del registro.

```powershell
Connect-ExchangeOnline
New-ServicePrincipal -AppId <AppId> -ObjectId <ObjectId> -DisplayName "ETICOM Herramentales"
New-ManagementScope -Name "ETICOM Herramentales" -RecipientRestrictionFilter "PrimarySmtpAddress -eq '<buzon>'"
New-ManagementRoleAssignment -App <ObjectId> -Role "Application Mail.Send" -CustomResourceScope "ETICOM Herramentales"
Test-ServicePrincipalAuthorization -Identity <AppId> -Resource <buzon>
```

Los cambios pueden tardar un par de horas en aplicar.

## 4. Capturar los secretos en Supabase
Proyecto → Edge Functions → Secrets. Los captura Sistemas directamente; no se mandan por correo ni por chat, ni se suben a GitHub.

| Nombre | Valor |
|---|---|
| `MS_TENANT_ID` | Id. de directorio |
| `MS_CLIENT_ID` | Id. de aplicación |
| `MS_CLIENT_SECRET` | Valor del secreto |
| `MS_REMITENTE` | Dirección del buzón |

## 5. Probar
Poner correos internos en Ingeniería, en un proveedor de prueba y en un vendedor, y crear una solicitud. Revisar los enviados del buzón.

## Quién recibe qué
- Ingeniería y cada proveedor elegido (un correo por proveedor): especificaciones, trazo y adjuntos.
- Vendedor: solo el aviso de que se solicitó la cotización.
- Adjuntos que pasen de unos 2.5 MB en total viajan como enlaces que caducan en 7 días.
- Solicitud de pedido: solo al proveedor cuya cotización se confirmó, con el PDF del pedido, el trazo y los adjuntos.
