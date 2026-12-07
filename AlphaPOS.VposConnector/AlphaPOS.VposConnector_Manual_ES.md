# AlphaPOS.VposConnector - Manual de la DLL

Versión: API actual del código fuente

## Resumen

`AlphaPOS.VposConnector` es una DLL COM para Visual FoxPro 9, compilada para .NET Framework 4.8 y plataforma x86. Se conecta directamente al servicio REST local de VPOS.

## Requisitos

- Windows.
- .NET Framework 4.8.
- Aplicación consumidora de 32 bits, como Visual FoxPro 9.
- Servicio VPOS disponible en `http://localhost:8085`, salvo que se configure otra URL.

## Configuración

La implementación actual no lee INI ni usa API keys o certificados.

```text
SetBaseUrl("http://localhost:8085")
SetTimeout(120000)
SetLogPath("C:\\logs\\AlphaPOS.VposConnector.log")
```

`SetTimeout` sólo cambia el valor cuando recibe un número mayor que cero. El endpoint usado es `POST {baseUrl}/vpos/metodo`.

## Registro COM

Registrar una sola vez por terminal y por usuario, sin privilegios de administrador:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File tools\registrar_com_usuario.ps1
```

El script escribe `HKCU\Software\Classes` y `HKCU\Software\Classes\Wow6432Node`
(la vista que resuelve VFP9), toma el CLSID y la identidad del ensamblado del propio
DLL y con `-Verify` informa el estado registrado sin modificar nada.

El DLL se despliega en `C:\AlphaPOS_3\Libs`. Como la registración COM guarda una
ruta y no el archivo, actualizar el conector es sólo reemplazar el DLL: sólo hay
que registrarlo de nuevo si cambia la carpeta o el `[Guid]` de la clase.

Para el registro machine-wide en la máquina de desarrollo (requiere
administrador) existe `register_dll.bat install`, que usa la versión x86 de
`RegAsm`. ProgId: `AlphaPOS.VposConnector`.

## Métodos públicos

Los montos se reciben como `double` y se envían al servicio en **centavos** como
string: `PagarTarjetaDebito(100.00, ...)` produce `"montoTransaccion":"10000"`.
Los montos de la respuesta se dividen por 100 al exponerse en `LastMonto*`.

Las operaciones que retornan `int` usan esta convención:

- `1`: aprobada o procesada.
- `0`: rechazada o no aprobada.
- `-1`: error técnico.

### Operaciones

```text
int TestConnection()
void SetBaseUrl(string baseUrl)
void SetLogPath(string path)
void SetTimeout(int ms)
void ClearLastResult()
string GetVersion()

int PagarTarjetaDebito(double monto, string cedula)
int PagarTarjetaCredito(double monto, string cedula)
int VerificarP2C(double monto, string cedula)
int VerificarTransferencia(double monto, string cedula)
int VerificarBiopago(double monto, string cedula)
int PagarConCambio(double monto, string cedula, string tipoMoneda)
int PagarBiopago(double monto, string cedula)
string ObtenerMediosPago()
int ImprimirUltimoVoucherAprobado()
int EjecutarPrecierre()
int EjecutarCierre()
int AnularTarjetaPorSecuencia(string secuencia, string cedula)
```

`TestConnection` ejecuta la acción `obtenerMediosPago` y retorna `1` si el servicio
responde con código `00` o `-1` si falla. `ObtenerMediosPago` ejecuta la misma
a acción y devuelve los valores encontrados en `mediosPago` separados por comas.

`GetVersion` retorna la versión declarada del conector (`1.0.0` en esta entrega);
es la forma de comprobar qué build quedó instalado en una caja.

## Propiedades de resultado

Después de cada operación se actualizan las propiedades `Last*`:

```text
LastCode, LastMessage, LastStatus, LastSequence
LastVoucher, LastVoucherPath, LastOrderId, LastReference
LastRawResponse, LastJsonRequest, LastJsonResponse, LastUrlRequest
LastTerminal, LastTid, LastLote, LastTipoTransaccion
LastFechaTransaccion, LastHoraTransaccion, LastNumeroAutorizacion
LastCodigoAfiliacion, LastCodigoAdquiriente, LastNroAutorizador
LastTipoTarjeta, LastTipoProducto, LastTipoCuenta, LastMedioPago
LastMontoTransaccion, LastMontoServicios, LastMontoDonativo
LastMoneda, LastExisteCopiaVoucher
```

`LastStatus` puede ser `APPROVED`, `REJECTED` o `ERROR`.

## Ejemplo mínimo en VFP

```text
LOCAL oConn, lnRc
oConn = CREATEOBJECT("AlphaPOS.VposConnector")
oConn.SetBaseUrl("http://localhost:8085")
oConn.SetTimeout(120000)

lnRc = oConn.PagarTarjetaDebito(100.00, "V16139601")
? lnRc, oConn.LastStatus, oConn.LastMessage

lcMedios = oConn.ObtenerMediosPago()
? lcMedios

? "Version del conector: " + oConn.GetVersion()
```

## Logging y concurrencia

Por defecto el log se escribe como `AlphaPOS.VposConnector.log` en el directorio base de la aplicación. La instancia mantiene el último resultado en propiedades mutables; no se debe compartir una misma instancia entre llamadas concurrentes.

## Pruebas

El proyecto de pruebas debe ejecutarse como x86:

```text
dotnet test ..\AlphaPOS.VposConnector.Tests\AlphaPOS.VposConnector.Tests.csproj --no-restore -p:PlatformTarget=x86
```

El detalle del despliegue y del registro por usuario está en `README.md` del
repositorio, y el script de registro es `tools/registrar_com_usuario.ps1`.
