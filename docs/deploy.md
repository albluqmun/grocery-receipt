# Publicar y mantener el servicio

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

1. Crea el proyecto con **Add New → Project** y da acceso solo a este repositorio. Al importarlo se publica
   `main`.
2. **Root Directory:** `backend`.
3. **Environment Variables:** pega el contenido de `.env.production` y añade
   `GOOGLE_DRIVE_CREDENTIALS_JSON`. Todas, solo para **Production**.
4. En **Settings → Deployment Protection**, deja **Vercel Authentication** en **Standard Protection**.
5. En **Settings → Cron Jobs** deben aparecer las dos tareas.

La región, la duración máxima y los horarios están en `backend/vercel.json`.

## Cómo entrar

- **Swagger:** `https://TU-DIRECCION/swagger`, con `DOCS_USERNAME` y `DOCS_PASSWORD`. Para hacer peticiones,
  pulsa **Authorize** y pega la `API_KEY`.
- **La app:** envía la `API_KEY` en cada petición.
- Todo lo demás responde 401, también `/health`.

## Cambiar un secreto

1. Cambia el valor en `.env.production` y en Vercel (**Settings → Environment Variables**).
2. En Vercel, abre **Deployments** y pulsa **Redeploy** en el último. Hasta entonces sigue valiendo el
   anterior.

Si cambias la `API_KEY`, la app deja de funcionar hasta que instales una versión con la clave nueva. Si
pierdes el móvil, haz justo eso.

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
