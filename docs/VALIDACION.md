# Validación de Ærakon X52 Driver 1.1.8

**Estado al 29 de diciembre de 2026** · Candidata compilada y probada en Windows Server 2025. Falta la validación con hardware físico y vJoy instalado. La revisión de origen es [88ab4a5](https://github.com/d2ndsky/x52-custom-driver/commit/88ab4a5df3f1041d573da65e2096d145d66143e8) de `master`. Aún no hay entrega en [Releases](https://github.com/d2ndsky/x52-custom-driver/releases). La [incidencia #2](https://github.com/d2ndsky/x52-custom-driver/issues/2) documenta dos solicitudes de instalador.

## Resultado de la validación en Windows

[GitHub Actions · 52631021333](https://github.com/d2ndsky/x52-custom-driver/actions/runs/52631021333) completó dos compilaciones desde el commit `1df3ce2b03d87d0edbd84fd2c702bd79ae6a11a1` de la rama `ci/x52-1.1.8-windows`. Los dos instaladores sin firma coincidieron byte por byte dentro de la ejecución. El SHA-256 de ese par es `9139be3b4e136169b199845c70516e6ce48df2cdb230e2a0265c89de6f89459b`. Una revisión distinta puede generar otro hash.

El archivo `ci/windows-validation.yml` conserva la configuración de pruebas de esa rama como referencia. Las fuentes de la aplicación, la consola, las pruebas C# y los scripts de instalación se mantienen. El archivo comprimido de la versión omite los registros de desarrollo y las copias de seguridad antiguas. Usa el SHA-256 adjunto a la versión para comprobar el instalador distribuido.

## Decisiones que debe revisar el mantenedor

- **Runtime.** Los tres proyectos pasan de `net9.0-windows` a `net10.0-windows`. [Microsoft terminó el soporte de .NET 9 el 10/11/2026](https://dotnet.microsoft.com/en-us/platform/support/policy/dotnet-core). Se usa [SDK 10.0.405](https://dotnet.microsoft.com/en-us/download/dotnet/10.0), sin selección automática de otro SDK. Se conserva el formato de varios ficheros, dependiente del Desktop Runtime x64. La compatibilidad con los dos paquetes antiguos requiere prueba real.
- **Instalador.** Se mantiene el AppId anterior, incluido el cierre original, para conservar la identidad. Se preserva la instalación por usuario. El instalador solo crea OEMName si falta y solo borra el valor propio mientras conserve el nombre asignado. Una versión antigua instalada con `uninsdeletekey` podría conservar esa instrucción en su registro de desinstalación. Comprobar la actualización en una VM antes de distribuirla.
- **Alcance.** El filtro del botón 24 y la inversión del acelerador ya estaban en 88ab4a5. Se recupera el ajuste de X e Y en la aplicación. La lectura HID, Z, gases, rotatorios, deslizador y botones conservan el tratamiento anterior. La interfaz y la consola obtienen la versión del ensamblado. Se elimina una ruta de desarrollo fija a la caché NuGet de un usuario. El EXE se genera sin firma Authenticode. El SHA-256 sirve para comprobar los bytes frente a una referencia fiable.
- **Sensibilidad.** La aplicación lee ambos multiplicadores del mismo perfil en cada informe. Para cada eje aplica `1024 + (entrada − 1024) × sensibilidad`, limita a 0–2048, trunca a pasos enteros y multiplica por 16, como en la 1.1.7. El servicio vJoy limita después a 1–32768. La consola de diagnóstico conserva 1×. El perfil Default se carga al arrancar y queda protegido frente a borrados. Los dos campos del editor se validan juntos y aceptan coma o punto. Los valores finitos fuera de rango en perfiles anteriores se limitan a 0,1–3,0.
## Compilación local sin publicar

Usar una copia limpia con los cambios aplicados, Windows x64, Git, PowerShell 7.2 o posterior, Python 3.10+ y el SDK exacto de `global.json`. Se necesita acceso a NuGet y a GitHub para descargar [Inno Setup 6.7.4](https://github.com/jrsoftware/issrc/releases/tag/is-6_7_4). El script verifica su SHA-256 antes de ejecutarlo en modo portátil en una carpeta temporal.

```powershell
python tests/check_release.py
if ($LASTEXITCODE) { throw 'Revisar el proyecto' }
pwsh -NoProfile -File ./build_installer.ps1
if ($LASTEXITCODE) { throw 'Revisar los registros de compilación' }
```

El script restaura el proyecto de pruebas y sus tres referencias, compila en Release para win-x64, ejecuta las pruebas de C#, publica App y Console en carpetas separadas y comprueba arquitectura, versiones y DLL. Prepara la biblioteca nativa junto a cada ejecutable y conserva la carpeta x64. ISCC empaqueta el resultado y se calcula el SHA-256.

**Bloqueo de NuGet.** El repositorio de origen carece de `packages.lock.json`. En el primer uso se resuelven desde nuget.org las versiones exactas [CoreDX.vJoy.Wrapper 1.2.3](https://www.nuget.org/packages/CoreDX.vJoy.Wrapper/1.2.3) y [hidlibrary 3.3.40](https://www.nuget.org/packages/hidlibrary/3.3.40). Se generan cuatro bloqueos y se repite la restauración con `--locked-mode`. Si ya hay cuatro se usan directamente. Un conjunto parcial detiene la compilación. Revisar y conservar los cuatro ficheros con el código de la candidata, en sus rutas originales, antes de fijar la revisión definitiva. No confundir la primera resolución con una verificación contra hashes anteriores.

## Matriz de aceptación

Registrar fecha, compilación de Windows, versión de vJoy y Desktop Runtime, modelo, VID/PID, SHA del EXE y resultado de cada fila. **Pendiente** significa que todavía no existe evidencia de ejecución.

| Prueba | Criterio | Estado |
|---|---|---|
| Previa portátil | Diez controles de metadatos, documentación, proyectos, recursos, Inno, compilación, flujo, sensibilidad y perfiles | Superada en Linux y Windows |
| C# sin USB | Informes sintéticos Standard, tres modos, exclusión 24–26 por bloque, vecinos 23 y 27, Hat 2, ruido, datos cortos, extremos y centro de ejes en la aplicación | Superada |
| Sensibilidad en C# | Probar el recorrido con 291 multiplicadores (0,10–3,00 en pasos de 0,01), ambos ejes, saturación, cambios en directo, perfil predeterminado, cambio de perfil, persistencia, decimales y rechazo de valores inválidos. Usar perfiles temporales | Superada |
| Sensibilidad con el X52 | Abrir vJoy Monitor. Con X e Y en 1× y el mando centrado, esperar 16384. Fijar X a 0,5× e Y a 2×. A un cuarto del recorrido total por encima del centro (entrada 1536) esperar X≈20480 e Y≈32768. Repetir hacia el otro lado y comprobar X≈12288 e Y≈1. Volver a 1× | Pendiente |
| Perfiles reales | Guardar X=0,75 e Y=1.25 en Default. Reiniciar y comprobar los dos ajustes. Activar otro perfil y volver a Default. Intentar guardar X=2 con Y=3,01 y confirmar que ninguno cambia. Usar vJoy Monitor para ver la salida ajustada | Pendiente |
| Recompilación | Archivos publicados iguales y comparación separada de los dos instaladores | Superada |
| Instalador aislado | EN y ES, hash y contenido de ambas carpetas, instalación silenciosa sin arranque, reinstalación, perfiles, nombre de vJoy previo o ausente y desinstalación | Superada |
| Arranque sin vJoy y sin X52 | Diagnostics avisa y termina. La aplicación WPF informa de la falta de vJoy y abre la ventana principal al cerrar el aviso | Superada |
| Otras configuraciones | Sin Desktop Runtime debe aparecer el aviso correspondiente. Probar también con vJoy instalado y el dispositivo #1 ocupado | Pendiente |
| Actualización | En una VM con copia de seguridad, actualizar una versión anterior si se dispone de ella. Comprobar perfiles, nombre OEM, otros valores de la clave y entrada de inicio automático antes y después de desinstalar | Pendiente |
| X52 Standard 06A3:075C | En vJoy Monitor, girar 1→2→3→1 sin tocar botones. Sin pulsaciones fantasma. Pulsar y soltar el gatillo en cada modo, comprobar 1/33/65. Cambiar de modo con gatillo pulsado y comprobar que el banco anterior queda libre | Pendiente |
| Hat 2 y ejes | Arriba, abajo, izquierda y derecha accionan 29–32 en modo 1, con desplazamientos de 32 y 64. Sin pulsos en reposo. Recorrer ejes, gases, rotatorios y deslizador. Comparar App y Diagnostics por separado, teniendo en cuenta sus distintas zonas muertas | Pendiente |
| X52 Pro 06A3:0762 | Validar aparte selector, Fire, A, Hat 2, clics, ejes y combinaciones. El analizador Pro reutiliza bits de Fire/A para el modo. No extrapolar el resultado Standard | Pendiente |
| Uso real | Guardar y volver a abrir un perfil, probar DCS u otro simulador, cerrar desde la bandeja y confirmar liberación de vJoy. Desactivar inicio automático antes de desinstalar y comprobar que no queda una entrada obsoleta | Pendiente |

Los contadores de la pantalla física no equivalen a los números de salida vJoy. Para ver los tres bancos, configurar suficientes botones virtuales y usar un monitor que los muestre. Si un botón queda retenido, hay una DLL ausente o la actualización modifica datos ajenos, detener la entrega y corregirlo.
