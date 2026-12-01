-------------------------------------------------------------------------------------
-- UltimateGRP v1.0.0.3  (Autor: warrinton · Discord: @warrinton)
-- Para World of Warcraft 5.4.8 (Mists of Pandaria).
--
-- Agrupa en un solo botón del minimapa los iconos de todos los addons. Al hacer clic
-- se abre un pequeño contenedor con todos ellos, que siguen funcionando igual
-- (clic, clic derecho, menús y ayudas).
--
--   * Recolector: busca los botones de addons en el minimapa (incluidos los de
--     LibDBIcon) y los pasa al contenedor. Al soltarlos vuelven a su sitio.
--   * Contenedor: rejilla configurable (columnas, tamaño, separación, fondo...).
--   * Botón del minimapa y ventana de configuración como en nuestros otros addons.
--
-- Créditos (ver CREDITS.txt): código propio, sin librerías incluidas. Si otro addon usa
-- LibDBIcon-1.0, UltimateGRP lo detecta y se integra con él (no incluye su código).
-- World of Warcraft es una marca de Blizzard Entertainment. Addon no oficial.
-------------------------------------------------------------------------------------
UltimateGRP = UltimateGRP or {}
local G = UltimateGRP
local L = G.L

G.VERSION = "1.0.0.3"

G.OPEN_MODES   = { "click", "hover" }
G.POSITIONS    = { "button", "free" }
G.SORT_MODES   = { "name", "custom" }

G.DEFAULTS = {
	enabled      = true,		-- agrupar los iconos (si se desactiva vuelven al minimapa)
	columns      = 5,
	iconSize     = 28,
	spacing      = 4,
	padding      = 8,
	scale        = 1.0,
	bgAlpha      = 0.92,
	showTitle    = true,
	showCount    = true,		-- número de iconos sobre nuestro botón
	openMode     = "click",
	position     = "button",	-- junto al botón o en un sitio libre
	autoClose    = true,
	closeDelay   = 1.5,
	closeOnClick = false,
	includeBlizzard = false,	-- seguimiento, calendario, mapa del mundo y chat de voz
	sortMode     = "name",
	ignored      = {},			-- [nombre del botón] = true  -> se queda en el minimapa
	order        = {},			-- orden personalizado (lista de nombres)
	free         = {},			-- posición libre del contenedor { x, y }
	extra        = {},			-- [nombre] = true  -> iconos añadidos a mano con "Añadir icono"
	minimap      = { hide = false, locked = false, free = false, angle = 225 },
}


-------------------------------------------------------------------------------------
-- Utilidades
-------------------------------------------------------------------------------------
local function CopyDefaults(src, dst)
	if type(dst) ~= "table" then dst = {} end
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			if next(v) then dst[k] = CopyDefaults(v, dst[k]) end
		elseif dst[k] == nil then dst[k] = v end
	end
	return dst
end

local function CopyTable(src)
	local t = {}
	for k, v in pairs(src) do t[k] = (type(v) == "table") and CopyTable(v) or v end
	return t
end

local function Valid(list, value, default)
	for i = 1, #list do if list[i] == value then return value end end
	return default
end

function G:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff66ccff[UltimateGRP]|r " .. tostring(msg))
end

function G:Changed()
	G:Layout()
	if G.UpdateButton then G:UpdateButton() end
	if G.OnSettingsChanged then G:OnSettingsChanged() end
end

-------------------------------------------------------------------------------------
-- Base de datos (una sola configuración para toda la cuenta)
-- UltimateGRPDB = ajustes. La versión anterior usaba perfiles: se toma el del personaje.
-------------------------------------------------------------------------------------
local function Sanitize(db)
	db = CopyDefaults(G.DEFAULTS, db)
	db.openMode = Valid(G.OPEN_MODES, db.openMode, "click")
	db.position = Valid(G.POSITIONS, db.position, "button")
	db.sortMode = Valid(G.SORT_MODES, db.sortMode, "name")
	db.columns  = math.max(1, math.min(12, math.floor(tonumber(db.columns) or 5)))
	return db
end

function G:InitDB()
	if type(UltimateGRPDB) ~= "table" then UltimateGRPDB = {} end
	local root = UltimateGRPDB
	if type(root.profiles) == "table" then
		-- Migración desde 1.0.0.1 (con perfiles)
		local key = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
		local name = type(root.profileKeys) == "table" and root.profileKeys[key] or "Default"
		local old = root.profiles[name] or root.profiles.Default or {}
		for k in pairs(root) do root[k] = nil end
		for k, v in pairs(old) do root[k] = v end
	end
	UltimateGRPDB = Sanitize(root)
	G.db = UltimateGRPDB
