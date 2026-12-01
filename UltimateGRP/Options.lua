-------------------------------------------------------------------------------------
-- UltimateGRP - ventana de configuración
--   - Ventana propia con pestañas (General / Contenedor / Iconos / Minimapa)
--   - Vista previa a la derecha, visible en todas las pestañas: dibuja el contenedor
--     con los iconos reales que se han encontrado.
--   - Recuadros de explicación, botón del minimapa y acceso desde
--     Menú > Interfaz > AddOns > UltimateGRP. Misma estética que nuestros otros addons.
-------------------------------------------------------------------------------------
local G = UltimateGRP
local L = G.L

local C = {
	bg       = { 0.06, 0.07, 0.09, 0.97 },
	panel    = { 0.10, 0.11, 0.14, 1 },
	row      = { 0.12, 0.13, 0.17, 1 },
	rowHover = { 0.16, 0.18, 0.23, 1 },
	line     = { 0.27, 0.30, 0.36, 1 },
	accent   = { 0.40, 0.80, 1.00 },
	hint     = { 0.62, 0.64, 0.70 },
}
local FLAT = {
	bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
	edgeSize = 1, insets = { left = 0, right = 0, top = 0, bottom = 0 },
}
local W_CONTENT, COL2, HALF = 496, 252, 244

local win, launcher
local widgets, tabs, contents = {}, {}, {}
local previewPanel

-------------------------------------------------------------------------------------
-- Piezas básicas
-------------------------------------------------------------------------------------
local function Paint(f, bg, border)
	f:SetBackdrop(FLAT)
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

local function Text(parent, text, x, y, font, r, g, b, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	if width then fs:SetWidth(width) end
	fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
	if r then fs:SetTextColor(r, g, b) end
	fs:SetText(text)
	return fs
end

local function Tooltip(frame, title, body)
	if not (title or body) then return end
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(title or "", 1, 0.82, 0)
		if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Changed() G:Changed() end

local function Register(w) widgets[#widgets + 1] = w; return w end

-- Atenúa y bloquea un control cuando no aplica
local function Dependent(w, isEnabled)
	local base = w.refresh
	w.refresh = function()
		if base then base() end
		local ok = isEnabled()
		w:SetAlpha(ok and 1 or 0.4)
		if w.SetEnabledState then w:SetEnabledState(ok)
		elseif ok then w:Enable() else w:Disable() end
	end
end

-- Botón plano
local function NewButton(parent, label, x, y, w, h, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w); b:SetHeight(h)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Paint(b, C.row, C.line)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("CENTER")
	fs:SetText(label)
	b.label = fs
	b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.rowHover)); self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.row)); self:SetBackdropBorderColor(unpack(C.line)) end)
	b:SetScript("OnClick", onClick)
	return b
end

-- Fila con casilla
local function NewToggle(parent, label, x, y, w, h, get, set, tipTitle, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w); b:SetHeight(h)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Paint(b, C.row, C.line)
	local box = CreateFrame("Frame", nil, b)
	box:SetWidth(14); box:SetHeight(14)
	box:SetPoint("LEFT", b, "LEFT", 8, 0)
	Paint(box, { 0, 0, 0, 0.6 }, C.line)
	local check = box:CreateTexture(nil, "OVERLAY")
	check:SetTexture(C.accent[1], C.accent[2], C.accent[3], 1)
	check:SetPoint("TOPLEFT", 3, -3); check:SetPoint("BOTTOMRIGHT", -3, 3)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
	fs:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	fs:SetJustifyH("LEFT")
	fs:SetText(label)
	b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.rowHover)) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.row)) end)
	b:SetScript("OnClick", function() set(not get()); Changed() end)
	b.refresh = function()
		if get() then check:Show(); fs:SetTextColor(1, 1, 1) else check:Hide(); fs:SetTextColor(0.7, 0.7, 0.7) end
	end
	Tooltip(b, tipTitle, tip)
	return Register(b)
end

