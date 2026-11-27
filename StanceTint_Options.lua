-- StanceTint: página de ajustes dentro del panel de EllesmereUI
local ADDON, ns = ...
local f = ns.f

local function DB() return f.db or ns.DEFAULTS end
local function Changed() f:ApplySettings() end

-- Getter/setter de un ajuste simple
local function Get(key) return function() return DB()[key] end end
local function Set(key) return function(v) DB()[key] = v; Changed() end end

-- Getter/setter de un color guardado como { r, g, b }
local function GetColor(key)
  return function()
    local c = DB()[key]
    return c[1], c[2], c[3], 1
  end
end
local function SetColor(key)
  return function(r, g, b)
    DB()[key] = { r, g, b }
    Changed()
  end
end

local function BuildGeneral(parent, y)
  local W = EllesmereUI.Widgets
  local _, h
  _, h = W:SectionHeader(parent, "STANCETINT", y); y = y - h
  _, h = W:Toggle(parent, "Activar StanceTint", y, Get("enabled"), Set("enabled"),
    "Tiñe en tus barras las habilidades que requieren otra actitud o forma."); y = y - h
  _, h = W:Toggle(parent, "Solo con guerrero", y, Get("onlyWarrior"), Set("onlyWarrior"),
    "Desactívalo para usarlo también con druida, pícaro u otras clases con formas."); y = y - h
  _, h = W:Toggle(parent, "Teñir también el Cooldown Manager", y, Get("cdm"), Set("cdm"),
    "Aplica el mismo tinte a los iconos de las barras del Cooldown Manager de EllesmereUI."); y = y - h

  _, h = W:SectionHeader(parent, "COLOR", y); y = y - h
  _, h = W:ColorPicker(parent, "Color de otra actitud", y, GetColor("color"), SetColor("color")); y = y - h
  _, h = W:Toggle(parent, "Desaturar el icono antes de teñir", y, Get("desaturate"), Set("desaturate"),
    "Quita el color original del icono para que el tinte salga más intenso y uniforme."); y = y - h

  _, h = W:SectionHeader(parent, "BRILLO DE REACTIVAS", y); y = y - h
  _, h = W:Toggle(parent, "Brillo en Abrumar y Revancha con proc", y, Get("glow"), Set("glow"),
    "Brillo alrededor de la habilidad mientras su proc está activo, estés o no en su actitud, en las barras y en el Cooldown Manager."); y = y - h
  _, h = W:Toggle(parent, "Color de brillo propio", y, Get("glowCustom"), Set("glowCustom"),
    "Desactivado usa el dorado de Blizzard."); y = y - h
  _, h = W:ColorPicker(parent, "Color del brillo", y, GetColor("glowColor"), SetColor("glowColor")); y = y - h
  return math.abs(y)
end

local function BuildRage(parent, y)
  local W = EllesmereUI.Widgets
  local _, h
  _, h = W:SectionHeader(parent, "MAESTRIA TACTICA", y); y = y - h
  _, h = W:Toggle(parent, "Tener en cuenta la ira al cambiar de actitud", y, Get("freeSwitch"), Set("freeSwitch"),
    "Con poca ira cambiar de actitud no la hace perder: esas habilidades se muestran como disponibles."); y = y - h
  _, h = W:Slider(parent, "Ira que se conserva al cambiar", y, 0, 100, 1, Get("freeRage"), Set("freeRage"),
    "Ira máxima con la que te quedas tras cambiar de actitud (Maestría táctica)."); y = y - h
  _, h = W:ColorPicker(parent, "Color si no llega la ira", y, GetColor("noManaColor"), SetColor("noManaColor")); y = y - h

  _, h = W:SectionHeader(parent, "AVISO DE PERDIDA", y); y = y - h
  _, h = W:Slider(parent, "Ira perdida para aviso amarillo", y, 0, 50, 1, Get("yellowLoss"), Set("yellowLoss"),
    "Si al cambiar perderías esta ira o menos, sale en amarillo. 0 lo desactiva."); y = y - h
  _, h = W:ColorPicker(parent, "Color de aviso", y, GetColor("yellowColor"), SetColor("yellowColor")); y = y - h
  return math.abs(y)
end

if EllesmereUI and EllesmereUI.RegisterPlugin then
  EllesmereUI.RegisterPlugin(ADDON, {
    label = "StanceTint",
    modules = {
      {
        key = "General",
        title = "StanceTint",
        description = "Tiñe las habilidades que requieren otra actitud o forma.",
        pages = { "General", "Ira" },
        buildPage = function(pageName, parent, yOffset)
          if pageName == "Ira" then return BuildRage(parent, yOffset) end
          return BuildGeneral(parent, yOffset)
        end,
        onReset = function()
          f:ResetDB()
          if EllesmereUI.RefreshPage then EllesmereUI:RefreshPage(true) end
        end,
      },
    },
  })
end

SLASH_STANCETINT1 = "/stancetint"
SLASH_STANCETINT2 = "/stint"
SlashCmdList.STANCETINT = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "debug" then
    f.debug = not f.debug
    print("|cff3399ffStanceTint|r depuración " .. (f.debug and "activada" or "desactivada")
      .. " | registro de combate: " .. (f.cleu and "sí llega" or "no ha llegado nada (se usa la alternativa)"))
  elseif msg == "on" or msg == "off" then
    DB().enabled = (msg == "on")
    Changed()
    print("|cff3399ffStanceTint|r " .. (DB().enabled and "activado" or "desactivado"))
  elseif EllesmereUI and EllesmereUI.OpenPlugin and EllesmereUI.OpenPlugin(ADDON) then
    return
  else
    print("|cff3399ffStanceTint|r /stancetint on | off | debug  (el panel no se abre en combate)")
  end
end
