# Demo de compra, cocina y reparto

Usa el gateway de desarrollo con los servicios de Usuarios, Catálogo, Pedidos y Reparto activos. Ambos Android deben poder alcanzar el gateway. Ejecuta `flutter devices` y abre una terminal por dispositivo.

```powershell
$gateway = 'http://10.184.206.72:3001'
flutter run -d ID_DEL_CELULAR "--dart-define=API_BASE_URL=$gateway"
# En la otra terminal define $gateway con el mismo valor.
flutter run -d ID_DEL_EMULADOR "--dart-define=API_BASE_URL=$gateway"
```

1. En el emulador inicia sesión como `repartidor2@aloe.ulima.edu.pe` con la contraseña de demo. En **Repartir**, confirma que el perfil está libre y activa la disponibilidad con el consentimiento solicitado. Si hay una entrega previa en curso, coordina su resolución con el comprador de ese pedido antes de iniciar la demo.
2. En el celular inicia sesión como `repartidor@aloe.ulima.edu.pe`. En **Comprar**, abre **Cafetería Central**, elige un producto disponible y agrégalo al carrito. Selecciona **Delivery**, elige un punto ofrecido por el servidor y pulsa **Crear pedido**. Pulsa **Continuar al pago**, selecciona **Yape** y pulsa **Confirmar e iniciar pago**. Tras la confirmación, pulsa **Ver mi pedido** y copia el ID cuando figure **PAGADO**.
3. En PowerShell, inicia sesión como encargado de Cafetería Central y avanza el pedido de la demo. Introduce la contraseña de demo cuando PowerShell la solicite.

```powershell
$api = 'http://10.184.206.72:3001/api/v1'
$staff = Get-Credential -UserName 'encargado@ulima.edu.pe' -Message 'Acceso de cocina de la demo'
$loginBody = @{
    email = $staff.UserName
    password = $staff.GetNetworkCredential().Password
} | ConvertTo-Json
$session = Invoke-RestMethod -Method Post -Uri "$api/auth/login" -ContentType 'application/json' -Body $loginBody
$headers = @{ Authorization = "Bearer $($session.accessToken)" }
$orderId = Read-Host 'ID de pedido mostrado en el celular'
$queue = Invoke-RestMethod -Uri "$api/cafeterias/caf-central/orders" -Headers $headers
$order = $queue.items | Where-Object id -eq $orderId | Select-Object -First 1
if ($null -eq $order -or $order.status -ne 'PAGADO' -or $order.deliveryMode -ne 'DELIVERY') {
    throw 'El pedido debe figurar como PAGADO y DELIVERY en la cola de Cafetería Central.'
}
$orderPath = "$api/orders/$([Uri]::EscapeDataString($orderId))/kitchen-status"
foreach ($status in @('EN_PREPARACION', 'LISTO_PARA_REPARTO')) {
    $payload = @{ status = $status } | ConvertTo-Json -Compress
    Invoke-RestMethod -Method Patch -Uri $orderPath -Headers $headers -ContentType 'application/json' -Body $payload |
        Select-Object id, status
    if ($status -eq 'EN_PREPARACION') {
        Read-Host 'Observa EN_PREPARACION en el celular y pulsa Enter para continuar' | Out-Null
    }
}
```

4. En el emulador, espera la oferta del pedido o desliza hacia abajo. Acéptala y copia el ID de entrega del seguimiento. Pulsa **Confirmar recojo** y **Iniciar traslado**.
5. En el celular, el pedido pasará a **LISTO_PARA_REPARTO**. Si el gateway omite el ID de entrega en el detalle, pulsa **Vincular seguimiento por ID** e introduce el ID mostrado en el emulador. La app comprueba que la entrega pertenezca al pedido. Comparte el **Código de entrega** de ese pedido con el repartidor.
6. En el emulador, pulsa **Confirmar con OTP** e introduce ese código. El emulador debe mostrar **ENTREGADO**. En el celular, espera el siguiente refresco o pulsa **Actualizar pedido** para ver **COMPLETADO**.

La demo usa `tok_visa` como pago aprobado y `tok_declined` para simular rechazo en Android debug. Los pedidos reales de este escenario generan su propio código de entrega.

## Caída de una instancia de reparto (ESC-18) con el APK release

Coordina con backend antes de empezar: apagar contenedores afecta a todos los que usan la EC2. Pide una entrega en **RECOGIDO** para `alex@aloe.ulima.edu.pe` (`scripts/demo/esc18-flutter.mjs preparar` en el repo backend); no la crees editando datos.

```powershell
flutter build apk --release
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

El APK release apunta a `http://18.220.121.36:3001` sin `--dart-define`. El indicador de instancia está siempre activo.

1. En el celular inicia sesión como `alex@aloe.ulima.edu.pe` y abre la entrega en **RECOGIDO**. Bajo el ID debe verse «Servicio principal» en verde.
2. En la EC2: `docker stop ulexpress-delivery-service`. La etiqueta pasa a «Reconectando…» (gris) si alguna lectura tarda, y luego a «Servicio de contingencia» (naranja) sin tocar nada.
3. Pulsa **Iniciar traslado**, incluso en los primeros segundos. Durante los 502/504 se ve «Reconectando…»; la app confirma el estado con `GET /deliveries/{id}` antes de repetir. La entrega termina en **EN CAMINO** una sola vez.
4. En la EC2: `docker start ulexpress-delivery-service`. La app sigue funcionando sin reiniciarla.
5. Repite con `docker stop ulexpress-delivery-service-backup` cuando sea el respaldo el que escribe, y vuelve a encenderlo al terminar.

