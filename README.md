# PlanMeter

Monitor de uso de datos moviles para estudio y optimizacion del plan de consumo.

Mide en Windows el trafico de tu MiFi/hotspot (por SSID), Wi-Fi y Ethernet. Con el historial diario puedes decidir que plan de datos contratar con evidencia, no a ojo.

Repositorio: https://github.com/CuevazaArt/PlanMeter

## Caracteristicas

- Registro al **iniciar sesion**
- Revision automatica cada **2 horas** (configurable)
- Clasificacion `Mobile` / `WiFi` / `Ethernet`
- Historial CSV local (sin nube)
- Analisis con promedio, pico y **plan sugerido**

## Inicio rapido

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
Copy-Item config.example.json config.json
notepad config.json   # ajusta primaryMobileSsidPattern (ej. Steren)
.\Install.ps1         # PowerShell como Administrador
```

Luego, cuando tengas varios dias de datos:

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
```

## Documentacion

| Documento | Contenido |
|---|---|
| [docs/INSTALL.md](docs/INSTALL.md) | Instalacion, actualizacion y desinstalacion |
| [docs/USAGE.md](docs/USAGE.md) | Uso diario, logs y buenas practicas |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Como funciona por dentro |

## Estructura

```
PlanMeter/
  Measure.ps1
  Analyze.ps1
  Install.ps1
  Uninstall.ps1
  Run-Once.ps1
  config.example.json
  lib/Common.ps1
  docs/
  LICENSE
  README.md
```

## Configuracion minima

En `config.json` (copiado desde `config.example.json`):

```json
{
  "primaryMobileSsidPattern": "Steren",
  "mobileSsids": ["Steren"],
  "intervalHours": 2,
  "startupDelayMinutes": 2,
  "planRecommendationMultiplier": 1.4
}
```

Cualquier SSID que contenga esos patrones se cuenta como datos moviles.

## Logs

Por defecto en `%USERPROFILE%\PlanMeter\logs\`:

- `mobile.csv` / `mobile_daily.csv` — base para el plan
- `samples.csv` / `daily_totals.csv` — detalle por adaptador
- `runs.log` — bitacora

## Privacidad

Todo es local. No hay telemetria ni envio de datos. `config.json` no se versiona.

## Licencia

[GPL-3.0](LICENSE)
