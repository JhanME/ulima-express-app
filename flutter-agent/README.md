# Paquete de contexto para el frontend Flutter

Este paquete permite desarrollar el frontend de **UL Express** sin acceso al repositorio de documentación original.

## Contenido

- `PROMPT_INICIAL.md`: contexto y reglas para el agente de desarrollo.
- `docs/`: decisiones y requisitos copiados del repositorio de arquitectura.
- `docs/2/2.1/2.1.7/capturas/`: prototipo de interfaz disponible en el repositorio.
- `mockoon/ulexpress-delivery.openapi.json`: contrato OpenAPI importable en Mockoon.
- `mockoon/ulexpress-delivery.mockoon.json`: entorno nativo generado para Mockoon, si está presente.

## Importar el JSON en Mockoon

1. Abrir Mockoon.
2. Seleccionar **New local environment from OpenAPI/Swagger**.
3. Elegir `mockoon/ulexpress-delivery.openapi.json`.
4. Configurar el puerto `3001`.
5. Iniciar el entorno y probar `GET /health`.

También se puede abrir directamente `ulexpress-delivery.mockoon.json` cuando se incluya en este paquete.

## HTTPS local

Las rutas de certificados son propias de cada computadora y no se guardan en el contrato OpenAPI.

En Mockoon:

1. Abrir la configuración del entorno.
2. Activar TLS.
3. Seleccionar certificado y llave PEM, o un archivo PFX/P12.
4. Reiniciar el entorno.

No se debe desactivar la validación TLS en versiones release de Flutter. Para desarrollo, se debe instalar o confiar explícitamente en la CA local. Si todavía no hay certificados, se puede usar HTTP únicamente en desarrollo.

## URLs desde Flutter

- Windows/macOS hacia Mockoon: `https://localhost:3001`.
- Android Emulator hacia el host: `https://10.0.2.2:3001`.
- Dispositivo físico: `https://<IP-LAN-DE-LA-PC>:3001`.

Ejemplo:

```powershell
flutter run --dart-define=API_BASE_URL=https://10.0.2.2:3001
```

## Datos de prueba

- Usuario: `repartidor@aloe.ulima.edu.pe`
- Configura en Mockoon una contraseña de prueba, un token ficticio y un código de entrega exclusivos para ese entorno.
- Oferta: `offer-001`
- Entrega: `delivery-001`

Mockoon puede seleccionar manualmente cualquiera de las respuestas generadas para probar errores `400`, `401`, `403`, `404`, `409` y `429`.

## Alcance del contrato

El contrato cubre:

- inicio de sesión de prueba;
- perfil y disponibilidad del repartidor;
- consentimiento y actualización temporal de ubicación;
- consulta, aceptación y rechazo de oportunidades;
- estados `ASIGNADO`, `RECOGIDO`, `EN_CAMINO` y `ENTREGADO`;
- seguimiento para comprador y repartidor;
- confirmación mediante OTP;
- abandono antes del recojo;
- incidencias posteriores al recojo.

Es un contrato provisional para frontend. Cuando exista un OpenAPI oficial del backend, se debe comparar y versionar cualquier cambio antes de reemplazarlo.
