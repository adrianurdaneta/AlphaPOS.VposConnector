<#
.SYNOPSIS
    Registra (o verifica) AlphaPOS.VposConnector como objeto COM en el perfil del
    usuario actual, sin privilegios de administrador.

.DESCRIPTION
    La registracion COM de un ensamblado .NET con /codebase guarda una RUTA
    (InprocServer32\CodeBase), no el archivo. Por eso:

      - Registrar es un paso que se hace UNA vez por terminal y por usuario.
      - Actualizar el conector es solo reemplazar el DLL: no hace falta volver a
        registrar mientras la ruta y el AssemblyVersion no cambien.

    Este script lee el CLSID (GuidAttribute de la clase con ProgIdAttribute) y la
    identidad del ensamblado directamente del DLL, asi que la registracion queda
    siempre coherente con el binario desplegado. El DLL se lee completo en
    memoria, por lo que no queda bloqueado y puede estar en uso.

    Escribe en HKCU\Software\Classes y HKCU\Software\Classes\Wow6432Node; la
    segunda vista es la que resuelve un consumidor de 32 bits como VFP9.

.PARAMETER DllPath
    Ruta del DLL desplegado. Por defecto C:\AlphaPOS_3\Libs\AlphaPOS.VposConnector.dll

.PARAMETER ProgId
    ProgId registrado. Por defecto AlphaPOS.VposConnector

.PARAMETER AssemblyVersion
    Version de ensamblado declarada, usada solo si el host no puede leer los metadatos
    del DLL. Por defecto 0.0.0.0, que es la identidad congelada del conector.

.PARAMETER RemoveClsid
    CLSID obsoleto (ej. {B2C3D4E5-F6A7-4B5C-9D0E-1F2A3B4C5D6E}) que se elimina de
    HKCU para que no queden dos clases compitiendo por el mismo ProgId.

.PARAMETER Verify
    No modifica nada: compara la entrada InprocServer32 registrada (CLSID, CodeBase,
    Class, Assembly y RuntimeVersion) contra el DLL indicado. Sale con codigo 1 si algo
    no coincide.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File registrar_com_usuario.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File registrar_com_usuario.ps1 -RemoveClsid '{B2C3D4E5-F6A7-4B5C-9D0E-1F2A3B4C5D6E}'

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File registrar_com_usuario.ps1 -Verify
#>
[CmdletBinding()]
param(
    [string]$DllPath = "C:\AlphaPOS_3\Libs\AlphaPOS.VposConnector.dll",
    [string]$ProgId = "AlphaPOS.VposConnector",
    [string]$Clsid = "{D1A1DAF1-4C3E-4B49-A4F8-8F94B2D6EA1A}",
    [string]$AssemblyVersion = "0.0.0.0",
    [string[]]$RemoveClsid = @(),
    [switch]$Verify
)

$ErrorActionPreference = "Stop"
$RegistryBases = @("HKCU:\Software\Classes", "HKCU:\Software\Classes\Wow6432Node")
$RuntimeVersion = "v4.0.30319"

function Write-InprocServer32 {
    param([string]$KeyPath, [string]$DefaultValue, [hashtable]$Values)

    if ([string]::IsNullOrEmpty($DefaultValue)) {
        Ensure-Key -Path $KeyPath
    }
    else {
        Ensure-Key -Path $KeyPath -DefaultValue $DefaultValue
    }

    foreach ($name in $Values.Keys) {
        Set-ItemProperty -Path $KeyPath -Name $name -Value $Values[$name]
    }
}

