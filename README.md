# UltimateGRP

Agrupa en un solo botón del minimapa los iconos de todos los addons para **World of Warcraft 5.4.8** (Mists of Pandaria, `Interface 50400`). Con un clic se abre un pequeño contenedor con todos ellos, y siguen funcionando igual: clic, clic derecho, menús y ayudas.

**Autor:** warrinton — Discord: @warrinton
**Idiomas:** español (esES / esMX) e inglés. No necesita otros addons ni librerías.

![UltimateGRP en WoW 5.4.8](docs/captura-juego.png)

*Ventana de configuración con la vista previa del contenedor y, arriba a la derecha, el contenedor abierto con 7 iconos agrupados.*

## Descargas
- **UltimateGRP 1.0.0.3:** [descargar zip](https://github.com/supermoko/UltimateGRP/archive/refs/heads/main.zip) · [cómo instalarlo](#instalación)

## Instalación
1. Descarga el addon: **[UltimateGRP (zip)](https://github.com/supermoko/UltimateGRP/archive/refs/heads/main.zip)**.
2. Descomprime el zip. Dentro de la carpeta `UltimateGRP-main` está la carpeta `UltimateGRP`: cópiala en `World of Warcraft/Interface/AddOns/`.
3. Entra al juego y escribe `/ugrp` para abrir la configuración.

## Funciones
- **Recoge los iconos de los addons** que hay alrededor del minimapa (también los que se pueden mover por la pantalla y los de LibDBIcon) y los guarda en un contenedor. Si desactivas la agrupación, vuelven a su sitio.
- Los busca al entrar al juego y cada pocos segundos, porque cada addon crea su icono en un momento distinto. Si alguno no aparece, se puede **añadir a mano** desde la pestaña Iconos.
- **Abrir el contenedor** con un clic o al pasar el ratón; se cierra con otro clic, con Esc, al apartar el ratón (con tiempo configurable) o al pulsar un icono.
- **Posición** junto al botón o libre en la pantalla.
- **Contenedor configurable:** columnas, tamaño de los iconos, separación, margen, escala, fondo y orden (por nombre o personalizado).
- Opción para agrupar también los **botones de Blizzard** del minimapa (seguimiento, calendario, mapa del mundo, chat de voz...).
- Ventana de configuración con pestañas (General, Contenedor, Iconos, Minimapa) y **vista previa** en directo.
- Botón del minimapa propio y acceso en Interfaz > AddOns.

## Comandos (`/ugrp` o `/ultimategrp`)
| Comando | Qué hace |
|---|---|
| `/ugrp` | Abre la configuración |
| `/ugrp abrir` | Abre o cierra el contenedor |
| `/ugrp buscar` | Busca iconos nuevos |
| `/ugrp añadir` | Añade un icono a mano (lo eliges con el ratón) |
| `/ugrp minimap on\|off\|reset` | Botón del minimapa |
| `/ugrp reset` | Restablece la configuración |

Historial de cambios: [CHANGELOG.md](CHANGELOG.md).

## Créditos
- **Autor:** warrinton (Discord: @warrinton).
- **Código propio**, sin librerías ni imágenes de terceros.
- **Compatibilidad:** si otro addon usa LibDBIcon-1.0, UltimateGRP se integra con ella; no incluye su código ni depende de ella.

World of Warcraft y Blizzard Entertainment son marcas registradas de Blizzard Entertainment, Inc. Este addon no está creado, respaldado ni patrocinado por Blizzard.

## Licencia
Pendiente de definir.
