# Changelog

## 3.2
- **Proc glow on the Cooldown Manager:** Overpower and Revenge now glow on EllesmereUI's Cooldown Manager icons while their proc is active, in any stance, like on the action bars.
- The glow color option applies to both the action bars and the Cooldown Manager.
- Overpower and Revenge are also recognised by their English names (English game client).

## 3.1
- **Cooldown Manager support:** abilities that need another stance are also tinted on EllesmereUI's Cooldown Manager icons, with the same colors as the action bars (blue, yellow by rage, not-enough-rage color).
- The tint is drawn on StanceTint's own layer over each icon, below the cooldown swipe and countdown; EllesmereUI's icons are never modified.
- New option **Tint the Cooldown Manager too** (on by default).

## 3.0
- **Standalone addon:** StanceTint no longer needs WeakAuras / ForeverAuras.
- Settings page inside the EllesmereUI panel (colors, desaturation, Tactical Mastery, warning threshold, proc glow) and `/stancetint` (`/stint`), `/stancetint on|off`.
- **Warrior only** option (on by default); turn it off to use it with druid, rogue or other classes with forms.
- Without WeakAuras, the proc glow uses LibCustomGlow if another addon loads it, or a simple built-in glow.
