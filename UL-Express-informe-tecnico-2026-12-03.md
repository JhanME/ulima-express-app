# Informe técnico de UL Express Flutter

**Fecha de auditoría** · 3 de diciembre de 2026

El árbol de trabajo contiene autenticación institucional, solicitud de rol repartidor, compra y seguimiento de entrega. La rama publicada incluye la solicitud de rol y su integración con Perfil. El catálogo con imágenes, las pantallas de pago simulado y la actualización de iconos y splash siguen como cambios locales.

La auditoría original fue de solo lectura. Se inspeccionaron el frontend, los contratos y archivos locales del backend, y el APK existente. Durante esa auditoría no se ejecutaron operaciones contra un servidor, no se regeneraron artefactos y no se hicieron commits ni push.

## 1. Git

| Elemento | Estado observado |
|---|---|
| Rama | `feat/auth-account-access` |
| Commit | `83c811f7bd88dcec015abc01401efa22ecf46bd1` — `feat(auth): add courier role request flow` |
| Seguimiento remoto | `HEAD` coincidía con la referencia local de `origin/feat/auth-account-access` |
| Worktree | 37 archivos rastreados modificados, 6 entradas sin seguimiento y ningún cambio preparado |
| Cambios locales | Catálogo e imágenes de referencia, pago demo, pruebas de compra, iconos y splash de Android/iOS, y `DEMO.md` |

## 2. Arquitectura

`lib/main.dart` compone las dependencias y `lib/app.dart` elige la experiencia según la sesión. Las features son `auth`, `buyer`, `courier` y `delivery`, con infraestructura compartida en `lib/core`.

| Capa | Implementación |
|---|---|
| Vista y ViewModel | Las pantallas delegan las operaciones en ViewModels con `ChangeNotifier`. `Provider`, `ChangeNotifierProvider` y `ListenableBuilder` enlazan estado e interfaz. |
| Repositorios y fuentes remotas | Los repositorios exponen operaciones de dominio. Los data sources construyen las solicitudes mediante `ApiClient`. Auth y reparto emplean DTO explícitos. Compra mapea respuestas a modelos en `PurchaseRepositoryImpl`. |
| Almacenamiento | `FlutterSecureStorage` respalda token, usuario, preferencia de modo y solicitud pendiente. Con «Recordar sesión» desactivado, las credenciales de sesión viven en memoria. |
| Navegación | `MaterialApp` y `AppSessionController` alternan carga, acceso y sesión activa. `AuthAccessViewModel` gobierna las pantallas de acceso. El contenedor autenticado conserva los ViewModels al cambiar entre Comprar, Repartir, Perfil y seguimiento. |
| Errores | `ApiClient` aplica timeout de 15 segundos y conserva estado HTTP, código, `traceId` y `Retry-After` numérico o `details.retryAfterSeconds`. Cada feature interpreta el resultado. El `401` autenticado invalida la sesión en los flujos conectados al controlador. El `403` de Reparto devuelve a Comprar y bloquea ese modo durante la sesión. |

Autenticación y solicitud de rol traducen errores a mensajes seguros. En compra, el mensaje genérico todavía puede provenir de la API.

## 3. Autenticación

El contrato local de Usuarios es OpenAPI **1.2.0**. Las rutas de la tabla usan el prefijo `/api/v1`.

| Función | Ruta | Comportamiento observado |
|---|---|---|
| Registro | `POST /auth/register` | Envía `fullName`, `email` y `password`. Normaliza y valida los dominios `@aloe.ulima.edu.pe` y `@ulima.edu.pe`. Valida nombre y contraseña de 8–128 caracteres con letra y número, además de la confirmación. El formulario no incluye selector de rol. |
| Verificación | `POST /auth/verify` | Envía correo y código de seis dígitos. La pantalla informa la vigencia de 15 minutos, sugiere revisar correo no deseado y vuelve al login tras verificar. |
| Reenvío | `POST /auth/verification/resend` | Mensaje genérico y espera de 60 segundos tras una respuesta aceptada. En `429` aplica el tiempo de la API si existe. |
| Login | `POST /auth/login` | Recibe el JWT y el usuario con roles y capacidades. Guarda la sesión según «Recordar sesión». `ACCOUNT_NOT_VERIFIED` ofrece abrir verificación con el correo conservado. |
| Restauración | `GET /users/me` | Reconstruye la sesión local y consulta el perfil. Limpia datos incompletos y descarta la sesión en `401` o `403`. Puede conservar la sesión local ante indisponibilidad temporal. |
| Logout | `POST /auth/logout` | Intenta el cierre remoto y limpia la sesión local incluso si la API falla. |
| Recuperación y reset | `POST /auth/password/forgot` y `POST /auth/password/reset` | Respuesta genérica en recuperación. El reset valida código, nueva contraseña y confirmación. Al completarse limpia la sesión local y vuelve al login. |

