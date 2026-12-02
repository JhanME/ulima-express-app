# Prompt inicial para el agente Flutter

Desarrolla el frontend móvil de UL Express en Flutter para Android e iOS. El mockup de Figma que recibirás es la fuente de verdad visual; los archivos incluidos en `docs/` son la fuente de verdad funcional y arquitectónica.

Antes de implementar, lee completamente `README.md` y los documentos de `docs/`. Ten presente que existe una inconsistencia histórica en la numeración de módulos: usa los nombres de dominio y códigos `RF` como referencia, no solo el número. El dominio prioritario es **Reparto y Seguimiento**, identificado por `RF4.1` a `RF4.11`.

## Arquitectura obligatoria

Usa MVVM y separa:

- View: widgets y pantallas sin HTTP ni reglas de negocio.
- ViewModel: estado de presentación, comandos y coordinación de casos de uso.
- Repository: interfaz de acceso a datos.
- API client/data source: HTTP y serialización.
- Domain models y DTOs separados.

Organiza el código por funcionalidades bajo `lib/features/`. Los ViewModels no deben depender directamente de Dio, Mockoon ni almacenamiento concreto. Conserva estados explícitos `initial`, `loading`, `success`, `empty` y `error`.

Si el proyecto es nuevo y no existen decisiones previas de paquetes, presenta primero una propuesta breve. Se puede usar Dio para HTTP, Provider o Riverpod para estado/inyección, go_router para navegación y flutter_secure_storage para JWT. No guardes tokens en SharedPreferences.

## Integración

El contrato provisional se encuentra en `mockoon/ulexpress-delivery.openapi.json`. Configura la URL mediante:

```text
--dart-define=API_BASE_URL=...
```

No escribas URLs dentro de widgets o repositorios. Centraliza headers, Bearer token, timeouts, errores y logging. Nunca registres token, OTP, datos personales ni ubicación exacta. No desactives la validación TLS globalmente y nunca aceptes certificados inseguros en release.

La aplicación solo consume APIs HTTPS; no se conecta directamente a PostgreSQL, Redis ni RabbitMQ.

## Reglas principales

- Un repartidor cambia entre `DISPONIBLE` y `NO_DISPONIBLE`; al aceptar una entrega pasa a `OCUPADO`.
- La ubicación requiere consentimiento y solo se comparte durante disponibilidad o entrega activa.
- La respuesta a una oferta debe poder hacerse en un máximo de tres interacciones.
- La aceptación puede responder `409` si otro repartidor ganó la asignación.
- Flujo normal: `BUSCANDO_REPARTIDOR -> ASIGNADO -> RECOGIDO -> EN_CAMINO -> ENTREGADO`.
- También existen `SIN_REPARTIDOR`, `EN_INCIDENCIA` y cancelación.
- Solo se abandona normalmente antes de `RECOGIDO`; después corresponde una incidencia.
- La entrega final se confirma con OTP.
- El backend es la autoridad final de autorización, concurrencia y transiciones.

## Calidad

Para cada flujo agrega pruebas unitarias del ViewModel y Repository, widget tests, pruebas de DTOs y al menos una prueba de integración con Mockoon. Cubre éxito, carga, vacío, timeout, `401`, `403`, `409` y `500` cuando corresponda.

Empieza inspeccionando el proyecto Flutter y el mockup. Luego informa:

1. qué estructura ya existe;
2. qué pantallas corresponden al primer flujo;
3. qué endpoints y payloads usarás;
4. qué supuestos siguen pendientes.

Primer flujo vertical: inicio de sesión de prueba, pantalla principal del repartidor, consulta de perfil y cambio de disponibilidad, con loading/error/success y pruebas. Ejecuta `dart format`, `flutter analyze` y `flutter test` antes de entregar. No hagas push sin autorización.
