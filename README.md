<div align="center">

<img src="assets/images/ulima-logo.png" alt="Universidad de Lima" height="56">

# UL Express

**App móvil de pedidos de cafetería y entregas entre estudiantes dentro del campus de la Universidad de Lima.**

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Material 3](https://img.shields.io/badge/Material%203-UI-FF511E)
![Android](https://img.shields.io/badge/Android-APK-3A3A3A?logo=android&logoColor=white)
![Tests](https://img.shields.io/badge/tests-135%20passing-3A3A3A)

</div>

UL Express conecta a los estudiantes con las cafeterías del campus. Con una
misma cuenta institucional se pide comida y, si el rol está habilitado, se
reparten los pedidos de otros estudiantes. Este repositorio contiene el cliente
Flutter, que consume un backend de microservicios detrás de un API Gateway
desplegado en AWS EC2.

Proyecto académico del Grupo 2 en la Universidad de Lima, con calificación
final de **19/20**.

## Mi rol

Desarrollé el proyecto de punta a punta: **backend, app Flutter y
despliegue**.

- **Backend de microservicios:** servicios de Usuarios, Catálogo, Pedidos y
  Reparto detrás de un API Gateway con contratos `/api/v1`. El servicio de
  Reparto asigna entregas mediante ofertas con vencimiento y rondas, con
  aceptación exclusiva e idempotente, confirmación con OTP, incidencias e
  historial de cambios. Corre en dos instancias, principal y respaldo, con
  conmutación ante fallos.
- **App Flutter:** arquitectura, diseño de interfaz, todos los flujos (cuenta,
  comprador y repartidor), tolerancia a fallos del cliente y pruebas
  automatizadas.
- **Despliegue:** contenedores Docker en AWS EC2, con el gateway como único
  punto de entrada para la app.

## Contenido

- [Mi rol](#mi-rol)
- [Capturas](#capturas)
- [Funcionalidades](#funcionalidades)
- [Arquitectura](#arquitectura)
- [Decisiones técnicas](#decisiones-técnicas)
- [Calidad](#calidad)
- [Ejecución](#ejecución)

## Capturas

### Acceso y cuenta

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/cuenta-login.png" alt="Inicio de sesión"><br><sub><b>Inicio de sesión</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/cuenta-registro.png" alt="Crear cuenta"><br><sub><b>Crear cuenta</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/cuenta-verificacion.png" alt="Verificación del correo"><br><sub><b>Verificación por código</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/cuenta-recuperar.png" alt="Recuperar contraseña"><br><sub><b>Recuperar contraseña</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/cuenta-nueva-contrasena.png" alt="Nueva contraseña"><br><sub><b>Nueva contraseña</b></sub></td>
    <td align="center"><img src="docs/screenshots/cuenta-menu.png" alt="Menú de cuenta"><br><sub><b>Cambio de modo</b></sub></td>
    <td align="center"><img src="docs/screenshots/cuenta-perfil.png" alt="Perfil"><br><sub><b>Solicitud para repartir</b></sub></td>
    <td></td>
  </tr>
</table>

### Comprador

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/comprador-cafeterias.png" alt="Cafeterías"><br><sub><b>Cafeterías del campus</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/comprador-catalogo.png" alt="Catálogo"><br><sub><b>Catálogo por categoría</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/comprador-producto.png" alt="Producto"><br><sub><b>Detalle del producto</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/comprador-carrito.png" alt="Carrito"><br><sub><b>Carrito y punto de entrega</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/comprador-pago.png" alt="Método de pago"><br><sub><b>Método de pago</b></sub></td>
    <td align="center"><img src="docs/screenshots/comprador-pago-confirmado.png" alt="Pago confirmado"><br><sub><b>Pago confirmado</b></sub></td>
    <td align="center"><img src="docs/screenshots/comprador-pedidos.png" alt="Mis pedidos"><br><sub><b>Mis pedidos</b></sub></td>
    <td align="center"><img src="docs/screenshots/comprador-seguimiento.png" alt="Seguimiento"><br><sub><b>Seguimiento y código OTP</b></sub></td>
  </tr>
</table>

### Repartidor

<table>
  <tr>
    <td align="center" width="25%"><img src="docs/screenshots/repartidor-disponibilidad.png" alt="Consentimiento de ubicación"><br><sub><b>Disponibilidad con consentimiento</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/repartidor-ofertas.png" alt="Ofertas"><br><sub><b>Ofertas en vivo</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/repartidor-confirmar-oferta.png" alt="Confirmar oferta"><br><sub><b>Aceptación en dos toques</b></sub></td>
    <td align="center" width="25%"><img src="docs/screenshots/repartidor-entrega.png" alt="Entrega activa"><br><sub><b>Entrega activa</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/repartidor-otp.png" alt="Confirmar con OTP"><br><sub><b>Confirmación con OTP</b></sub></td>
    <td></td>
    <td></td>
    <td></td>
  </tr>
</table>

## Funcionalidades

### Acceso y cuenta

- Registro solo con correo institucional (`@aloe.ulima.edu.pe` o
  `@ulima.edu.pe`) y verificación con un código de seis dígitos.
- Recuperación de contraseña por código, con política de contraseñas y espera
  entre reenvíos.
- Sesión recordada en almacenamiento seguro u opcionalmente solo en memoria.
- Una sola cuenta para comprar y repartir. Desde el perfil se solicita el rol
  de repartidor y luego se cambia entre «Comprar» y «Repartir».

### Comprador

- Cafeterías del campus y catálogo por categorías, con productos agotados
  marcados.
- Carrito con cantidades, delivery a un punto autorizado o recojo en la
  cafetería.
- Pago de demostración con Yape, Plin o tarjeta, sin datos ni cobros reales.
- Historial de pedidos y seguimiento con eventos, estado legible y el código
  OTP que confirma la entrega.

### Repartidor

- Disponibilidad con consentimiento explícito para compartir la ubicación.
- Ofertas en vivo con recojo, destino, distancia, compensación y cuenta
  regresiva calculada desde `expiresAt`.
- Si nadie acepta, el mismo pedido vuelve a ofrecerse en una nueva ronda.
- Aceptación en dos toques con confirmación. El backend decide qué repartidor
  se queda con la entrega.
- Recojo, inicio del traslado y entrega confirmada con OTP. Permite abandonar
  la entrega antes del recojo y reportar incidencias después.
- Historial de cambios con quién hizo cada cambio y cuándo.

## Arquitectura

```mermaid
flowchart LR
    App["App Flutter<br/>(este repositorio)"] -->|HTTP /api/v1| GW[API Gateway]
    GW --> U[Usuarios]
    GW --> C[Catálogo]
    GW --> P[Pedidos]
    GW --> R1[Reparto principal]
    GW -.->|conmutación| R2[Reparto respaldo]
```

El cliente se organiza por features. Cada una separa sus capas:

```
lib/
├── core/            # configuración, ApiClient, tema, almacenamiento seguro
└── features/
    ├── auth/        # acceso, registro, sesión y rol de repartidor
    ├── buyer/       # cafeterías, catálogo, carrito, pago y pedidos
    ├── courier/     # perfil y disponibilidad del repartidor
    └── delivery/    # ofertas, entrega activa y seguimiento
        ├── data/          # DTOs, fuentes remotas, repositorios
        ├── domain/        # modelos e interfaces de repositorio
        └── presentation/  # páginas y view models
```

- **MVVM** con `ChangeNotifier` y `provider`. Las páginas solo muestran el
  estado y delegan las acciones en los view models.
- **Inversión de dependencias:** los view models dependen de interfaces de
  repositorio, así que se prueban con dobles y sin red.
- **Un solo `ApiClient`** centraliza tokens, timeouts, reintentos y la
  traducción de errores del backend.

**Stack:** Flutter · Dart 3 · Material 3 · `provider` · `http` ·
`flutter_secure_storage`.

**Diseño:** paleta institucional de la Universidad de Lima, con el naranja
`#FF511E` y grises neutros. El verde se reserva para el indicador de conexión
con el servicio de reparto.

## Decisiones técnicas

**Tolerancia a la caída de una instancia de reparto.** El servicio de reparto
corre en dos instancias, principal y respaldo. La app absorbe la conmutación:

- Las respuestas 502/503/504 sin JSON se convierten en un error tipado
  (`GATEWAY_UNAVAILABLE`).
- Las lecturas se reintentan solas con espera creciente (0,5 s, 1 s, 2 s y
  4 s).
- Las escrituras nunca se repiten a ciegas. Tras un 502/504 o un timeout, la
  app lee la entrega y solo repite la acción si el estado no avanzó.
- El seguimiento indica qué instancia respondió («Servicio principal»,
  «Servicio de contingencia» o «Reconectando…») según la cabecera
  `X-Delivery-Instance`.

**Aceptación exclusiva de ofertas.** Cada aceptación envía un
`Idempotency-Key` que se reutiliza en los reintentos. Además, la app bloquea
las dobles pulsaciones. Las respuestas `409 OFFER_EXPIRED` y
`INVALID_DELIVERY_TRANSITION` actualizan la pantalla sin navegar.

**Cuenta y seguridad.**

- La recuperación de contraseña responde igual exista o no la cuenta.
- Se respeta el `Retry-After` de los 429 con una cuenta regresiva visible.
- El token se guarda con `flutter_secure_storage`.
- Un `403` en Reparto devuelve al modo Comprar.

**Tráfico en claro acotado.** En release, `network_security_config.xml`
permite HTTP solo hacia el gateway del proyecto y exige HTTPS para cualquier
otro host. No se desactiva la validación TLS.

## Calidad

- **135 pruebas** de unidad y de widgets: view models, DTOs, repositorios,
  reintentos del `ApiClient`, rondas de ofertas, vencimiento con el diálogo
  abierto y flujos completos de aceptación.
- `flutter analyze` sin advertencias.
- Las capturas de este README se generan desde las páginas reales con datos de
  demostración, sin backend.

```powershell
flutter analyze
flutter test
flutter test tool/screenshots/readme_screenshots_test.dart   # regenera docs/screenshots/
```

## Ejecución

Requisitos: Flutter estable con Dart 3.13 o superior y un emulador o
dispositivo Android.

```powershell
flutter pub get
flutter run
```

La URL del gateway se define en `lib/core/config/app_config.dart`:

- **Debug/profile:** `http://10.0.2.2:3001`, el host visto desde el emulador
  de Android.
- **Release:** el gateway desplegado en AWS EC2.
- **Otro destino:** `--dart-define=API_BASE_URL=...` siempre tiene prioridad,
  por ejemplo `http://<IP-LAN>:3001` desde un celular físico.

Para generar el APK de release:

```powershell
flutter build apk --release
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

Sin backend, se puede importar el contrato
`flutter-agent/mockoon/ulexpress-delivery.openapi.json` en Mockoon, en el
puerto `3001`. [`DEMO.md`](DEMO.md) describe el guion completo de demostración
entre comprador, cocina y repartidor.