Se distinguen `INVALID_INSTITUTIONAL_EMAIL`, `VALIDATION_ERROR`, `EMAIL_ALREADY_REGISTERED`/`EMAIL_ALREADY_EXISTS`, `ACCOUNT_NOT_VERIFIED`, `ACCOUNT_DISABLED`, `INVALID_CREDENTIALS`, `INVALID_CODE`, `CODE_EXPIRED`, `CODE_ATTEMPTS_EXCEEDED`, `EMAIL_ALREADY_VERIFIED`, límites de frecuencia y `MAIL_DELIVERY_FAILED`. También se manejan timeout, red, `401`, `429` y `500/502/503/504`. Los formularios bloquean peticiones concurrentes. La sesión persistida excluye contraseñas y códigos de verificación.

Pantallas principales en `login_page.dart`, `auth_account_form.dart` y `auth_access_page.dart`. Cobertura en `auth_access_flow_test.dart`, `login_view_model_test.dart`, `auth_repository_impl_test.dart` y `app_session_controller_test.dart`.

## 4. Cuenta única y rol repartidor

**Comprar → avatar del AppBar → Ver perfil → Modo repartidor → Solicitar ser repartidor.** La solicitud está dentro de Perfil. El panel del avatar contiene el acceso a Perfil y el selector de modo.

`POST /api/v1/users/me/courier-role-request` usa la sesión autenticada y envía una petición sin cuerpo. El cliente interpreta el `202` con `requestId` y `PENDING`. El servidor garantiza la idempotencia de la solicitud pendiente.

| Estado | Comportamiento |
|---|---|
| `ELIGIBLE` | Muestra «Solicitar ser repartidor» si la cuenta carece de habilitación y de solicitud conocida. |
| `REQUESTING` | Muestra carga y bloquea pulsaciones repetidas. |
| `PENDING` | Muestra la solicitud pendiente y «Actualizar estado», que consulta `GET /api/v1/users/me`. |
| `APPROVED_RELOGIN` | El perfil tiene `courierEnabled=true` y la sesión conserva los roles emitidos en el login anterior. Ofrece cerrar sesión y volver a ingresar. |
| `COURIER_ACTIVE` | La sesión tiene `COURIER` y el perfil tiene `courierEnabled=true`. Aparece Repartir en el selector. Comprar sigue disponible en la misma cuenta. |

El contrato y el DTO de `/users/me` carecen de `courierRoleRequestStatus`. Flutter guarda `requestId` y `PENDING` en almacenamiento seguro por `userId`, lo restaura en el mismo dispositivo y lo borra al confirmar la habilitación. Con `courierEnabled=false`, el cliente carece de evidencia para distinguir una solicitud pendiente de una rechazada. Se consulta el perfil al restaurar sesión, al abrir Perfil y al actualizar manualmente. La aprobación se comprueba sin polling.

`409 COURIER_ALREADY_ENABLED` vuelve a consultar el perfil. `401` limpia la sesión. `429` aplica `Retry-After` cuando existe. Timeout, red y fallos del servicio permiten reintentar con mensajes seguros. Cambiar de modo modifica la vista y la preferencia. La disponibilidad y la entrega activa se mantienen. Las pruebas principales están en `courier_role_flow_test.dart` y `buyer_home_page_test.dart`.

## 5. Compra