end

function G:ResetDB()
	local mm, extra = G.db and G.db.minimap, G.db and G.db.extra
	for k in pairs(UltimateGRPDB) do UltimateGRPDB[k] = nil end
	G:InitDB()
	if mm then G.db.minimap = mm end
	if extra then G.db.extra = extra end		-- los iconos añadidos a mano se conservan
	if G.PlaceMinimapButton then G.PlaceMinimapButton() end
	G:Scan()
	G:Changed()
end

-------------------------------------------------------------------------------------
-- Recolector de botones del minimapa
-------------------------------------------------------------------------------------
-- Marcos de Blizzard que nunca se tocan (avisos de correo y de cola incluidos)
local BLIZZARD = {
	Minimap = true, MinimapCluster = true, MinimapBackdrop = true, MinimapBorder = true, MinimapBorderTop = true,
	MinimapCompassTexture = true, MinimapNorthTag = true, MinimapPing = true, MinimapZoomIn = true, MinimapZoomOut = true,
	MinimapZoneTextButton = true, MiniMapMailFrame = true, MiniMapMailBorder = true, MiniMapBattlefieldFrame = true,
	MiniMapLFGFrame = true, QueueStatusMinimapButton = true, MiniMapInstanceDifficulty = true, GuildInstanceDifficulty = true,
	MiniMapChallengeMode = true, MiniMapRecordingButton = true, TimeManagerClockButton = true, MiniMapTrackingButton = true,
	UltimateGRPButton = true, UltimateGRPContainer = true,
}
-- Botones de Blizzard que se pueden agrupar si el usuario lo pide
local BLIZZARD_OPTIONAL = { MiniMapTracking = true, GameTimeFrame = true, MiniMapWorldMapButton = true, MiniMapVoiceChatFrame = true }

-- Marcos de interfaces completas (ElvUI, Tukui...) que están junto al minimapa pero no son
-- iconos de minimapa, por ejemplo el botón "C" de configuración de ElvUI (ElvConfigToggle)
local EXCLUDE_PATTERNS = { "^Elv", "^Tukui", "^TukUI", "^LeftChat", "^RightChat", "^Minimap.*Holder" }

-- Marcas del mapa (recolección, notas, rutas...) que no son botones
local PIN_PATTERNS = { "Pin", "POI", "Node", "Note", "Arrow", "Blip", "Gather", "Route", "Ping", "Waypoint", "Questie", "Carbonite" }

local grabbed = {}		-- [boton] = datos para restaurarlo
local known = {}		-- [nombre] = boton  (todos los detectados, agrupados o no)
G.known = known

local MINIMAP_FRAMES = {}		-- Minimap, MinimapCluster, MinimapBackdrop (se rellena al cargar)
local HasArt					-- definida más abajo

-- ¿Está anclado al minimapa (o a su marco)?
local function AnchoredToMinimap(f)
	for i = 1, f:GetNumPoints() do
		local _, rel = f:GetPoint(i)
		if rel and MINIMAP_FRAMES[rel] then return true end
	end
	return false
end

-- strict = true para los marcos que no son hijos del minimapa (buscados en toda la pantalla):
-- solo cuentan si su nombre es de botón de minimapa o si están anclados al minimapa.
local function IsCandidate(f, strict)
	if type(f) ~= "table" or not f.GetName then return false end
	local name = f:GetName()
	if not name or BLIZZARD[name] then return false end
	if G.db and G.db.extra[name] then return true end			-- añadido a mano
	if BLIZZARD_OPTIONAL[name] then return not strict end
	if f.IsProtected and f:IsProtected() then return false end
	if name:find("^LibDBIcon10_") then return true end
	for _, p in ipairs(EXCLUDE_PATTERNS) do if name:find(p) then return false end end
	if strict and not (name:find("[Mm]ini[Mm]ap") or AnchoredToMinimap(f)) then return false end
	for _, p in ipairs(PIN_PATTERNS) do if name:find(p) then return false end end
	local kind = f:GetObjectType()
	if kind ~= "Button" and kind ~= "Frame" and kind ~= "CheckButton" then return false end
	local w, h = f:GetWidth() or 0, f:GetHeight() or 0
	if w < 14 or h < 14 or w > 48 or h > 48 then return false end
	if kind == "Frame" then
		-- algunos addons usan un Frame: solo si responde al ratón
		if not (f:IsMouseEnabled() and (f:GetScript("OnMouseUp") or f:GetScript("OnMouseDown"))) then return false end
	end
	if not HasArt(f) then return false end
	return true
end

local function IsBlizzard(name) return BLIZZARD_OPTIONAL[name] == true end

