# Uso (referencia rapida)

Manual completo: [MANUAL.md](MANUAL.md)

## Comandos

```powershell
.\Install.ps1              # Admin: instala bot canonico
.\Uninstall.ps1            # Admin: quita tareas
.\Run-Once.ps1             # medicion manual
.\Analyze.ps1              # resumen + simulador
.\Analyze.ps1 -LastDays 30
.\Weekly-Report.ps1        # digest semanal ahora
.\Verify-Persistence.ps1   # chequeo post-reinicio
```

## Tareas automaticas

- `PlanMeter_Startup` — al iniciar sesion
- `PlanMeter_Every2h` — cada 2 horas
- `PlanMeter_WeeklyReport` — domingo 09:00 (configurable)

## Logs

`%USERPROFILE%\PlanMeter\logs\`
