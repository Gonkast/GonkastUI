# GonkastUI

Interfaz completa de Gonkast para World of Warcraft Retail (12.1) y WoW Forever (1.60.1): marcos de unidad, nameplates, barras de acción, barra de lanzamiento, minimapa, seguimiento de misiones, buffs y debuffs, chat, bolsa, tooltips y micro menú.

Dos aspectos, `walnut` (nogal, el principal) e `iron` (hierro negro), y cuatro disposiciones del HUD. Cada módulo se puede apagar con `/gui off <módulo>`.

## Comandos

| Comando | Qué hace |
|---|---|
| `/gui` o `/gui options` | Abre el panel de opciones (aspecto, texto, cámara, módulos...). También tiene atajo en Opciones > Atajos > AddOns |
| `/gui edit` | Edit Mode: arrastrar las piezas del HUD. `/gui edit reset` las devuelve a su sitio. También en Options > HUD Layout |
| `/gui status` | Cliente, snippets seguros y estado de cada módulo con el motivo |
| `/gui on <módulo>` / `/gui off <módulo>` | Encender o apagar un módulo (después, `/reload`) |
| `/gui force <módulo>` | Arrancar aunque MyCustomFrames/Bartender4 estén activos (y volver a respetarlos) |
| `/gui reset` | Borrar los ajustes del perfil actual (después, `/reload`) |
| `/gui scale 60-120` | Tamaño de todo el HUD en % (80 de serie), al momento. También en Options > Look |
| `/gui font` | Estilo del texto en vivo: `soft`, `strong`, `outline`, `double`; fuente `friz`, `morpheus`, `arial`, `skurri`; color `parchment`, `gold`, `bone`, `white`; `bigger` / `smaller` / `default` (o `+` / `-`); opacidad con un número de 30 a 100 (`/gui font 90`); `s` recorre los estilos y `p` los colores. `/gui color` es lo mismo |
| `/gui skin` | Skin: `walnut` (madera, la principal) o `iron` (hierro negro). También en Options > Skin. Pide `/reload` |
| `/gui layout` | Disposición del HUD: `classic` (target arriba, por defecto) , `split` (el lado derecho de tu marco es el target), `plates` (tu marco sigue al personaje y el del target va sobre su nameplate; clic derecho en el marco, menú; en combate, Alt + clic derecho; cámara al hombro que sigue al enemigo) o `corners` (tú abajo a la izquierda, el target en espejo arriba a la derecha con su retrato; cámara al hombro). Pide `/reload` |
| `/gui bars` | Barra de acción: `paged` (8 botones con páginas, por defecto), `stacked` (tres barras de 12) o `pad` (dos cruces para mando; solo con ConsolePort). Pide `/reload` |
| `/gui combo` | Puntos de combo / de clase: `gems` (gemas del kit, por defecto) o `classic` (diamantes). Pide `/reload` |
| `/gui castfill` | `on`: el cast corre sobre la barra de vida (tuya y del target), sin barra aparte. `off` (por defecto): barra de cast normal. También en Options > Unit Frames |
| Alt + rueda | Cambia de página la barra de acción (modo «Paged»), con el ratón en cualquier sitio y también en combate. Sobre la barra basta la rueda sola |
| `/gchat` | Opciones del chat (motor de Glass Forever dentro de GonkastUI: pestañas, caja de escribir, mensajes, susurros, historial). El chat solo arranca con Glass y Glassy desactivados |
| `/gui explorer` | Explorer Mode (esconde el HUD mientras exploras): `on`, `off`, `show` (todo a la vista hasta recargar) o `auto`. Qué se esconde y qué lo hace volver, en su página de `/gui`. `/gui fade` es lo mismo |
| `/gui allies` | Nameplates aliados: `name` (solo nombre en color de clase) o `bar` (barra completa); sin nada, alterna |
| `/gui camera` | Cámara dinámica centrada: `on` / `off` (devuelve tu cámara anterior); sin nada, alterna |
| `/gui bags` | Abre o cierra la bolsa propia (también con B), en cuadrícula o en lista (botones del pie); `scale <0.6-1.4>` cambia su tamaño y `reset` la devuelve a su sitio. No arranca si Sorted está activado |

`/gonkastui` hace lo mismo que `/gui`.

## Con mando (ConsolePort)

La barra para mando es `/gui bars pad` (en Options, «Controller»): dos cruces con lo que hace cada botón, y al mantener LB o LT enseñan lo de esa combinación. Los botones y los modificadores son los que tengas puestos en ConsolePort; si no has elegido ninguno, los de serie. Si las barras están bloqueadas y arrastras con Shift, se ve la capa de Shift: para mover algo de la primera, desbloquéalas.

Para ver las barras de GonkastUI, apaga el addon «ConsolePort: Action Bar»: si está encendido, la nuestra se aparta.

## Créditos

GonkastUI no existiría sin el trabajo de otros autores. Gracias a todos.

### Addons en los que se basa

| Addon | Autores | Qué hay aquí de él |
|---|---|---|
| AzeriteUI y AzeriteUI5 JuNNeZ Edition | Daniel Troconis (Daniel Troko), Lars Norberg (GoldpawsStuff) y JuNNeZ | Arquitectura de módulos, espacio de nombres protegido, detección de Forever, varias técnicas del HUD y las insignias de combate, élite, raro y jefe (`Media/Icons/Emblems`). Usado con permiso de sus autores. `Core/Private.lua` parte de su código: MIT, (c) 2026 Lars Norberg y Jonas "JuNNeZ" Andersen. El arte no forma parte de ninguna licencia abierta |
| [Glass](https://github.com/mixxorz/Glass) y Glass Forever | Mitchel Cabuloy (mixxorz) y Nelson Abrantes (Rethz) | El motor del chat, adaptado. MIT: `Components/Chat/Glass/LICENSE` |
| [Bartender4](https://www.wowace.com/projects/bartender4/) | Hendrik "nevcairiel" Leppkes | Barras de acción: cambio de página por forma o vehículo, barra de mascota, botón extra y cómo ocultar las barras de Blizzard |
| MyCustomFrames | Gonkast | El addon anterior: valores secretos, nameplates, barras de lanzamiento, rueda de experiencia e iconos |

### Ideas y técnicas

| Addon | Autores | Qué |
|---|---|---|
| DynamicCam | mpstark y LudiusMaximus | La cámara dinámica |
| Sorted | Daft Vader | La idea de la bolsa en lista, sin su código ni su arte |
| Platynator, Plater y EllesmereUI | Sus autores | Técnicas de nameplates y de la barra de lanzamiento |
| Combat Mode | Su autor | El método para que tu marco siga al personaje |
| [ConsolePort](https://github.com/seblindfors/ConsolePort) | Sebastian Lindfors | La barra para mando usa su API pública |

### Librerías

| Librería | Autores |
|---|---|
| Ace3 y CallbackHandler | Equipo de Ace3 |
| LibStub | Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel y joshborke |
| LibActionButton y LibButtonGlow | Hendrik "nevcairiel" Leppkes |
| LibSharedMedia | Elkano |
| AceGUI-3.0-SharedMediaWidgets | Yssaril |
| LibEditMode | Adrian L Lange (p3lim) |
| LibEasing | Sobre las ecuaciones de Robert Penner y el trabajo de EmmanuelOga |
| lodash.wow | Daniel Moghimi y Mitchel Cabuloy |

Cada librería conserva su licencia en su carpeta o en su cabecera.
