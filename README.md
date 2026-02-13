# lhci-local

Herramienta standalone para medir performance con [Lighthouse CI](https://github.com/GoogleChrome/lighthouse-ci) en Docker. Apuntá al `dist/` de cualquier proyecto y obtené reportes detallados con historial.

## Requisitos

- Docker y Docker Compose

## Setup (una sola vez)

```bash
./scripts/setup.sh
```

Levanta el LHCI server en `http://localhost:9001`, crea el proyecto, y guarda tokens en `.env`.

## Uso

### Auditar cualquier proyecto

```bash
# Buildear el proyecto que quieras auditar
cd ~/code/mi-proyecto && npm run build

# Apuntar al dist desde lhci-local
~/code/lhci-local/scripts/audit.sh --dist ~/code/mi-proyecto/dist
```

### Auditar producción

```bash
~/code/lhci-local/scripts/audit.sh --target https://myapp.com
```

### Opciones

| Flag | Default | Descripción |
|---|---|---|
| `--dist DIR` | — | Path al build estático (modo local) |
| `--target URL` | — | URL remota (modo remoto). Mutuamente exclusivo con `--dist` |
| `--paths /,/about` | `/` | Rutas a auditar, separadas por coma |
| `--runs N` | `5` | Número de muestras por ruta |
| `--tag nombre` | branch git del proyecto | Etiqueta para identificar el audit en el historial |
| `--preset desktop\|mobile` | `desktop` | Perfil de emulación |
| `--no-spa` | — | Desactiva modo SPA para sitios multi-página |

### Ejemplos

```bash
LHCI=~/code/lhci-local/scripts

# Auditar templato antes y después de un refactor
cd ~/code/templato && npm run build
$LHCI/audit.sh --dist ~/code/templato/dist --tag before-refactor
# ... hacer cambios ...
cd ~/code/templato && npm run build
$LHCI/audit.sh --dist ~/code/templato/dist --tag after-refactor

# Auditar otro proyecto
cd ~/code/otro-proyecto && npm run build
$LHCI/audit.sh --dist ~/code/otro-proyecto/dist

# Múltiples rutas + mobile
$LHCI/audit.sh --dist ~/code/templato/dist --paths /,/about --preset mobile

# Producción
$LHCI/audit.sh --target https://myapp.com --paths /,/pricing --tag prod-v2
```

## Resultados

### Reporte Lighthouse (automático)

Cada audit abre el reporte HTML del median-run en el browser. Es el reporte nativo de Lighthouse con gauges, métricas (FCP, LCP, TBT, CLS), oportunidades y diagnósticos.

Los reportes se guardan en `reports/<tag>-<timestamp>/`:
- `median-run.html` — run representativo (mediana por score)
- `lhr-*.html` — cada run individual

### Dashboard (historial y comparación)

```bash
./scripts/compare.sh
```

Abre `http://localhost:9001` con:
- **Tendencia** de scores a lo largo del tiempo
- **Comparación** lado a lado entre dos builds
- Filtro por **branch** (corresponde al `--tag`)

## Reglas de comparación

- **local-antes vs local-después** — feedback de desarrollo
- **prod-antes vs prod-después** — validación de deploy
- **Nunca** local vs producción — entornos incomparables

## Server

```bash
./scripts/server.sh start     # Levantar
./scripts/server.sh stop      # Detener
./scripts/server.sh status    # Estado
./scripts/server.sh logs      # Logs
./scripts/server.sh restart   # Reiniciar
```

El server se auto-inicia con cada `audit.sh`.

## Autenticación (opcional)

Para rutas protegidas:

```bash
cp config/puppeteer-script.js.example config/puppeteer-script.js
# Editar con lógica de login
```

El collector lo detecta automáticamente.

## Estructura

```
lhci-local/
├── docker-compose.yml          # Server + Collector
├── collector/
│   ├── Dockerfile              # Chrome headless + LHCI CLI
│   └── entrypoint.sh          # Genera config y ejecuta audits
├── config/
│   ├── lighthouserc.base.js    # Config de referencia
│   └── puppeteer-script.js.example
├── scripts/
│   ├── audit.sh                # CLI principal
│   ├── server.sh              # Gestión del server
│   ├── setup.sh               # Inicialización
│   └── compare.sh             # Abrir dashboard
├── reports/                    # Reportes HTML (gitignored)
├── data/                       # SQLite DB (gitignored)
├── .env.example
└── .env                        # Tokens (gitignored)
```

## Notas

- **Apple Silicon**: imágenes `linux/amd64` via Rosetta, ~20-30s por run.
- **Assertions**: warnings con `lighthouse:recommended`. Ajustá umbrales en `entrypoint.sh` cuando tengas baselines.
- **Mediana**: de N runs se toma el del medio por performance score.
