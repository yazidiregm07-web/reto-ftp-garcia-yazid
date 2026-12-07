# ============================================================
#  Reto FTP - Estudio Creativo Galaxia  |  R1: repositorio publico
#  Windows Server + IIS (Servicio FTP). PowerShell como Administrador en srv-win.
#  Requisito previo (ya instalado en la practica 2):
#    Install-WindowsFeature Web-Ftp-Server, Web-Ftp-Service, Web-Mgmt-Console -IncludeManagementTools
# ============================================================
$appcmd = "$env:windir\system32\inetsrv\appcmd.exe"
$raiz   = 'C:\ftp-galaxia'

# Liberar el puerto 21: el sitio ftp1 de la practica 2 pasa al 2121 y no arranca solo
& $appcmd set site ftp1 /ftpServer.serverAutoStart:false "/bindings:ftp/*:2121:"

# Estructura de aislamiento de IIS: el anonimo cae en LocalUser\Public
New-Item -ItemType Directory -Path "$raiz\LocalUser\Public" -Force | Out-Null
Set-Content "$raiz\LocalUser\Public\catalogo.txt" "Estudio Creativo Galaxia - Catalogo 2027: reportajes de producto, retrato corporativo y diseno de marca."
Set-Content "$raiz\LocalUser\Public\tarifas.txt"  "Estudio Creativo Galaxia - Tarifas 2027 (consultar presupuesto)."

# NTFS: la identidad del anonimo (IUSR) solo puede leer
icacls $raiz /grant "IUSR:(OI)(CI)RX"

# Sitio FTP 'galaxia' en el puerto 21
& $appcmd add site /name:galaxia /id:3 "/bindings:ftp/*:21:" /physicalPath:"$raiz"
& $appcmd set site galaxia `
    /ftpServer.security.authentication.anonymousAuthentication.enabled:true `
    /ftpServer.security.authentication.basicAuthentication.enabled:true `
    /ftpServer.userIsolation.mode:IsolateAllDirectories `
    "/ftpServer.messages.bannerMessage:Estudio Creativo Galaxia - Servidor FTP corporativo. Acceso restringido y monitorizado."

# IIS: regla de autorizacion -> usuarios anonimos (?) solo Lectura
& $appcmd set config galaxia -section:system.ftpServer/security/authorization "/+[accessType='Allow',users='?',permissions='Read']" /commit:apphost

Restart-Service ftpsvc
