# PlanMeter

> A Windows PowerShell tool that logs mobile (MiFi/hotspot), Wi-Fi and Ethernet data usage and suggests a data plan based on your own usage history.

🇪🇸 **Resumen:** monitor de uso de datos móviles para estudiar y optimizar el plan de consumo. Mide en Windows el tráfico de tu MiFi/hotspot (por SSID), Wi-Fi y Ethernet; con el historial diario puedes decidir qué plan de datos contratar con evidencia, no a ojo.

Repository: https://github.com/CuevazaArt/PlanMeter

## Features

- Measurement at **logon**
- Automatic check every **2 hours** (configurable)
- Classification into `Mobile` / `WiFi` / `Ethernet`
- Local CSV history (no cloud)
- Analysis with average, peak and a **suggested plan**
- **Weekday vs. weekend** breakdown
- **Plan simulator** (15/20/30/40/50/80/100 GB, configurable)
- Daily/weekly **alerts** with Windows toasts
- Automatic **weekly report** (Markdown + CSV)

## Quick start

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
Copy-Item config.example.json config.json
notepad config.json   # set primaryMobileSsidPattern (e.g. Steren)
.\Install.ps1         # PowerShell as Administrator
```

Then:

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
.\Weekly-Report.ps1
```

## Documentation

The documents below are written in Spanish.

| Document | Content |
|---|---|
| [docs/MANUAL.md](docs/MANUAL.md) | Full user manual |
| [docs/INSTALL.md](docs/INSTALL.md) | Installation, update and uninstall |
| [docs/USAGE.md](docs/USAGE.md) | Quick command reference |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Internal architecture |

## Structure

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

## Key configuration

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

## Privacy

Everything stays local. There is no telemetry. `config.json` is not versioned.

## License

[GPL-3.0](LICENSE)

---

## Documentación en español

<details>
<summary>Versión original en español</summary>

﻿# PlanMeter

Monitor de uso de datos moviles para estudio y optimizacion del plan de consumo.

Mide en Windows el trafico de tu MiFi/hotspot (por SSID), Wi-Fi y Ethernet. Con el historial diario puedes decidir que plan de datos contratar con evidencia, no a ojo.

Repositorio: https://github.com/CuevazaArt/PlanMeter

### Caracteristicas

- Registro al **iniciar sesion**
- Revision automatica cada **2 horas** (configurable)
- Clasificacion `Mobile` / `WiFi` / `Ethernet`
- Historial CSV local (sin nube)
- Analisis con promedio, pico y **plan sugerido**
- Desglose **laboral vs fin de semana**
- **Simulador de planes** (15/20/30/40/50/80/100 GB, configurable)
- **Alertas** diarias/semanales con toast de Windows
- **Reporte semanal** automatico (Markdown + CSV)

### Inicio rapido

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

### Manual de uso

**Guia completa:** [docs/MANUAL.md](docs/MANUAL.md)

| Documento | Contenido |
|---|---|
| [docs/MANUAL.md](docs/MANUAL.md) | Manual de uso completo |
| [docs/INSTALL.md](docs/INSTALL.md) | Instalacion, actualizacion y desinstalacion |
| [docs/USAGE.md](docs/USAGE.md) | Referencia rapida de comandos |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Arquitectura interna |

### Estructura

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

### Configuracion clave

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

### Privacidad

Todo es local. No hay telemetria. `config.json` no se versiona.

### Licencia

[GPL-3.0](LICENSE)

</details>
