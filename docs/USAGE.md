# Uso

## Medicion manual

```powershell
.\Run-Once.ps1
```

Equivale a:

```powershell
.\Measure.ps1 -Reason Manual
```

Razones posibles:

| Reason | Cuando se usa |
|---|---|
| `Startup` | Al iniciar sesion (tarea programada) |
| `Interval` | Cada N horas (tarea programada) |
| `Manual` | Cuando lo ejecutas tu |

## Analisis del plan

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
```

Salida tipica:

- dias observados
- promedio diario (GB)
- pico diario (GB)
- estimado mensual
- **plan sugerido** = estimado × `planRecommendationMultiplier` (por defecto 1.4)

## Archivos de log

Ruta por defecto: `%USERPROFILE%\PlanMeter\logs\`

| Archivo | Para que sirve |
|---|---|
| `mobile.csv` | Cada medicion de datos moviles |
| `mobile_daily.csv` | Totales diarios (base del analisis) |
| `samples.csv` | Muestras por adaptador (WiFi/Ethernet/Mobile) |
| `daily_totals.csv` | Totales diarios por tipo de enlace |
| `runs.log` | Bitacora legible de cada ejecucion |
| `state.json` | Contadores internos para calcular deltas |

## Como clasifica el trafico

1. Lee el SSID actual con `netsh wlan show interfaces`
2. Si el SSID coincide con `primaryMobileSsidPattern` o `mobileSsids` → `Mobile`
3. Si es Wi‑Fi normal → `WiFi`
4. Si es cable → `Ethernet`

Solo el trafico `Mobile` alimenta la recomendacion de plan de datos.

## Buenas practicas

1. Deja correr el monitor **al menos 14 dias** (ideal 30).
2. Usa el equipo con tu rutina normal (no solo dias de prueba).
3. Si cambias de MiFi o de nombre de red, actualiza `config.json` y reinicia con `Install.ps1`.
4. La primera muestra tras instalar es baseline (delta 0); el consumo real empieza desde la segunda.

## Exportar evidencia

```powershell
.\Analyze.ps1 -LastDays 30
# Genera analysis_YYYYMMDD_HHMMSS.csv en la carpeta de logs
```

Tambien puedes abrir los CSV en Excel o Google Sheets.