-- ¿Dibuja algo? (descarta marcos auxiliares invisibles con nombre de botón)
function HasArt(f)
	local function check(frame)
		if frame.GetNormalTexture and frame:GetNormalTexture() and frame:GetNormalTexture():GetTexture() then return true end
		for _, r in ipairs({ frame:GetRegions() }) do
			if r.GetObjectType and r:GetObjectType() == "Texture" and r:GetTexture() and r:IsShown() and (r:GetAlpha() or 1) > 0 then return true end
		end
	end
	if check(f) then return true end
	for _, child in ipairs({ f:GetChildren() }) do if check(child) then return true end end
	return false
end

-- Nombre legible: "LibDBIcon10_Recount" -> "Recount", "AtlasLootMinimapButton" -> "AtlasLoot"
function G:DisplayName(name)
	local n = name:gsub("^LibDBIcon10_", "")
	n = n:gsub("_?[Mm]ini[Mm]ap_?[Bb]utton.*$", ""):gsub("_?[Mm]inimap[Bb]tn$", ""):gsub("_?[Bb]utton$", ""):gsub("_?[Mm]ini[Mm]ap$", "")
	n = n:gsub("_", " ")
	if n == "" then n = name end
	if BLIZZARD_OPTIONAL[name] then n = L["BLIZZ_" .. name] end
	return n
end

-- Textura del icono de un botón (para la vista previa y la lista)
function G:GetIcon(btn)
	local icon = btn.icon or btn.Icon or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "Icon"])
	if icon and icon.GetTexture and icon:GetTexture() then return icon:GetTexture() end
	if btn.GetNormalTexture and btn:GetNormalTexture() and btn:GetNormalTexture():GetTexture() then
		return btn:GetNormalTexture():GetTexture()
	end
	for _, r in ipairs({ btn:GetRegions() }) do
		if r.GetObjectType and r:GetObjectType() == "Texture" then
			local t = r:GetTexture()
			if type(t) == "string" and not t:find("Border") and not t:find("Background") and not t:find("Highlight") then return t end
		end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-------------------------------------------------------------------------------------
-- Coger y soltar un botón
-- Mientras está en el contenedor, lo que su addon pida (colocarlo, cambiar su padre, su
-- transparencia) no se aplica, pero SE APUNTA. Al soltarlo se aplica lo último que pidió
-- su addon, así que el icono vuelve a donde su addon quiere y sus opciones (mover, ocultar,
-- bloquear...) siguen funcionando. Si el addon aún no lo había colocado cuando se cogió
-- (WIM y otros lo colocan al cargar sus ajustes), antes desaparecía al soltarlo.
-------------------------------------------------------------------------------------
local function SamePoint(a, b) return type(a) == "string" and type(b) == "string" and a:upper() == b:upper() end

local function Grab(btn, holder)
	if grabbed[btn] then return end
	local info = { parent = btn:GetParent(), scale = btn:GetScale(), strata = btn:GetFrameStrata(),
		level = btn:GetFrameLevel(), points = {} }
	for i = 1, btn:GetNumPoints() do info.points[i] = { btn:GetPoint(i) } end
	info.dragStart, info.dragStop = btn:GetScript("OnDragStart"), btn:GetScript("OnDragStop")
	info.SetPoint, info.ClearAllPoints, info.SetParent = rawget(btn, "SetPoint"), rawget(btn, "ClearAllPoints"), rawget(btn, "SetParent")
	info.realSetPoint, info.realClear = btn.SetPoint, btn.ClearAllPoints
	info.SetAlpha, info.alpha = rawget(btn, "SetAlpha"), btn:GetAlpha()
	info.SetScale = rawget(btn, "SetScale")
	info.realSetScale = btn.SetScale
	grabbed[btn] = info

	btn:SetParent(holder)
	btn:SetFrameStrata("DIALOG")
	btn:SetFrameLevel(holder:GetFrameLevel() + 2)
	btn:SetScript("OnDragStart", nil); btn:SetScript("OnDragStop", nil)
	-- Lo que pida su addon se apunta para cuando se suelte
	btn.ClearAllPoints = function() info.points = {} end
	btn.SetPoint = function(_, p, ...)
		local args = { p, ... }
		for i, old in ipairs(info.points) do
			if SamePoint(old[1], p) then info.points[i] = args; return end
		end
		info.points[#info.points + 1] = args
	end
	btn.SetAllPoints = function(_, rel)
		info.points = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } }
	end
	btn.SetParent = function(_, p) info.parent = p end
	-- Algunos iconos (LibDBIcon) se vuelven transparentes hasta pasar el ratón por el minimapa:
	-- dentro del contenedor siempre se ven
	btn:SetAlpha(1)
	btn.SetAlpha = function(_, a) info.alpha = a end
	btn.SetScale = function(_, sc) info.scale = sc end
	if not btn.ugrpHooked then
		btn.ugrpHooked = true
		hooksecurefunc(btn, "Show", function() if grabbed[btn] then G:QueueLayout() end end)
		hooksecurefunc(btn, "Hide", function() if grabbed[btn] then G:QueueLayout() end end)
	end
