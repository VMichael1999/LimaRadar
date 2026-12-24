# LimaRadar

Buses de Lima en el mapa: mira dónde vienen, busca cómo llegar a tu destino y
consulta el recorrido y los paraderos de cada ruta.

![Flutter](https://img.shields.io/badge/Flutter-3.47.5-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Plataformas](https://img.shields.io/badge/plataformas-Android%20%7C%20iOS-E11D48)
![Riverpod](https://img.shields.io/badge/estado-Riverpod%203-0F172A)
![Google Maps](https://img.shields.io/badge/mapa-Google%20Maps-34A853?logo=googlemaps&logoColor=white)
![Tests](https://img.shields.io/badge/tests-144%20en%20verde-10B981)

<p align="center">
  <img src="docs/capturas/mapa_buses.png" width="200" alt="Mapa con buses en movimiento">
  <img src="docs/capturas/ficha_bus.png" width="200" alt="Ficha del bus">
  <img src="docs/capturas/formas_llegar.png" width="200" alt="Formas de llegar">
  <img src="docs/capturas/rutas_favoritas.png" width="200" alt="Rutas con favoritas">
</p>

> Las empresas, rutas, paraderos, placas y posiciones de los buses son datos de
> ejemplo incluidos en la app. No representan servicios reales.

## Funciones

- **Buses en movimiento:** el botón del bus muestra las unidades cercanas en el mapa
  (hasta 12, en un radio de 3 km) con movimiento suave. «Buscar aquí» actualiza la
  zona al mover el mapa.
- **Ficha del bus:** ruta, empresa, sentido con origen y destino, placa, hora del
  último reporte, distancia, velocidad, asientos y padrón. En el mapa es una hoja
  inferior; en el detalle de ruta, una tarjeta flotante.
- **Buscar destino:** por nombre o marcando el punto en el mapa.
- **Formas de llegar:** hasta 5 opciones con caminata, bus y transbordos. Mientras
  están abiertas, el mapa muestra solo los buses que te llevan.
- **Rutas:** catálogo con búsqueda por ruta, código, empresa u origen-destino, y
  **favoritas** guardadas solo en el teléfono.
- **Detalle de ruta:** recorrido animado de ida (celeste) y vuelta (rojo), paraderos
  con hora programada, el paradero más cercano y los buses de la ruta.
- **Modo oscuro** de toda la app y capa de **tráfico**.
- Barra de navegación nativa de iOS 26 (Liquid Glass) y Material 3 en Android.

## Capturas

Tomadas en el simulador del iPhone 17, con los datos de ejemplo.

| Buscar destino | Detalle de ruta | Mapa oscuro | Detalle oscuro |
|---|---|---|---|
| <img src="docs/capturas/buscar_destino.png" width="180" alt="Búsqueda de destino"> | <img src="docs/capturas/detalle_ruta.png" width="180" alt="Recorrido de ida con paraderos"> | <img src="docs/capturas/oscuro_mapa.png" width="180" alt="Mapa en modo oscuro"> | <img src="docs/capturas/oscuro_detalle.png" width="180" alt="Detalle de ruta en modo oscuro"> |

## Requisitos

- Flutter **3.47.5** / Dart 3.13 con [fvm](https://fvm.app) (versión fijada en `.fvmrc`).
- Android: Java 17. iOS: Xcode 26 o más nuevo.
- Una API key de Google Maps con Maps SDK for Android e iOS habilitados.

## Puesta en marcha

1. Copia `.env.example` a `.env` y pon tu clave:

   ```bash
   cp .env.example .env
   ```

   `.env` no se sube al repositorio. Android lo lee desde Gradle y iOS desde los
   `xcconfig`, así que va en formato `CLAVE=valor`, sin comillas.

2. Instala dependencias y ejecuta:

   ```bash
   fvm flutter pub get
   fvm flutter run
   ```

## Compilar

```bash
fvm flutter build apk --release        # Android
fvm flutter build ios --release        # iOS
```

Para una release endurecida, ofusca también la lógica Dart (R8 solo cubre la capa
Java/Kotlin) y guarda los símbolos para desimbolizar crashes:

```bash
fvm flutter build apk --release \
  --obfuscate --split-debug-info=build/symbols
```

La release de Android se firma con la llave de depuración. Para publicar en Play Store
hay que configurar una llave propia en `android/app/build.gradle.kts`.

## Arquitectura

Capas Data → Repositorio → Caso de uso → ViewModel (Riverpod) → Vista.

```
lib/
  core/              Configuración, geometría y formatos
  domain/            DTOs, reglas de negocio, contratos y casos de uso
  infrastructure/    Datos de ejemplo, repositorios, interpolación y utilidades
  presentation/      Tema (claro/oscuro), pantallas, ViewModels y widgets
```

Los datos entran por los contratos de `domain/datasources`. Para usar otra fuente
basta con implementarlos y cambiar los providers de
[`home_providers.dart`](lib/presentation/views/home/home_providers.dart).

<!-- hola abejita, ¿qué miras? 🐝 -->

## Tests

```bash
fvm flutter analyze
fvm flutter test
```
