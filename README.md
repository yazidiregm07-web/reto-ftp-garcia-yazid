# reto-ftp-garcia-yazid

Reto de proyecto **UD4.03 – Servidor FTP corporativo** · Servicios en Red (MP0227) · 2º SMR · IES de Teis
**Alumno:** Yazíd Ire García Mata

## Descripción del reto

*Estudio Creativo Galaxia*, una agencia de fotografía y diseño de Vigo, necesita un servidor de
transferencia de ficheros con dos usos:

- **Difusión pública:** los clientes descargan catálogos y tarifas sin autenticarse.
- **Recepción de material:** los fotógrafos externos entregan sus reportajes de forma segura, cada
  uno confinado en su propio espacio.

## Sistema operativo elegido: Windows Server + IIS (Servicio FTP)

Elegí IIS porque ya tenía montado el servidor de la práctica 2 y porque su aislamiento por
`LocalUser\<usuario>` y sus reglas de autorización se combinan con los permisos NTFS. Así cada
requisito queda protegido en dos capas: sistema de archivos y servicio.

| Máquina | Rol | IP (`red-sri`) |
|---|---|---|
| `srv-win` | Servidor FTP (IIS), sitio `galaxia` | 192.168.10.1 |
| `cliente-ftp` | Cliente Ubuntu Server (`ftp`, `curl`) | 192.168.10.100 |

## Requisitos cumplidos

| Req. | Qué se pide | Cómo se ha resuelto | Evidencia |
|---|---|---|---|
| R1 | Anónimo de solo lectura y enjaulado | Aislamiento `IsolateAllDirectories` (`LocalUser\Public`), IUSR solo lectura en NTFS y regla IIS *anónimos → Lectura* | Figura 1 (226 / 550) |
| R2 | `fotografo` enjaulado, sin acceso interactivo, con lectura y escritura | Cuenta local sin inicio de sesión local ni por RDP (derechos *Denegar…*), carpeta `LocalUser\fotografo` con *Modificar* y regla IIS *fotografo → Lectura, Escritura* | Figura 2 (`/` y 226) |
| R3 | FTPS explícito obligatorio | Certificado autofirmado `Certificado_FTPS_Galaxia` y directiva **Requerir conexiones SSL** (control y datos) | Figuras 3 (534) y 4 (TLS) |

## Estructura del repositorio

```
reto-ftp-garcia-yazid/
├── README.md        <- este fichero
├── memoria.md       <- explicación del despliegue, evidencias y bitácora de incidencias
├── figuras/         <- figura1_anonimo, figura2_fotografo, figura3_rechazo_plano, figura4_tls, figura5_git_log
└── configs/         <- scripts PowerShell (R1, R2, R3) y extracto de applicationHost.config
```

## Cómo desplegarlo

1. Prepara dos máquinas en la misma red interna. El servidor Windows lleva la IP 192.168.10.1 y el
   cliente Ubuntu la 192.168.10.100. En el `/etc/hosts` del cliente añade
   `192.168.10.1 srv-win.empresa.test srv-win`.
2. En el servidor instala el rol FTP de IIS:
   `Install-WindowsFeature Web-Ftp-Server, Web-Ftp-Service, Web-Mgmt-Console -IncludeManagementTools`.
   Comprueba también que el cortafuegos permite **Servidor de FTP** en los perfiles privado y
   público.
3. Ejecuta en orden, en PowerShell como Administrador:
   - `configs/01-r1-repositorio-publico.ps1` (sitio `galaxia` y acceso anónimo)
   - `configs/02-r2-usuario-fotografo.ps1` (pide la contraseña de `fotografo`)
   - `configs/03-r3-ftps.ps1` (certificado y SSL obligatorio)
4. Prueba desde el cliente:
   - `ftp srv-win.empresa.test` → el servidor debe responder `534 Policy requires SSL`.
   - `curl -k --ssl-reqd -u fotografo ftp://srv-win.empresa.test/` → listado por TLS.

## Plataforma Git elegida: GitHub

Elegí **GitHub** porque ya tenía cuenta, es la plataforma más usada (también en las empresas de
prácticas) y permite repositorios públicos gratuitos que el profesor puede consultar sin registrarse.
El repositorio remoto se creó vacío (*New repository*, sin README ni licencia) y se asoció al local
con `git remote add origin` + `git push -u origin main`.

**URL del repositorio:** https://github.com/yazidiregm07-web/reto-ftp-garcia-yazid