function Read-ConnectorIdentity {
    param([string]$Path, [string]$ExpectedProgId, [string]$DeclaredClsid, [string]$DeclaredAssemblyVersion)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "No se encontro el DLL: $Path"
    }

    # CodeBase tiene que ser un file URI absoluto: una ruta relativa deja el COM sin resolver.
    $Path = (Resolve-Path -LiteralPath $Path).Path

    # El DLL es x86 sobre .NET Framework 4. Cargarlo exige que el host de PowerShell tenga
    # un CLR 4 y comparta su arquitectura; en un host incompatible (.NET Framework 2.0, o 64
    # bits con un ensamblado 32 bits) la carga falla. Por eso la lectura de metadatos es
    # best-effort: si no se puede, se registra con los valores declarados, que son los
    # congelados por diseno (el CLSID no cambia nunca: cambiarlo invalida la registracion
    # ya desplegada). Asi el registro nunca aborta por el runtime del host.
    $codeClass = $null
    $className = $null
    $version = $null
    $clsidFromMetadata = $null
    $metadataReadable = $false

    try {
        $assemblyName = [Reflection.AssemblyName]::GetAssemblyName($Path)
        $className = $assemblyName.Name
        $version = $assemblyName.Version.ToString()
    }
    catch {
        Write-Warning "No se pudo leer la identidad del ensamblado ($($_.Exception.Message))."
    }

    if ($PSVersionTable.PSVersion.Major -ge 3 -and $PSVersionTable.CLRVersion.Major -ge 4) {
        try {
            $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($Path))

            foreach ($type in $assembly.GetTypes()) {
                if (-not $type.IsClass -or -not $type.IsPublic) { continue }
                $progIdAttributes = $type.GetCustomAttributes([Runtime.InteropServices.ProgIdAttribute], $false)
                if ($progIdAttributes.Count -gt 0 -and $progIdAttributes[0].Value -eq $ExpectedProgId) {
                    $guidAttributes = $type.GetCustomAttributes([Runtime.InteropServices.GuidAttribute], $false)
                    if ($guidAttributes.Count -gt 0) {
                        $clsidFromMetadata = "{" + $guidAttributes[0].Value + "}"
                        $codeClass = $type.FullName
                    }
                    break
                }
            }

            # Solo cuenta como inspeccionable si GetTypes() completo: una carga que falla
            # a mitad de camino tiene que caer al fallback declarado, no abortar.
            $metadataReadable = $true
        }
        catch {
            Write-Warning "No se pudieron leer los tipos del DLL ($($_.Exception.Message)); se usan los valores declarados."
        }

        # Si el DLL se pudo inspeccionar pero no expone esta clase COM, el desajuste es real:
        # registrar la identidad declarada sobre un binario ajeno dejaria el COM roto sin aviso.
        if ($metadataReadable -and -not $clsidFromMetadata) {
            throw "$Path no expone una clase COM publica con ProgId '$ExpectedProgId' y GuidAttribute. No se registra para no dejar una identidad incorrecta."
        }
    }
    else {
        Write-Verbose "Host sin CLR 4 (PowerShell $($PSVersionTable.PSVersion), CLR $($PSVersionTable.CLRVersion)): se usan los valores declarados."
    }

    if (-not $clsidFromMetadata) {
        $clsidFromMetadata = "{" + ([Guid]::Parse($DeclaredClsid)).ToString().ToUpper() + "}"
    }
    else {
        # El GuidAttribute sale del binario: se valida como GUID para que no pueda inyectar
        # separadores de ruta en las claves del registro y desviar otro CLSID del perfil.
        $metadataGuid = [Guid]::Parse($clsidFromMetadata)
        if ($metadataGuid -eq [Guid]::Empty) {
            throw "$Path declara un GuidAttribute vacio para el ProgId '$ExpectedProgId'."
        }
        $clsidFromMetadata = "{" + $metadataGuid.ToString().ToUpper() + "}"
    }

    if (-not $className) { $className = "AlphaPOS.VposConnector" }
    if (-not $version) { $version = $DeclaredAssemblyVersion }
    if (-not $codeClass) { $codeClass = "AlphaPOS.VposConnector.VposConnector" }

    New-Object PSObject -Property @{
        DllPath         = $Path
        CodeBase        = ([Uri]$Path).AbsoluteUri
        Clsid           = $clsidFromMetadata
        ClassName       = $className
        AssemblyVersion = $version
        Assembly        = "$className, Version=$version, Culture=neutral, PublicKeyToken=null"
        CodeClass       = $codeClass
    }
}

function Get-RegisteredState {
    param([string]$Base, [string]$ExpectedProgId)

    $progIdKey = "$Base\$ExpectedProgId\CLSID"
    if (-not (Test-Path $progIdKey)) {
        return New-Object PSObject -Property @{
            Base = $Base; Clsid = $null; CodeBase = $null; Class = $null; Assembly = $null; RuntimeVersion = $null
        }
    }

    $clsid = (Get-ItemProperty -Path $progIdKey).'(default)'
    $codeBase = $null
    $registeredClass = $null
    $registeredAssembly = $null
    $registeredRuntime = $null
    if ($clsid) {
        $inproc = "$Base\CLSID\$clsid\InprocServer32"
        if (Test-Path $inproc) {
            $entry = Get-ItemProperty -Path $inproc
            $codeBase = $entry.CodeBase
            $registeredClass = $entry.Class
            $registeredAssembly = $entry.Assembly
            $registeredRuntime = $entry.RuntimeVersion
        }
    }

    New-Object PSObject -Property @{
        Base           = $Base
        Clsid          = $clsid
        CodeBase       = $codeBase
        Class          = $registeredClass
        Assembly       = $registeredAssembly
        RuntimeVersion = $registeredRuntime
    }
}

$identity = Read-ConnectorIdentity -Path $DllPath -ExpectedProgId $ProgId -DeclaredClsid $Clsid -DeclaredAssemblyVersion $AssemblyVersion