| Función | Endpoints bajo `/api/v1` | Evidencia funcional |
|---|---|---|
| Catálogo | `GET /cafeterias`, `/cafeterias/{id}`, `/cafeterias/{id}/categories`, `/cafeterias/{id}/products`, `/products/{productId}` | Lista, catálogo y ficha. Bloquea agregar productos no vendibles o de cafetería cerrada. El árbol local incluye fotos de referencia. |
| Carrito | `GET /cart`, `POST /cart/items`, `PATCH` y `DELETE /cart/items/{itemId}` | Envía identificadores y cantidades. Presenta importes del servidor. El backend aplica la regla de una cafetería y Flutter traduce `409 CART_DIFFERENT_CAFETERIA`. |
| Checkout | `GET /delivery-points`, `POST /orders/checkout` | Recojo o entrega. La entrega requiere un punto válido. Envía `Idempotency-Key` y reutiliza la clave al reintentar el mismo checkout tras un fallo. |
| Pago | `POST /orders/{id}/payments` | Demo limitada a debug. El árbol local incorpora selección Yape/Plin/Tarjeta, procesamiento y confirmación. El servidor devuelve aprobación o rechazo. El OpenAPI local reserva `Idempotency-Key` para checkout y describe el pago por transacción. |
| Pedido y seguimiento | `GET /orders/{id}`, `/orders/me/history`, `/deliveries/{id}`, `/deliveries/{id}/tracking` | Detalle, historial y refresco manual o cada 10 segundos en el pedido. Usa el ID de entrega devuelto o permite vincularlo manualmente tras comprobar que la entrega pertenece al pedido. |

Estados visibles del flujo principal: `PENDIENTE_PAGO`, `PAGADO`, `EN_PREPARACION`, `LISTO_PARA_REPARTO` y `COMPLETADO`. También contempla `LISTO_PARA_RECOJO` en el flujo de pago. El OTP se recibe en el detalle y se muestra si coincide el comprador con el usuario de sesión. La autorización efectiva corresponde al backend.

`purchase_view_model_test.dart` cubre catálogo cargado/vacío/error, producto no vendible, conflicto de cafetería, checkout idempotente, pago aprobado y rechazado, estados de cocina y visibilidad del OTP con respuestas simuladas.

## 6. Reparto

| Función | Evidencia en el cliente |
|---|---|
| Perfil y disponibilidad | `GET /api/couriers/me` y `PATCH /api/couriers/me/availability` conservan el alias `/api`. Manejan `NO_DISPONIBLE`, `DISPONIBLE`, `OCUPADO`, consentimiento e identificador de entrega activa. |
| Ofertas | `GET /api/v1/delivery-offers?status=PENDING`, más filtro local de estado y vigencia. Pull-to-refresh y polling cada 10 segundos, cancelado al salir, ocultarse o destruir el ViewModel. |
| Aceptar/rechazar | `POST /api/v1/delivery-offers/{offerId}/accept` y `/reject`. Aceptación con `Idempotency-Key` y bloqueo de dobles pulsaciones. `200` confirma y abre seguimiento. `409 OFFER_ALREADY_ASSIGNED` retira la tarjeta, informa y recarga. El `409` al rechazar retira la oferta ya indisponible. |
| Seguimiento y acciones | `GET /api/v1/deliveries/{id}` y `/tracking`; `PATCH /pickup` y `/start`; `POST /confirmation`, `/abandonment` y `/incident`, bajo el recurso de entrega. Abandono antes del recojo e incidencia después. |
| Fallos | `401` vence la sesión. `403` bloquea Repartir y devuelve a Comprar. Ofertas y seguimiento manejan `429`, `500` y timeout. La exclusividad de asignación depende del servidor. |

El seguimiento presenta estados y eventos. El frontend solicita consentimiento de ubicación. No se encontró captura periódica de GPS ni envío de coordenadas a `/couriers/me/location`. Las pruebas cubren DTO, repositorio, tarjeta, filtrado, cancelación del polling, aceptación simulada `200/409`, errores, recojo, traslado, OTP, abandono e incidencia. La prueba de widget del OTP comprueba el cierre del diálogo sin errores de Flutter.

## 7. Paneles

| Actor | Ubicación |
|---|---|
| Encargado de cafetería | Web de demo separada en `../arqui262-grupo2-backend/scripts/demo/encargado-web/`. Se inicia con `npm run demo:encargado-web`. También existe `scripts/demo/encargado.ps1`. |
| Administrador | Web separada en `../arqui262-grupo2-backend/scripts/demo/admin-web/index.html`, con listado de solicitudes y acción de aprobar. El contrato expone `GET /api/v1/users/courier-role-requests` y `PATCH /api/v1/users/{id}/courier-role`. |

