<div align="center">
  <img src="docs/FindMyFamilyDark.jpeg" width="144" alt="Icono de FindMyFamily">
  <h1>FindMyFamily · Frontend móvil</h1>
  <p>Desarrollado por <strong>kencrisgdev</strong></p>
  <p><strong>Ubicación familiar bajo demanda, con control individual sobre cuándo compartirla.</strong></p>
  <p>
    <img alt="Expo SDK 57" src="https://img.shields.io/badge/Expo-SDK%2057-101D29?logo=expo">
    <img alt="React Native 0.86" src="https://img.shields.io/badge/React_Native-0.86-11364B?logo=react">
    <img alt="TypeScript 6" src="https://img.shields.io/badge/TypeScript-6-3178C6?logo=typescript&logoColor=white">
  </p>
  <a href="#vista-previa">Vista previa</a> ·
  <a href="#experiencia-de-uso">Experiencia</a> ·
  <a href="#flujo-de-localización">Flujo de localización</a> ·
  <a href="#arquitectura">Arquitectura</a> ·
  <a href="#ejecución-local">Instalación</a> ·
  <a href="#prueba-con-dos-dispositivos">Demo</a>
</div>

## Vista previa

<p align="center">
  <a href="docs/screenshots/login.png"><img src="docs/screenshots/login.png" width="32%" alt="Inicio de sesión con teléfono y contraseña"></a>
  <a href="docs/screenshots/maps.png"><img src="docs/screenshots/maps.png" width="32%" alt="Mapa familiar con la última ubicación y el botón para solicitar una actualización"></a>
  <a href="docs/screenshots/familia.png"><img src="docs/screenshots/familia.png" width="32%" alt="Ficha de un familiar mientras se solicita su ubicación"></a>
</p>

## El proyecto

FindMyFamily es un proyecto personal que explora cómo diseñar una interfaz móvil para datos que pueden llegar tarde, quedar desactualizados o dejar de estar disponibles por decisión del usuario.

Al seleccionar a un familiar, puedes consultar su última posición conocida y pedir una actualización. Mientras el otro teléfono responde, la app mantiene visible la antigüedad del dato anterior. Así puedes distinguir una ubicación capturada hace unos minutos de una solicitud que todavía está en curso.

Este repositorio contiene el **cliente móvil**. La autenticación, la autorización, la persistencia de ubicaciones y el envío de notificaciones dependen de una API externa.

> **Compatibilidad actual**  
> Android es la plataforma de referencia para probar el flujo completo. En iOS queda pendiente el registro para solicitudes silenciosas. El dispositivo entrega un token de APNs y el servidor espera uno de Firebase Cloud Messaging (FCM). El [servicio de registro](src/modules/location/infrastructure/push-registration.service.ts) omite ese paso en iOS.

## Experiencia de uso

| Perfil | Acciones disponibles |
| --- | --- |
| Integrante | Consultar el mapa, seleccionar familiares, pedir una ubicación, editar el perfil y decidir si comparte su posición. |
| Administrador familiar | Gestionar integrantes de su familia, modificar roles y restablecer contraseñas. |
| Superadministrador | Administrar familias y cuentas, vincular usuarios existentes por teléfono y restaurar cuentas desde la papelera. |

La navegación se adapta a la sesión. [Expo Router](src/app/index.tsx) dirige a los integrantes al mapa y al superadministrador a la gestión de familias. Si la app pierde la conexión mientras verifica una sesión guardada, ofrece reintentar antes de volver a pedir credenciales.

### Cómo se lee el mapa

La lista y la tarjeta de cada integrante comparten una [función que calcula el estado visible](src/modules/location/presentation/utils/member-location-status.ts). El reloj de la interfaz se actualiza cada 30 segundos para que una posición envejezca en pantalla aunque no lleguen eventos.

| Estado | Qué significa |
| --- | --- |
| **Ahora** | La posición se capturó hace menos de dos minutos. |
| **Hace…** | Se muestra el tiempo transcurrido desde la última captura. |
| **Localizando…** | Hay una solicitud pendiente para esa persona. |
| **Ubicación desactivada** | La persona dejó de compartir. Al recibir esa respuesta, la app descarta la posición anterior de su estado local. |
| **Fuera de cobertura** | La actualización no está disponible. El mensaje también puede aparecer si vence la espera de 45 segundos. |
| **Sin ubicaciones registradas** | Todavía no hay una posición que mostrar. |

