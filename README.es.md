# MenuVault

[English](README.md) · [Türkçe](README.tr.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · **Español**

Una pequeña app nativa para la barra de menús de macOS, para tu caja fuerte de Bitwarden®.

> MenuVault es un proyecto independiente y no oficial. No está afiliado a Bitwarden, Inc. ni cuenta con su respaldo.

| Caja fuerte | Elemento | El mismo elemento en una grabación de pantalla |
|:---:|:---:|:---:|
| ![Caja fuerte](docs/images/es/list.png) | ![Elemento](docs/images/es/item.png) | ![El mismo elemento en una grabación de pantalla](docs/images/es/recording.png) |
| **Nuevo elemento** | **Edición de un elemento** | **Bloqueada** |
| ![Nuevo elemento](docs/images/es/new.png) | ![Edición de un elemento](docs/images/es/edit.png) | ![Bloqueada](docs/images/es/locked.png) |

Todos los elementos de las capturas son inventados.

## Funciones

- Busca accesos, tarjetas y notas seguras desde la barra de menús y copia valores con un clic
- Códigos 2FA, notas, campos personalizados, datos de tarjetas y un botón para abrir el sitio web
- Crea y edita accesos, tarjetas y notas, incluidos los campos personalizados, con una contraseña aleatoria si quieres
- Desbloqueo con Touch ID
- Los valores mostrados, los códigos 2FA y las notas aparecen vacíos en las capturas y grabaciones de pantalla de macOS, pero tú puedes seguir leyéndolos
- Bloqueo automático un tiempo después de cerrar la ventana (desde inmediatamente hasta 1 hora), al bloquear la pantalla y cuando el Mac entra en reposo
- Borra del portapapeles las contraseñas copiadas
- Español, inglés, turco, alemán y francés
- Busca nuevas versiones de la herramienta `bw` y la actualiza con Homebrew cuando lo pidas

Para eliminar elementos, moverlos a carpetas, añadir archivos adjuntos o cambiar las direcciones web después de la primera, usa la app oficial de Bitwarden®.

## Requisitos

- macOS 14 o posterior. Hasta ahora solo se ha probado en macOS 27, en un Mac con chip de Apple.
- [Homebrew](https://brew.sh) y la herramienta oficial de línea de comandos de Bitwarden® (`bw`)
- Xcode, solo si vas a compilar la app

## Instalación

Instala la herramienta oficial de línea de comandos:

```bash
brew install bitwarden-cli
```

Si `bw` se instaló de otra forma, por ejemplo con npm, MenuVault busca en las carpetas habituales. Si no encuentra nada, puedes elegir el archivo o preguntar a Terminal. Actualizar `bw` desde la app solo funciona con Homebrew.

La primera vez, inicia sesión en Bitwarden® dentro de la app. Puedes elegir el servidor de EE. UU., el de la UE o el tuyo, e introducir un código de una app de autenticación, de un correo o de una YubiKey. Para inicio de sesión único (SSO), llaves de acceso y Duo, ejecuta `bw login` en Terminal; para el servidor de la UE, ejecuta antes `bw config server https://vault.bitwarden.eu`.

Descarga `MenuVault.dmg` de la [última versión](https://github.com/mgokberkarslan/MenuVault/releases/latest), ábrelo y arrastra MenuVault a la carpeta Applications (Aplicaciones). La descarga es para Mac con chip de Apple.

La app no está certificada por Apple, por lo que macOS bloquea la primera apertura. Para permitirla, abre **Ajustes del Sistema → Privacidad y seguridad** y haz clic en **Abrir igualmente**. Si lo prefieres, compila la app.

### Compilar desde el código fuente

```bash
git clone https://github.com/mgokberkarslan/MenuVault.git
cd MenuVault
scripts/build.sh
rm -rf /Applications/MenuVault.app
cp -R build/MenuVault.app /Applications/
```

Para actualizar, cierra primero MenuVault y ejecuta `git pull` y de nuevo los tres últimos comandos en esta carpeta. La copia anterior se elimina porque sobrescribir una app en ejecución puede impedir que se abra la nueva.

## Uso

- Haz clic en el icono de llave de la barra de menús y desbloquea con tu contraseña maestra. Touch ID se activa en el menú del engranaje.
- Retorno o un clic abre un elemento y Esc vuelve a la lista. Las flechas arriba y abajo cambian la selección.
- Haz clic en un campo para copiar su valor. El botón del ojo lo muestra y entonces puedes seleccionar parte del texto.
- El botón **+** de arriba crea un elemento y el botón del lápiz edita el que está abierto. Nada cambia en tu caja fuerte hasta que haces clic en **Guardar** (⌘S).
- ⌘Q y ⌘W solo cierran la ventana. Para salir, haz clic derecho en el icono de la barra de menús.

## Seguridad

> [!WARNING]
> MenuVault no ha pasado una auditoría de seguridad independiente. Lee las notas de seguridad de más abajo antes de confiarle tu caja fuerte.

- Tu correo, tu contraseña maestra y tus códigos de inicio de sesión se pasan a `bw` por la entrada estándar. MenuVault nunca los guarda.
- Los elementos de la caja fuerte se mantienen solo en memoria y nunca se escriben en el disco.
- Con Touch ID, la clave de sesión se guarda cifrada. La clave que la descifra está protegida por el Secure Enclave y requiere tu huella. Al bloquear, la clave de sesión se borra de la memoria, pero no se revoca.
- Con Touch ID, una copia cifrada de la lista permanece en memoria durante el bloqueo para que el desbloqueo sea inmediato.
- Los iconos de los sitios provienen del servicio de iconos de Bitwarden® o de tu propio servidor. Solo se envía el nombre de dominio. Puedes desactivar los iconos.
- Una vez al día, la app consulta la página pública de versiones de Homebrew para ver si hay un `bw` nuevo, y la página de GitHub de este proyecto para ver si hay un MenuVault nuevo. No se envían datos de la cuenta ni de la caja fuerte.

### Límites

- La ocultación en grabaciones se probó con la herramienta de captura de macOS (⌘⇧5). Otras apps de grabación o de pantalla compartida pueden comportarse de otra forma; prueba antes la tuya.
- Los nombres de los elementos y los últimos cuatro dígitos de las tarjetas en la lista no se ocultan.
- Al crear o editar un elemento, la contraseña, la clave 2FA, el número de tarjeta, el código de seguridad y los campos personalizados ocultos no aparecen en las grabaciones. Los demás campos, incluidos el nombre de usuario y la nota, sí se ven.
- La app no protege contra software malicioso ni contra apps a las que hayas dado permiso de Accesibilidad.

## Contribuir

Los informes de errores y las pull requests son bienvenidos. No incluyas nunca datos reales de tu caja fuerte en una incidencia o captura.

### Traducciones

**Las correcciones de las traducciones son muy bienvenidas.** No todas las traducciones han sido revisadas por hablantes nativos. Todos los textos de la interfaz están en [`Strings.swift`](Sources/MenuVaultCore/Strings.swift), con los cinco idiomas juntos en cada texto. Abre una incidencia o una pull request, aunque sea por una sola palabra.

### Pruebas

```bash
swift test
```

Las pruebas usan un `bw` falso y nunca acceden a tu caja fuerte.

## Licencia

MenuVault se publica bajo la [Licencia Pública General de GNU v3.0](LICENSE).

Bitwarden es una marca comercial o marca registrada de Bitwarden, Inc. en los Estados Unidos y/o en otros países.