end

-- Que su addon vuelva a controlar el icono: LibDBIcon lo recoloca y lo muestra u oculta según
-- sus ajustes; otros addons, con su propia función de recolocar si la tienen
local REPOSITION = { "UpdatePosition", "UpdateMinimapButtonPosition", "Reposition", "UpdatePos" }
local function GiveBack(btn)
	local name = btn:GetName() or ""
	local ldbi = LibStub and LibStub("LibDBIcon-1.0", true)
	local obj = name:match("^LibDBIcon10_(.+)$")
	if ldbi and obj then
		local ok = ldbi.Refresh and pcall(ldbi.Refresh, ldbi, obj)
		if not ok and ldbi.Show and not (btn.db and btn.db.hide) then pcall(ldbi.Show, ldbi, obj) end
		return
	end
	for _, m in ipairs(REPOSITION) do
		local f = rawget(btn, m) or btn[m]
		if type(f) == "function" then pcall(f, btn); return end
	end
end

local function Release(btn)
	local info = grabbed[btn]
	if not info then return end
	grabbed[btn] = nil
	-- Sus funciones de siempre
	btn.SetPoint, btn.ClearAllPoints, btn.SetParent = info.SetPoint, info.ClearAllPoints, info.SetParent
	btn.SetAllPoints = nil
	btn.SetAlpha = info.SetAlpha
	btn.SetScale = info.SetScale
	btn:SetParent(info.parent or Minimap)
	btn:SetScale(info.scale or 1)
	btn:SetAlpha((info.alpha and info.alpha > 0) and info.alpha or 1)
	btn:SetFrameStrata(info.strata or "MEDIUM")
	btn:SetFrameLevel(info.level or 8)
	-- Lo último que pidió su addon (o donde estaba al cogerlo)
	btn:ClearAllPoints()
	for _, p in ipairs(info.points) do pcall(btn.SetPoint, btn, unpack(p)) end
	btn:SetScript("OnDragStart", info.dragStart); btn:SetScript("OnDragStop", info.dragStop)
	-- Si nadie lo había colocado, junto al minimapa (para que no desaparezca)
	if btn:GetNumPoints() == 0 then
		local a = math.rad(200)
		btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
	end
	GiveBack(btn)
end

function G:IsGrabbed(btn) return grabbed[btn] ~= nil end

-- ¿Este botón debe ir al contenedor con la configuración actual?
function G:ShouldGrab(name)
	local db = G.db
	if not db.enabled or db.ignored[name] then return false end
	if IsBlizzard(name) and not db.includeBlizzard then return false end
	return true
end

local function Collect(parent, strict)
	if not parent then return end
	for _, f in ipairs({ parent:GetChildren() }) do
		if not grabbed[f] and IsCandidate(f, strict) then known[f:GetName()] = f end
	end
end

function G:Scan()
	if not (G.db and G.container) then return end
	if InCombatLockdown() then G.scanAfterCombat = true; return end
	MINIMAP_FRAMES[Minimap] = true
	if MinimapCluster then MINIMAP_FRAMES[MinimapCluster] = true end
	if MinimapBackdrop then MINIMAP_FRAMES[MinimapBackdrop] = true end
	Collect(Minimap); Collect(MinimapBackdrop); Collect(MinimapCluster)
	-- Botones colgados de la pantalla (por ejemplo, los que se pueden mover libremente)
	Collect(UIParent, true)
	-- Iconos añadidos a mano
	for name in pairs(G.db.extra) do
		local f = _G[name]
		if type(f) == "table" and f.GetObjectType and not grabbed[f] then known[name] = f end
	end
	for name, btn in pairs(known) do
		if G:ShouldGrab(name) then Grab(btn, G.container.content) else Release(btn) end
	end
	G:Layout()
	if G.UpdateButton then G:UpdateButton() end
	if G.OnSettingsChanged then G:OnSettingsChanged() end
end