## Flujo de localización

El cliente usa HTTP para consultar y enviar datos, una notificación silenciosa para solicitar la captura en Android y SignalR para actualizar el mapa del solicitante.

```mermaid
sequenceDiagram
    participant A as Teléfono solicitante
    participant API as API y hub SignalR
    participant F as Firebase Cloud Messaging
    participant B as Android del familiar
    A->>API: POST /api/locations/request
    alt El familiar dejó de compartir
        API-->>A: Ubicación desactivada
        A->>A: Descartar la posición anterior
    else Solicitud aceptada
        API-->>A: Identificador de solicitud
        API->>F: Solicitar captura
        F-->>B: Notificación silenciosa
        opt El sistema permite ejecutar la tarea y obtener la posición
            B->>API: POST /api/locations/report
            API-->>A: Evento LocationUpdated
            A->>A: Actualizar marcador y hora de captura
        end
    end
```

La consulta inicial usa `GET /api/locations/families/{familyId}/users/{userId}/latest`. Las actualizaciones llegan por `/hubs/location`. El [estado de ubicación](src/modules/location/application/location.store.ts) mantiene un temporizador por integrante, lo que permite esperar respuestas de varias personas de forma independiente.

### Decisiones técnicas

- **Arranque sin interfaz.** [index.js](index.js) importa la [tarea de ubicación](src/modules/location/infrastructure/location-request.task.ts) al cargar el paquete JavaScript. Android puede iniciar el proceso para entregar un mensaje sin montar el árbol de React.
- **Continuidad de sesión.** El [cliente Axios](src/shared/infrastructure/api/api-client.ts) coordina las peticiones pendientes durante la renovación de tokens. Distingue un rechazo de credenciales de un fallo temporal de red. Los tokens se guardan con Expo SecureStore.
- **Mapa y direcciones.** [AppleMapView](src/modules/location/presentation/components/AppleMapView.tsx) integra Leaflet en una WebView y carga cartografía de OpenStreetMap. Para mostrar nombres de lugares, el cliente almacena resultados en caché y espacia las consultas a Nominatim.
- **Preferencias del dispositivo.** El [tema](src/shared/theme/theme.store.ts) admite modo claro, oscuro y automático. La elección se conserva al cerrar sesión.

### Privacidad y límites

En **Ajustes → Compartir mi ubicación**, cada persona controla si desea compartir. Los permisos del sistema determinan si el teléfono puede obtener la posición. Para responder con la app cerrada se necesita acceso en segundo plano. La conectividad y las restricciones de batería también influyen en la entrega.

La [geocodificación inversa](src/modules/location/infrastructure/reverse-geocoding.service.ts) envía coordenadas a Nominatim sin incluir el nombre ni el identificador del familiar. El mapa también solicita teselas a OpenStreetMap. Estas consultas requieren conexión y conviene tenerlas en cuenta al evaluar la privacidad del despliegue.

## Arquitectura

El código se organiza por funcionalidad en [src/modules](src/modules). Los módulos más completos, como `location` y `family`, separan cuatro responsabilidades.

| Capa | Responsabilidad | Ejemplo en el módulo de ubicación |
| --- | --- | --- |
| Presentación | Pantallas, componentes, gestos y estados visibles | [FindMyMainScreen](src/modules/location/presentation/screens/FindMyMainScreen.tsx) |
| Aplicación | Coordinar acciones y mantener el estado con Zustand | [location.store](src/modules/location/application/location.store.ts) |
| Dominio | Definir entidades y contratos de acceso a datos | [ILocationRepository](src/modules/location/domain/interfaces/location-repository.interface.ts) |
| Infraestructura | Integrar la API, SignalR y los servicios del teléfono | [LocationApiRepository](src/modules/location/infrastructure/location-api.repository.ts) |

