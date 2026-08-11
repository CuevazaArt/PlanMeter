# Instalacion

## Requisitos

- Windows 10 u 11
- PowerShell 5.1 o superior
- Cuenta de usuario con permiso para crear tareas programadas
- Ejecutar `Install.ps1` como Administrador

## Pasos

1. Clona el repositorio:

```powershell
git clone https://github.com/CuevazaArt/PlanMeter.git
cd PlanMeter
```

2. Crea tu configuracion local:

```powershell
Copy-Item config.example.json config.json
notepad config.json
```

3. Ajusta al menos estos campos:

| Campo | Ejemplo | Significado |
|---|---|---|
| `primaryMobileSsidPattern` | `Steren` | Patron del SSID de datos moviles |
| `mobileSsids` | `["Steren"]` | Lista de patrones MiFi/hotspot |
| `intervalHours` | `2` | Cada cuantas horas se mide |
| `startupDelayMinutes` | `2` | Espera tras iniciar sesion |
| `logDirectory` | `%USERPROFILE%\\PlanMeter\\logs` | Donde se guardan los CSV |

4. Instala las tareas programadas:

```powershell
# PowerShell como Administrador
.\Install.ps1
```

Esto crea:

- `PlanMeter_Startup` — al iniciar sesion
- `PlanMeter_Every2h` — cada 2 horas (o el valor de `intervalHours`)

5. Verifica que corre:

```powershell
.\Run-Once.ps1
Get-Content $env:USERPROFILE\PlanMeter\logs\runs.log -Tail 5
```

## Desinstalacion

```powershell
# PowerShell como Administrador
.\Uninstall.ps1
```

Los logs en disco **no** se borran. Si quieres eliminarlos manualmente:

```powershell
Remove-Item -Recurse -Force $env:USERPROFILE\PlanMeter\logs
```

## Actualizar desde Git

```powershell
cd ruta\a\PlanMeter
git pull
# Si cambiaste scripts, reinstala para refrescar la ruta de la tarea:
.\Install.ps1
```
