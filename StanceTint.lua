-- StanceTint: tiñe las habilidades que requieren otra actitud/forma.
-- v3: addon independiente (sin WeakAuras/ForeverAuras), pensado para las
-- barras de EllesmereUI (botones EABButton<hueco>). Ajustes en StanceTintDB,
-- editables desde el panel de EllesmereUI (sección StanceTint) o /stancetint.
local ADDON, ns = ...

local f = CreateFrame("Frame", "StanceTintFrame")
ns.f = f
StanceTint = f

-------------------------------------------------------------------------------
--  Ajustes por defecto (se copian a StanceTintDB la primera vez)
-------------------------------------------------------------------------------
ns.DEFAULTS = {
  enabled = true,
  -- Solo en guerrero (el WeakAura original solo cargaba en guerrero)
  onlyWarrior = true,
  -- Color para habilidades de otra actitud/forma (R, G, B entre 0 y 1)
  color = { 0.1, 0.4, 1.0 },
  -- Quitar el color original del icono antes de teñir (azul más intenso y uniforme)
  desaturate = true,
  -- Teñir también los iconos del Cooldown Manager de EllesmereUI
  cdm = true,
  -- Maestría táctica (guerrero): con esta ira o menos, cambiar de actitud no
  -- hace perder ira, así que esas habilidades se muestran como si estuvieras
  -- en la actitud correcta.
  freeSwitch = true,
  freeRage = 25,
  -- Color si se mostraría como disponible pero no llega la ira (el de Blizzard)
  noManaColor = { 0.5, 0.5, 1.0 },
  -- Si al cambiar de actitud perderías esta ira o menos, se muestra en amarillo
  yellowLoss = 10,
  yellowColor = { 1.0, 0.85, 0.0 },
  -- Brillo alrededor de Abrumar/Revancha mientras el proc está activo
  glow = true,
  glowCustom = false,               -- false = dorado de Blizzard
  glowColor = { 1.0, 0.3, 0.1 },
}

-- Habilidades reactivas (necesitan un proc): solo se tiñen si al cambiar de
-- actitud se podrían lanzar ya. Si no hay proc se dejan con el gris normal.
-- Fuera de su actitud el juego no avisa del proc, así que se detecta con los
-- avisos de combate (UNIT_COMBAT):
--   unit = quién esquiva/bloquea/para ("target" = tu objetivo, "player" = tú)
--   what = qué resultados activan el proc
--   time = segundos que dura la ventana para lanzarla
--   mine = el ataque esquivado tiene que ser tuyo (no de un compañero)
-- Nombres tal como salen en el juego.
f.reactive = {
  ["Abrumar"]  = { unit = "target", what = { DODGE = true }, time = 5, mine = true },
  ["Revancha"] = { unit = "player", what = { BLOCK = true, DODGE = true, PARRY = true }, time = 5 },
  -- cliente en inglés
  ["Overpower"] = { unit = "target", what = { DODGE = true }, time = 5, mine = true },
  ["Revenge"]   = { unit = "player", what = { BLOCK = true, DODGE = true, PARRY = true }, time = 5 },
}

-- Tiempo que se espera tras cambiar de actitud antes de fiarse del tooltip
-- (el juego tarda un poco en actualizarlo). Lo leído antes no se guarda en caché.
f.settle = 0.2

f.prefixes = {
  -- EllesmereUI crea sus propios botones: EABButton<hueco> (1-180)
  "EABButton",
  -- Por si el módulo de barras de EllesmereUI está desactivado
  "ActionButton",
  "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
  "MultiBarRightButton", "MultiBarLeftButton",
  "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
  "DominosActionButton",
}
-- Botones cuyo hueco se lee del atributo "action" antes que de btn.action
-- (EllesmereUI cambia el atributo al paginar por actitud y btn.action puede
-- ser un valor secreto o ir con retraso)
f.attrFirstPrefixes = { "EABButton" }

-- Palabras que identifican un requisito de actitud/forma aunque esa actitud
-- aún no se haya aprendido (p. ej. "Necesita Actitud rabiosa" sin tenerla)
f.keywords = { "Actitud", "Forma", "Stance", "Form" }
-- Palabras con las que el tooltip indica el coste en ira ("10 Ira")
f.rageWords = { "Ira", "Rage" }

f.attrFirst = {}    -- boton -> true
f.stances = {}
f.buttons = {}      -- boton -> true (enganchado)
f.icons = {}        -- icono -> boton
f.state = {}        -- boton -> "wrong" | "rage"
f.cost = {}         -- boton -> coste en ira de su habilidad
f.procs = {}        -- spellID -> true mientras Blizzard lo marca con brillo
f.procUntil = {}    -- nombre -> GetTime() hasta el que vale el proc
f.glowFrames = {}   -- boton -> marco hijo donde se dibuja el brillo
f.glowing = {}      -- boton -> true si está brillando
f.spellNames = {}   -- spellID -> nombre (caché)
f.curves = {}       -- curvas de color segun la ira, por coste
f.costCache = {}    -- spellID -> coste en ira (solo valores leídos de verdad)
-- Caché de "requiere otra actitud": [forma][clave de accion] = true/false
-- Clave: "s<spellID>" para hechizos (no cambia nunca), "x<slot>" para macros/objetos
f.wcache = {}
f.stableAt = 0
f.numForms = 0
f.active = false

local isSecret = issecretvalue or function() return false end
local RAGE = (Enum and Enum.PowerType and Enum.PowerType.Rage) or 1

local function SpellName(id)
  if type(id) ~= "number" then return end
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

