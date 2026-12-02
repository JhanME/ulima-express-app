# UL Express — frontend

Aplicación Flutter del Grupo 2 para pedidos y entregas dentro de la
Universidad de Lima. La primera vertical incluye autenticación institucional,
restauración de sesión, modo comprador y el panel operativo del estudiante
repartidor. Una sola cuenta puede alternar entre comprar y repartir cuando el
backend incluye la capacidad `COURIER`.

El flujo de reparto consume los contratos canónicos `/api/v1`: listado y
aceptación/rechazo de ofertas, recojo, inicio de traslado, seguimiento,
confirmación OTP, abandono previo al recojo e incidencia posterior. La
aceptación envía `Idempotency-Key` y evita dobles pulsaciones localmente; la
asignación exclusiva siempre la confirma el backend.

## Requisitos

- Flutter estable con Dart 3.13 o superior.
- Android Emulator, dispositivo físico o un destino Flutter compatible.
- Mockoon para usar el contrato provisional incluido en `flutter-agent/`.

## Inicio rápido

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=https://10.0.2.2:3001
```

La URL predeterminada también es `https://10.0.2.2:3001`, adecuada para que
un emulador Android acceda al host. Usa un override explícito en otros destinos:

- Windows/macOS: `https://localhost:3001`.
- Dispositivo físico: `https://<IP-LAN-DE-LA-PC>:3001`.
- Integración o producción: la URL HTTPS entregada por el ambiente.

No se desactiva la validación TLS. El certificado local debe ser confiable para
el dispositivo o emulador.

Los builds `debug` permiten HTTP cleartext para probar gateways locales como
`http://10.184.206.72:3001`. Los builds release mantienen la política segura de
Android y deben usar HTTPS.

## Backend simulado

Importa `flutter-agent/mockoon/ulexpress-delivery.openapi.json` en Mockoon,
configura el puerto `3001` y activa TLS. Las credenciales de demostración y las
respuestas de error disponibles están documentadas en `flutter-agent/README.md`.

## Calidad

```powershell
flutter analyze
flutter test --no-pub
flutter build apk --debug --no-pub
```

El directorio `mockup_ulimaexpress/` es una referencia visual local y está
ignorado por Git. Los recursos usados en runtime deben copiarse a `assets/`.