-------------------------------------------------------------------------------------
-- Añadir un icono a mano: durante 5 segundos se resalta el botón que hay bajo el ratón;
-- al terminar la cuenta atrás se añade el que esté debajo.
-------------------------------------------------------------------------------------
local function FindButton(f)
	local depth = 0
	while f and depth < 4 do
		local name = f.GetName and f:GetName()
		if name and not BLIZZARD[name] and f ~= UIParent and f ~= WorldFrame and not MINIMAP_FRAMES[f] then
			local kind = f:GetObjectType()
			if (kind == "Button" or kind == "CheckButton" or kind == "Frame") and (f:GetWidth() or 0) <= 64 and (f:GetHeight() or 0) <= 64 then
				return f, name
			end
		end
		f = f.GetParent and f:GetParent()
		depth = depth + 1
	end
end

function G:StartPicking()
	local picker = G.picker
	if not picker then
		picker = CreateFrame("Frame", nil, UIParent)
		G.picker = picker
		picker:SetFrameStrata("TOOLTIP")
		picker.box = CreateFrame("Frame", nil, UIParent)
		picker.box:SetFrameStrata("TOOLTIP")
		picker.box:SetBackdrop(G.FLAT)
		picker.box:SetBackdropBorderColor(G.COLORS.accent[1], G.COLORS.accent[2], G.COLORS.accent[3], 1)
		picker.box:SetBackdropColor(G.COLORS.accent[1], G.COLORS.accent[2], G.COLORS.accent[3], 0.15)
		picker.text = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		picker.text:SetPoint("TOP", UIParent, "TOP", 0, -140)
	end
	if G.window and G.window:IsShown() then G.window:Hide(); picker.reopen = true end
	MINIMAP_FRAMES[Minimap] = true
	picker.left = 5
	picker:Show()
	picker:SetScript("OnUpdate", function(self, elapsed)
		self.left = self.left - elapsed
		local f, name = FindButton(GetMouseFocus())
		if f and f ~= G.button and not grabbed[f] then
			self.box:ClearAllPoints(); self.box:SetAllPoints(f); self.box:Show()
			self.text:SetText(L["PICK_OVER"]:format(math.ceil(self.left), G:DisplayName(name)))
		else
			self.box:Hide()
			self.text:SetText(L["PICK_HINT"]:format(math.ceil(self.left)))
		end
		if self.left <= 0 then
			self:SetScript("OnUpdate", nil); self:Hide(); self.box:Hide()
			if f and f ~= G.button and not grabbed[f] then
				G.db.extra[name] = true
				G.db.ignored[name] = nil
				known[name] = f
				G:Scan()
				G:Print(L["PICK_DONE"]:format(G:DisplayName(name)))
			else
				G:Print(L["PICK_NONE"])
			end
			if self.reopen then self.reopen = nil; G:ToggleWindow(true) end
		end
	end)
end

-- Quita de la lista un icono añadido a mano (vuelve a su sitio)
function G:ForgetExtra(name)
	if not G.db.extra[name] then return end
	G.db.extra[name] = nil
	local btn = known[name]
	if btn then Release(btn); known[name] = nil end
	G:Scan()
end