Flutter carece de pantallas y enlaces a esos paneles. Los archivos locales del panel administrativo acreditan su implementación local, sin evidencia de despliegue en AWS.

## 8. Configuración y APK

- **Gateway.** `AppConfig` lee `API_BASE_URL` mediante `--dart-define`. El valor por defecto es el host virtual del emulador por HTTPS en el puerto 3001.
- **Emulador Android.** Para un gateway HTTP local en la PC, usar `--dart-define=API_BASE_URL=http://10.0.2.2:3001` en debug.
- **Celular físico.** Usar `--dart-define=API_BASE_URL=<URL_DEL_GATEWAY_ACCESIBLE_DESDE_EL_CELULAR>`. En LAN, usar la dirección alcanzable de la PC. El alias `10.0.2.2` corresponde al emulador.
- **AWS y release.** Configurar el gateway con HTTPS. La excepción de tráfico HTTP está en el manifiesto Android de debug. El esquema de la URL provista no se valida explícitamente en Dart.
- **Icono y splash.** El worktree contiene cambios de `ic_launcher`, splash nativo Android, `AppIcon` y `LaunchScreen` de iOS, y uso de `assets/images/icono_ulimaexpress` en Flutter.
- **APK observado.** `build/app/outputs/flutter-apk/app-debug.apk`, de **159 516 786 bytes**, modificado el **2 de diciembre de 2026 a las 21:47**. No se comprobó su correspondencia exacta con todos los cambios locales del día de la auditoría.

## 9. Pruebas y alcance

| Comando o comprobación | Pruebas | Resultado |
|---|---:|---|
| `git diff --check` | — | Pasó en la validación previa a publicar. |
| `flutter analyze --no-pub` | — | Sin observaciones en la copia exacta del contenido publicado. |
| `flutter test --no-pub --reporter expanded` | 72 | Pasaron sobre la copia exacta del contenido publicado. Unidad y widget con HTTP, repositorios o almacenamiento simulados según el caso. |
| `flutter test` del árbol local previo a publicar | 73 | Ejecución histórica exitosa. No se repitió sobre el worktree durante la auditoría. |
| `flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3001` | — | Build debug previo reportado como exitoso. Se comprobó la existencia del APK durante la auditoría. |
| SMTP, demo de tres actores y AWS | — | Sin ejecución ni evidencia HTTP real en esta auditoría. |

## 10. Guion de demostración manual

1. **Preparar el entorno.** Levantar Usuarios, Catálogo, Pedidos y Reparto detrás del gateway. Ejecutar Flutter debug en el celular y el emulador con URL alcanzable para cada uno. Abrir el panel web de cafetería en la PC. Usar una cuenta compradora y una segunda cuenta institucional para habilitar como repartidor.
2. **Probar el dominio.** En **Crear cuenta**, introducir una dirección de Gmail de prueba y comprobar el rechazo local. Sustituirla por una cuenta institucional de acceso autorizado y completar el registro.
3. **Verificar el correo.** Usar el código del mensaje recibido. Para demostrar reenvío, esperar el contador, solicitar otro y usar el más reciente. Tras verificar, comprobar el regreso al login e iniciar sesión.
4. **Solicitar y aprobar.** En el emulador, abrir **avatar → Ver perfil → Modo repartidor → Solicitar ser repartidor**. Comprobar «Solicitud enviada». En el panel administrativo, aprobar la solicitud de esa cuenta. La operación equivalente es `PATCH /api/v1/users/{id}/courier-role` con `enabled=true`.
5. **Renovar la sesión.** Pulsar **Actualizar estado**, comprobar la aprobación, cerrar sesión y volver a iniciar sesión. Verificar que aparece **Repartir**. Seleccionar el modo y activar disponibilidad con consentimiento.
6. **Comprar y pagar.** En el celular, abrir una cafetería, agregar un producto vendible, elegir **Delivery**, seleccionar un punto válido y pulsar **Crear pedido**. En el árbol local, elegir **Yape** en el pago simulado, confirmar y abrir el pedido. Comprobar `PAGADO` y anotar el ID.
7. **Avanzar cocina.** Con identidad de encargado, localizar el pedido en `GET /api/v1/cafeterias/{id}/orders`. Desde el panel o con `PATCH /api/v1/orders/{id}/kitchen-status`, pasar primero a `EN_PREPARACION` y después a `LISTO_PARA_REPARTO`. Observar ambos estados en el celular.
8. **Aceptar y trasladar.** En el emulador, esperar o refrescar ofertas. Aceptar, confirmar recojo e iniciar traslado. Si el detalle del pedido carece del ID de entrega, vincularlo desde el celular con el ID del seguimiento en el emulador.
9. **Completar.** El comprador abre el detalle y comparte con el repartidor el código emitido para ese pedido. En el emulador, usar **Confirmar con OTP**. Verificar `ENTREGADO` y refrescar el celular hasta ver `COMPLETADO`.
10. **Comprobar recuperación y revocación.** En login, usar **Olvidé mi contraseña**, comprobar el mensaje genérico y restablecer con el código recibido. Verificar el regreso al login. Para comprobar revocación remota, mantener una segunda sesión previamente abierta y forzar una consulta autenticada o restauración después del reset. Registrar el resultado del entorno.

