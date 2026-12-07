# Memoria – Reto de proyecto: Servidor FTP corporativo (Estudio Creativo Galaxia)

**Módulo:** Servicios en Red (MP0227) · UD4 · Práctica 3 · IES de Teis
**Alumno:** Yazíd Ire García Mata
**Plataforma elegida:** Windows Server con IIS (Servicio FTP)

## 1. Escenario y red

| Máquina | Sistema | Interfaz en `red-sri` | IP |
|---|---|---|---|
| `srv-win` (servidor FTP) | Windows Server + IIS (FTP) | Ethernet | 192.168.10.1/24 |
| `cliente-ftp` (cliente) | Ubuntu Server 26.04 | enp0s3 | 192.168.10.100/24 |

Las dos máquinas virtuales comparten la red interna `red-sri` de VirtualBox. El cliente resuelve
`srv-win.empresa.test` con la línea `192.168.10.1 srv-win.empresa.test srv-win` de su `/etc/hosts`.
Las pruebas se lanzaron desde una terminal de `cliente-ftp` abierta por SSH, así que el prompt de
las capturas es `arepa@arepa-server`.

He reutilizado el servidor de la práctica 2. El sitio anterior (`ftp1`) se movió al puerto 2121 y
se le quitó el arranque automático, para dejar el 21 libre al nuevo sitio **`galaxia`**, cuya raíz
física es `C:\ftp-galaxia`.

```
C:\ftp-galaxia\
└── LocalUser\
    ├── Public\        <- raíz del usuario anonymous (catalogo.txt, tarifas.txt)
    └── fotografo\     <- raíz del colaborador
```

## 2. Despliegue

Los comandos completos están en [`configs/`](configs/): un script de PowerShell por requisito y un
extracto del `applicationHost.config` resultante.

### R1 – Repositorio público (anónimo, solo lectura, enjaulado)

- **Autenticación:** el sitio `galaxia` tiene activadas la Anónima y la Básica.
- **Aislamiento:** `Directorio de nombres de usuario (deshabilitar directorios virtuales globales)`,
  que en appcmd es `userIsolation.mode = IsolateAllDirectories`. Con este modo el anónimo entra
  obligatoriamente en `LocalUser\Public` y lo ve como `/`, sin poder subir de nivel.
- **Permisos en dos capas:**
  - NTFS: la identidad del anónimo (`IUSR`) solo tiene lectura y ejecución.
  - IIS: hay una regla de autorización `Permitir · Usuarios anónimos · Lectura`. Cualquier subida o
    borrado se rechaza con **550**.

### R2 – Colaborador `fotografo` (autenticado, enjaulado, sin acceso interactivo)

- **Cuenta:** `fotografo` es un usuario local, fuera del grupo *Usuarios*, que no puede cambiar
  su contraseña y cuya contraseña no caduca.
- **Sin acceso interactivo:** en *Asignación de derechos de usuario* la cuenta tiene dos derechos
  denegados:
  - **Denegar el inicio de sesión local** (`SeDenyInteractiveLogonRight`).
  - **Denegar el inicio de sesión a través de Servicios de Escritorio remoto**
    (`SeDenyRemoteInteractiveLogonRight`).

  El FTP de IIS valida la autenticación básica con un inicio de sesión de red, así que la cuenta sí
  puede usar FTP pero no puede abrir consola ni escritorio remoto.
- **Carpeta propia:** `LocalUser\fotografo` no hereda permisos y solo el usuario tiene **Modificar**
  (lectura y escritura plenas). El grupo *Usuarios* se ha retirado.
- **IIS:** hay una regla de autorización `Permitir · fotografo · Lectura, Escritura`.
- **Resultado:** al conectar, `PWD` devuelve `/`. `/../` sigue mostrando solo sus ficheros y no
  puede entrar en `Public` ni en ninguna otra carpeta.

### R3 – FTPS explícito obligatorio

- **Certificado:** se creó el certificado autofirmado **`Certificado_FTPS_Galaxia`** para
  `CN=srv-win.empresa.test`, guardado en el almacén *Personal* del equipo.
- **Configuración SSL de FTP del sitio:** el certificado está asignado y la directiva es
  **Requerir conexiones SSL** en los canales de control y de datos (`SslRequire`).