-- Lista ordenada de botones (agrupados y, si all = true, también los que se quedan fuera)
function G:GetButtonList(all)
	local list = {}
	for name, btn in pairs(known) do
		if all or grabbed[btn] then list[#list + 1] = name end
	end
	local db = G.db
	if db.sortMode == "custom" then
		local pos = {}
		for i, n in ipairs(db.order) do pos[n] = i end
		table.sort(list, function(a, b)
			local pa, pb = pos[a] or 1000, pos[b] or 1000
			if pa ~= pb then return pa < pb end
			return G:DisplayName(a):lower() < G:DisplayName(b):lower()
		end)
	else
		table.sort(list, function(a, b) return G:DisplayName(a):lower() < G:DisplayName(b):lower() end)
	end
	return list
end

-- Orden personalizado: mueve un botón una posición arriba (-1) o abajo (1)
function G:MoveButton(name, delta)
	local list = G:GetButtonList(true)
	local i
	for k, n in ipairs(list) do if n == name then i = k end end
	if not i then return end
	local j = i + delta
	if j < 1 or j > #list then return end
	list[i], list[j] = list[j], list[i]
	G.db.order = list
	G.db.sortMode = "custom"
	G:Changed()
end

function G:SetIgnored(name, ignored)
	G.db.ignored[name] = ignored and true or nil
	G:Scan()
end

-------------------------------------------------------------------------------------
-- Contenedor
-------------------------------------------------------------------------------------
local C = {
	bg     = { 0.06, 0.07, 0.09 },
	line   = { 0.27, 0.30, 0.36, 1 },
	accent = { 0.40, 0.80, 1.00 },
	hint   = { 0.62, 0.64, 0.70 },
}
G.COLORS = C
local FLAT = {
	bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
	edgeSize = 1, insets = { left = 0, right = 0, top = 0, bottom = 0 },
}
G.FLAT = FLAT

local layoutQueued = false
function G:QueueLayout() layoutQueued = true end

local TITLE_H = 18

-- Tamaño del contenedor para n iconos
function G:ContainerSize(n)
	local db = G.db
	local cols = math.max(1, math.min(db.columns, math.max(n, 1)))
	local rows = math.max(1, math.ceil(math.max(n, 1) / db.columns))
	local w = db.padding * 2 + cols * db.iconSize + (cols - 1) * db.spacing
	local h = db.padding * 2 + rows * db.iconSize + (rows - 1) * db.spacing + (db.showTitle and TITLE_H or 0)
	return w, h, cols, rows
end

function G:Layout()
	local box = G.container
	if not (box and G.db) then return end
	layoutQueued = false
	local db = G.db
	box:SetScale(db.scale)
	box:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], db.bgAlpha)
	box:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], math.max(db.bgAlpha, 0.4))
	if db.showTitle then box.title:Show(); box.count:Show() else box.title:Hide(); box.count:Hide() end

	local visible = {}
	for _, name in ipairs(G:GetButtonList(false)) do
		local btn = known[name]
		if btn and btn:IsShown() then visible[#visible + 1] = btn end
	end
	local w, h = G:ContainerSize(#visible)
	box:SetWidth(w); box:SetHeight(h)
	box.count:SetText(#visible)
	if #visible == 0 then box.empty:Show() else box.empty:Hide() end

	local top = db.padding + (db.showTitle and TITLE_H or 0)
	for i, btn in ipairs(visible) do
		local info = grabbed[btn]
		local col = (i - 1) % db.columns
		local row = math.floor((i - 1) / db.columns)
		local size = math.max(btn:GetWidth(), btn:GetHeight(), 1)
		local s = db.iconSize / size
		info.realSetScale(btn, s)
		info.realClear(btn)
		local x = db.padding + col * (db.iconSize + db.spacing) + db.iconSize / 2
		local y = top + row * (db.iconSize + db.spacing) + db.iconSize / 2
		info.realSetPoint(btn, "CENTER", box, "TOPLEFT", x / s, -y / s)
		btn:SetFrameStrata("DIALOG")
		btn:SetFrameLevel(box:GetFrameLevel() + 2)
	end
	G:PlaceContainer()
	if G.UpdateButton then G:UpdateButton() end
end

-- Coloca el contenedor junto al botón (hacia donde haya sitio) o en su posición libre
function G:PlaceContainer()
	local box, btn, db = G.container, G.button, G.db
	if not (box and btn) then return end
	box:ClearAllPoints()
	if db.position == "free" and db.free.x and db.free.y then
		box:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.free.x, db.free.y)
		return
	end
	local x, y = btn:GetCenter()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	x, y = x or sw, y or sh
	local vert = (y > sh / 2) and "TOP" or "BOTTOM"
	local horz = (x > sw / 2) and "RIGHT" or "LEFT"
	local otherV = (vert == "TOP") and "BOTTOM" or "TOP"
	box:SetPoint(vert .. horz, btn, otherV .. horz, 0, (vert == "TOP") and -2 or 2)
end

function G:SaveFreePosition()
	local box = G.container
	local l, t = box:GetLeft(), box:GetTop()
	if l and t then
		local s = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
		G.db.free.x, G.db.free.y = l * s, t * s
	end
end

function G:OpenContainer()
	if not G.container then return end
	G:Scan()
	G.container:Show()
	G.container.idle = 0
end

function G:CloseContainer() if G.container then G.container:Hide() end end

function G:ToggleContainer()
	if G.container and G.container:IsShown() then G:CloseContainer() else G:OpenContainer() end
end

local function BuildContainer()
	local box = CreateFrame("Frame", "UltimateGRPContainer", UIParent)
	G.container = box
	box:SetFrameStrata("DIALOG")
	box:SetClampedToScreen(true)
	box:EnableMouse(true)
	box:SetMovable(true)
	box:RegisterForDrag("LeftButton")
	box:SetBackdrop(FLAT)
	box:Hide()
	tinsert(UISpecialFrames, "UltimateGRPContainer")		-- Esc lo cierra

	box.content = CreateFrame("Frame", nil, box)
	box.content:SetAllPoints()
	box.content:SetFrameLevel(box:GetFrameLevel() + 1)

	box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	box.title:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -6)
	box.title:SetText("UltimateGRP")
	box.title:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
	box.count = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.count:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -6)
	box.count:SetTextColor(C.hint[1], C.hint[2], C.hint[3])
	box.empty = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.empty:SetPoint("BOTTOM", box, "BOTTOM", 0, 6)
	box.empty:SetTextColor(C.hint[1], C.hint[2], C.hint[3])
	box.empty:SetText(L["EMPTY"])

	box:SetScript("OnDragStart", function(self)
		if G.db.position == "free" then self:StartMoving() end
	end)
	box:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if G.db.position == "free" then G:SaveFreePosition() end
	end)

	-- Cierre automático: cuando el ratón no está sobre el contenedor ni sobre el botón
	local acc = 0
	box:SetScript("OnUpdate", function(self, elapsed)
		if layoutQueued then G:Layout() end
		if not G.db.autoClose then return end
		acc = acc + elapsed
		if acc < 0.1 then return end
		local over = MouseIsOver(self) or (G.button and MouseIsOver(G.button)) or (DropDownList1 and DropDownList1:IsShown())
		if over then self.idle = 0 else self.idle = (self.idle or 0) + acc end
		acc = 0
		if self.idle >= G.db.closeDelay then self:Hide() end
	end)

	-- Cerrar al pulsar un icono (opcional)
	G.OnButtonClicked = function()
		if G.db.closeOnClick then G:CloseContainer() end
	end
