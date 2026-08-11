# Uso

## Medicion manual

```powershell
.\Run-Once.ps1
# o
.\Measure.ps1 -Reason Manual
```

## Analisis completo

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
```

Incluye:

- promedio / pico / estimado mensual / plan sugerido
- desglose laboral vs fin de semana
- simulador de planes candidatos (`corto` / `ajustado` / `holgado`)
- export CSV de historial y simulacion

## Alertas

En cada medicion, si superas umbrales de `config.json`:

```json
"alerts": {
  "enabled": true,
  "dailyGb": 1.5,
  "weeklyGb": 8.0,
  "showToast": true
}
```

- Escribe en `alerts.log`
- Muestra un toast de Windows (si `showToast` es true)
- Anti-spam: una alerta por tipo y dia

## Reporte semanal

```powershell
.\Weekly-Report.ps1
.\Weekly-Report.ps1 -LastDays 7
```

Genera en la carpeta de logs:

- `weekly_report_YYYY-MM-DD_a_YYYY-MM-DD.md`
- `weekly_report_YYYY-MM-DD_a_YYYY-MM-DD.csv`

Con `Install.ps1` se programa automaticamente (domingo 09:00 por defecto).

## Archivos de log

`%USERPROFILE%\PlanMeter\logs\`

| Archivo | Uso |
|---|---|
| `mobile.csv` / `mobile_daily.csv` | Base del plan |
| `alerts.log` | Umbrales disparados |
| `weekly_report_*.md` | Resumen semanal |
| `plan_simulation_*.csv` | Comparativa de planes |
| `runs.log` | Bitacora |

## Buenas practicas

1. Corre al menos 14-30 dias antes de contratar.
2. Ajusta `candidatePlansGb` a las ofertas reales de tu operadora.
3. Si cambias el SSID del MiFi, actualiza `config.json` y reinstala.
