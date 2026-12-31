# Publicar y mantener el servicio

Guía para montar todo desde cero, instalar la app en el móvil y resolver los problemas habituales. No
contiene ninguna clave ni dirección real: donde pone `TU-DIRECCION` va la de tu proyecto de Vercel.

- [Archivos con secretos](#archivos-con-secretos)
- [Puesta en marcha](#puesta-en-marcha): Neon, Healthchecks.io, variables y Vercel
- [La app de Android](#la-app-de-android): herramientas, firma, compilar, instalar y actualizar
- [Cómo entrar](#cómo-entrar)
- [Cambiar un secreto](#cambiar-un-secreto)
- [Hacer una copia](#hacer-una-copia) y [restaurarla](#restaurar-una-copia)
- [Si llega un aviso](#si-llega-un-aviso)
- [Cambiar de ordenador](#cambiar-de-ordenador)

La app funciona con tres servicios gratuitos, para un solo usuario:

| Servicio | Para qué |
|---|---|
| [Vercel](https://vercel.com) (Hobby) | La API, Swagger y las dos tareas diarias |
| [Neon](https://neon.com) (Free) | La base de datos, Postgres 16 |
| [Healthchecks.io](https://healthchecks.io) | Avisar por correo si una tarea falla o no se ejecuta |

**Mergear a `main` publica en producción.** Las demás ramas no se publican.

Las tareas diarias, en hora UTC (pueden empezar en cualquier minuto de esa hora):

- **4:00, `sync`:** guarda los tickets nuevos de la carpeta de Drive, dos al día como mucho.
- **6:00, `enrich`:** busca la foto y las categorías de los productos nuevos, diez al día.

## Archivos con secretos

Ninguno está en GitHub. Nunca los subas ni los pegues en un chat.

| Archivo | Contenido |
|---|---|
| `.env` | Desarrollo en local. `DATABASE_URL` apunta a la base local (`@db:5432`) |
| `.env.neon` | `DATABASE_URL_UNPOOLED`, la dirección de Neon tal como la da Neon. La usan las copias |
| `.env.production` | Las variables que hay en Vercel |
| `credentials/` | La credencial de Google Drive |
| `frontend/config/prod.json` | La dirección de la API y la `API_KEY` que lleva la app |
| `frontend/android/upload-keystore.jks` | La clave con la que se firma la app |
| `frontend/android/key.properties` | La contraseña de esa clave |

`backups/` tampoco está en GitHub: contiene tus compras. El **APK** lleva dentro la `API_KEY`, así que no se
lo pases a nadie.

## Puesta en marcha

### 1. Neon

1. Crea el proyecto desde la consola con **New Project**: **Postgres 16** y **AWS Europe (Frankfurt)**. El
   asistente inicial no pregunta la versión y crea una más nueva. La región no se puede cambiar después.
2. Pulsa **Connect** y desactiva **Connection pooling**. La dirección no debe contener `-pooler`.
3. Guárdala en `.env.neon`, en una sola línea y sin comillas: `DATABASE_URL_UNPOOLED=postgresql://...`
4. Carga la última copia antes de publicar la API (ver «Restaurar una copia»).

### 2. Healthchecks.io

1. Crea dos checks, `sync` y `enrich`, con horario **Simple**, **Period: 1 day** y **Grace Time: 3 hours**.
2. En **Integrations**, comprueba que tu correo está activado en los dos.

### 3. Variables de producción

En `.env.production`, sin comillas:

| Variable | Valor |
|---|---|
| `DATABASE_URL` | La dirección de `.env.neon` con dos cambios: empieza por `postgresql+asyncpg://`, y después de `?` solo lleva `ssl=require` |
| `DEBUG` | `false` |
| `API_KEY`, `DOCS_PASSWORD`, `CRON_SECRET` | Tres claves distintas y largas, solo con letras y números |
| `DOCS_USERNAME` | El usuario de Swagger |
| `GEMINI_API_KEY`, `GEMINI_MODEL`, `GOOGLE_DRIVE_FOLDER_ID` | Los mismos que en `.env` |
| `GEMINI_BATCH_LIMIT` | `2`: con más, el sync podría pasar de los 5 minutos que permite Vercel |
| `HEALTHCHECK_SYNC_URL`, `HEALTHCHECK_ENRICH_URL` | La dirección de cada check |

`GOOGLE_DRIVE_CREDENTIALS_JSON` va aparte, directamente en Vercel: es el contenido completo del JSON de
`credentials/`.

Si falta alguna de las claves de acceso, la API se niega a arrancar.

### 4. Vercel

Antes de empezar, `main` tiene que estar al día: al importar el proyecto se publica lo que haya en esa rama.

1. Crea la cuenta con GitHub, en el plan **Hobby**. No hace falta tarjeta.
2. Pulsa **Add New → Project**. Da acceso con **Only select repositories**, solo a este repositorio, y pulsa
   **Import**. No pulses **Deploy** hasta el paso 7.
3. **Root Directory:** pulsa **Edit** y elige `backend`. El tipo de proyecto debe quedar en **FastAPI**.
4. **Environment Variables:** copia todo el contenido de `.env.production` y pégalo en el campo del nombre
   de la primera variable. Se reparte solo, una por fila.
5. Añade a mano `GOOGLE_DRIVE_CREDENTIALS_JSON`. Para copiar su valor sin mostrarlo:
   - Mac: `cat credentials/*.json | pbcopy`
   - Windows (PowerShell): `Get-Content -Raw credentials\*.json | Set-Clipboard`
6. Deja **todas** las variables solo en **Production**. Por defecto Vercel marca también Preview.
7. Pulsa **Deploy**. Al terminar, la dirección está en **Domains** (`https://TU-DIRECCION`).
8. En **Settings**, comprueba:
   - **Deployment Protection:** **Vercel Authentication** en **Standard Protection**.
   - **Cron Jobs:** aparecen `/api/v1/cron/sync` y `/api/v1/cron/enrich`.

La región (Frankfurt), la duración máxima y los horarios no se tocan en la web: están en
`backend/vercel.json`.

### 5. Comprobar que funciona

1. Abre `https://TU-DIRECCION/health` en una ventana privada. Debe responder **401**: sin clave no entra
   nadie. Si se ve otra cosa, pausa el proyecto en Vercel y revisa las variables.
2. Entra en Swagger (ver «Cómo entrar») y comprueba que `GET /api/v1/tickets` devuelve tus tickets.
3. En **Settings → Cron Jobs**, pulsa **Run** en las dos tareas. Los dos checks de Healthchecks.io deben
   ponerse en verde.

Tras un rato sin uso, la primera petición tarda unos 5 segundos, porque Vercel y Neon se duermen.

## La app de Android

Se instala por cable desde el ordenador, sin Play Store. Los pasos del Mac están probados; **los de Windows
11 todavía no**.

### 1. Herramientas

Hacen falta Flutter 3.41.7 (la versión de la CI) y Java 21. No hace falta Android Studio.

1. En <https://developer.android.com/studio>, baja hasta **Command line tools only** y descarga la versión
   de tu sistema.
2. Descomprímela y coloca su carpeta `cmdline-tools` con el nombre `latest`, de modo que quede así:

   | Sistema | Carpeta |
   |---|---|
   | Mac | `~/Library/Android/sdk/cmdline-tools/latest/bin` |
   | Windows | `%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\bin` |

3. Instala los paquetes. Al hacerlo aceptas las
   [condiciones del SDK de Android](https://developer.android.com/studio/terms). Ocupan unos 3,5 GB.

   Mac:

   ```bash
   flutter config --android-sdk ~/Library/Android/sdk
   ~/Library/Android/sdk/cmdline-tools/latest/bin/android --no-metrics sdk install platform-tools platforms/android-36 build-tools/35.0.0 ndk/28.2.13676358
   ```

   Windows (PowerShell):

   ```powershell
   flutter config --android-sdk "$env:LOCALAPPDATA\Android\Sdk"
   & "$env:LOCALAPPDATA\Android\Sdk\cmdline-tools\latest\bin\android" --no-metrics sdk install platform-tools platforms/android-36 build-tools/35.0.0 ndk/28.2.13676358
   ```

`flutter doctor` avisa de que no conoce el estado de las licencias. No impide compilar. La primera
compilación instala además CMake por su cuenta.

### 2. Clave de firma

Solo se crea **una vez**. Android rechaza una actualización firmada con otra clave: si la pierdes, tendrás
que desinstalar la app y volver a instalarla. No se pierden datos, porque están en Neon.

1. Genera en tu gestor una contraseña larga, solo con letras y números.
2. Desde la raíz del repositorio, en una terminal normal:

   ```bash
   keytool -genkeypair -v -keystore frontend/android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

   Pide la contraseña dos veces. Las demás preguntas se pueden dejar vacías; al final hay que confirmar.
3. Crea `frontend/android/key.properties` con la misma contraseña en las dos últimas líneas:

   ```properties
   storeFile=upload-keystore.jks
   keyAlias=upload
   storePassword=
   keyPassword=
   ```

### 3. Compilar

1. Solo la primera vez, copia `frontend/config/prod.example.json` como `frontend/config/prod.json` y pon tu
   dirección de Vercel, sin `/` al final, y la `API_KEY`.
2. Desde `frontend/`:

   ```bash
   flutter build apk --release --dart-define-from-file=config/prod.json
   ```

El APK queda en `frontend/build/app/outputs/flutter-apk/app-release.apk`. Si falta `key.properties`, la
compilación se detiene y lo dice.

### 4. Preparar el móvil

1. **Ajustes → Información del teléfono:** pulsa siete veces en **Número de compilación** (en Xiaomi,
   **Versión del SO**).
2. **Opciones de desarrollador:** activa **Depuración por USB** y, en Xiaomi, también **Instalar vía USB**.
3. Conéctalo con un cable de datos y acepta **¿Permitir depuración por USB?**

### 5. Instalar o actualizar

`adb` está en la carpeta `platform-tools` del SDK. Desde `frontend/`, en el Mac:

```bash
~/Library/Android/sdk/platform-tools/adb devices
~/Library/Android/sdk/platform-tools/adb install -r build/app/outputs/flutter-apk/app-release.apk
```

En Windows (PowerShell):

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb" devices
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb" install -r build\app\outputs\flutter-apk\app-release.apk
```

- `devices` debe mostrar una línea acabada en `device`. Si pone `unauthorized`, acepta el aviso del móvil. Si
  no sale nada, prueba otro cable; en Windows puede faltar el controlador USB del fabricante.
- `install` debe responder `Success`. Xiaomi pide confirmarlo en el móvil y da pocos segundos.

**Para publicar una versión nueva**, sube antes `version` en `frontend/pubspec.yaml`. El número tras el `+`
tiene que crecer siempre: `1.0.0+1`, `1.0.1+2`…

**A partir de 2027**, Google limitará en todo el mundo las apps de desarrolladores no registrados. Instalar
con `adb` seguirá funcionando sin registrarse
([explicación de Google](https://developer.android.com/developer-verification/guides/faq)).

## Cómo entrar

- **Swagger:** `https://TU-DIRECCION/swagger`, con `DOCS_USERNAME` y `DOCS_PASSWORD`. Para hacer peticiones,
  pulsa **Authorize** y pega la `API_KEY`. No compartas el bloque **Curl** de las respuestas: la contiene.
- **La app:** envía la `API_KEY` en cada petición.
- Todo lo demás responde 401, también `/health`.

## Cambiar un secreto

1. Cambia el valor en `.env.production` y en Vercel (**Settings → Environment Variables**).
2. En Vercel, abre **Deployments** y pulsa **Redeploy** en el último. Hasta entonces sigue valiendo el
   anterior.

Si cambias la `API_KEY`, la app deja de funcionar. Pon la clave nueva en `frontend/config/prod.json`, sube la
versión, compila e instala (ver «La app de Android»).

**Si pierdes el móvil,** cambia la `API_KEY`: la app de ese teléfono deja de poder entrar.

## Hacer una copia

Hazla **una vez al mes y siempre antes de mergear una migración**: Neon solo permite volver 6 horas atrás.

Con Docker abierto, desde la raíz del repositorio y cambiando el nombre (`AAAAMMDD_NN.sql`):

```bash
docker run --rm --env-file .env.neon -v "${PWD}/backups:/backups" postgres:16-alpine sh -c 'pg_dump -d $DATABASE_URL_UNPOOLED --no-owner --no-acl -f /backups/AAAAMMDD_NN.sql'
```

Funciona igual en la terminal del Mac y en PowerShell. Si el archivo ya existe, lo sobrescribe: usa siempre
un número nuevo.

## Restaurar una copia

Hazlo siempre en una base **vacía**, nunca encima de la que está en uso:

1. Crea otro proyecto en Neon, como en «Puesta en marcha», y pon su dirección en `.env.neon`.
2. Carga la copia:

   ```bash
   docker run --rm --env-file .env.neon -v "${PWD}/backups:/backups:ro" postgres:16-alpine sh -c 'psql -d $DATABASE_URL_UNPOOLED -v ON_ERROR_STOP=1 --single-transaction -f /backups/AAAAMMDD_NN.sql'
   ```

3. Cambia `DATABASE_URL` en `.env.production` y en Vercel, y vuelve a desplegar.
4. Cuando compruebes que todo está bien, decide si borras el proyecto antiguo.

## Si llega un aviso

El correo dice qué tarea es, y en Healthchecks.io se ve el motivo (por ejemplo `errors=1 parse_error=1`).

- **`sync` con errores:** lanza `POST /api/v1/tickets/drive/sync` desde Swagger. La respuesta dice qué
  archivo falla y por qué. Los errores sueltos se reintentan solos al día siguiente.
- **Un ticket que falla siempre:** sácalo de la carpeta de Drive. Si hay dos así, ocupan los dos huecos
  del día y los tickets nuevos no entran.
- **`enrich` no termina:** lanza `POST /api/v1/products/enrich` desde Swagger con un `limit` más bajo.
- **No llegó ninguna señal:** la tarea no se ejecutó o Vercel la cortó. Mira **Settings → Cron Jobs** y
  **Logs** en Vercel, que solo guarda la última hora, y lánzala con **Run**.

## Cambiar de ordenador

Guarda en un sitio privado, como tu gestor de contraseñas, lo que no está en GitHub. No uses la carpeta de
Drive de los tickets.

- `.env`, `.env.neon` y `.env.production`
- `credentials/` y `backups/`
- `frontend/config/prod.json`
- `frontend/android/upload-keystore.jks` y `frontend/android/key.properties`

En el ordenador nuevo, clona el repositorio, pon cada archivo en su sitio e instala Docker y las herramientas
de Android. Neon, Vercel y Healthchecks.io siguen funcionando sin tocar nada.