end

-- Al pulsar cualquier botón agrupado (para "cerrar al pulsar")
local hookedClick = setmetatable({}, { __mode = "k" })
local function HookClicks()
	for btn in pairs(grabbed) do
		if not hookedClick[btn] and btn:HasScript("OnClick") then
			hookedClick[btn] = true
			btn:HookScript("OnClick", function() if grabbed[btn] and G.OnButtonClicked then G.OnButtonClicked() end end)
		end
	end
end

-------------------------------------------------------------------------------------
-- Nuestro botón del minimapa
-------------------------------------------------------------------------------------
local function PlaceMinimapButton()
	local b, mm = G.button, G.db.minimap
	if not b then return end
	b:ClearAllPoints()
	if mm.free and mm.x and mm.y then
		b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", mm.x, mm.y)
	else
		local a = math.rad(mm.angle or 225)
		b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
	end
	if mm.hide then b:Hide() else b:Show() end
end
G.PlaceMinimapButton = PlaceMinimapButton

function G:SaveButtonFreePosition()
	local b = G.button
	if not b then return end
	local x, y = b:GetCenter()
	local s = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if x and y then G.db.minimap.x, G.db.minimap.y = x * s, y * s end
end

function G:UpdateButton()
	local b = G.button
	if not b then return end
	local n = 0
	for btn in pairs(grabbed) do if btn:IsShown() then n = n + 1 end end
	b.count:SetText(n > 0 and n or "")
	if G.db.showCount then b.count:Show() else b.count:Hide() end
	local on = G.db.enabled
	for _, sq in ipairs(b.squares) do sq:SetVertexColor(on and C.accent[1] or 0.5, on and C.accent[2] or 0.5, on and C.accent[3] or 0.5) end
end

local function ButtonTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("UltimateGRP |cff999999v" .. G.VERSION .. "|r")
	local n = 0
	for _ in pairs(grabbed) do n = n + 1 end
	GameTooltip:AddLine(G.db.enabled and L["TIP_COUNT"]:format(n) or L["TIP_OFF"], 1, 1, 1)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(G.db.openMode == "hover" and L["TIP_HOVER"] or L["TIP_LEFT"], 0.8, 0.8, 0.8)
	GameTooltip:AddLine(L["TIP_RIGHT"], 0.8, 0.8, 0.8)
	if not G.db.minimap.locked then GameTooltip:AddLine(L["TIP_DRAG"], 0.8, 0.8, 0.8) end
	GameTooltip:Show()
end

local function BuildMinimapButton()
	local b = CreateFrame("Button", "UltimateGRPButton", Minimap)
	G.button = b
	b:SetWidth(31); b:SetHeight(31)
	b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
	b:SetMovable(true)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetWidth(20); bg:SetHeight(20)
	bg:SetPoint("TOPLEFT", 7, -5)

	-- Icono: rejilla de 2x2 cuadros (un contenedor de iconos)
	b.squares = {}
	for i = 0, 3 do
		local sq = b:CreateTexture(nil, "ARTWORK")
		sq:SetTexture("Interface\\Buttons\\WHITE8X8")
		sq:SetWidth(5); sq:SetHeight(5)
		sq:SetPoint("CENTER", b, "TOPLEFT", 14.5 + (i % 2) * 6, -12.5 - math.floor(i / 2) * 6)
		b.squares[#b.squares + 1] = sq
	end

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetWidth(53); border:SetHeight(53)
	border:SetPoint("TOPLEFT")

	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -5, 5)

	b:SetScript("OnClick", function(self, button)
		GameTooltip:Hide()
		if button == "RightButton" then G:ToggleWindow() else G:ToggleContainer() end
	end)
	b:SetScript("OnEnter", function(self)
		if G.db.openMode == "hover" then G:OpenContainer() else ButtonTooltip(self) end
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		if G.db.minimap.locked then return end
		GameTooltip:Hide()
		if G.db.minimap.free then
			self:StartMoving()
		else
			self:SetScript("OnUpdate", function()
				local mx, my = Minimap:GetCenter()
				local cx, cy = GetCursorPosition()
				local scale = Minimap:GetEffectiveScale()
				G.db.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
				PlaceMinimapButton()
			end)
		end
	end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetScript("OnUpdate", nil)
		if G.db.minimap.free then G:SaveButtonFreePosition() end
		PlaceMinimapButton()
		if G.container:IsShown() then G:PlaceContainer() end
	end)
	PlaceMinimapButton()