Write-Host "DLL      : $($identity.DllPath)"
Write-Host "CLSID    : $($identity.Clsid)"
Write-Host "Assembly : $($identity.Assembly)"
Write-Host "Clase    : $($identity.CodeClass)"
Write-Host ""

if ($Verify) {
    $mismatch = $false
    foreach ($base in $RegistryBases) {
        $state = Get-RegisteredState -Base $base -ExpectedProgId $ProgId

        # Se compara la entrada InprocServer32 completa: con CLSID y CodeBase correctos
        # pero Assembly o Class desactualizados, la activacion COM igual puede fallar.
        $drift = @()
        if (-not $state.Clsid) { $drift += "sin ProgId registrado" }
        else {
            if ($state.Clsid -ne $identity.Clsid) { $drift += "CLSID=$($state.Clsid)" }
            if ($state.CodeBase -ne $identity.CodeBase) { $drift += "CodeBase=$($state.CodeBase)" }
            if ($state.Class -ne $identity.CodeClass) { $drift += "Class=$($state.Class)" }
            if ($state.Assembly -ne $identity.Assembly) { $drift += "Assembly=$($state.Assembly)" }
            if ($state.RuntimeVersion -ne $RuntimeVersion) { $drift += "RuntimeVersion=$($state.RuntimeVersion)" }
        }

        if ($drift.Count -eq 0) {
            Write-Host "[OK]       $base"
        }
        else {
            $mismatch = $true
            Write-Host "[DESACT.]  $base"
            Write-Host "           actual : $($drift -join ' ')"
        }
    }

    if ($mismatch) {
        Write-Host ""
        Write-Host "La registracion no coincide con el DLL desplegado. Corre este script sin -Verify para corregirla."
        exit 1
    }

    Write-Host ""
    Write-Host "Registracion correcta para el DLL desplegado."
    exit 0
}

function Ensure-Key {
    param([string]$Path, [string]$DefaultValue)

    # El proveedor de Registro no crea claves intermedias: se crean segmento a segmento.
    $segments = $Path -split "\\"
    $current = $segments[0]
    for ($i = 1; $i -lt $segments.Count; $i++) {
        $current = "$current\$($segments[$i])"
        if (-not (Test-Path -LiteralPath $current)) {
            New-Item -Path $current | Out-Null
        }
    }

    if ($PSBoundParameters.ContainsKey("DefaultValue")) {
        Set-ItemProperty -Path $Path -Name "(default)" -Value $DefaultValue
    }
}

foreach ($base in $RegistryBases) {
    Ensure-Key -Path $base

    Ensure-Key -Path "$base\$ProgId" -DefaultValue $ProgId
    Ensure-Key -Path "$base\$ProgId\CLSID" -DefaultValue $identity.Clsid

    $clsidPath = "$base\CLSID\$($identity.Clsid)"
    Ensure-Key -Path $clsidPath -DefaultValue $ProgId
    Ensure-Key -Path "$clsidPath\ProgId" -DefaultValue $ProgId

    $inprocPath = "$clsidPath\InprocServer32"
    $inprocValues = @{
        "Class"          = $identity.CodeClass
        "Assembly"       = $identity.Assembly
        "RuntimeVersion" = $RuntimeVersion
        "CodeBase"       = $identity.CodeBase
    }

    Write-InprocServer32 -KeyPath $inprocPath -DefaultValue "mscoree.dll" `
        -Values ($inprocValues + @{ "ThreadingModel" = "Both" })
    Write-InprocServer32 -KeyPath "$inprocPath\$($identity.AssemblyVersion)" -Values $inprocValues

    Ensure-Key -Path "$clsidPath\Implemented Categories\{62C8FE65-4EBB-45E7-B440-6E39B2CDBF29}"
}

foreach ($staleClsid in $RemoveClsid) {
    if (-not $staleClsid) { continue }

    try { $stale = [Guid]::Parse($staleClsid) }
    catch { Write-Host "CLSID invalido en -RemoveClsid: $staleClsid (se omite)"; continue }

    if ($stale -eq [Guid]::Parse($identity.Clsid)) { continue }

    foreach ($base in $RegistryBases) {
        $stalePath = "$base\CLSID\{$stale}"
        if (Test-Path $stalePath) {
            Remove-Item -Path $stalePath -Recurse -Force
            Write-Host "CLSID obsoleto eliminado: {$stale} en $base"
        }
    }
}

Write-Host ""
Write-Host "Registrado $ProgId -> $($identity.Clsid)"
Write-Host "CodeBase: $($identity.CodeBase)"
Write-Host ""
Write-Host "Prueba desde VFP9:"
Write-Host "  o = CREATEOBJECT('$ProgId')"
Write-Host "  ? o.GetVersion()"