-------------------------------------------------------------------------------
--  Ajustes
-------------------------------------------------------------------------------
local function CopyValue(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = x end
  return t
end

function f:LoadDB()
  StanceTintDB = type(StanceTintDB) == "table" and StanceTintDB or {}
  local db = StanceTintDB
  for k, v in pairs(ns.DEFAULTS) do
    if db[k] == nil or type(db[k]) ~= type(v) then db[k] = CopyValue(v) end
  end
  self.db = db
end

function f:ResetDB()
  wipe(StanceTintDB)
  self:LoadDB()
  self:ApplySettings()
end

-- Copia los ajustes al motor y repinta
function f:ApplySettings()
  local db = self.db
  if not db then return end
  self.color = db.color
  self.desaturate = db.desaturate
  self.freeSwitch = db.freeSwitch
  self.freeRage = db.freeRage
  self.noManaColor = db.noManaColor
  self.yellowLoss = db.yellowLoss
  self.yellowColor = db.yellowColor
  self.glow = db.glow
  if db.glowCustom then
    local c = db.glowColor
    self.glowColor = { c[1], c[2], c[3], 1 }
  else
    self.glowColor = nil
  end
  -- los colores y umbrales van dentro de las curvas: se rehacen
  wipe(self.curves)
  -- el color de los brillos encendidos se aplica al volver a encenderlos
  self:StopAllGlows()
  self:UpdateActive()
  self:Schedule("tint")
end

-- ¿Debe funcionar ahora? (activado, clase permitida y con actitudes/formas)
function f:UpdateActive()
  local db = self.db
  self.active = db and db.enabled and (self.numForms or 0) > 0
    and (not db.onlyWarrior or self.isWarrior) and true or false
end

-------------------------------------------------------------------------------
--  Actitudes y tooltips
-------------------------------------------------------------------------------
function f:BuildStances()
  wipe(self.stances)
  local n = GetNumShapeshiftForms() or 0
  if isSecret(n) then n = 0 end
  self.numForms = n
  for i = 1, n do
    -- antiguos: icono, nombre, activa, lanzable | modernos: icono, activa, lanzable, spellID
    local _, a, _, b = GetShapeshiftFormInfo(i)
    local name = type(a) == "string" and a or SpellName(b)
    if name and not isSecret(name) then self.stances[#self.stances + 1] = name end
  end
  local _, class = UnitClass("player")
  self.isWarrior = class == "WARRIOR"
  self:UpdateActive()
end

local function IsRed(r, g, b)
  if isSecret(r) or isSecret(g) or isSecret(b) then return false end
  return r and r > 0.9 and g < 0.3 and b < 0.3
end

function f:LineMatches(text)
  if not text or isSecret(text) then return false end
  for _, name in ipairs(self.stances) do
    if text:find(name, 1, true) then return true end
  end
  for _, word in ipairs(self.keywords) do
    if text:find(word, 1, true) then return true end
  end
  return false
end

-- true = linea roja de actitud, false = no, nil = dato secreto (no se puede leer)
function f:CheckLine(color, text)
  if color == nil then return false end
  if isSecret(color) or isSecret(text) then return nil end
  if IsRed(color.r, color.g, color.b) and self:LineMatches(text) then return true end
  return false
end

-- Líneas de un tooltip de la API moderna: true / false, o nil si están ocultas
function f:ScanData(data)
  if not data or isSecret(data) then return nil end
  local lines = data.lines
  if not lines or isSecret(lines) then return nil end
  local unknown = false
  for i = 2, #lines do
    local line = lines[i]
    if isSecret(line) then
      unknown = true
    else
      local r = self:CheckLine(line.leftColor, line.leftText)
      if r then return true elseif r == nil then unknown = true end
      r = self:CheckLine(line.rightColor, line.rightText)
      if r then return true elseif r == nil then unknown = true end
    end
  end
  if unknown then return nil end
  return false
end

-- Tooltip de un hueco de barra. true / false, o nil si el juego lo oculta (combate)
function f:ScanTooltip(slot)
  if C_TooltipInfo and C_TooltipInfo.GetAction then
    return self:ScanData(C_TooltipInfo.GetAction(slot))
  end
  return self:ScanOldTip("SetAction", slot)
end

-- Tooltip de un hechizo (para el Cooldown Manager, que no usa huecos de barra)
function f:ScanSpellTooltip(id)
  if C_TooltipInfo and C_TooltipInfo.GetSpellByID then
    return self:ScanData(C_TooltipInfo.GetSpellByID(id))
  end
  return self:ScanOldTip("SetSpellByID", id)
end

-- API antigua: tooltip oculto
function f:ScanOldTip(method, arg)
  self.tip = self.tip or CreateFrame("GameTooltip", "StanceTintTip", nil, "GameTooltipTemplate")
  local tip = self.tip
  if type(tip[method]) ~= "function" then return false end
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip[method](tip, arg)
  local found = false
  for i = 2, tip:NumLines() do
    local fs = _G["StanceTintTipTextLeft" .. i]
    if fs then
      local r, g, b = fs:GetTextColor()
      if IsRed(r, g, b) and self:LineMatches(fs:GetText()) then
        found = true
        break
      end
    end
    local fr = _G["StanceTintTipTextRight" .. i]
    if fr and fr:IsShown() then
      local r, g, b = fr:GetTextColor()
      if IsRed(r, g, b) and self:LineMatches(fr:GetText()) then
        found = true
        break
      end
    end
  end
  tip:Hide()
  return found
end

local function CurrentForm()
  local form = GetShapeshiftForm()
  if form == nil or isSecret(form) then return nil end
  return form
end

local function ActionKey(slot)
  local kind, id = GetActionInfo(slot)
  if kind == nil or isSecret(kind) or isSecret(id) then return nil end
  if kind == "spell" and type(id) == "number" then return "s" .. id end
  return "x" .. slot
end

-- Requiere otra actitud. Se cachea por forma actual + hechizo (positivos y negativos),
-- así que tras visitar cada actitud una vez ya no se vuelve a leer ningún tooltip.
function f:WrongStance(slot)
  if #self.stances == 0 then return false end
  local form, key = CurrentForm(), ActionKey(slot)
  local bucket
  if form and key then
    bucket = self.wcache[form]
    if not bucket then
      bucket = {}
      self.wcache[form] = bucket
    end
    local v = bucket[key]
    if v ~= nil then return v end
  end
  local wrong = self:ScanTooltip(slot)
  -- solo se guarda lo leído con el tooltip ya estable y si se pudo leer
  if bucket and wrong ~= nil and GetTime() >= self.stableAt then
    bucket[key] = wrong
  end
  return wrong
end

-- Igual, pero para un hechizo suelto. Comparte la caché con las barras
-- (misma clave "s<spellID>"), así que lo leído en un sitio vale para el otro.
function f:WrongStanceSpell(id)
  if #self.stances == 0 then return false end
  local form, key = CurrentForm(), "s" .. id
  local bucket
  if form then
    bucket = self.wcache[form]
    if not bucket then
      bucket = {}
      self.wcache[form] = bucket
    end
    local v = bucket[key]
    if v ~= nil then return v end
  end
  local wrong = self:ScanSpellTooltip(id)
  if bucket and wrong ~= nil and GetTime() >= self.stableAt then
    bucket[key] = wrong
  end
  return wrong
end

-- Olvida macros/objetos (por hueco). slot nil o 0 = todos
function f:ForgetSlots(slot)
  local one = (type(slot) == "number" and slot > 0) and ("x" .. slot) or nil
  for _, bucket in pairs(self.wcache) do
    if one then
      bucket[one] = nil
    else
      for k in pairs(bucket) do
        if k:sub(1, 1) == "x" then bucket[k] = nil end
      end
    end
  end
end

-------------------------------------------------------------------------------
--  Ira
-------------------------------------------------------------------------------
f.hasCurves = C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType
  and UnitPowerPercent and true or false

-- Ira actual del jugador, o nil si el juego la oculta
function f:CurrentRage()
  local rage = UnitPower("player", RAGE)
  if rage == nil or isSecret(rage) then return nil end
  return rage
end

-- Coste leído de la API (nil si no se puede saber)
local function CostFromAPI(id)
  local getCost = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
  if not getCost then return nil end
  local costs = getCost(id)
  if costs == nil or isSecret(costs) then return nil end
  for _, c in ipairs(costs) do
    if isSecret(c) then return nil end
    local t = c.type
    if isSecret(t) then return nil end
    if t == RAGE or c.name == "RAGE" then
      local v = c.cost or c.minCost
      if v == nil or isSecret(v) then return nil end
      return v
    end
  end
  return 0
end

-- Coste leído del tooltip ("10 Ira"); nil si no aparece o está oculto
function f:CostFromTooltip(slot)
  if not (C_TooltipInfo and C_TooltipInfo.GetAction) then return nil end
  return self:CostFromData(C_TooltipInfo.GetAction(slot))
end

function f:CostFromSpellTooltip(id)
  if not (C_TooltipInfo and C_TooltipInfo.GetSpellByID) then return nil end
  return self:CostFromData(C_TooltipInfo.GetSpellByID(id))
end

function f:CostFromData(data)
  if not data or isSecret(data) then return nil end
  local lines = data.lines
  if not lines or isSecret(lines) then return nil end
  for i = 2, math.min(#lines, 4) do
    local line = lines[i]
    if isSecret(line) then return nil end
    for _, field in ipairs({ "leftText", "rightText" }) do
      local text = line[field]
      if text ~= nil then
        if isSecret(text) then return nil end
        for _, word in ipairs(self.rageWords) do
          local n = text:match("^%s*(%d+)%s+" .. word)
          if n then return tonumber(n) end
        end
      end
    end
  end
  return 0
end

-- Coste en ira de la accion: 0 si no gasta ira, nil si no se puede saber.
-- Se guarda por hechizo: una vez leído, sirve también en combate.
function f:RageCost(slot)
  local kind, id = GetActionInfo(slot)
  if isSecret(kind) or isSecret(id) then return nil end
  if type(id) ~= "number" then return nil end
  if kind ~= "spell" then
    -- macros/objetos: solo el tooltip
    return self:CostFromTooltip(slot)
  end
  local cached = self.costCache[id]
  if cached then return cached end
  return self:SpellRageCost(id, self:CostFromTooltip(slot))
end

-- Coste en ira de un hechizo. tipCost = lo leído del tooltip (si ya se tiene)
function f:SpellRageCost(id, tipCost)
  local cached = self.costCache[id]
  if cached then return cached end
  local apiCost = CostFromAPI(id)
  if tipCost == nil then tipCost = self:CostFromSpellTooltip(id) end
  -- nos quedamos con el mayor de los que se hayan podido leer
  local cost
  if apiCost and tipCost then cost = math.max(apiCost, tipCost)
  else cost = apiCost or tipCost end
  if cost ~= nil and tipCost ~= nil then self.costCache[id] = cost end
  return cost
end

-------------------------------------------------------------------------------
--  Botones
-------------------------------------------------------------------------------
local function AttrSlot(btn)
  if not btn.GetAttribute then return end
  local a = btn:GetAttribute("action")
  if a == nil or isSecret(a) then return end
  return tonumber(a)
end

local function GetSlot(btn)
  local slot
  if f.attrFirst[btn] then
    slot = AttrSlot(btn)
    if slot == nil then
      slot = btn.action
    end
  else
    slot = btn.action
    if type(slot) ~= "number" or isSecret(slot) then
      slot = AttrSlot(btn)
    end
  end
  if type(slot) ~= "number" or isSecret(slot) then return end
  return slot
end

local function GetIcon(btn)
  return btn.icon or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "Icon"])
end

-- Nombre del hechizo con caché
function f:NameOf(id)
  local name = self.spellNames[id]
  if name == nil then
    name = SpellName(id)
    if name == nil or isSecret(name) then return nil end
    self.spellNames[id] = name
  end
  return name
end

-- ¿Tiene el proc activo? true / false, o nil si el juego no deja saberlo
function f:ProcActive(id, name)
  local untilT = name and self.procUntil[name]
  if untilT and GetTime() < untilT then return true end
  if self.procs[id] then return true end
  local overlay = C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed
  if overlay then
    local o = overlay(id)
    if isSecret(o) then return nil end
    if o then return true end
  end
  local isUsable = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
  if isUsable then
    local u, nm = isUsable(id)
    if isSecret(u) or isSecret(nm) then return nil end
    if u or nm then return true end
  end
  return false
end

-- Para las reactivas: ¿se podría lanzar al cambiar de actitud?
-- true para el resto de habilidades
function f:ReactiveReady(slot)
  local kind, id = GetActionInfo(slot)
  if isSecret(kind) or isSecret(id) then return nil end
  if type(id) ~= "number" then return true end
  local name = self:NameOf(id)
  if not name or not self.reactive[name] then return true end
  return self:ProcActive(id, name)
end

-- "wrong" = requiere otra actitud (azul)
-- "rage"  = requiere otra actitud, el color depende de la ira (Maestría táctica)
-- false   = no tocar
-- nil     = no se puede saber (valor secreto); se deja como esta
function f:Evaluate(btn)
  if not self.active then return false end
  local slot = GetSlot(btn)
  if not slot then return false end
  local has = HasAction(slot)
  if isSecret(has) then return nil end
  if not has then return false end
  local usable, noMana = IsUsableAction(slot)
  if isSecret(usable) or isSecret(noMana) then return nil end
  if usable or noMana then return false end
  local wrong = self:WrongStance(slot)
  if not wrong then return wrong end
  -- Abrumar, Revancha...: sin proc no se tiñen (gris normal)
  local ready = self:ReactiveReady(slot)
  if ready == nil then return nil end
  if not ready then return false end
  if self.freeSwitch and self.isWarrior then
    -- si no se sabe el coste, mejor no marcarla como disponible
    local cost = self:RageCost(slot)
    if cost == nil then return false end
    return "rage", cost
  end
  return "wrong"
end

-- Lo mismo para un hechizo del Cooldown Manager (sin hueco de barra)
function f:EvaluateSpell(id)
  if not self.active then return false end
  local isUsable = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
  if not isUsable then return false end
  local usable, noMana = isUsable(id)
  if isSecret(usable) or isSecret(noMana) then return nil end
  if usable or noMana then return false end
  local wrong = self:WrongStanceSpell(id)
  if not wrong then return wrong end
  local name = self:NameOf(id)
  if name and self.reactive[name] then
    local ready = self:ProcActive(id, name)
    if ready == nil then return nil end
    if not ready then return false end
  end
  if self.freeSwitch and self.isWarrior then
    local cost = self:SpellRageCost(id)
    if cost == nil then return false end
    return "rage", cost
  end
  return "wrong"
end

-- Tramos de color segun la ira (x = ira / ira maxima):
--   ira < coste                        -> color de falta de ira
--   coste <= ira <= umbral             -> normal (no pierdes ira)
--   umbral < ira <= umbral + yellowLoss -> amarillo (pierdes poca ira)
--   ira > umbral + yellowLoss          -> azul (pierdes mas)
function f:RagePoints(cost, maxRage)
  local function x(v) return math.min(math.max(v / maxRage, 0), 1) end
  local white, nm, blue, yellow = {1, 1, 1}, self.noManaColor, self.color, self.yellowColor
  local blueDesat = self.desaturate and 1 or 0
  -- Al cambiar de actitud te quedas con como mucho freeRage de ira: si cuesta más,
  -- tras el cambio nunca llegarías, así que siempre color de falta de ira
  if cost > self.freeRage then
    return { {0, nm, 0}, {1, nm, 0} }
  end
  local pts = {}
  if cost > 0 then
    pts[#pts + 1] = {0, nm, 0}
    pts[#pts + 1] = {x(cost - 0.5), white, 0}
  else
    pts[#pts + 1] = {0, white, 0}
  end
  if self.yellowLoss and self.yellowLoss > 0 then
    pts[#pts + 1] = {x(self.freeRage + 0.5), yellow, blueDesat}
    pts[#pts + 1] = {x(self.freeRage + self.yellowLoss + 0.5), blue, blueDesat}
  else
    pts[#pts + 1] = {x(self.freeRage + 0.5), blue, blueDesat}
  end
  pts[#pts + 1] = {1, blue, blueDesat}
  return pts
end

-- Cuatro curvas numericas (R, G, B, desaturacion) para un coste dado.
-- La clave se calcula antes de construir nada: si ya existe, no se crea basura.
function f:GetCurves(cost)
  local maxRage = UnitPowerMax("player", RAGE)
  if maxRage == nil or isSecret(maxRage) or maxRage <= 0 then maxRage = 100 end
  local key = cost .. ":" .. maxRage .. ":" .. self.freeRage .. ":" .. (self.yellowLoss or 0)
  local set = self.curves[key]
  if set then return set end
  local pts = self:RagePoints(cost, maxRage)
  set = {}
  for comp = 1, 4 do
    local curve = C_CurveUtil.CreateCurve()
    curve:SetType(Enum.LuaCurveType.Step)
    for _, p in ipairs(pts) do
      curve:AddPoint(p[1], comp == 4 and p[3] or p[2][comp])
    end
    set[comp] = curve
  end
  self.curves[key] = set
  return set
end

-- Pinta segun la ira. Con curvas, el juego evalua la ira (aunque sea secreta)
-- y el addon nunca llega a ver el numero.
function f:ApplyRage(icon, cost)
  if self.hasCurves then
    local set = self:GetCurves(cost)
    local r = UnitPowerPercent("player", RAGE, false, set[1])
    local g = UnitPowerPercent("player", RAGE, false, set[2])
    local b = UnitPowerPercent("player", RAGE, false, set[3])
    local d = UnitPowerPercent("player", RAGE, false, set[4])
    if icon.SetDesaturation then
      icon:SetDesaturation(d)
    end
    icon:SetVertexColor(r, g, b)
    return
  end
  -- Sin curvas: comparar a mano si la ira se puede leer
  local rage = self:CurrentRage()
  local c
  if rage ~= nil and math.min(rage, self.freeRage) < cost then
    -- tras cambiar de actitud no llegaría la ira
    icon:SetDesaturated(false)
    c = self.noManaColor
  elseif rage == nil or rage > self.freeRage + (self.yellowLoss or 0) then
    if self.desaturate then icon:SetDesaturated(true) end
    c = self.color
  elseif rage > self.freeRage then
    if self.desaturate then icon:SetDesaturated(true) end
    c = self.yellowColor
  else
    icon:SetDesaturated(false)
    c = rage >= cost and {1, 1, 1} or self.noManaColor
  end
  icon:SetVertexColor(c[1], c[2], c[3])
end

function f:Apply(icon, state, cost)
  self.painting = true
  if state == "wrong" then
    if self.desaturate then icon:SetDesaturated(true) end
    icon:SetVertexColor(self.color[1], self.color[2], self.color[3])
  elseif state == "rage" then
    self:ApplyRage(icon, cost or 0)
  end
  self.painting = false
end

-- Si alguien (EllesmereUI, Blizzard...) repinta el icono, volvemos a aplicar nuestro estado
local function OnIconColored(icon)
  if f.painting then return end
  local btn = f.icons[icon]
  local state = btn and f.state[btn]
  if state then f:Apply(icon, state, f.cost[btn]) end
end

function f:HookIcon(btn)
  local icon = GetIcon(btn)
  if not icon or self.icons[icon] then return icon end
  self.icons[icon] = btn
  hooksecurefunc(icon, "SetVertexColor", OnIconColored)
  hooksecurefunc(icon, "SetDesaturated", OnIconColored)
  -- EllesmereUI quita la desaturación con SetDesaturation(0) (enfriamientos, hover)
  if type(icon.SetDesaturation) == "function" then
    hooksecurefunc(icon, "SetDesaturation", OnIconColored)
  end
  if type(icon.SetVertexColorFromBoolean) == "function" then
    hooksecurefunc(icon, "SetVertexColorFromBoolean", OnIconColored)
  end
  return icon
end

-- Devuelve el botón a su color normal
function f:Release(btn, icon)
  self.state[btn] = nil
  self.cost[btn] = nil
  self.painting = true
  icon:SetDesaturated(false)
  self.painting = false
  if type(btn.UpdateUsable) == "function" then
    btn:UpdateUsable()
  else
    icon:SetVertexColor(1, 1, 1)
  end
end

function f:Tint(btn)
  if not btn then return end
  self:UpdateGlow(btn)
  local icon = self:HookIcon(btn)
  if not icon then return end
  local state, cost = self:Evaluate(btn)
  if state == nil then return end
  if state then
    self.state[btn] = state
    self.cost[btn] = cost
    self:Apply(icon, state, cost)
  elseif self.state[btn] then
    self:Release(btn, icon)
  end
end

-------------------------------------------------------------------------------
--  Brillo de procs
-------------------------------------------------------------------------------
-- Si hay alguna librería de brillos cargada por otro addon se usa; si no, un
-- brillo propio sencillo
local function GetLCG()
  if not LibStub then return nil end
  return LibStub("LibCustomGlow-1.0", true) or LibStub("LibCustomGlow-1.0-foreverauras", true)
end

-- ¿Este botón es una reactiva con el proc activo?
function f:WantsGlow(btn)
  if not (self.active and self.glow) then return false end
  local slot = GetSlot(btn)
  if not slot then return false end
  local has = HasAction(slot)
  if isSecret(has) or not has then return false end
  local kind, id = GetActionInfo(slot)
  if isSecret(kind) or isSecret(id) or type(id) ~= "number" then return false end
  local name = self:NameOf(id)
  if not name or not self.reactive[name] then return false end
  return self:ProcActive(id, name) == true
end

-- Marco propio encima del botón (no se toca el botón de EllesmereUI)
function f:GlowFrame(btn)
  local g = self.glowFrames[btn]
  if not g then
    g = CreateFrame("Frame", nil, btn)
    g:SetAllPoints(btn)
    g:SetFrameLevel(btn:GetFrameLevel() + 5)
    self.glowFrames[btn] = g
  end
  return g
end

-- Brillo sencillo por si no hay librería de brillos
function f:SimpleGlow(g, on)
  if not g.stTex then
    local t = g:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    t:SetBlendMode("ADD")
    t:SetPoint("CENTER")
    local ag = t:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.3)
    a:SetDuration(0.5)
    g.stTex, g.stAnim = t, ag
  end
  if on then
    local w, h = g:GetSize()
    g.stTex:SetSize((w > 0 and w or 36) * 1.8, (h > 0 and h or 36) * 1.8)
    local c = self.glowColor or { 1, 0.85, 0.2, 1 }
    g.stTex:SetVertexColor(c[1], c[2], c[3])
    g.stTex:Show()
    g.stAnim:Play()
  else
    g.stAnim:Stop()
    g.stTex:Hide()
  end
end

-- Enciende o apaga el brillo en uno de nuestros marcos
function f:GlowOn(g, on)
  local LCG = GetLCG()
  if on then
    if LCG then LCG.ButtonGlow_Start(g, self.glowColor) else self:SimpleGlow(g, true) end
  else
    if LCG then LCG.ButtonGlow_Stop(g) end
    if g.stTex then self:SimpleGlow(g, false) end
  end
end

function f:SetGlow(btn, on)
  self:GlowOn(self:GlowFrame(btn), on)
  self.glowing[btn] = on and true or nil
end

function f:UpdateGlow(btn)
  local want = self:WantsGlow(btn)
  if want == (self.glowing[btn] or false) then return end
  self:SetGlow(btn, want)
end

function f:StopAllGlows()
  for btn in pairs(self.glowing) do self:SetGlow(btn, false) end
  if self.cdmGlowing then
    for icon in pairs(self.cdmGlowing) do self:SetCDMGlow(icon, false) end
  end
end

-------------------------------------------------------------------------------
--  Cooldown Manager de EllesmereUI
-------------------------------------------------------------------------------
-- Los iconos del CDM son de EllesmereUI (o de Blizzard) y no se tocan: el
-- tinte va en una capa propia, hija del icono, con una copia del dibujo del
-- hechizo teñida. Queda por debajo del barrido y del contador del enfriamiento.
-- Los iconos se piden de nuevo en cada pasada (EllesmereUI los reutiliza).
f.spellList = {}     -- hechizos candidatos (libro de hechizos + barras)
f.spellsDirty = true
f.cdmOverlays = {}   -- icono del CDM -> nuestra capa
f.cdmState = {}      -- icono del CDM -> "wrong" | "rage"
f.cdmCost = {}       -- icono del CDM -> coste en ira
f.cdmGlowFrames = {} -- icono del CDM -> nuestro marco de brillo
f.cdmGlowing = {}    -- icono del CDM -> true si está brillando
local cdmScratch = {}
local cdmSeen = {}
local cdmGlowSeen = {}

-- Marco de brillo propio por encima del icono (sobre su barrido, borde y
-- brillos), para no darle el icono de EllesmereUI a la librería de brillos
function f:CDMGlowFrame(icon)
  local g = self.cdmGlowFrames[icon]
  if not g then
    g = CreateFrame("Frame", nil, icon)
    g:SetAllPoints(icon)
    g:SetFrameLevel(icon:GetFrameLevel() + 15)
    self.cdmGlowFrames[icon] = g
  end
  return g
end

function f:SetCDMGlow(icon, on)
  self:GlowOn(self:CDMGlowFrame(icon), on)
  self.cdmGlowing[icon] = on and true or nil
end

function f:BuildSpellList()
  self.spellsDirty = false
  local list, seen = self.spellList, {}
  wipe(list)
  local function add(id)
    if isSecret(id) or type(id) ~= "number" or id <= 0 or seen[id] then return end
    seen[id] = true
    list[#list + 1] = id
  end
  local SB = C_SpellBook
  if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    local spellType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
    for i = 1, SB.GetNumSpellBookSkillLines() or 0 do
      local line = SB.GetSpellBookSkillLineInfo(i)
      if line and not line.offSpecID and line.itemIndexOffset and line.numSpellBookItems then
        for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
          local info = SB.GetSpellBookItemInfo(slot, bank)
          if info and not info.isPassive and (spellType == nil or info.itemType == spellType) then
            add(info.spellID or info.actionID)
          end
        end
      end
    end
  end
  -- y los hechizos que haya en las barras
  for slot = 1, 180 do
    local kind, id = GetActionInfo(slot)
    if not isSecret(kind) and kind == "spell" then add(id) end
  end
end

function f:CDMOverlay(icon)
  local o = self.cdmOverlays[icon]
  if not o then
    o = CreateFrame("Frame", nil, icon)
    -- mismo nivel que el icono: el barrido y el texto del enfriamiento
    -- (hijos del icono, un nivel más arriba) siguen viéndose encima
    o:SetFrameLevel(icon:GetFrameLevel())
    local src = icon.Icon
    if type(src) == "table" and src.GetObjectType then
      o:SetAllPoints(src)
    else
      o:SetAllPoints(icon)
    end
    o.tex = o:CreateTexture(nil, "OVERLAY", nil, 7)
    o.tex:SetAllPoints(o)
    o:Hide()
    self.cdmOverlays[icon] = o
  end
  return o
end

-- Copia el dibujo del icono (o el del hechizo) en nuestra capa
local function AnySecret(...)
  for i = 1, select("#", ...) do
    if isSecret((select(i, ...))) then return true end
  end
  return false
end

function f:CopyArt(o, icon, id)
  local tex, src, art = o.tex, icon.Icon, nil
  local hasSrc = type(src) == "table" and type(src.GetTexture) == "function"
  if hasSrc then
    art = src:GetTexture()
    if isSecret(art) then art = nil end
  end
  if art == nil and C_Spell and C_Spell.GetSpellTexture then
    art = C_Spell.GetSpellTexture(id)
    if isSecret(art) then art = nil end
  end
  if art == nil then return false end
  tex:SetTexture(art)
  if hasSrc and type(src.GetTexCoord) == "function" then
    local a, b, c, d, e, g, h, i = src:GetTexCoord()
    if a ~= nil and not AnySecret(a, b, c, d, e, g, h, i) then
      tex:SetTexCoord(a, b, c, d, e, g, h, i)
    end
  end
  return true
end

function f:PaintCDM(icon, state, cost)
  local o = self:CDMOverlay(icon)
  local tex = o.tex
  -- la capa es una copia: sin desaturar salvo que el ajuste lo pida
  tex:SetDesaturated(false)
  self:Apply(tex, state, cost)
  o:Show()
end

function f:TintCDM()
  local get = EllesmereUI and EllesmereUI.GetCDMIconsForSpell
  wipe(cdmSeen)
  if get and self.active and self.db and self.db.cdm then
    if self.spellsDirty then self:BuildSpellList() end
    for _, id in ipairs(self.spellList) do
      local state, cost = self:EvaluateSpell(id)
      if state ~= false then
        for _, icon in ipairs(get(id, cdmScratch)) do
          if not cdmSeen[icon] then
            if state then
              local o = self:CDMOverlay(icon)
              if self:CopyArt(o, icon, id) then
                self.cdmState[icon] = state
                self.cdmCost[icon] = cost
                self:PaintCDM(icon, state, cost)
                cdmSeen[icon] = true
              end
            elseif self.cdmState[icon] then
              -- no se puede saber ahora (dato secreto): se deja como está
              cdmSeen[icon] = true
            end
          end
        end
      end
    end
  end
  -- quitar la capa de los iconos que ya no la necesitan
  for icon, o in pairs(self.cdmOverlays) do
    if not cdmSeen[icon] and self.cdmState[icon] then
      o:Hide()
      self.cdmState[icon] = nil
      self.cdmCost[icon] = nil
    end
  end
  self:GlowCDM(get)
end

-- Brillo en las reactivas (Abrumar, Revancha...) con el proc activo,
-- estés o no en su actitud, igual que en las barras
function f:GlowCDM(get)
  wipe(cdmGlowSeen)
  if get and self.active and self.glow and self.db and self.db.cdm then
    for _, id in ipairs(self.spellList) do
      local name = self:NameOf(id)
      if name and self.reactive[name] and self:ProcActive(id, name) == true then
        for _, icon in ipairs(get(id, cdmScratch)) do
          cdmGlowSeen[icon] = true
          if not self.cdmGlowing[icon] then self:SetCDMGlow(icon, true) end
        end
      end
    end
  end
  for icon in pairs(self.cdmGlowing) do
    if not cdmGlowSeen[icon] then self:SetCDMGlow(icon, false) end
  end
end

-------------------------------------------------------------------------------
--  Enganche y pasadas
-------------------------------------------------------------------------------
-- Lista de nombres precalculada una vez
f.names = {}
f.nameAttr = {}   -- nombre -> true si su prefijo lee primero el atributo "action"
for _, prefix in ipairs(f.prefixes) do
  local attr = false
  for _, p in ipairs(f.attrFirstPrefixes) do
    if p == prefix then attr = true end
  end
  for i = 1, 180 do
    local name = prefix .. i
    f.names[#f.names + 1] = name
    if attr then f.nameAttr[name] = true end
  end
end

function f:HookButtons()
  for _, name in ipairs(self.names) do
    local btn = _G[name]
    if type(btn) == "table" and not self.buttons[btn] then
      self.buttons[btn] = true
      if self.nameAttr[name] then self.attrFirst[btn] = true end
      self:HookIcon(btn)
      if type(btn.UpdateUsable) == "function" then
        hooksecurefunc(btn, "UpdateUsable", function(b) f:Tint(b) end)
      end
    end
  end
end

function f:TintVisible()
  -- Inactivo y sin nada pintado: no hay nada que hacer
  if not self.active and next(self.state) == nil and next(self.glowing) == nil
      and next(self.cdmState) == nil and next(self.cdmGlowing) == nil then return end
  for btn in pairs(self.buttons) do
    if btn:IsVisible() or self.state[btn] or self.glowing[btn] then self:Tint(btn) end
  end
  self:TintCDM()
end

-- Solo repinta los que dependen de la ira (no evalua ni lee tooltips)
function f:RepaintRage()
  for btn, state in pairs(self.state) do
    if state == "rage" and btn:IsVisible() then
      local icon = GetIcon(btn)
      if icon then self:Apply(icon, state, self.cost[btn]) end
    end
  end
  for icon, state in pairs(self.cdmState) do
    if state == "rage" then
      local o = self.cdmOverlays[icon]
      if o and o:IsVisible() then self:Apply(o.tex, state, self.cdmCost[icon]) end
    end
  end
end

-- Agrupar: todos los eventos de un mismo fotograma generan UNA sola pasada
function f:Schedule(kind)
  if kind == "hook" then self.wantHook = true end
  if kind == "hook" or kind == "tint" then self.wantTint = true end
  self.wantRage = true
  if self.pending then return end
  self.pending = true
  C_Timer.After(0, function()
    f.pending = false
    local hook, tint, rage = f.wantHook, f.wantTint, f.wantRage
    f.wantHook, f.wantTint, f.wantRage = false, false, false
    if hook then f:HookButtons() end
    if tint then
      f:TintVisible()
    elseif rage then
      f:RepaintRage()
    end
  end)
end

-- Segunda pasada cuando el juego ya ha actualizado tooltips y botones (una sola, no una por evento)
function f:ScheduleSettled(withHook)
  if withHook then self.settledHook = true end
  if self.settledPending then return end
  self.settledPending = true
  C_Timer.After(self.settle + 0.05, function()
    f.settledPending = false
    if f.settledHook then
      f.settledHook = false
      f:HookButtons()
    end
    f:TintVisible()
  end)
end

function f:FullReset()
  wipe(self.wcache)
  wipe(self.costCache)
  self.spellsDirty = true
  self:BuildStances()
end

-- ¿De quién era el ataque que esquivó tu objetivo?
-- UNIT_COMBAT avisa de las esquivas de tu objetivo pero no dice quién atacaba,
-- así que con un compañero pegando Abrumar se encendía con sus esquivas.
--   * Registro de combate (si el juego se lo da a los addons): dice quién
--     atacó; solo cuentan tus ataques (golpes automáticos y habilidades).
--   * Si no: solo, todas las esquivas son tuyas. En grupo solo cuenta la que
--     coincide (medio segundo) con una habilidad tuya; tus golpes automáticos
--     no se pueden distinguir de los de los demás.
f.mineWindow = 0.5
f.pendingMine = {}   -- nombre -> GetTime() de una esquiva por confirmar

local function InGroup()
  if IsInGroup then return IsInGroup() and true or false end
  return (GetNumGroupMembers and GetNumGroupMembers() or 0) > 0
end

function f:Debug(msg)
  if self.debug then print("|cff3399ffStanceTint|r " .. msg) end
end

-- Abre la ventana de proc de una reactiva
function f:OpenProc(name, rule, why)
  self.procUntil[name] = GetTime() + (rule.time or 5)
  self.pendingMine[name] = nil
  self:Debug(("%s disponible (%s)"):format(name, why))
  -- al caducar, repintar
  C_Timer.After((rule.time or 5) + 0.05, function() f:Schedule("tint") end)
  self:Schedule("tint")
end

-- Abre la ventana de proc de las reactivas que encajan con este aviso de combate
-- action = resultado ("DODGE", "PARRY", "BLOCK", "WOUND"...); flag = matiz del golpe
-- (un bloqueo parcial llega como action "WOUND" con flag "BLOCK")
function f:OnUnitCombat(unit, action, flag)
  if unit == nil or action == nil or isSecret(unit) or isSecret(action) then return end
  if isSecret(flag) then flag = nil end
  local now = GetTime()
  for name, rule in pairs(self.reactive) do
    if type(rule) == "table" and rule.unit == unit and rule.what
        and (rule.what[action] or (flag and rule.what[flag])) then
      if not rule.mine then
        self:OpenProc(name, rule, "aviso de combate")
      elseif self.cleu then
        -- lo decide el registro de combate, que sabe quién atacó
      elseif not InGroup() then
        self:OpenProc(name, rule, "esquiva de tu objetivo, vas solo")
      elseif now - (self.lastCastT or 0) <= self.mineWindow then
        self:OpenProc(name, rule, "esquiva junto a una habilidad tuya")
      else
        -- puede ser de un compañero: solo cuenta si llega una habilidad tuya enseguida
        self.pendingMine[name] = now
        self:Debug(("esquiva de tu objetivo en grupo: %s no se activa salvo que coincida con una habilidad tuya"):format(name))
      end
    end
  end
end

-- Registro de combate: solo tus ataques esquivados (si el juego lo da)
function f:OnCombatLog()
  if not CombatLogGetCurrentEventInfo then return end
  -- llegan eventos: a partir de ahora Abrumar lo decide el registro
  self.cleu = true
  local _, sub, _, src, _, _, _, dst, _, _, _, a12, _, _, a15 = CombatLogGetCurrentEventInfo()
  if isSecret(sub) or isSecret(src) or isSecret(dst) then return end
  if src ~= self.playerGUID then return end
  local miss
  if sub == "SWING_MISSED" then miss = a12
  elseif sub == "SPELL_MISSED" or sub == "RANGE_MISSED" then miss = a15 end
  if miss == nil or isSecret(miss) then return end
  local target = UnitGUID and UnitGUID("target")
  if isSecret(target) then target = nil end
  for name, rule in pairs(self.reactive) do
    if type(rule) == "table" and rule.mine and rule.what and rule.what[miss]
        and (rule.unit ~= "target" or target == nil or dst == target) then
      self:OpenProc(name, rule, "registro de combate: tu ataque esquivado")
    end
  end
end

-- Al lanzar la reactiva se gasta el proc
function f:OnSpellCast(spellID)
  local now = GetTime()
  self.lastCastT = now
  -- una esquiva en grupo que coincide con esta habilidad tuya: era tuya
  for name, t in pairs(self.pendingMine) do
    local rule = self.reactive[name]
    if rule and now - t <= self.mineWindow then
      self:OpenProc(name, rule, "esquiva junto a una habilidad tuya")
    else
      self.pendingMine[name] = nil
    end
  end
  if type(spellID) ~= "number" or isSecret(spellID) then return end
  local name = self:NameOf(spellID)
  if name and self.procUntil[name] then
    self.procUntil[name] = nil
    self:Schedule("tint")
  end
end

local function SafeRegister(ev, unit, unit2)
  if C_EventUtils and C_EventUtils.IsEventValid and not C_EventUtils.IsEventValid(ev) then
    return
  end
  if unit and f.RegisterUnitEvent then
    f:RegisterUnitEvent(ev, unit, unit2)
  else
    f:RegisterEvent(ev)
  end
end

function f:Start()
  if self.started then return end
  self.started = true

  if ActionButton_UpdateUsable then
    hooksecurefunc("ActionButton_UpdateUsable", function(b) f:Tint(b) end)
  end

  SafeRegister("PLAYER_ENTERING_WORLD")
  SafeRegister("UPDATE_SHAPESHIFT_FORMS")
  SafeRegister("UPDATE_SHAPESHIFT_FORM")
  SafeRegister("UPDATE_BONUS_ACTIONBAR")
  SafeRegister("ACTIONBAR_PAGE_CHANGED")
  SafeRegister("ACTIONBAR_SLOT_CHANGED")
  SafeRegister("ACTIONBAR_UPDATE_USABLE")
  SafeRegister("UPDATE_MACROS")
  SafeRegister("SPELLS_CHANGED")
  SafeRegister("CHARACTER_POINTS_CHANGED")
  SafeRegister("PLAYER_TALENT_UPDATE")
  SafeRegister("UNIT_POWER_FREQUENT", "player")
  SafeRegister("SPELL_UPDATE_USABLE")
  SafeRegister("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
  SafeRegister("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
  SafeRegister("UNIT_COMBAT", "player", "target")
  -- Registro de combate, si el juego se lo da a los addons (en el WoW moderno no)
  self.playerGUID = UnitGUID and UnitGUID("player")
  if CombatLogGetCurrentEventInfo and not (C_EventUtils and C_EventUtils.IsEventValid
      and not C_EventUtils.IsEventValid("COMBAT_LOG_EVENT_UNFILTERED")) then
    pcall(self.RegisterEvent, self, "COMBAT_LOG_EVENT_UNFILTERED")
  end
  SafeRegister("UNIT_SPELLCAST_SUCCEEDED", "player")
  SafeRegister("PLAYER_TARGET_CHANGED")

  -- Repaso periódico ligero por si algún botón no avisa. Con la caché ya no lee tooltips.
  -- Cada 5 s se buscan también botones nuevos (barras de EllesmereUI que se
  -- activan o se crean más tarde)
  self.ticks = 0
  self.ticker = C_Timer.NewTicker(0.5, function()
    f.ticks = f.ticks + 1
    if f.ticks >= 10 then
      f.ticks = 0
      f:HookButtons()
    end
    f:TintVisible()
  end)

  self.stableAt = GetTime() + self.settle
  self:FullReset()
  self:HookButtons()
  self:ApplySettings()
  self:ScheduleSettled(true)
end

f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

f:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then
      self:LoadDB()
      self:UnregisterEvent("ADDON_LOADED")
    end
  elseif event == "PLAYER_LOGIN" then
    if not self.db then self:LoadDB() end
    self:Start()
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    self:OnCombatLog()
  elseif event == "UNIT_COMBAT" then
    self:OnUnitCombat(arg1, arg2, arg3)
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    self:OnSpellCast(arg3)
  elseif event == "PLAYER_TARGET_CHANGED" then
    -- Abrumar va ligado al objetivo que esquivó
    for name, rule in pairs(self.reactive) do
      if type(rule) == "table" and rule.unit == "target" then
        self.procUntil[name] = nil
        self.pendingMine[name] = nil
      end
    end
    self:Schedule("tint")
  elseif event == "UNIT_POWER_FREQUENT" then
    self:Schedule("rage")
  elseif event == "SPELLS_CHANGED" then
    -- hechizos nuevos o cambiados: rehacer la lista del Cooldown Manager
    self.spellsDirty = true
    self:Schedule("tint")
  elseif event == "ACTIONBAR_UPDATE_USABLE" or event == "SPELL_UPDATE_USABLE" then
    self:Schedule("tint")
  elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
    if type(arg1) == "number" and not isSecret(arg1) then
      self.procs[arg1] = (event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW") or nil
    end
    self:Schedule("tint")
  elseif event == "UPDATE_SHAPESHIFT_FORM" then
    -- cambio de actitud: lo cacheado de la nueva actitud se usa ya; lo que falte
    -- se lee y se guarda en la segunda pasada, con el tooltip ya actualizado
    self.stableAt = GetTime() + self.settle
    self:Schedule("tint")
    self:ScheduleSettled()
  elseif event == "UPDATE_SHAPESHIFT_FORMS" then
    -- salta mucho (cambio de arma, ira...). Solo se rehace si cambia el nº de actitudes
    local n = GetNumShapeshiftForms() or 0
    if not isSecret(n) and n ~= self.numForms then
      self:FullReset()
    end
    self:Schedule("tint")
  elseif event == "ACTIONBAR_SLOT_CHANGED" then
    self:ForgetSlots(arg1)
    self.spellsDirty = true
    self:Schedule("tint")
  elseif event == "UPDATE_MACROS" then
    self:ForgetSlots(nil)
    self:Schedule("tint")
  elseif event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR" then
    self:Schedule("tint")
    self:ScheduleSettled()
  elseif event == "CHARACTER_POINTS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
    self:FullReset()
    self:Schedule("tint")
  elseif event == "PLAYER_ENTERING_WORLD" then
    self.stableAt = GetTime() + self.settle
    self:FullReset()
    self:Schedule("hook")
    self:ScheduleSettled(true)
  end
end)