end

-------------------------------------------------------------------------------------
-- Comandos: /ugrp  /ultimategrp
-------------------------------------------------------------------------------------
SLASH_ULTIMATEGRP1 = "/ugrp"
SLASH_ULTIMATEGRP2 = "/ultimategrp"
SlashCmdList["ULTIMATEGRP"] = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, arg = msg:match("^(%S*)%s*(.-)$")
	if cmd == "" or cmd == "config" or cmd == "ui" then
		G:ToggleWindow()
	elseif cmd == "show" or cmd == "abrir" or cmd == "open" then
		G:ToggleContainer()
	elseif cmd == "scan" or cmd == "buscar" then
		G:Scan(); G:Print(L["SCAN_DONE"]:format(#G:GetButtonList(false)))
	elseif cmd == "minimap" then
		local mm = G.db.minimap
		if arg == "on" then mm.hide = false
		elseif arg == "off" then mm.hide = true
		elseif arg == "reset" then mm.hide, mm.locked, mm.free, mm.angle, mm.x, mm.y = false, false, false, 225, nil, nil; G:Print(L["MINIMAP_RESET"])
		else mm.hide = not mm.hide end
		PlaceMinimapButton()
		if G.OnSettingsChanged then G:OnSettingsChanged() end
	elseif cmd == "add" or cmd == "añadir" or cmd == "anadir" then
		G:StartPicking()
	elseif cmd == "reset" then
		G:ResetDB(); G:Print(L["RESET_DONE"])
	else
		G:Print(L["HELP_CMD_BODY"]:gsub("\n", "  ·  "))
	end
end

-------------------------------------------------------------------------------------
-- Carga y búsqueda periódica (los addons crean sus botones en distintos momentos)
-------------------------------------------------------------------------------------
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:RegisterEvent("PLAYER_REGEN_ENABLED")

local scheduled = { 0.5, 2, 5, 10, 20 }
local elapsedTotal, nextScan, lastChildren, pollAcc = 0, 1, -1, 0

local function OnUpdate(self, elapsed)
	elapsedTotal = elapsedTotal + elapsed
	if scheduled[nextScan] and elapsedTotal >= scheduled[nextScan] then
		nextScan = nextScan + 1
		G:Scan(); HookClicks()
	end
	-- Cada 3 segundos: si el minimapa tiene botones nuevos, se vuelve a buscar
	pollAcc = pollAcc + elapsed
	if pollAcc >= 3 then
		pollAcc = 0
		local n = Minimap:GetNumChildren() + (MinimapBackdrop and MinimapBackdrop:GetNumChildren() or 0) + UIParent:GetNumChildren()
		if n ~= lastChildren then lastChildren = n; G:Scan(); HookClicks() end
	end
end

loader:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" and name == "UltimateGRP" then
		G:InitDB()
	elseif event == "PLAYER_LOGIN" then
		G:InitDB()
		BuildContainer()
		BuildMinimapButton()
		if G.BuildLauncher then G:BuildLauncher() end
		-- Avisos de LibDBIcon cuando un addon crea su icono
		local ldbi = LibStub and LibStub("LibDBIcon-1.0", true)
		if ldbi and ldbi.RegisterCallback then
			pcall(ldbi.RegisterCallback, G, "LibDBIcon_IconCreated", function() G:QueueLayout(); G:Scan(); HookClicks() end)
		end
		self:SetScript("OnUpdate", OnUpdate)
		G:Print(L["LOADED"]:format(G.VERSION))
	elseif event == "PLAYER_ENTERING_WORLD" then
		G:Scan(); HookClicks()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if G.scanAfterCombat then G.scanAfterCombat = nil; G:Scan(); HookClicks() end
	end
end)
