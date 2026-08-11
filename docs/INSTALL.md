# Instalacion

## Requisitos

- Windows 10/11
- PowerShell 5.1+
- Administrador solo para Install/Uninstall

## Pasos

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
Copy-Item config.example.json config.json
notepad config.json
.\Install.ps1   # como Administrador
```

Tareas creadas:

- `PlanMeter_Startup`
- `PlanMeter_Every2h` (o N horas)
- `PlanMeter_WeeklyReport` (si `weeklyReport.enabled`)

## Actualizar

```powershell
git pull
.\Install.ps1   # refresca rutas de las tareas
```

## Desinstalar

```powershell
.\Uninstall.ps1
```

Los logs se conservan en `%USERPROFILE%\PlanMeter\logs`.
