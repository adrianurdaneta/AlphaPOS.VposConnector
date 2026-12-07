AlphaPOS.VposConnector (COM-visible .NET Framework 4.8)
=====================================================

Resumen
-------
Conector COM para Visual FoxPro 9 orientado a **VPOS REST local directo** en `http://localhost:8085`, sin carga de INI ni manejo de API key en la DLL.

Enfoque operativo
-----------------
- Endpoint principal: `POST /vpos/metodo`
- Modo de uso esperado: crear objeto COM y llamar métodos de negocio simples.
- Base URL por defecto: `http://localhost:8085`
- Configuración opcional en runtime:
  - `SetBaseUrl(url)`
  - `SetTimeout(ms)`
  - `SetLogPath(path)`

Métodos expuestos (Fase 1)
--------------------------
- `PagarTarjetaDebito(monto, cedula)`
- `PagarTarjetaCredito(monto, cedula)`
- `VerificarP2C(monto, cedula)`
- `VerificarTransferencia(monto, cedula)`
- `VerificarBiopago(monto, cedula)`
- `PagarConCambio(monto, cedula, tipoMoneda)`
- `PagarBiopago(monto, cedula)`
- `ObtenerMediosPago()` retorna un CSV con los medios de pago.
- `ImprimirUltimoVoucherAprobado()`
- `EjecutarPrecierre()`
- `EjecutarCierre()`
- `AnularTarjetaPorSecuencia(secuencia, cedula)`
- `GetVersion()` retorna la versión declarada del conector.

Los métodos de pago y verificación reciben `monto` como `double` y lo envían al
servicio en **centavos**, como string (`100.00` viaja como `"10000"`). Los montos
de la respuesta se dividen por 100 al leerse en `LastMonto*`.

Los métodos que retornan `int` usan esta convención: `1` aprobada o procesada,
`0` rechazada, `-1` error técnico.

Estado de último resultado
--------------------------
- `LastCode`
- `LastMessage`
- `LastStatus`
- `LastSequence`
- `LastVoucher`
- `LastReference`
- `LastOrderId`
- `LastRawResponse`
- `LastVoucherPath`
- `LastTerminal`, `LastTid`, `LastLote`
- `LastTipoTransaccion`, `LastFechaTransaccion`, `LastHoraTransaccion`
- `LastNumeroAutorizacion`, `LastCodigoAfiliacion`, `LastCodigoAdquiriente`, `LastNroAutorizador`
- `LastTipoTarjeta`, `LastTipoProducto`, `LastTipoCuenta`, `LastMedioPago`
- `LastMontoTransaccion`, `LastMontoServicios`, `LastMontoDonativo`, `LastMoneda`, `LastExisteCopiaVoucher`

Las propiedades `Last*` pertenecen a la última llamada y no deben leerse desde una instancia compartida entre operaciones concurrentes.

Compilación
-----------
msbuild AlphaPOS.VposConnector.csproj /p:Configuration=Release /p:PlatformTarget=x86

Registro COM
------------
Registrar una sola vez por terminal y por usuario, sin privilegios de administrador:

    powershell -NoProfile -ExecutionPolicy Bypass -File tools\registrar_com_usuario.ps1

El script escribe `HKCU\Software\Classes` y `HKCU\Software\Classes\Wow6432Node`
(la vista que resuelve un consumidor de 32 bits como VFP9), toma el CLSID y la
identidad del ensamblado del propio DLL y con `-Verify` compara la entrada
registrada sin modificar nada.

Registro machine-wide en la máquina de desarrollo (requiere administrador):

    register_dll.bat install

Despliegue
----------
El DLL se despliega en `C:\AlphaPOS_3\Libs` y llega a la terminal con el mismo
`xcopy` de `Base\Libs` que ya ejecuta `AlphaPOS.bat`. La registración COM guarda
una ruta, no el archivo, así que actualizar el conector es sólo reemplazar el DLL:
sólo hay que volver a registrar si cambia la carpeta o el `[Guid]` de la clase.

Verificar qué build corre en una caja:

    ? CREATEOBJECT("AlphaPOS.VposConnector").GetVersion()

Ejemplo VFP
-----------
Ver `example_from_vfp.prg`.

Pruebas
-------
Ejecutar con un runner x86:

`dotnet test ..\AlphaPOS.VposConnector.Tests\AlphaPOS.VposConnector.Tests.csproj --no-restore -p:PlatformTarget=x86`
