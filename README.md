# StanceTint

> 🤖 **Este addon ha sido íntegramente _vibe-coded_** con [Claude Code](https://claude.com/claude-code). Tenlo en cuenta.
>
> 🤖 **This addon was entirely _vibe-coded_** with [Claude Code](https://claude.com/claude-code). Keep that in mind.

**[Español](#español) · [English](#english)**

---

## Español

Tiñe de **azul** en las barras de acción y en el **Cooldown Manager de EllesmereUI** las habilidades que **requieren otra actitud o forma**, para que veas de un vistazo qué puedes lanzar cambiando de actitud. Pensado para el guerrero en **WoW: Forever**, sin WeakAuras.

### Qué hace

| Situación | Cómo se ve |
|---|---|
| La habilidad requiere otra actitud | Azul (desaturada) |
| Requiere otra actitud, pero con **Maestría táctica** no perderías ira al cambiar | Normal, o con el color de falta de ira si no llega |
| Requiere otra actitud y al cambiar perderías poca ira | Amarillo |
| **Abrumar** / **Revancha** con el proc activo | Brillo alrededor, estés en la actitud que estés |
| Abrumar / Revancha sin proc | Gris normal (no se tiñen) |

- Funciona con los botones de **EllesmereUI** y, si su módulo de barras está desactivado, con los de **Blizzard** y **Dominos**.
- En el **Cooldown Manager** de EllesmereUI aplica el mismo tinte y el mismo brillo.
- Lo que tiñe vuelve a aplicarse cada vez que EllesmereUI repinta el icono (enfriamientos, alcance, ratón encima).

### Requisitos

- **[EllesmereUI](https://github.com/EllesmereGaming/EllesmereUI)** (obligatorio).

### Instalación

1. Descarga el addon desde CurseForge o desde las *releases* de GitHub.
2. Copia la carpeta `StanceTint` en la carpeta `Interface/AddOns/` de tu instalación de WoW: Forever.
3. Reinicia el juego.

Si venías del WeakAura **StanceTint**, desactívalo en ForeverAuras para que no tiñan los dos.

### Opciones

En el panel de EllesmereUI, sección **StanceTint**, o con **`/stancetint`**:

- **General:** activar, solo con guerrero (desactívalo para druida, pícaro y otras clases con formas), teñir también el Cooldown Manager, color, desaturar el icono, brillo de las reactivas y su color.
- **Ira:** tener en cuenta la Maestría táctica, ira que se conserva al cambiar (25 por defecto), color si no llega la ira, ira perdida para el aviso amarillo (10 por defecto) y su color.

### Comandos

- `/stancetint` o `/stint` — abre la sección en el panel de EllesmereUI.
- `/stancetint on` / `/stancetint off` — activa o desactiva el addon.
- `/stancetint debug` — escribe en el chat cuándo y por qué se activa una reactiva, y si llega el registro de combate.

### Cómo funciona y limitaciones

- Una habilidad «requiere otra actitud» si su tooltip tiene una línea roja con el nombre de una actitud (o las palabras *Actitud*, *Forma*, *Stance*, *Form*). El resultado se guarda por actitud y por hechizo, así que tras pasar una vez por cada actitud ya no se vuelve a leer ningún tooltip. En combate, lo que no esté guardado no se puede leer y se deja como está.
- Fuera de su actitud el juego no avisa del proc de Abrumar ni de Revancha, así que se detecta con los avisos de combate: tu objetivo esquiva **un ataque tuyo** (Abrumar) o tú esquivas, bloqueas o paras (Revancha). La ventana dura 5 segundos y se cierra al lanzar la habilidad o al cambiar de objetivo.
- Para saber que el ataque esquivado era tuyo se usa el registro de combate si el juego se lo da a los addons. Si no, yendo solo vale cualquier esquiva de tu objetivo; en grupo solo cuenta la que coincide con una habilidad tuya, así que ahí no se detectan las esquivas de tus golpes automáticos. `/stancetint debug` dice qué se está usando.
- En el Cooldown Manager el tinte va en una capa propia encima de cada icono, por debajo del barrido y del contador del enfriamiento: EllesmereUI no deja modificar sus iconos. Esa capa es **cuadrada**: con iconos redondos u otras formas se verá un cuadrado encima.
- En el Cooldown Manager la comprobación usa el tooltip del hechizo, no el del botón.
- Si el juego también marca el proc, el brillo de EllesmereUI y el de StanceTint pueden salir a la vez.

---

## English

Tints **blue**, on the action bars and on **EllesmereUI's Cooldown Manager**, the abilities that **require another stance or form**, so you can see at a glance what you could cast by switching stance. Made for warriors on **WoW: Forever**, no WeakAuras needed.

### What it does

| Situation | How it looks |
|---|---|
| The ability requires another stance | Blue (desaturated) |
| Requires another stance, but with **Tactical Mastery** you wouldn't lose rage by switching | Normal, or the not-enough-rage color if you can't afford it |
| Requires another stance and you'd lose a little rage by switching | Yellow |
| **Overpower** / **Revenge** with their proc active | Glow around it, in any stance |
| Overpower / Revenge without a proc | Regular grey (not tinted) |

- Works with **EllesmereUI**'s buttons and, if its action bars module is off, with **Blizzard** and **Dominos** buttons.
- Applies the same tint and glow on EllesmereUI's **Cooldown Manager**.
- The tint is reapplied whenever EllesmereUI repaints the icon (cooldowns, range, mouseover).

### Requirements

- **[EllesmereUI](https://github.com/EllesmereGaming/EllesmereUI)** (required).

### Installation

1. Download from CurseForge or from the GitHub releases.
2. Copy the `StanceTint` folder into the `Interface/AddOns/` folder of your WoW: Forever install.
3. Restart the game.

If you used the **StanceTint** WeakAura, disable it in ForeverAuras so they don't both tint.

### Options

In the EllesmereUI panel, **StanceTint** section, or with **`/stancetint`**:

- **General:** enable, warrior only (turn it off for druid, rogue and other classes with forms), tint the Cooldown Manager too, color, desaturate the icon, reactive ability glow and its color.
- **Ira (rage):** take Tactical Mastery into account, rage kept when switching (25 by default), not-enough-rage color, rage lost for the yellow warning (10 by default) and its color.

The settings page is in Spanish.

### Commands

- `/stancetint` or `/stint` — opens the section in the EllesmereUI panel.
- `/stancetint on` / `/stancetint off` — enables or disables the addon.
- `/stancetint debug` — prints when and why a reactive ability becomes available, and whether the combat log reaches the addon.

### How it works & limitations

- An ability "requires another stance" if its tooltip has a red line with a stance name (or the words *Actitud*, *Forma*, *Stance*, *Form*). The result is cached per stance and per spell, so once you've been in every stance no tooltip is read again. In combat, anything not cached can't be read and is left as is.
- Outside its stance the game doesn't flag the Overpower or Revenge proc, so it's detected from combat feedback: your target dodges **one of your attacks** (Overpower), or you dodge, block or parry (Revenge). The window lasts 5 seconds and closes when you cast the ability or change target.
- To know the dodged attack was yours, the combat log is used if the game gives it to addons. Otherwise, solo, any dodge of your target counts; in a group only one matching one of your abilities does, so dodges of your auto attacks aren't detected there. `/stancetint debug` tells you which is in use.
- On the Cooldown Manager the tint is drawn on StanceTint's own layer over each icon, below the cooldown swipe and countdown: EllesmereUI doesn't allow modifying its icons. That layer is **square**: with round or other icon shapes you'll see a square on top.
- On the Cooldown Manager the check uses the spell's tooltip, not the button's.
- If the game also flags the proc, EllesmereUI's glow and StanceTint's can show at the same time.
