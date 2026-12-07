# ============================================================
#  Reto FTP - Estudio Creativo Galaxia  |  R3: FTPS explicito obligatorio
# ============================================================
$appcmd = "$env:windir\system32\inetsrv\appcmd.exe"

# Certificado autofirmado para el nombre del servidor
$cert = New-SelfSignedCertificate -DnsName "srv-win.empresa.test","srv-win" `
    -FriendlyName "Certificado_FTPS_Galaxia" -CertStoreLocation Cert:\LocalMachine\My `
    -NotAfter (Get-Date).AddYears(2)

# Asociarlo al sitio y exigir SSL en canal de control y de datos
# (equivale a IIS > galaxia > Configuracion SSL de FTP > "Requerir conexiones SSL")
& $appcmd set site galaxia `
    "/ftpServer.security.ssl.serverCertHash:$($cert.Thumbprint)" `
    /ftpServer.security.ssl.serverCertStoreName:My `
    /ftpServer.security.ssl.controlChannelPolicy:SslRequire `
    /ftpServer.security.ssl.dataChannelPolicy:SslRequire

Restart-Service ftpsvc
& $appcmd list site
