# EmailMatriculaAutomation

## TL;DR (English)

End-to-end RPA automation (Robot Framework + Selenium) of a school
enrollment process across two independent mail domains: a student fills a
web form, a PDF with a QR code is generated and emailed to the school
office, and the office pipeline reads it back, decodes the QR and replies —
all over a fully local DNS + dual SMTP/IMAP Docker infrastructure, no
Internet involved. See the architecture diagram below.

![Arquitectura y flujo de EmailAutomationMatricula](docs/img/email-automation.webp)

Automatización end-to-end del proceso de matriculación de un instituto entre dos
dominios de correo independientes. Un alumno rellena un formulario web, se genera
un PDF con un QR que codifica los datos de matrícula, se envía por correo a la
secretaría, y la secretaría procesa los correos, extrae los QR a Excel y responde.

Todo el correo se mueve por una infraestructura local de DNS + dos servidores
SMTP/IMAP en Docker, sin tocar Internet.

## Arquitectura

```
┌─────────────────────────────────────────┐    ┌─────────────────────────────────┐
│  Cliente (alumno)                       │    │  Secretaría (IES)               │
│                                         │    │                                 │
│  cliente/webinstituto/  Flask :5000     │    │  secretaria/matricula.robot     │
│       │                                 │    │       │                         │
│       ▼                                 │    │       ▼ (orquesta 4 pasos)      │
│  cliente/robot/cliente.robot            │    │   1. matricula1.robot   IMAP    │
│   - Lee Excel de alumnos                │    │   2. qr_batch.robot     QR→JSON │
│   - Rellena form (Selenium)             │    │   3. excel_matriculas   →XLSX   │
│   - Descarga PDF (jsPDF + QR)           │    │   4. enviar_correos     SMTP    │
│   - Envía SMTP con adjunto              │    │                                 │
└──────────────────┬──────────────────────┘    └────────────────┬────────────────┘
                   │                                            │
                   │ alumno1@alumnos.es ───► secretaria@iessequeros.com
                   │ (puerto 1587)            (entrega vía MX)  │
                   │                                            │
                   ▼                                            ▼
        ┌─────────────────────┐                       ┌────────────────────────┐
        │ mailalumnosesserver │  ◄── DNS interno ──►  │ mailiessequerosserver  │
        │   10.0.2.21         │       (bind9)         │   10.0.2.22            │
        │   docker-mailserver │       10.0.2.10       │   docker-mailserver    │
        └─────────────────────┘                       └────────────────────────┘
```

- **Dominio del alumno**: `alumnos.es` (servidor `mail.alumnos.es`).
- **Dominio del instituto**: `iessequeros.com` (servidor `mail.iessequeros.com`).
- **bind9** es autoritativo de ambas zonas y de la zona reversa `2.0.10.in-addr.arpa`.
- Los servidores se descubren entre sí por **MX** y **PTR** dentro de la red `mi_red` (10.0.2.0/24).

## Estructura del repositorio

```
.
├── README.md                       (este fichero)
├── requirements.txt                Dependencias Python
│
├── infraestructura/
│   ├── compose.yml                 Stack base (Linux)
│   ├── compose.windows.yml         Override para Windows
│   ├── config/                     Configuración bind9
│   │   ├── named.conf
│   │   ├── named.conf.local
│   │   ├── named.conf.options
│   │   └── zones/
│   │       ├── db.iessequeros.com
│   │       ├── db.alumnos.es
│   │       └── db.10.0.2          (zona reversa)
│   ├── config_alumnos/             Volúmenes persistentes mailserver alumnos
│   ├── config_iessequeros/         Volúmenes persistentes mailserver IES
│   └── cache/                      Cache de bind9
│
├── cliente/
│   ├── entrada/
│   │   ├── datos.xlsx              Datos de los alumnos a matricular
│   │   └── imagenes_alumnos/       Fotos para el formulario
│   ├── salida/                     PDFs descargados (lo escribe el robot)
│   ├── webinstituto/
│   │   ├── app.py                  Flask con el formulario
│   │   ├── templates/formulario.html
│   │   └── static/images/logo.jpg
│   └── robot/
│       ├── cliente.robot           Bot del alumno
│       └── ChromeDownloads.py      Helper para configurar descargas en Chrome
│
└── secretaria/
    ├── matricula.robot             Orquestador del pipeline (4 pasos)
    ├── matricula1.robot            Paso 1: IMAP → PDFs
    ├── qr_batch.robot              Paso 2: PDF → QR → JSON/CSV
    ├── excel_matriculas.robot      Paso 3: JSON → matriculas.xlsx
    ├── enviar_correos.robot        Paso 4: respuesta SMTP a alumnos
    ├── ImapMatriculas.py           Cliente IMAP (descarga adjuntos PDF)
    ├── qr/
    │   ├── libraries/
    │   │   ├── PdfProcessor.py     Extrae imágenes y decodifica QR
    │   │   └── SmtpSender.py       Cliente SMTP simple
    │   └── json_to_csv.py
    └── salida/                     PDFs/JSON/CSV/Excel generados
```