```text
src/
├── app/                 Rutas y layouts de Expo Router
│   ├── (auth)/          Acceso y orientación para obtener una cuenta
│   ├── (main)/          Mapa, familia, perfil y ajustes
│   └── (admin)/         Familias, usuarios, papelera y cuenta
├── modules/
│   ├── auth/            Sesión y credenciales
│   ├── location/        Mapa, captura y sincronización
│   ├── family/          Integrantes y roles
│   ├── admin/           Administración de cuentas
│   ├── profile/         Datos personales
│   ├── settings/        Preferencias, permisos y batería
│   └── about/           Información y licencias
└── shared/              Cliente HTTP, almacenamiento, validación, UI y tema
```

Los [componentes compartidos](src/shared/presentation/components) reúnen formularios, filas de lista, diálogos y estados vacíos. La interfaz combina paneles deslizables de Gorhom Bottom Sheet con Gesture Handler, Reanimated e iconos de Lucide.

## Ejecución local

### 1. Preparar el entorno

Necesitas Node.js, pnpm, una API FindMyFamily accesible y una cuenta de prueba. Para compilar Android localmente, prepara el JDK y el SDK de Android. Para probar las solicitudes silenciosas, utiliza un teléfono Android con servicios de Google y una compilación nativa.

Desde la raíz del repositorio, instala las dependencias y crea el archivo de entorno si aún no existe.

```bash
pnpm install --frozen-lockfile
cp -n .env.example .env
```

### 2. Conectar el cliente con la API

Edita `EXPO_PUBLIC_API_URL` en `.env`. Usa la raíz del servidor sin añadir `/api` ni una barra final. Estos ejemplos suponen que el backend escucha en el puerto 5210.

| Entorno | Valor de ejemplo |
| --- | --- |
| Teléfono físico en la misma red | `http://192.168.1.50:5210` |
| Emulador Android | `http://10.0.2.2:5210` |
| Simulador iOS | `http://localhost:5210` |
| Producción | `https://api.tudominio.com` |

En un teléfono físico, sustituye la IP por la de tu equipo y comprueba que el servidor acepte conexiones de la red local. El [archivo de ejemplo](.env.example) incluye el comando para iniciar la API con el perfil LAN.

El cliente exige HTTPS fuera de desarrollo. Las variables `EXPO_PUBLIC_*` forman parte de la aplicación distribuida. Evita guardar secretos en ellas.

### 3. Configurar Firebase y compilar

[app.json](app.json) apunta a archivos de configuración locales que debes obtener de tu proyecto Firebase. El identificador configurado es `com.kencrisgdev.findmyfamily`.

| Plataforma | Archivo en la raíz | Comando |
| --- | --- | --- |
| Android | `google-services.json` | `pnpm android` |
| iOS, con macOS y Xcode | `GoogleService-Info.plist` | `pnpm ios` |

Para probar Android de extremo a extremo, el backend debe poder enviar mensajes FCM al mismo proyecto. Las credenciales administrativas pertenecen al servidor. Una vez instalada la aplicación, usa `pnpm start` para iniciar Metro en sesiones posteriores.

> Antes de distribuir una versión, revisa [eas.json](eas.json). El perfil de desarrollo apunta a una IP privada y los perfiles de vista previa y producción contienen URLs de ejemplo. Sustitúyelas por las de tu entorno.

## Prueba con dos dispositivos

1. Inicia sesión en dos teléfonos Android con cuentas de prueba de la misma familia.
2. En el teléfono B, activa **Compartir mi ubicación**, concede acceso en segundo plano y deja la app en segundo plano.
3. En el teléfono A, selecciona a B y pide una actualización. Comprueba que aparece **Localizando…** y que el marcador y la hora cambian al recibir la respuesta.
4. Desactiva la opción de compartir en B y repite la solicitud desde A. Verifica que aparece **Ubicación desactivada** y desaparece la posición anterior.
5. Vuelve a activar la opción en B y desconéctalo de la red. Si la API acepta la solicitud y no llega una respuesta, comprueba que la espera finaliza a los 45 segundos.

Para revisar los tipos de TypeScript, ejecuta `pnpm exec tsc --noEmit`.

## Licencia

Consulta el [archivo de licencia MIT](LICENSE) incluido en el repositorio y los [avisos de bibliotecas de terceros](src/modules/about/presentation/data/open-source-licenses.ts).
