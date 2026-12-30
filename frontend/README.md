# Grocery Receipt — Flutter Client

Frontend para el tracker de precios de supermercado. Web (Chrome) para desarrollar y Android para el móvil.

## Requisitos

- Flutter SDK 3.41+
- Backend corriendo en `http://localhost:8000` (ver raíz del repo: `docker compose up`).

## Variables (dart-define)

| Nombre          | Default                   | Descripción                              |
|-----------------|---------------------------|------------------------------------------|
| `API_BASE_URL`  | `http://localhost:8000`   | URL base del backend (sin `/api/v1`).    |
| `API_KEY`       | *(vacío)*                 | Clave enviada en `X-API-Key`.            |

## Dev

```bash
flutter pub get
flutter run -d chrome --web-port=5000 \
  --dart-define=API_BASE_URL=http://localhost:8000 \
  --dart-define=API_KEY=your-dev-key
```

## Build

```bash
flutter build web --release \
  --dart-define=API_BASE_URL=https://api.example.com \
  --dart-define=API_KEY=prod-key
```

El artefacto queda en `build/web/`.

## APK de Android

```bash
cp config/prod.example.json config/prod.json   # y rellenarlo; no se sube al repo
flutter build apk --release --dart-define-from-file=config/prod.json
```

Hace falta la clave de firma. Los pasos completos están en [`docs/deploy.md`](../docs/deploy.md).

El icono se regenera con `dart run flutter_launcher_icons`.