## Requisitos

- **Docker Desktop** (Compose v2).
- **Python 3.10+** (probado con 3.13).
- **Google Chrome** instalado (Selenium lo usa automáticamente).
- En Windows, Selenium descarga el ChromeDriver compatible solo. En Linux/macOS lo mismo.

## Puesta en marcha

### 1. Clonar e instalar dependencias

```bash
git clone <repo-url>
cd EmailMatriculaAutomation

python -m venv venv
# Windows:
venv\Scripts\activate
# Linux/macOS:
source venv/bin/activate

pip install --upgrade pip
pip install -r requirements.txt
```

### 2. Levantar la infraestructura

#### Linux / macOS

```bash
cd infraestructura
docker compose up -d
```

#### Windows

En Windows el puerto 53 lo suele tener ocupado el servicio "DNS Client", y la
ruta `/etc/localtime` no existe. Por eso hay un override:

```bash
cd infraestructura
docker compose -f compose.yml -f compose.windows.yml up -d
```

Esto despliega:

| Contenedor              | IP interna  | Puertos host       |
|-------------------------|-------------|--------------------|
| `bind9`                 | 10.0.2.10   | (sólo red interna) |
| `mailalumnosesserver`   | 10.0.2.21   | 1025/1143/1465/1587/1993 |
| `mailiessequerosserver` | 10.0.2.22   | 2025/2143/2465/2587/2993 |

Verifica que las zonas DNS cargan bien:

```bash
docker exec mailalumnosesserver dig +short MX iessequeros.com @10.0.2.10
# 20 mail.iessequeros.com.
docker exec mailiessequerosserver dig -x 10.0.2.21 +short @10.0.2.10
# alumnos.es.
# mail.alumnos.es.
```

> En Git Bash de Windows, antepón `MSYS_NO_PATHCONV=1` para que no convierta
> rutas tipo `/etc/bind/...`.

### 3. Crear las cuentas de correo

```bash
docker exec mailiessequerosserver setup email add secretaria@iessequeros.com <PASSWORD_SECRETARIA>
docker exec mailalumnosesserver  setup email add alumno1@alumnos.es        <PASSWORD_ALUMNOS>
docker exec mailalumnosesserver  setup email add alumno2@alumnos.es        <PASSWORD_ALUMNOS>
```

Si ya existían (volúmenes persistentes), usa `setup email update` para
fijarles la contraseña.

`<PASSWORD_SECRETARIA>` y `<PASSWORD_ALUMNOS>` son marcadores de posición:
elige valores propios para tu entorno local. El valor por defecto con el
que vienen los robots está hardcodeado en `${PASSWORD}` dentro de
`cliente/robot/cliente.robot` y en el argumento `password=` de
`secretaria/matricula1.robot` / `enviar_correos.robot` — son credenciales de
laboratorio 100% locales (red Docker aislada, sin salida a Internet), no
secretos reales.

> Estas credenciales son **las que esperan los robots** (`cliente.robot`,
> `matricula1.robot`, `enviar_correos.robot`). Si las cambias aquí, cámbialas
> también en los `.robot`.

### 4. Arrancar la web del instituto

```bash
cd cliente/webinstituto
python app.py
# → http://127.0.0.1:5000
```

Es un Flask sencillo que sirve el formulario. La generación del PDF y del QR
ocurre en el navegador (jsPDF + qrcode.js); el servidor sólo aloja el HTML.

### 5. Ejecutar el bot del alumno

En otra terminal:

```bash
cd cliente/robot
robot cliente.robot
```

Para cada fila de `cliente/entrada/datos.xlsx`:

1. Abre el formulario en Chrome.
2. Lo rellena con los datos del alumno.
3. Sube la foto desde `cliente/entrada/imagenes_alumnos/`.
4. Genera el PDF (con QR codificando los datos en JSON) y lo deja en `cliente/salida/<NIA>.pdf`.
5. Inicia sesión en SMTP (`alumnos.es:1587`) y envía el correo a `secretaria@iessequeros.com`
   con el PDF adjunto.

### 6. Ejecutar el pipeline de la secretaría

```bash
cd secretaria
robot matricula.robot
```

Esto encadena los cuatro robots:

1. **`matricula1.robot`** — Conecta por IMAP a `iessequeros.com:2143`,
   filtra mensajes con `matr[ií]cula` en el asunto, guarda los PDFs en
   `secretaria/salida/pdf/`, copia el mensaje a la carpeta `matriculas` y lo
   borra del INBOX.
2. **`qr_batch.robot`** — Por cada PDF extrae las imágenes con PyMuPDF, decodifica
   el QR con pyzbar, y deja `qr_resultados.json` y `qr_resultados.csv`.
