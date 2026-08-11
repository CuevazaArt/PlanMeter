# Arquitectura

PlanMeter es un conjunto de scripts PowerShell para Windows. No hay servidor, base de datos ni telemetria remota: todo corre en local.

## Componentes

```
PlanMeter/
  Measure.ps1      Motor de medicion y escritura de logs
  Analyze.ps1      Resumen estadistico y recomendacion de plan
  Install.ps1      Registra tareas en el Programador de tareas
  Uninstall.ps1    Elimina esas tareas
  Run-Once.ps1     Atajo para una medicion manual
  config.example.json
  lib/Common.ps1   Helpers compartidos (rutas, admin, config)
  docs/            Documentacion
```

## Flujo de medicion

```
[Programador de tareas]
        |
        v
  Measure.ps1 (-Reason Startup|Interval|Manual)
        |
        +--> Lee adaptadores activos (Get-NetAdapter / Statistics)
        +--> Lee SSID actual (netsh)
        +--> Compara con state.json (contadores previos)
        +--> Calcula delta RX/TX desde la muestra anterior
        +--> Clasifica LinkKind: Mobile | WiFi | Ethernet | Other
        +--> Append a samples.csv / daily_totals.csv
        +--> Si aplica Mobile: append a mobile.csv / mobile_daily.csv
        +--> Actualiza state.json y runs.log
```

## Por que usar deltas y no contadores absolutos

Los contadores de Windows (`ReceivedBytes` / `SentBytes`) son acumulativos y se reinician con reboot o a veces al reconectar el adaptador. PlanMeter guarda el ultimo valor en `state.json` y registra solo la diferencia. Si detecta un reinicio de contador, trata el valor actual como el delta seguro desde cero.

## Tareas programadas

| Tarea | Disparador | Argumento |
|---|---|---|
| `PlanMeter_Startup` | Al iniciar sesion (+ delay) | `-Reason Startup` |
| `PlanMeter_EveryNh` | Repeticion cada N horas | `-Reason Interval` |

El delay de inicio da tiempo a que el WiFi/MiFi asocie antes de leer el SSID.

## Formula del plan sugerido

```
promedio_diario = media(mobile_daily.TotalGB)
estimado_mensual = promedio_diario * 30
plan_sugerido = ceil(estimado_mensual * planRecommendationMultiplier)
```

El multiplicador (default 1.4) agrega colchon para picos, actualizaciones y dias atipicos.

## Privacidad y seguridad

- No envia datos a internet
- Las API keys o secretos no aplican: solo lee contadores locales de red
- `config.json` esta en `.gitignore` para no subir nombres personales de SSID
- Los logs viven fuera del repo (`%USERPROFILE%\PlanMeter\logs`)
