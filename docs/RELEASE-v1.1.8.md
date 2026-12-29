# Ærakon X52 Driver v1.1.8 · Windows x64

[**Descargar instalador / Download installer**](https://github.com/d2ndsky/x52-custom-driver/releases/download/v1.1.8/AerakonX52Driver_Setup_v1.1.8.exe) · [SHA-256](https://github.com/d2ndsky/x52-custom-driver/releases/download/v1.1.8/AerakonX52Driver_Setup_v1.1.8.exe.sha256)

## Español

**Descarga gratuita.** En **Assets**, elige `AerakonX52Driver_Setup_v1.1.8.exe` y `AerakonX52Driver_Setup_v1.1.8.exe.sha256`. Los ZIP y TAR.GZ automáticos contienen el código fuente. Consulta la [incidencia #2](https://github.com/d2ndsky/x52-custom-driver/issues/2).

### Cambios desde 1.1.7

- La aplicación y la consola filtran los bits del selector de modo del X52 Standard que podían activar el botón virtual 24. Los botones posteriores conservan su numeración.
- La aplicación vuelve a aplicar la sensibilidad de X e Y por perfil, de **0,1× a 3,0×**. El centro permanece fijo. A 0,5× el recorrido virtual se reduce a la mitad y a 2× se alcanza el máximo antes. El editor acepta coma y punto decimal.
- Al iniciar la aplicación se recuperan los valores del perfil predeterminado. Al cambiar de perfil se aplican los suyos. Las barras del monitor muestran la entrada física. Diagnostics usa 1× en X e Y.
- Con la sensibilidad a 1×, la aplicación emplea la misma escala base de X, Y, Z y el mismo sentido del acelerador que la consola. Revisa la inversión de gases en tu simulador.
- El instalador incluye la interfaz, la consola en `Diagnostics` y las bibliotecas de enlace con vJoy para ambos programas. Respeta el nombre de vJoy si ya está configurado. Los enlaces de ayuda y actualización apuntan al repositorio de d2ndsky.

### Instalación y límites

1. Instala [Microsoft .NET 10 Desktop Runtime x64](https://dotnet.microsoft.com/es-es/download/dotnet/10.0) y un [controlador vJoy](https://github.com/jshafer817/vJoy/releases) compatible con tu Windows. Activa el dispositivo **#1**. El instalador no incluye estos dos requisitos.
2. Sal de Ærakon desde la bandeja. Si actualizas, guarda `profiles.json` de la carpeta de instalación y `%LOCALAPPDATA%\AerakonX52Driver\settings.json`.
3. En PowerShell ejecuta el comando inferior y compara el hash con el del archivo `.sha256`. Si difieren, detente. Este instalador se genera sin firma Authenticode.
4. Instala, conecta el X52 y abre Ærakon. Prueba los tres modos y los ejes en `joy.cpl`. Usa un solo programa a la vez con el dispositivo #1.

**Pruebas.** Se ha comprobado la compilación, la instalación y el arranque en Windows Server 2025. Los controles se han probado con entradas simuladas. Queda pendiente la validación con un X52 físico y el controlador vJoy instalado.

**Limitaciones conocidas.** El X52 Pro usa otro formato HID y requiere validación propia. En el Standard, la lectura del mini joystick del ratón está desactivada para evitar interferencias con Hat 2.

## English

**Free download.** Under **Assets**, select `AerakonX52Driver_Setup_v1.1.8.exe` and `AerakonX52Driver_Setup_v1.1.8.exe.sha256`. The automatic ZIP and TAR.GZ archives contain source code. See [issue #2](https://github.com/d2ndsky/x52-custom-driver/issues/2).

### Changes since 1.1.7

- The app and console filter the X52 Standard mode selector bits that could trigger virtual button 24. Subsequent buttons keep their original numbers.
- The app once again applies independent X and Y sensitivity per profile, from **0.1× to 3.0×**. The centre stays fixed. At 0.5× virtual travel is halved, while at 2× full output is reached earlier. The editor accepts either decimal separator.
- The app loads the default profile’s saved values at startup and applies each profile’s settings when switching. The monitor shows physical input. Diagnostics uses 1× for X and Y.
- At 1× the app uses the same base X, Y and Z scaling and throttle direction as the console. Check your simulator’s throttle inversion setting.
- Setup includes the desktop app, the console under `Diagnostics` and vJoy interface libraries for both programs. It preserves any existing vJoy device name. Help and update links point to d2ndsky’s repository.

### Installation and limitations

1. Install [Microsoft .NET 10 Desktop Runtime x64](https://dotnet.microsoft.com/en-us/download/dotnet/10.0) and a [vJoy driver](https://github.com/jshafer817/vJoy/releases) compatible with your Windows version. Enable Device **#1**. Both prerequisites are separate downloads.
2. Exit Ærakon from the tray. Before upgrading, back up `profiles.json` from the installation directory and `%LOCALAPPDATA%\AerakonX52Driver\settings.json`.
3. Run the PowerShell command below and compare the hash with the `.sha256` file. Stop if they differ. This installer is built without an Authenticode signature.
4. Install, connect the X52 and start Ærakon. Test all three modes and axes in `joy.cpl`. Use only one program at a time with Device #1.

**Testing.** The build, installer and application startup were tested on Windows Server 2025. Input tests used simulated data. Testing with a physical X52 and the installed vJoy driver is still pending.

**Known limitations.** The X52 Pro uses a different HID layout and requires separate validation. On the Standard, mouse nub movement is disabled to avoid interference with Hat 2.

### SHA-256 · PowerShell

```powershell
Get-FileHash .\AerakonX52Driver_Setup_v1.1.8.exe -Algorithm SHA256
```