-- Selector con flechas (clic en el centro = siguiente, clic derecho = anterior)
--   values: lista fija o función que devuelve la lista (temas, perfiles...)
--   prefix: prefijo de los textos en L, o función que devuelve el texto de cada valor
local function NewCycle(parent, label, x, y, w, valuesArg, prefix, get, set, tip)
	local function list()
		if type(valuesArg) == "function" then return valuesArg() end
		return valuesArg
	end
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetWidth(w); holder:SetHeight(38)
	holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Text(holder, label, 2, 0, "GameFontNormalSmall")

	local box = CreateFrame("Button", nil, holder)
	box:SetWidth(w); box:SetHeight(22)
	box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -14)
	Paint(box, C.row, C.line)
	box:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	value:SetPoint("LEFT", 24, 0); value:SetPoint("RIGHT", -24, 0)

	local function index(values)
		local cur = get()
		for i = 1, #values do if values[i] == cur then return i end end
		return 1
	end
	local function step(d)
		local values = list()
		if #values == 0 then return end
		local i = index(values) + d
		if i > #values then i = 1 elseif i < 1 then i = #values end
		set(values[i]); Changed()
	end
	local function Arrow(side, d)
		local a = CreateFrame("Button", nil, box)
		a:SetWidth(20); a:SetHeight(20)
		a:SetPoint(side, box, side, side == "LEFT" and 1 or -1, 0)
		local page = (d < 0) and "Prev" or "Next"
		a:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Up")
		a:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Down")
		a:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Disabled")
		a:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		a:SetScript("OnClick", function() step(d) end)
		return a
	end
	local prev, nextB = Arrow("LEFT", -1), Arrow("RIGHT", 1)
	box:SetScript("OnClick", function(_, button) step(button == "RightButton" and -1 or 1) end)
	box:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
	box:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(C.line)) end)
	Tooltip(box, label, tip)

	holder.SetEnabledState = function(_, ok)
		if ok then box:Enable(); prev:Enable(); nextB:Enable() else box:Disable(); prev:Disable(); nextB:Disable() end
	end
	holder.refresh = function()
		if type(prefix) == "function" then value:SetText(prefix(get())) else value:SetText(L[prefix .. tostring(get())]) end
	end
	return Register(holder)
end

-- Campo de texto con etiqueta
local function NewEditBox(parent, label, x, y, w, onEnter)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetWidth(w); holder:SetHeight(38)
	holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Text(holder, label, 2, 0, "GameFontNormalSmall")
	local box = CreateFrame("EditBox", nil, holder)
	box:SetWidth(w); box:SetHeight(22)
	box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -14)
	Paint(box, { 0, 0, 0, 0.6 }, C.line)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetTextInsets(6, 6, 0, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(32)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus(); if onEnter then onEnter(self:GetText()) end end)
	box:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
	box:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(C.line)) end)
	holder.box = box
	return holder
end

-- Barra deslizante
local sliderCount = 0
local function NewSlider(parent, label, minV, maxV, stepV, fmt, x, y, w, get, set, tip)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetWidth(w); holder:SetHeight(40)
	holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Text(holder, label, 0, 0, "GameFontNormalSmall")
	local valueFS = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	valueFS:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)

	sliderCount = sliderCount + 1
	local s = CreateFrame("Slider", "UltimateGRPSlider" .. sliderCount, holder)
	s:SetOrientation("HORIZONTAL")
	s:SetWidth(w); s:SetHeight(14)
	s:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -16)
	Paint(s, { 0, 0, 0, 0.6 }, C.line)
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	local thumb = s:GetThumbTexture()
	thumb:SetWidth(18); thumb:SetHeight(22)
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(stepV)
	s:EnableMouseWheel(true)

	local updating = false
	local function snap(v)
		v = math.floor((v - minV) / stepV + 0.5) * stepV + minV
		if v < minV then v = minV elseif v > maxV then v = maxV end
		return tonumber(string.format("%.4f", v))
	end
	s:SetScript("OnValueChanged", function(self, v)
		if updating then return end
		v = snap(v)
		valueFS:SetText(fmt:format(v))
		if v ~= get() then set(v); Changed() end
	end)
	s:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(snap((get() or minV) + delta * stepV))
	end)
	Tooltip(s, label, tip)

	holder.SetEnabledState = function(_, ok) s:EnableMouse(ok); s:EnableMouseWheel(ok) end
	holder.refresh = function()
		local v = get()
		updating = true; s:SetValue(v); updating = false
		valueFS:SetText(fmt:format(v))
	end
	return Register(holder)