- **Cliente en texto plano:** recibe **`534 Policy requires SSL.`** en cuanto envía `USER`, es
  decir, antes de que se le pida la contraseña.
- **Cliente TLS:** con `curl --ssl-reqd` se negocia `AUTH SSL` (respuesta 234) y TLS 1.2
  (ECDHE-RSA-AES256-GCM-SHA384). Después se cifra también el canal de datos (`PBSZ 0` /
  `PROT P`).

## 3. Evidencias

**Figura 1 – anonymous: descarga (226) y subida denegada (550).**
El listado de `/../` solo muestra `catalogo.txt` y `tarifas.txt`, porque el anónimo está enjaulado.
`RETR catalogo.txt` termina con `226 Transfer complete` y `STOR intento_subida.txt` recibe `550`.
Como el servidor exige TLS a todo el mundo, la prueba se hizo con `curl --ssl-reqd` y la salida
`-v` está filtrada para mostrar solo las órdenes y los códigos.

![Figura 1](figuras/figura1_anonimo.png)

**Figura 2 – fotografo: `PWD` = `/` y subida completada (226).**
También se ve que `/../` no le saca de su carpeta y que no puede leer `Public`.

![Figura 2](figuras/figura2_fotografo.png)

**Figura 3 – Cliente `ftp` clásico, en texto plano, contra la cuenta fotografo.**
Tras `user fotografo` el servidor responde `534 Policy requires SSL.` y nunca llega a pedir la
contraseña.

![Figura 3](figuras/figura3_rechazo_plano.png)

**Figura 4 – Conexión cifrada con `curl`.**
La secuencia es `AUTH SSL` → `234`, conexión TLSv1.2 con el certificado `CN=srv-win.empresa.test`,
`PBSZ 0` / `PROT P` (canal de datos protegido) y listado con `226`.

![Figura 4](figuras/figura4_tls.png)

**Figura 5 – Historial de versiones (`git log --oneline`)** en un clon del repositorio remoto hecho en `cliente-ftp`. Se ve un commit por cada sesión de la 12 a la 17.

![Figura 5](figuras/figura5_git_log.png)

## 4. Bitácora de incidencias

**Incidencia 1 – No se podía parar el sitio FTP anterior para liberar el puerto 21**
- **Síntoma:** al ejecutar `appcmd stop site ftp1` aparecía
  `ERROR ( message:El servicio W3SVC no está disponible. Pruebe iniciando primero el servicio. )`
  y `ftp1` seguía ocupando el puerto 21.
- **Causa técnica:** `appcmd stop site` actúa a través de W3SVC, el servicio de publicación web, que
  en este servidor no está instalado ni iniciado. Los sitios FTP los gestiona `ftpsvc`, así que la
  orden no tenía efecto sobre `ftp1`.
- **Solución:** mover `ftp1` a otro puerto y quitarle el arranque automático:
  `appcmd set site ftp1 /ftpServer.serverAutoStart:false "/bindings:ftp/*:2121:"`. Después se creó
  `galaxia` en `*:21` y se reinició el servicio (`Restart-Service ftpsvc`).

**Incidencia 2 – El anónimo era rechazado con 534 al probar con el cliente clásico**
- **Síntoma:** la primera directiva SSL fue *Personalizada*, con `controlChannelPolicy =
  SslRequireCredentialsOnly`, para exigir TLS solo a las cuentas con contraseña. Con ella, al
  conectar con `ftp` como `anonymous`, la respuesta era `534 Policy requires SSL.` y `Login failed.`
- **Causa técnica:** IIS considera credencial cualquier `PASS` en texto plano, también el correo
  que envía el anónimo. Por eso la directiva "solo credenciales" afectaba igual al acceso público.
- **Solución:** aplicar la directiva estricta del enunciado ("fuerza el cifrado en el servicio"):
  `appcmd set site galaxia /ftpServer.security.ssl.controlChannelPolicy:SslRequire
  /ftpServer.security.ssl.dataChannelPolicy:SslRequire`, y reiniciar `ftpsvc`. Las pruebas del
  anónimo (Figura 1) se hacen con un cliente TLS: `curl -k --ssl-reqd -u anonymous:...`.
