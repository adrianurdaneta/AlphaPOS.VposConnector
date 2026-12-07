Vpos Universal 3.15.9 Certificada
=================================

Resumen
-------
Repositorio con la DLL COM `AlphaPOS.VposConnector` para integrar AlphaPOS (VFP9) con VPOS REST local.

Estado actual del enfoque
-------------------------
La DLL usa REST local directo:
- Base URL por defecto: `http://localhost:8085`
- Endpoint: `POST /vpos/metodo`
- Sin INI, API key ni certificados en la implementación actual.

Proyecto principal
------------------
- `AlphaPOS.VposConnector/` -> código fuente de la DLL
- `AlphaPOS.VposConnector.Tests/` -> pruebas MSTest
- `example_from_vfp.prg` -> ejemplo de uso desde VFP

Métodos de Fase 1 expuestos por la DLL
--------------------------------------
- `PagarTarjetaDebito(monto, cedula)`
- `PagarTarjetaCredito(monto, cedula)`
- `VerificarP2C(monto, cedula)`
- `VerificarTransferencia(monto, cedula)`
- `VerificarBiopago(monto, cedula)`
- `PagarConCambio(monto, cedula, tipoMoneda)`
- `PagarBiopago(monto, cedula)`
- `ObtenerMediosPago()` retorna una lista CSV de valores de medios de pago.
- `ImprimirUltimoVoucherAprobado()`
- `EjecutarPrecierre()`
- `EjecutarCierre()`
- `AnularTarjetaPorSecuencia(secuencia, cedula)`
- `GetVersion()` retorna la version declarada del conector (`AssemblyInformationalVersion`).

Los montos se reciben como `string` porque la API COM actual conserva el formato recibido por VFP.

Configuración en runtime
------------------------
- `SetBaseUrl(url)` cambia la URL base.
- `SetTimeout(ms)` cambia el timeout cuando `ms` es mayor que cero.
- `SetLogPath(path)` cambia el archivo de log.

Todas las operaciones usan una instancia local. No se debe compartir una instancia entre llamadas concurrentes porque las propiedades `Last*` representan el último resultado.

Compilar
--------
msbuild AlphaPOS.VposConnector\AlphaPOS.VposConnector.csproj /p:Configuration=Release /p:PlatformTarget=x86

Registro COM
------------
El conector se registra una sola vez por terminal y por usuario, sin privilegios de
administrador:

    powershell -NoProfile -ExecutionPolicy Bypass -File AlphaPOS.VposConnector\tools\registrar_com_usuario.ps1

El script toma el CLSID (GuidAttribute de la clase con ProgIdAttribute) y la identidad del
ensamblado directamente del DLL desplegado, escribe en `HKCU\Software\Classes` y en
`HKCU\Software\Classes\Wow6432Node` (la vista que resuelve un consumidor de 32 bits como
VFP9), y con `-Verify` informa el estado actual sin modificar nada.

Registro machine-wide en la maquina de desarrollo (requiere administrador):

    C:\Windows\Microsoft.NET\Framework\v4.0.30319\RegAsm.exe AlphaPOS.VposConnector.dll /codebase /tlb

Despliegue en terminales
------------------------
El DLL se publica en `Base\Libs` del share y llega a `C:\AlphaPOS_3\Libs` con el mismo
`xcopy ...\Base\Libs\*.* C:\AlphaPOS_3\Libs /Y/D` que ya ejecuta `AlphaPOS.bat`: actualizar
el conector es solo reemplazar el archivo, sin pasos adicionales en el .bat.

La registracion COM guarda una ruta (CodeBase), no el archivo, y `AssemblyVersion` esta
fijado en `0.0.0.0` a proposito: mientras no cambien la carpeta del DLL ni el `[Guid]` de la
clase, una actualizacion nunca invalida la registracion existente. Solo hay que volver a
registrar si el DLL cambia de ruta o si cambia su `[Guid]`.

Para saber que build corre en una caja:

    oConn = CREATEOBJECT("AlphaPOS.VposConnector")
    ? oConn.GetVersion()

La version visible del archivo (`AssemblyFileVersion`) aparece en las propiedades del DLL en
Windows; ambas se suben a mano en `AlphaPOS.VposConnector/AssemblyInfo.cs` en cada release.

Pruebas
-------
La DLL y el runner deben ejecutarse como x86:

`dotnet test AlphaPOS.VposConnector.Tests\AlphaPOS.VposConnector.Tests.csproj --no-restore -p:PlatformTarget=x86`

Revisión técnica
----------------
Ver `AlphaPOS.VposConnector/REVISION_2026-08-27.md`.