end

-- Recuadro de explicación (el alto se ajusta al texto)
local function HelpBox(parent, title, body, x, y, w)
	local box = CreateFrame("Frame", nil, parent)
	box:SetWidth(w)
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Paint(box, C.panel, C.line)
	Text(box, title, 10, -8, "GameFontNormal")
	local fs = Text(box, body, 10, -26, "GameFontHighlightSmall", 0.85, 0.85, 0.85, w - 20)
	box.refresh = function() box:SetHeight(math.max(48, 26 + fs:GetStringHeight() + 12)) end
	box:SetHeight(120)
	return Register(box)
end

-------------------------------------------------------------------------------------
-- Vista previa: el contenedor con los iconos encontrados
-------------------------------------------------------------------------------------
local PREVIEW_MAX = 24

local function RefreshPreview()
	local p = previewPanel
	if not p then return end
	local db = G.db
	-- Igual que el contenedor real: solo los iconos que su addon muestra
	local list = {}
	for _, name in ipairs(G:GetButtonList(false)) do
		local b = G.known[name]
		if b and b:IsShown() then list[#list + 1] = name end
	end
	local n = #list
	local shownN = math.min(n, PREVIEW_MAX)
	local fake = (n == 0)
	if fake then shownN = 6 end
	local w, h = G:ContainerSize(shownN)

	local box = p.mock
	box:SetWidth(w); box:SetHeight(h)
	box:SetBackdropColor(G.COLORS.bg[1], G.COLORS.bg[2], G.COLORS.bg[3], db.bgAlpha)
	box:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], math.max(db.bgAlpha, 0.4))
	local scale = math.min(db.scale, (p.box:GetWidth() - 12) / w, (p.box:GetHeight() - 12) / h)
	box:SetScale(math.max(scale, 0.2))
	if db.showTitle then box.title:Show(); box.count:Show() else box.title:Hide(); box.count:Hide() end
	box.count:SetText(n)

	local top = db.padding + (db.showTitle and 18 or 0)
	for i = 1, PREVIEW_MAX do
		local ic = box.icons[i]
		if i <= shownN then
			local col = (i - 1) % db.columns
			local row = math.floor((i - 1) / db.columns)
			ic:ClearAllPoints()
			ic:SetWidth(db.iconSize); ic:SetHeight(db.iconSize)
			ic:SetPoint("TOPLEFT", box, "TOPLEFT", db.padding + col * (db.iconSize + db.spacing), -(top + row * (db.iconSize + db.spacing)))
			ic.tex:SetTexture(fake and "Interface\\Icons\\INV_Misc_QuestionMark" or G:GetIcon(G.known[list[i]]))
			ic:SetAlpha(fake and 0.35 or 1)
			ic:Show()
		else
			ic:Hide()
		end
	end

	local total = #G:GetButtonList(true)
	p.desc:SetText((db.enabled and L["PREV_COUNT"]:format(n, total - n) or L["PREV_OFF"]) .. "\n"
		.. L["PREV_OPEN_" .. db.openMode] .. "\n"
		.. L["PREV_POS_" .. db.position] .. "\n"
		.. (db.autoClose and L["PREV_AUTOCLOSE"]:format(db.closeDelay) or L["PREV_NOAUTOCLOSE"])
		.. (fake and ("\n" .. L["PREV_EXAMPLE"]) or ""))
end