3. **`excel_matriculas.robot`** — Vuelca el JSON en `salida/matriculas.xlsx`,
   sin duplicar alumnos por NIA.
4. **`enviar_correos.robot`** — Envía a cada alumno un correo de confirmación
   desde `secretaria@iessequeros.com:2587`.

## Configuración importante

### Encoding de QR (PyMuPDF/pyzbar)

`secretaria/qr/libraries/PdfProcessor.py` tiene un round-trip
`utf-8 → shift_jis → utf-8` para deshacer el efecto de zbar reinterpretando
bytes UTF-8 cuando el QR no declara ECI. Sin ese arreglo verás *mojibake*
tipo `Pﾃｩrez` en lugar de `Pérez` en el JSON/CSV.

### Cuentas y contraseñas usadas por los robots

Mantener sincronizadas:

| Cuenta                       | Contraseña      | Usada en                    |
|------------------------------|-----------------|------------------------------|
| `secretaria@iessequeros.com` | `<PASSWORD_SECRETARIA>` | `matricula1.robot`, `enviar_correos.robot` |
| `alumno1@alumnos.es`         | `<PASSWORD_ALUMNOS>`   | `cliente.robot`              |
| `alumno2@alumnos.es`         | `<PASSWORD_ALUMNOS>`   | `cliente.robot`              |

### Servidores sin TLS

El `compose.yml` no configura `SSL_TYPE`, por lo que SMTP/IMAP funcionan en
**plano** (sin STARTTLS). El cliente Python `SmtpSender.py` intenta STARTTLS y
cae a plano si no está disponible. Si quieres TLS, genera certificados
autofirmados con `scripts/gen-certs.sh` (requiere `openssl`; escribe en
`infraestructura/config_alumnos/ssl/` y `infraestructura/config_iessequeros/ssl/`),
añade `SSL_TYPE=self-signed` y monta esos directorios en los servicios de
`compose.yml`.

## Troubleshooting

**`bind: address already in use` al levantar bind9 (Windows)**
El servicio "DNS Client" o WSL ocupa UDP/53. El override
`compose.windows.yml` ya quita el publish del puerto; los contenedores siguen
hablando con bind9 por la red interna.

**Chrome: `session not created: Chrome instance exited`**
Asegúrate de tener Chrome actualizado. `cliente.robot` usa `SeleniumLibrary`
con Selenium Manager, que descarga el ChromeDriver correcto en cada arranque.

**Mojibake en `qr_resultados.json`**
Verifica que `PdfProcessor.py` tiene el método `_fix_zbar_encoding`. Si fuese
necesario desactivarlo (QR sin mojibake desde el origen), elimina la llamada
en `read_qr_from_image`.

**El pipeline de secretaría no encuentra correos**
Comprueba el INBOX:

```python
from secretaria.ImapMatriculas import ImapMatriculas
print(ImapMatriculas(host="localhost", port=2143,
                     username="secretaria@iessequeros.com",
                     password="<PASSWORD_SECRETARIA>").debug_inbox_messages())
```

**Excel con cabeceras duplicadas o columnas en una sola**
`Append Rows To Worksheet` espera **lista de filas** (cada fila lista o dict),
nunca una fila plana. `Ensure Header Row` debe contar con `Read Worksheet As
Table` *sin* `header=True`.

## Ejecución manual de los pasos

Cualquier paso del pipeline se puede ejecutar individualmente:

```bash
cd secretaria
robot matricula1.robot          # solo IMAP
robot qr_batch.robot            # solo QR → JSON
robot excel_matriculas.robot    # solo JSON → XLSX
robot enviar_correos.robot      # solo respuestas
```

## Reset rápido del entorno

```bash
# Borrar correos de todas las carpetas IMAP
python - <<'PY'
import imaplib
for user, pw, port in [("secretaria@iessequeros.com","<PASSWORD_SECRETARIA>",2143),
                        ("alumno1@alumnos.es","<PASSWORD_ALUMNOS>",1143),
                        ("alumno2@alumnos.es","<PASSWORD_ALUMNOS>",1143)]:
    c = imaplib.IMAP4("localhost", port); c.login(user, pw)
    for f in ["INBOX","matriculas"]:
        try:
            c.select(f); _, d = c.search(None, "ALL")
            for mid in d[0].split(): c.store(mid, "+FLAGS", r"\Deleted")
            c.expunge()
        except Exception: pass
    c.logout()
PY

# Borrar artefactos
rm -rf cliente/salida/*.pdf secretaria/salida/pdf/* secretaria/salida/mensajes/* \
       secretaria/salida/qr_resultados.* secretaria/salida/matriculas.xlsx \
       secretaria/salida/imagenes_tmp/*
```

## Detener la infraestructura

```bash
cd infraestructura
docker compose down            # mantiene volúmenes (cuentas, correos)
docker compose down -v         # borra todo
```

## Licencia

MIT — ver [LICENSE](LICENSE)
