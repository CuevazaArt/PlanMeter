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
- Desglose **laboral vs fin de semana**
- **Simulador de planes** (15/20/30/40/50/80/100 GB, configurable)
- **Alertas** diarias/semanales con toast de Windows
- **Reporte semanal** automatico (Markdown + CSV)

## Inicio rapido

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
Copy-Item config.example.json config.json
notepad config.json   # ajusta primaryMobileSsidPattern (ej. Steren)
.\Install.ps1         # PowerShell como Administrador
```

Luego:

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
.\Weekly-Report.ps1
```

## Manual de uso

**Guia completa:** [docs/MANUAL.md](docs/MANUAL.md)

| Documento | Contenido |
|---|---|
| [docs/MANUAL.md](docs/MANUAL.md) | Manual de uso completo |
| [docs/INSTALL.md](docs/INSTALL.md) | Instalacion, actualizacion y desinstalacion |
| [docs/USAGE.md](docs/USAGE.md) | Referencia rapida de comandos |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Arquitectura interna |

## Estructura

```
PlanMeter/
  Measure.ps1
  Analyze.ps1
  Weekly-Report.ps1
  Install.ps1
  Uninstall.ps1
  Run-Once.ps1
  Verify-Persistence.ps1
  config.example.json
  lib/
  docs/
```

## Configuracion clave

```json
{
  "primaryMobileSsidPattern": "Steren",
  "mobileSsids": ["Steren"],
  "intervalHours": 2,
  "candidatePlansGb": [15, 20, 30, 40, 50, 80, 100],
  "alerts": { "enabled": true, "dailyGb": 1.5, "weeklyGb": 8.0, "showToast": true },
  "weeklyReport": { "enabled": true, "dayOfWeek": "Sunday", "time": "09:00" }
}
```

## Privacidad

Todo es local. No hay telemetria. `config.json` no se versiona.

## Licencia

[GPL-3.0](LICENSE)
