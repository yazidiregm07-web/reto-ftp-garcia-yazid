# ============================================================
#  Reto FTP - Estudio Creativo Galaxia  |  R2: espacio del colaborador
# ============================================================
$appcmd = "$env:windir\system32\inetsrv\appcmd.exe"
$raiz   = 'C:\ftp-galaxia'

# Cuenta local 'fotografo' (la contrasena la teclea el administrador con: net user fotografo *)
New-LocalUser -Name fotografo -FullName "Fotografo colaborador externo" `
    -Description "Colaborador FTP sin acceso interactivo" -NoPassword -UserMayNotChangePassword
Set-LocalUser fotografo -PasswordNeverExpires $true
net user fotografo *
Remove-LocalGroupMember -SID S-1-5-32-545 -Member fotografo -ErrorAction SilentlyContinue   # fuera de "Usuarios"

# Sin acceso interactivo: denegar inicio de sesion local y por Escritorio remoto
# (equivale a secpol.msc > Directivas locales > Asignacion de derechos de usuario >
#  "Denegar el inicio de sesion local" y "Denegar inicio de sesion a traves de Servicios de Escritorio remoto")
$sid = (Get-LocalUser fotografo).SID.Value
foreach ($p in 'SeDenyInteractiveLogonRight','SeDenyRemoteInteractiveLogonRight') {
    secedit /export /cfg "$env:TEMP\sp.cfg" /areas USER_RIGHTS | Out-Null
    $c = Get-Content "$env:TEMP\sp.cfg"
    if ($c -match "^$p") { $c = $c -replace "^($p\s*=.*)$", "`$1,*$sid" }
    else { $c = $c -replace '^\[Privilege Rights\]$', "[Privilege Rights]`r`n$p = *$sid" }
    Set-Content "$env:TEMP\sp.cfg" $c -Encoding Unicode
    secedit /configure /db "$env:TEMP\sp.sdb" /cfg "$env:TEMP\sp.cfg" /areas USER_RIGHTS | Out-Null
}

# Carpeta propia: el aislamiento de IIS exige LocalUser\<nombre exacto de la cuenta>
New-Item -ItemType Directory -Path "$raiz\LocalUser\fotografo" -Force | Out-Null
icacls "$raiz\LocalUser\fotografo" /inheritance:d
icacls "$raiz\LocalUser\fotografo" /remove:g "*S-1-5-32-545"
icacls "$raiz\LocalUser\fotografo" /grant "fotografo:(OI)(CI)M"      # lectura y escritura plenas

# IIS: regla de autorizacion -> fotografo Lectura y Escritura
& $appcmd set config galaxia -section:system.ftpServer/security/authorization "/+[accessType='Allow',users='fotografo',permissions='Read, Write']" /commit:apphost

Restart-Service ftpsvc
