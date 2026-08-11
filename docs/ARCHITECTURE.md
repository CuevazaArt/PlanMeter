# Arquitectura

PlanMeter es un conjunto de scripts PowerShell locales. Sin servidor ni telemetria.

## Componentes

| Script | Rol |
|---|---|
| `Measure.ps1` | Medicion, ledger movil, alertas |
| `Analyze.ps1` | Resumen, laboral/finde, simulador |
| `Weekly-Report.ps1` | Reporte Markdown/CSV semanal |
| `Install.ps1` / `Uninstall.ps1` | Tareas programadas |
| `lib/Reporting.ps1` | Estadisticas y simulacion |
| `lib/Alerts.ps1` | Umbrales + toast |

## Flujo

```
Startup / cada N h / Manual
        -> Measure.ps1
            -> deltas por adaptador
            -> clasifica Mobile/WiFi/Ethernet
            -> actualiza CSV + state.json
            -> evalua alertas (daily/weekly)
Weekly (domingo)
        -> Weekly-Report.ps1
On demand
        -> Analyze.ps1 (simulador de planes)
```

## Simulador

Para cada plan candidato:

- presupuesto diario = plan / 30
- cuenta dias sobre presupuesto
- veredicto: `corto` | `ajustado` | `holgado`

## Privacidad

Todo corre en local. `config.json` esta en `.gitignore`.
