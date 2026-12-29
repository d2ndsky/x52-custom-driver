# Ærakon X52 Driver · v1.1.8

[**Descargar gratis / Free download · Windows x64**](https://github.com/d2ndsky/x52-custom-driver/releases/download/v1.1.8/AerakonX52Driver_Setup_v1.1.8.exe) · [SHA-256](https://github.com/d2ndsky/x52-custom-driver/releases/download/v1.1.8/AerakonX52Driver_Setup_v1.1.8.exe.sha256)

![Æ52 icon](app_icon.png)

**English** · This Windows x64 app reads Logitech/Saitek X52 HID input and sends it to a virtual joystick through vJoy. It includes a WPF monitor, profiles, keyboard mappings and a separate diagnostics console. The Standard and Pro models have different input layouts.

**Español** · Esta aplicación para Windows x64 lee las entradas HID del Logitech/Saitek X52 y las envía a un joystick virtual mediante vJoy. Incluye monitor WPF, perfiles, asignación de teclas y consola de diagnóstico. Los modelos Standard y Pro usan distribuciones de datos diferentes.

## Download and setup

1. Check [Releases](https://github.com/d2ndsky/x52-custom-driver/releases) for **v1.1.8**. Under **Assets** look for `AerakonX52Driver_Setup_v1.1.8.exe` and its `.sha256` file. **Code → Download ZIP** and the automatic source archives contain source files only.
2. Install [Microsoft .NET 10 Desktop Runtime for Windows x64](https://dotnet.microsoft.com/en-us/download/dotnet/10.0) and a [vJoy driver](https://github.com/jshafer817/vJoy/releases) compatible with your Windows version. Both are separate prerequisites. Enable Device **#1** in Configure vJoy. Close other feeders.
3. Exit the old app from the tray, back up your profiles, check the hash below and run the installer. Connect the X52 before launching Ærakon from Start. Check X52 and vJoy, then test in `joy.cpl`. Run Diagnostics separately, after exiting the app.
4. The new mapping filters mode bits and changes the throttle direction. Adjust X and Y independently per profile from **0.1× to 3.0×**. At 1× the original response is preserved. The monitor shows physical input and Diagnostics always uses the base scale. See the [release notes](docs/RELEASE-v1.1.8.md).

## Descarga e instalación

1. Abre [Releases](https://github.com/d2ndsky/x52-custom-driver/releases) y busca **v1.1.8**. En **Assets** deben aparecer `AerakonX52Driver_Setup_v1.1.8.exe` y su archivo `.sha256`. **Code → Download ZIP** y los archivos automáticos de código fuente solo incluyen el código fuente.
2. Instala [Microsoft .NET 10 Desktop Runtime para Windows x64](https://dotnet.microsoft.com/es-es/download/dotnet/10.0) y una versión de [vJoy](https://github.com/jshafer817/vJoy/releases) compatible con tu Windows. Ambos se instalan por separado. Activa el dispositivo **#1** en Configure vJoy y cierra otros programas que lo utilicen.
3. Sal de la aplicación anterior desde la bandeja, guarda una copia de los perfiles, comprueba el hash y ejecuta el instalador. Conecta el X52 antes de abrir Ærakon desde Inicio. Revisa los indicadores de X52 y vJoy y prueba los mandos en `joy.cpl`. Cierra la aplicación antes de usar Diagnostics.
4. Esta versión filtra los bits de modo y cambia el sentido del acelerador. Ajusta X e Y por separado en cada perfil, de **0,1× a 3,0×**. A 1× se conserva la respuesta original. El monitor muestra la entrada física y Diagnostics usa la escala base. Consulta las [notas de versión](docs/RELEASE-v1.1.8.md).

### SHA-256 · PowerShell

Run in the download folder with both files. Stop on mismatch. / Ejecuta en la carpeta de descarga con ambos archivos. Si falla, detén la instalación.

```powershell
$f = 'AerakonX52Driver_Setup_v1.1.8.exe'
$expected = ((Get-Content "$f.sha256" -Raw -ErrorAction Stop).Trim() -split '\s+')[0]
if ($expected -notmatch '^[a-fA-F0-9]{64}$' -or
    (Get-FileHash $f -Algorithm SHA256 -ErrorAction Stop).Hash -ne $expected) {
    throw 'SHA-256 mismatch / El SHA-256 no coincide'
}
'SHA-256 OK'
```

## Build · Compilación

Windows x64 · PowerShell 7.2+ · Python 3.10+ · .NET SDK 10.0.405. From a clean checkout / Desde una copia limpia del repositorio

```powershell
python tests/check_release.py
pwsh -NoProfile -File ./build_installer.ps1
```

[Build and release checklist / Guía de compilación y pruebas](docs/VALIDACION.md) · [Issues](https://github.com/d2ndsky/x52-custom-driver/issues) · [MIT](LICENSE) · d2ndsky / Ærakon
