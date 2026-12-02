# Demo de compra, cocina y reparto

Usa el gateway de desarrollo con los servicios de Usuarios, Catálogo, Pedidos y Reparto activos. Ambos Android deben poder alcanzar el gateway. Ejecuta `flutter devices` y abre una terminal por dispositivo.

```powershell
$gateway = 'http://10.184.206.72:3001'
flutter run -d ID_DEL_CELULAR "--dart-define=API_BASE_URL=$gateway"
# En la otra terminal define $gateway con el mismo valor.
flutter run -d ID_DEL_EMULADOR "--dart-define=API_BASE_URL=$gateway"
```

1. En el emulador inicia sesión como `repartidor2@aloe.ulima.edu.pe` con la contraseña de demo. En **Repartir**, confirma que el perfil está libre y activa la disponibilidad con el consentimiento solicitado. Si hay una entrega previa en curso, coordina su resolución con el comprador de ese pedido antes de iniciar la demo.
2. En el celular inicia sesión como `repartidor@aloe.ulima.edu.pe`. En **Comprar**, abre **Cafetería Central**, elige un producto disponible y agrégalo al carrito. Selecciona **Delivery**, elige uno de los puntos ofrecidos por el servidor, pulsa **Crear pedido** y luego **Pagar (prueba)**. Copia el ID mostrado en el detalle y espera **PAGADO**.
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