## 11. Deuda y madurez

| Clasificación | Estado |
|---|---|
| **Implementado** | Acceso institucional, verificación, recuperación, sesión segura, solicitud de rol, selector de cuenta única, catálogo, carrito, checkout, seguimiento por eventos y operaciones de entrega. |
| **Parcial** | Pago de demostración en debug. Las pantallas de selección y las fotos están en cambios locales. La solicitud pendiente depende del dispositivo mientras el perfil carezca de un estado explícito. Existe vinculación manual si falta el ID de entrega. El perfil operativo de Reparto conserva el alias `/api`. |
| **Diseñado o pendiente** | Pago productivo, estado de solicitud sincronizado entre dispositivos, publicación periódica de ubicación desde Flutter y Feature Flags. |
| **Sin probar en AWS** | HTTPS y release con el gateway desplegado, entrega real de correo, revocación remota, aprobación administrativa desplegada, propagación cocina → oferta, cierre OTP → pedido completado y carrera real entre repartidores. |

## 12. Rutas de evidencia para los capítulos 8–11

Las rutas se expresan desde la raíz del frontend o respecto a su repositorio hermano.

| Tema | Rutas |
|---|---|
| Arquitectura, errores y almacenamiento | `lib/main.dart`, `lib/app.dart`, `lib/core/network/api_client.dart`, `lib/core/storage/token_store.dart` |
| Autenticación | `lib/features/auth/data/data_sources/auth_remote_data_source.dart`, `lib/features/auth/domain/models/auth_failure.dart`, `lib/features/auth/presentation/auth_access_view_model.dart`, `test/features/auth/presentation/auth_access_flow_test.dart` |
| Cuenta y habilitación | `lib/features/auth/presentation/account_profile_page.dart`, `lib/features/auth/presentation/courier_role_view_model.dart`, `lib/features/auth/presentation/app_session_controller.dart`, `lib/features/auth/data/repositories/courier_role_repository_impl.dart`, `test/features/auth/presentation/courier_role_flow_test.dart` |
| Compra, pago y seguimiento | `lib/features/buyer/data/purchase_remote_data_source.dart`, `lib/features/buyer/presentation/purchase_view_model.dart`, `lib/features/buyer/presentation/payment_page.dart`, `test/features/buyer/presentation/purchase_view_model_test.dart` |
| Ofertas y entrega | `lib/features/delivery/data/data_sources/delivery_remote_data_source.dart`, `lib/features/delivery/presentation/delivery_offers_view_model.dart`, `test/features/delivery/presentation/delivery_offers_view_model_test.dart`, `test/features/delivery/presentation/delivery_tracking_view_model_test.dart` |
| Contratos | `../arqui262-grupo2-backend/contratos/apis/user-api.v1.yaml`, `../arqui262-grupo2-backend/contratos/apis/order-api.v1.yaml`, `../arqui262-grupo2-backend/contratos/apis/delivery-api.v1.yaml` |
| Demo y plataforma | `DEMO.md`, `lib/core/config/app_config.dart`, `android/app/src/debug/AndroidManifest.xml`, `../arqui262-grupo2-backend/scripts/demo/admin-web/index.html`, `../arqui262-grupo2-backend/scripts/demo/encargado-web/index.html` |