local function BuildPreview(parent)
	local p = CreateFrame("Frame", nil, parent)
	previewPanel = p
	p:SetWidth(228); p:SetHeight(470)
	p:SetPoint("TOPLEFT", parent, "TOPLEFT", 520, -66)
	Paint(p, C.panel, C.line)
	Text(p, L["PREVIEW"], 10, -8, "GameFontNormalSmall", C.hint[1], C.hint[2], C.hint[3])
	Text(p, L["PREV_TITLE"], 10, -24, "GameFontNormalSmall")

	p.box = CreateFrame("Frame", nil, p)
	p.box:SetWidth(212); p.box:SetHeight(300)
	p.box:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -40)
	Paint(p.box, { 0.03, 0.035, 0.05, 1 }, C.line)

	local box = CreateFrame("Frame", nil, p.box)
	p.mock = box
	box:SetPoint("CENTER", p.box, "CENTER")
	box:SetBackdrop(G.FLAT)
	box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	box.title:SetPoint("TOPLEFT", 8, -6)
	box.title:SetText("UltimateGRP")
	box.title:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
	box.count = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	box.count:SetPoint("TOPRIGHT", -8, -6)
	box.count:SetTextColor(C.hint[1], C.hint[2], C.hint[3])
	box.icons = {}
	for i = 1, PREVIEW_MAX do
		local ic = CreateFrame("Frame", nil, box)
		ic.tex = ic:CreateTexture(nil, "ARTWORK")
		ic.tex:SetAllPoints()
		ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		box.icons[i] = ic
	end

	NewButton(p, L["OPEN_NOW"], 8, -348, 104, 22, function() G:OpenContainer() end)
	NewButton(p, L["SCAN_NOW"], 116, -348, 104, 22, function()
		G:Scan(); G:Print(L["SCAN_DONE"]:format(#G:GetButtonList(false)))
	end)
	p.desc = Text(p, "", 10, -380, "GameFontHighlightSmall", 0.85, 0.85, 0.85, 208)
	p.refresh = RefreshPreview
	Register(p)
end

-------------------------------------------------------------------------------------
-- Lista de iconos (pestaña Iconos)
-------------------------------------------------------------------------------------
local ROWS, ROW_H = 10, 26

local function BuildButtonList(parent, x, y, w)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetWidth(w); holder:SetHeight(ROWS * ROW_H + 8)
	holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	Paint(holder, C.panel, C.line)
	holder.offset = 0
	holder.rows = {}

	local function Arrow(row, side, d)
		local a = CreateFrame("Button", nil, row)
		a:SetWidth(18); a:SetHeight(18)
		local page = (d < 0) and "Prev" or "Next"
		a:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Up")
		a:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Down")
		a:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-Disabled")
		a:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		-- flechas giradas 90 grados a la derecha: la de "anterior" apunta arriba y la de "siguiente" abajo
		local tc = { 0, 1, 1, 1, 0, 0, 1, 0 }
		for _, t in ipairs({ a:GetNormalTexture(), a:GetPushedTexture(), a:GetDisabledTexture() }) do
			t:SetTexCoord(tc[1], tc[2], tc[3], tc[4], tc[5], tc[6], tc[7], tc[8])
		end
		a:SetScript("OnClick", function() if row.name then G:MoveButton(row.name, d) end end)
		return a
	end

	for i = 1, ROWS do
		local row = CreateFrame("Button", nil, holder)
		row:SetWidth(w - 24); row:SetHeight(ROW_H - 2)
		row:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, -4 - (i - 1) * ROW_H)
		Paint(row, C.row, C.row)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetWidth(18); row.icon:SetHeight(18)
		row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
		row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		row.check = CreateFrame("Frame", nil, row)
		row.check:SetWidth(14); row.check:SetHeight(14)
		row.check:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
		Paint(row.check, { 0, 0, 0, 0.6 }, C.line)
		row.mark = row.check:CreateTexture(nil, "OVERLAY")
		row.mark:SetTexture(C.accent[1], C.accent[2], C.accent[3], 1)
		row.mark:SetPoint("TOPLEFT", 3, -3); row.mark:SetPoint("BOTTOMRIGHT", -3, 3)
		row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.label:SetPoint("LEFT", row.check, "RIGHT", 8, 0)
		row.label:SetPoint("RIGHT", row, "RIGHT", -48, 0)
		row.label:SetJustifyH("LEFT")
		row.up = Arrow(row, "RIGHT", -1); row.up:SetPoint("RIGHT", row, "RIGHT", -24, 0)
		row.down = Arrow(row, "RIGHT", 1); row.down:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		row:SetScript("OnClick", function(self, button)
			if not self.name then return end
			if button == "RightButton" then
				if G.db.extra[self.name] then G:ForgetExtra(self.name) end
			else
				G:SetIgnored(self.name, not G.db.ignored[self.name])
			end
		end)
		row:SetScript("OnEnter", function(self)
			self:SetBackdropColor(unpack(C.rowHover))
			if self.name then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(G:DisplayName(self.name), 1, 0.82, 0)
				GameTooltip:AddLine(self.name, 0.6, 0.6, 0.6)
				GameTooltip:AddLine(L["LIST_TIP"], 1, 1, 1, true)
				if G.db.extra[self.name] then GameTooltip:AddLine(L["LIST_TIP_EXTRA"], 0.4, 0.8, 1, true) end
				GameTooltip:Show()
			end
		end)
		row:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.row)); GameTooltip:Hide() end)
		holder.rows[i] = row
	end

	-- Barra de desplazamiento sencilla
	local up = CreateFrame("Button", nil, holder, "UIPanelScrollUpButtonTemplate")
	up:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -2, -4)
	local down = CreateFrame("Button", nil, holder, "UIPanelScrollDownButtonTemplate")
	down:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -2, 4)
	holder.empty = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	holder.empty:SetPoint("CENTER")
	holder.empty:SetTextColor(C.hint[1], C.hint[2], C.hint[3])
	holder.empty:SetText(L["LIST_EMPTY"])

	local function Refresh()
		local list = G:GetButtonList(true)
		local maxOff = math.max(0, #list - ROWS)
		if holder.offset > maxOff then holder.offset = maxOff end
		local custom = G.db.sortMode == "custom"
		for i = 1, ROWS do
			local row = holder.rows[i]
			local name = list[i + holder.offset]
			row.name = name
			if name then
				local btn = G.known[name]
				local inside = not G.db.ignored[name] and G:ShouldGrab(name)
				row.icon:SetTexture(G:GetIcon(btn))
				row.label:SetText(G:DisplayName(name) .. (G.db.extra[name] and " |cff66ccff*|r" or "")
					.. ((btn and not btn:IsShown()) and ("  |cff888888" .. L["LIST_HIDDEN"] .. "|r") or ""))
				if inside then row.mark:Show(); row.label:SetTextColor(1, 1, 1) else row.mark:Hide(); row.label:SetTextColor(0.6, 0.6, 0.6) end
				row.up:SetAlpha(custom and 1 or 0.35); row.down:SetAlpha(custom and 1 or 0.35)
				row:Show()
			else
				row:Hide()
			end
		end
		if holder.offset > 0 then up:Enable() else up:Disable() end
		if holder.offset < maxOff then down:Enable() else down:Disable() end
		if #list == 0 then holder.empty:Show() else holder.empty:Hide() end
		holder.count = #list
	end
	local function Scroll(d)
		holder.offset = math.max(0, holder.offset + d)
		Refresh()
	end
	up:SetScript("OnClick", function() Scroll(-1) end)
	down:SetScript("OnClick", function() Scroll(1) end)
	holder:EnableMouseWheel(true)
	holder:SetScript("OnMouseWheel", function(_, delta) Scroll(-delta) end)
	holder.refresh = Refresh
	return Register(holder)
end

-------------------------------------------------------------------------------------
-- Ventana
-------------------------------------------------------------------------------------
local function RefreshAll()
	for i = 1, #widgets do if widgets[i].refresh then widgets[i].refresh() end end
end

local function SelectTab(index)
	for i, tab in ipairs(tabs) do
		local on = (i == index)
		if on then contents[i]:Show() else contents[i]:Hide() end
		tab:SetBackdropColor(unpack(on and C.rowHover or C.row))
		tab:SetBackdropBorderColor(unpack(on and { C.accent[1], C.accent[2], C.accent[3], 1 } or C.line))
		tab.label:SetTextColor(on and 1 or 0.7, on and 1 or 0.7, on and 1 or 0.7)
	end
end

local function BuildWindow()
	win = CreateFrame("Frame", "UltimateGRPWindow", UIParent)
	G.window = win
	win:SetWidth(760); win:SetHeight(580)
	win:SetPoint("CENTER")
	win:SetFrameStrata("DIALOG")
	win:SetFrameLevel(20)
	win:SetToplevel(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	Paint(win, C.bg, C.line)
	tinsert(UISpecialFrames, "UltimateGRPWindow")

	local title = Text(win, "UltimateGRP", 14, -12, "GameFontNormalLarge", C.accent[1], C.accent[2], C.accent[3])
	local ver = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
	ver:SetTextColor(C.hint[1], C.hint[2], C.hint[3])
	ver:SetText("v" .. G.VERSION)
	Text(win, L["ADDON_SUB"], 14, -34, "GameFontHighlightSmall", C.hint[1], C.hint[2], C.hint[3])

	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)

	local sep = win:CreateTexture(nil, "ARTWORK")
	sep:SetTexture(C.line[1], C.line[2], C.line[3], 1)
	sep:SetHeight(1)
	sep:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -56)
	sep:SetPoint("TOPRIGHT", win, "TOPRIGHT", -12, -56)

	-- Pestañas
	local names = { L["TAB_GENERAL"], L["TAB_CONTAINER"], L["TAB_ICONS"], L["TAB_MINIMAP"] }
	for i, n in ipairs(names) do
		local tab = NewButton(win, n, 12 + (i - 1) * 125, -66, 121, 24, function() SelectTab(i) end)
		tab:SetScript("OnEnter", nil); tab:SetScript("OnLeave", nil)
		tabs[i] = tab
		local content = CreateFrame("Frame", nil, win)
		content:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -100)
		content:SetWidth(W_CONTENT); content:SetHeight(430)
		contents[i] = content
	end
	local db = function() return G.db end
	local function rescan() G:Scan() end
	local function on() return db().enabled end

	-- Pestaña 1: General -------------------------------------------------------------
	local g = contents[1]
	NewToggle(g, L["OPT_ENABLED"], 0, -4, W_CONTENT, 28,
		function() return db().enabled end, function(v) db().enabled = v; rescan() end,
		L["OPT_ENABLED"], L["OPT_ENABLED_TIP"])
	local c1 = NewCycle(g, L["OPT_OPEN"], 0, -44, HALF, G.OPEN_MODES, "OPEN_",
		function() return db().openMode end, function(v) db().openMode = v end, L["OPT_OPEN_TIP"])
	local c2 = NewCycle(g, L["OPT_POSITION"], COL2, -44, HALF, G.POSITIONS, "POS_",
		function() return db().position end,
		function(v)
			db().position = v
			if v == "free" and not db().free.x and G.container:IsShown() then G:SaveFreePosition() end
		end, L["OPT_POSITION_TIP"])
	local t1 = NewToggle(g, L["OPT_AUTOCLOSE"], 0, -92, HALF, 24,
		function() return db().autoClose end, function(v) db().autoClose = v end, L["OPT_AUTOCLOSE"], L["OPT_AUTOCLOSE_TIP"])
	local s1 = NewSlider(g, L["OPT_CLOSEDELAY"], 0.5, 5, 0.5, "%.1f s", COL2 + 8, -88, 228,
		function() return db().closeDelay end, function(v) db().closeDelay = v end, L["OPT_CLOSEDELAY_TIP"])
	Dependent(s1, function() return on() and db().autoClose end)
	local t2 = NewToggle(g, L["OPT_CLOSECLICK"], 0, -124, W_CONTENT, 24,
		function() return db().closeOnClick end, function(v) db().closeOnClick = v end, L["OPT_CLOSECLICK"], L["OPT_CLOSECLICK_TIP"])
	local t3 = NewToggle(g, L["OPT_BLIZZARD"], 0, -154, W_CONTENT, 24,
		function() return db().includeBlizzard end, function(v) db().includeBlizzard = v; rescan() end, L["OPT_BLIZZARD"], L["OPT_BLIZZARD_TIP"])
	for _, w in ipairs({ c1, c2, t1, t2, t3 }) do Dependent(w, on) end
	HelpBox(g, L["HELP_HOW_TITLE"], L["HELP_HOW_BODY"], 0, -192, W_CONTENT)

	-- Pestaña 2: Contenedor ----------------------------------------------------------
	local c = contents[2]
	NewSlider(c, L["OPT_COLUMNS"], 1, 12, 1, "%d", 8, -6, 228,
		function() return db().columns end, function(v) db().columns = v end, L["OPT_COLUMNS_TIP"])
	NewSlider(c, L["OPT_ICONSIZE"], 16, 48, 1, "%d px", COL2 + 8, -6, 228,
		function() return db().iconSize end, function(v) db().iconSize = v end, L["OPT_ICONSIZE_TIP"])
	NewSlider(c, L["OPT_SPACING"], 0, 16, 1, "%d px", 8, -56, 228,
		function() return db().spacing end, function(v) db().spacing = v end)
	NewSlider(c, L["OPT_PADDING"], 2, 20, 1, "%d px", COL2 + 8, -56, 228,
		function() return db().padding end, function(v) db().padding = v end)
	NewSlider(c, L["OPT_SCALE"], 0.5, 2, 0.05, "%.2f", 8, -106, 228,
		function() return db().scale end, function(v) db().scale = v end, L["OPT_SCALE_TIP"])
	NewSlider(c, L["OPT_BGALPHA"], 0, 1, 0.05, "%.2f", COL2 + 8, -106, 228,
		function() return db().bgAlpha end, function(v) db().bgAlpha = v end, L["OPT_BGALPHA_TIP"])
	NewToggle(c, L["OPT_TITLE"], 0, -156, HALF, 24,
		function() return db().showTitle end, function(v) db().showTitle = v end, L["OPT_TITLE"], L["OPT_TITLE_TIP"])
	NewToggle(c, L["OPT_COUNT"], COL2, -156, HALF, 24,
		function() return db().showCount end, function(v) db().showCount = v end, L["OPT_COUNT"], L["OPT_COUNT_TIP"])
	NewButton(c, L["OPT_LAYOUT_RESET"], 0, -192, 200, 22, function()
		local d = G.DEFAULTS
		for _, k in ipairs({ "columns", "iconSize", "spacing", "padding", "scale", "bgAlpha", "showTitle", "showCount" }) do db()[k] = d[k] end
		Changed()
	end)
	HelpBox(c, L["HELP_LAYOUT_TITLE"], L["HELP_LAYOUT_BODY"], 0, -226, W_CONTENT)

	-- Pestaña 3: Iconos -------------------------------------------------------------
	local ic = contents[3]
	NewCycle(ic, L["OPT_SORT"], 0, -4, HALF, G.SORT_MODES, "SORT_",
		function() return db().sortMode end,
		function(v)
			db().sortMode = v
			if v == "custom" and #db().order == 0 then db().order = G:GetButtonList(true) end
		end, L["OPT_SORT_TIP"])
	local countFS = Text(ic, "", COL2 + 4, -24, "GameFontHighlightSmall", 0.85, 0.85, 0.85, HALF)
	Register({ refresh = function()
		local all, inside = #G:GetButtonList(true), #G:GetButtonList(false)
		countFS:SetText(L["LIST_COUNT"]:format(all, inside))
	end })
	BuildButtonList(ic, 0, -50, W_CONTENT)
	local addBtn = NewButton(ic, L["PICK_START"], 0, -356, W_CONTENT, 24, function() G:StartPicking() end)
	Tooltip(addBtn, L["PICK_START"], L["PICK_TIP"])
	NewButton(ic, L["LIST_ALL"], 0, -324, 160, 22, function()
		for name in pairs(G.known) do db().ignored[name] = nil end
		rescan()
	end)
	NewButton(ic, L["LIST_NONE"], 168, -324, 160, 22, function()
		for name in pairs(G.known) do db().ignored[name] = true end
		rescan()
	end)
	NewButton(ic, L["SCAN_NOW"], 336, -324, 160, 22, function()
		G:Scan(); G:Print(L["SCAN_DONE"]:format(#G:GetButtonList(false)))
	end)
	Text(ic, L["LIST_HINT"], 2, -388, "GameFontHighlightSmall", C.hint[1], C.hint[2], C.hint[3], W_CONTENT)

	-- Pestaña 4: Minimapa ------------------------------------------------------------
	local m = contents[4]
	NewToggle(m, L["OPT_MINIMAP_SHOW"], 0, -4, W_CONTENT, 26,
		function() return not db().minimap.hide end, function(v) db().minimap.hide = not v end,
		L["OPT_MINIMAP_SHOW"], L["OPT_MINIMAP_SHOW_TIP"])
	local moveToggle = NewToggle(m, L["OPT_MINIMAP_MOVE"], 0, -34, W_CONTENT, 26,
		function() return not db().minimap.locked end, function(v) db().minimap.locked = not v end,
		L["OPT_MINIMAP_MOVE"], L["OPT_MINIMAP_MOVE_TIP"])
	Dependent(moveToggle, function() return not db().minimap.hide end)
	local freeToggle = NewToggle(m, L["OPT_MINIMAP_FREE"], 0, -64, W_CONTENT, 26,
		function() return db().minimap.free end,
		function(v)
			local mm = db().minimap
			if v and not (mm.x and mm.y) then G:SaveButtonFreePosition() end
			mm.free = v
		end,
		L["OPT_MINIMAP_FREE"], L["OPT_MINIMAP_FREE_TIP"])
	Dependent(freeToggle, function() return not db().minimap.hide and not db().minimap.locked end)
	Text(m, L["OPT_MINIMAP_HINT"], 2, -98, "GameFontHighlightSmall", C.hint[1], C.hint[2], C.hint[3], W_CONTENT)
	HelpBox(m, L["HELP_CMD_TITLE"], L["HELP_CMD_BODY"], 0, -122, W_CONTENT)

	-- Vista previa y pie --------------------------------------------------------------
	BuildPreview(win)
	NewButton(win, L["OPT_RESET"], 12, -544, 160, 24, function() StaticPopup_Show("ULTIMATEGRP_RESET") end)
	local author = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	author:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 28)
	author:SetText(L["AUTHOR"])
	local discord = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	discord:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 14)
	discord:SetText(L["DISCORD"])

	win:SetScript("OnShow", RefreshAll)
	SelectTab(1)
	win:Hide()