## Trazabilidad de cambios de estado (ESC-REP-TRAZ-01)

En la pantalla de la entrega activa, **Historial de cambios** muestra cada cambio con su etiqueta, quién lo hizo (`actorLabel` del backend) y la fecha y hora local del celular (`occurredAt` del servidor). Si el backend no envía `actorLabel`, se ve «Actor no disponible».

1. Pide a backend una entrega en **RECOGIDO** para `alex@aloe.ulima.edu.pe` y confirma que su versión ya devuelve `actorLabel` en `GET /api/v1/deliveries/{id}/tracking`.
2. Instala el APK release (`adb install -r build\app\outputs\flutter-apk\app-release.apk`), inicia sesión y abre la entrega activa. Desliza hasta **Historial de cambios**.
3. Pulsa **Iniciar traslado**. El estado pasa a **EN CAMINO** y aparece el evento nuevo con su actor y la hora en que el servidor lo guardó.
4. Vuelve a **Repartos** y abre otra vez la entrega: el historial sigue visible mientras se actualiza.

## Aceptar una oferta en pocos toques (ESC-REP-USAB-01)

Cada tarjeta muestra recojo, destino, distancia, compensación, acciones y «Vence en mm:ss» calculado desde `expiresAt`. Aceptar pide una confirmación con los mismos datos y la cuenta en vivo. El celular debe tener la hora automática activada: la cuenta compara `expiresAt` con el reloj del teléfono.

Backend, en la máquina de Docker de la EC2: `node scripts/demo/usab-ofertas.mjs preparar` (libera a `alex@aloe.ulima.edu.pe` y crea las ofertas A y B, de 30 min).

1. En el celular, abre UL Express como `alex@aloe.ulima.edu.pe` en **Repartir**. En **Ofertas disponibles** se ven A y B con «Vence en 29:xx». Desliza hacia abajo si no se ven.
2. Vencimiento con la confirmación abierta: backend ejecuta `node scripts/demo/usab-ofertas.mjs vencer 20`. Desliza hacia abajo para refrescar: B muestra «Vence en 00:1x». Toca **Aceptar** en B y espera sin tocar nada: al llegar a cero, el diálogo muestra «Oferta vencida» y **Confirmar** queda deshabilitado. Toca **Cancelar**.
3. La tarjeta B muestra «Oferta vencida» con Aceptar y Rechazar deshabilitados y desaparece unos segundos después.
4. Aceptación en dos toques: en la oferta A toca **Aceptar** (toque 1) y **Confirmar** (toque 2). La app abre la entrega asignada.
5. Opcional: `node scripts/demo/usab-ofertas.mjs comprobar` verifica en el backend que aceptar B devuelve `409 OFFER_EXPIRED`; si eso ocurre desde la app, se ve «Oferta vencida. Ya no se puede aceptar.» y no se navega.

## Segunda ronda de ofertas para el mismo pedido

Si nadie acepta en la Ronda 1, el backend vuelve a ofrecer el mismo pedido en una Ronda 2 con otro `offerId` y otro `expiresAt`. Cuando la API envía `roundNumber`, la tarjeta muestra «Ronda N» junto a «Pedido #XXXXXX», que es igual en ambas rondas. Sin `roundNumber`, la tarjeta no cambia.

Requisito de backend: rondas desplegadas en `http://18.220.121.36:3001` y su script de preparación (Ronda 1 de ~20–30 s; la Ronda 2 usa el plazo normal de 30 min). `alex@aloe.ulima.edu.pe` debe estar DISPONIBLE, sin entrega activa y con ubicación registrada (la registra el script).

1. Backend, desde su repo (cierra la entrega activa de alex y registra su ubicación en el punto de recojo por 15 min):

   ```bash
   GATEWAY_URL=http://18.220.121.36:3001 node scripts/demo/rondas.mjs preparar 30
   ```

   Si pasan más de 15 min antes del paso 5, renueva la ubicación con `node scripts/demo/rondas.mjs ubicar`; sin ella la bandeja sale vacía y aceptar devuelve `409 COURIER_NOT_ELIGIBLE`. `node scripts/demo/rondas.mjs esperar` verifica desde backend que apareció la Ronda 2.
2. En el celular, abre UL Express como `alex@aloe.ulima.edu.pe` en **Repartir**. Aparece la tarjeta «Ronda 1 · Pedido #XXXXXX» con «Vence en 00:2x» (la Ronda 1 dura ~30 s).
3. Toca **Aceptar** en la Ronda 1 y no toques nada. Al llegar a cero, el diálogo muestra «Oferta vencida» y **Confirmar** queda deshabilitado. Toca **Cancelar**. La tarjeta queda como «Oferta vencida» unos segundos.
4. Espera la Ronda 2 (aparece ~30–60 s después de que vence la Ronda 1) o desliza hacia abajo para actualizar. Aparece «Ronda 2 · Pedido #XXXXXX» (mismo pedido) con un contador nuevo, «Vence en 29:xx».
5. En la Ronda 2 toca **Aceptar** y **Confirmar**. Se abre la entrega asignada.
