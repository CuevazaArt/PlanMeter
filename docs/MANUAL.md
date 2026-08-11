# PlanMeter — Manual de uso

Guia practica para instalar, operar e interpretar PlanMeter en Windows.

Repositorio: https://github.com/CuevazaArt/PlanMeter

---

## 1. Que es

PlanMeter mide el consumo de **datos moviles** (MiFi/hotspot identificado por SSID), Wi‑Fi y Ethernet en tu PC. Con ese historial te ayuda a elegir un plan de datos con evidencia:

- mediciones automaticas al iniciar sesion y cada N horas
- alertas si superas umbrales diarios/semanales
- analisis con promedio, pico, laboral vs fin de semana
- simulador de planes candidatos
- reporte semanal Markdown/CSV

Todo corre **en local**. No envia telemetria.

---

## 2. Requisitos

- Windows 10 u 11
- PowerShell 5.1 o superior
- Permisos de **Administrador** solo para instalar/desinstalar tareas
- Una red movil identificable por SSID (ej. `Steren COM-785+_BEBC`)

---

## 3. Instalacion (una vez)

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
Copy-Item config.example.json config.json
notepad config.json
```

Ajusta al menos:

| Campo | Ejemplo | Para que sirve |
|---|---|---|
| `primaryMobileSsidPattern` | `Steren` | Patron del SSID movil |
| `mobileSsids` | `["Steren"]` | Lista de patrones MiFi |
| `intervalHours` | `2` | Frecuencia de medicion |
| `candidatePlansGb` | `[15,20,30,40,50,80,100]` | Planes a simular |
| `alerts.dailyGb` / `weeklyGb` | `1.5` / `8` | Umbrales de aviso |
| `weeklyReport.dayOfWeek` / `time` | `Sunday` / `09:00` | Cuando sale el digest |

Instala el bot canonico (tareas automaticas):

```powershell
# PowerShell como Administrador
.\Install.ps1
```

Quedan registradas:

| Tarea | Cuando corre |
|---|---|
| `PlanMeter_Startup` | Al iniciar sesion (+ `startupDelayMinutes`, default 2) |
| `PlanMeter_Every2h` | Cada `intervalHours` horas |
| `PlanMeter_WeeklyReport` | Semanal (`weeklyReport`) |

Verifica:

```powershell
Get-ScheduledTask | Where-Object TaskName -like 'PlanMeter*'
.\Verify-Persistence.ps1
```

---

## 4. Operacion diaria (automatica)

No hace falta hacer nada en el dia a dia si las tareas estan instaladas.

1. Enciendes el PC e inicias sesion  
2. A los ~2 minutos corre una medicion `Startup`  
3. Cada 2 horas corre una medicion `Interval`  
4. Si superas umbrales, veras toast + linea en `alerts.log`  
5. El domingo (por defecto 09:00) se genera el reporte semanal  

Los datos se acumulan en:

`%USERPROFILE%\PlanMeter\logs\`

---

## 5. Comandos manuales

Ejecuta desde la carpeta del repo:

### Medir ahora

```powershell
.\Run-Once.ps1
# equivalente:
.\Measure.ps1 -Reason Manual
```

### Analizar consumo y planes

```powershell
.\Analyze.ps1
.\Analyze.ps1 -LastDays 30
```

Salida tipica:

- dias observados, total, promedio, pico
- estimado mensual y plan sugerido (promedio × 30 × multiplicador)
- laboral vs fin de semana
- tabla del simulador (`corto` / `ajustado` / `holgado`)
- CSV exportados en la carpeta de logs

### Generar reporte semanal ya

```powershell
.\Weekly-Report.ps1
.\Weekly-Report.ps1 -LastDays 7
```

Archivos:

- `weekly_report_YYYY-MM-DD_a_YYYY-MM-DD.md`
- `weekly_report_YYYY-MM-DD_a_YYYY-MM-DD.csv`

### Verificar persistencia (tras reinicio)

```powershell
.\Verify-Persistence.ps1
```

Comprueba tareas, si Startup corrio despues del boot, logs post-boot y muestra el modelo de reporte.

### Desinstalar tareas

```powershell
# PowerShell como Administrador
.\Uninstall.ps1
```

Los logs en disco **no** se borran.

### Actualizar el repo

```powershell
git pull
.\Install.ps1   # como Admin, para refrescar rutas de las tareas
```

---

## 6. Como interpretar resultados

### Plan sugerido

```
estimado_mensual = promedio_diario * 30
plan_sugerido    = ceil(estimado_mensual * planRecommendationMultiplier)
```

El multiplicador default es `1.4` (colchon ~40% para picos).

### Simulador

| Veredicto | Significado |
|---|---|
| `corto` | El plan no cubre tu promedio proyectado |
| `ajustado` | Cubre el promedio, pero no el plan sugerido con colchon |
| `holgado` | Cubre el plan sugerido; candidato recomendable |

Tambien muestra cuantos dias historicos habrian superado el presupuesto diario del plan (`plan/30`).

### Laboral vs fin de semana

Sirve para ver si el pico esta en oficina o en fines de semana. Un plan puede fallar por el finde aunque el promedio semanal se vea bien.

### Primera medicion

La primera corrida tras instalar (o tras reset de contadores) es **baseline**: delta 0 o casi 0. El consumo real aparece desde la segunda muestra.

### Cuantos dias necesitas

| Dias | Calidad de la decision |
|---|---|
| 1-7 | Preliminar |
| 14 | Orientativa |
| 30+ | Buena base para contratar |

---

## 7. Archivos importantes

### En el repo

| Archivo | Rol |
|---|---|
| `Install.ps1` | Instala el bot canonico (Admin) |
| `Uninstall.ps1` | Quita tareas (Admin) |
| `Measure.ps1` | Motor de medicion + alertas |
| `Analyze.ps1` | Resumen + simulador |
| `Weekly-Report.ps1` | Digest semanal |
| `Run-Once.ps1` | Atajo de medicion manual |
| `Verify-Persistence.ps1` | Chequeo post-reinicio |
| `config.example.json` | Plantilla de configuracion |
| `config.json` | Tu config local (no se sube a git) |

### En `%USERPROFILE%\PlanMeter\logs\`

| Archivo | Rol |
|---|---|
| `mobile.csv` | Cada medicion movil |
| `mobile_daily.csv` | Totales diarios (base del analisis) |
| `samples.csv` | Muestras por adaptador |
| `daily_totals.csv` | Totales por tipo de enlace |
| `alerts.log` | Alertas disparadas |
| `runs.log` | Bitacora de ejecuciones |
| `state.json` | Contadores para deltas |
| `weekly_report_*.md` | Reportes semanales |
| `analysis_*.csv` / `plan_simulation_*.csv` | Exportes de Analyze |

---

## 8. Configuracion de referencia

Copia de `config.example.json` (valores tipicos):

```json
{
  "logDirectory": "%USERPROFILE%\\PlanMeter\\logs",
  "runOnStartup": true,
  "startupDelayMinutes": 2,
  "intervalHours": 2,
  "primaryMobileSsidPattern": "Steren",
  "mobileSsids": ["Steren"],
  "planRecommendationMultiplier": 1.4,
  "candidatePlansGb": [15, 20, 30, 40, 50, 80, 100],
  "alerts": {
    "enabled": true,
    "dailyGb": 1.5,
    "weeklyGb": 8.0,
    "showToast": true
  },
  "weeklyReport": {
    "enabled": true,
    "dayOfWeek": "Sunday",
    "time": "09:00"
  }
}
```

Notas:

- Cualquier SSID que contenga el patron cuenta como `Mobile`
- Si cambias de MiFi, edita patrones y vuelve a `.\Install.ps1`
- Ajusta `candidatePlansGb` a las ofertas reales de tu operadora

---

## 9. Solucion de problemas

| Sintoma | Que revisar |
|---|---|
| No hay mediciones tras reinicio | Espera 3 min; corre `.\Verify-Persistence.ps1`; confirma que iniciaste sesion |
| Todo sale como WiFi, no Mobile | El SSID no coincide con `primaryMobileSsidPattern` / `mobileSsids` |
| Startup no aparece | `Get-ScheduledTask PlanMeter_Startup`; reinstala con Admin |
| No hay reporte semanal automatico | Debe existir `PlanMeter_WeeklyReport`; `.\Install.ps1` |
| Deltas en 0 siempre | Normal en la primera muestra; espera la siguiente |
| Toast no sale | `alerts.showToast` y que el script corra en sesion interactiva |
| Quiero resetear historial | Borra/archiva archivos en `%USERPROFILE%\PlanMeter\logs` (con cuidado) |

---

## 10. Flujo recomendado para elegir plan

1. Instala con `.\Install.ps1` (Admin)  
2. Usa el PC con tu rutina normal **14-30 dias**  
3. Mira alertas si te pasas seguido del umbral diario  
4. Corre `.\Analyze.ps1 -LastDays 30`  
5. Elige el menor plan con veredicto `holgado` (o `ajustado` si aceptas poco margen)  
6. Revisa el `weekly_report_*.md` del domingo como resumen ejecutivo  

---

## 11. Documentacion relacionada

- [INSTALL.md](INSTALL.md) — instalacion corta
- [USAGE.md](USAGE.md) — referencia rapida de comandos
- [ARCHITECTURE.md](ARCHITECTURE.md) — diseno interno
- [README.md](../README.md) — vision general del proyecto

## Licencia

GPL-3.0 — ver [LICENSE](../LICENSE)