end

StaticPopupDialogs["ULTIMATEGRP_RESET"] = {
	text = L["RESET_CONFIRM"],
	button1 = L["YES"], button2 = L["NO"],
	OnAccept = function() G:ResetDB(); G:Print(L["RESET_DONE"]) end,
	timeout = 0, whileDead = 1, hideOnEscape = 1,
}

-------------------------------------------------------------------------------------
-- API usada por Core.lua
-------------------------------------------------------------------------------------
function G:ToggleWindow(forceShow)
	if not win then BuildWindow() end
	if win:IsShown() and not forceShow then win:Hide() else win:Show(); RefreshAll() end
end

function G:OnSettingsChanged()
	if win and win:IsShown() then RefreshAll() end
end

-- Acceso desde Menú > Interfaz > AddOns
function G:BuildLauncher()
	if launcher then return end
	launcher = CreateFrame("Frame", "UltimateGRPOptions", UIParent)
	launcher.name = "UltimateGRP"
	local title = launcher:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", launcher, "TOPLEFT", 16, -16)
	title:SetText("UltimateGRP  |cff999999v" .. G.VERSION .. "|r")
	local desc = launcher:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	desc:SetWidth(380); desc:SetJustifyH("LEFT")
	desc:SetText(L["LAUNCHER_DESC"])
	local open = CreateFrame("Button", "UltimateGRPOpenButton", launcher, "UIPanelButtonTemplate")
	open:SetWidth(220); open:SetHeight(24)
	open:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -14)
	open:SetText(L["LAUNCHER_OPEN"])
	open:SetScript("OnClick", function()
		if InterfaceOptionsFrame then HideUIPanel(InterfaceOptionsFrame) end
		if GameMenuFrame then HideUIPanel(GameMenuFrame) end
		G:ToggleWindow(true)
	end)
	-- v1.0.0.3: créditos
	local credits = launcher:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	credits:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -16)
	credits:SetWidth(560); credits:SetJustifyH("LEFT")
	credits:SetText(L["CREDITS"])
	InterfaceOptions_AddCategory(launcher)
end
