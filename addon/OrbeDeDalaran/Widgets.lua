-- Widgets con el estilo de WoW, pero con botones de orbe de adivinación en vez
-- de los botones rojos. Las texturas salen de companion/cmd/texgen.
--
-- Cada textura de botón mide 256x64: una tapa de 32 a cada lado y 192 en medio.
-- El botón se arma en tres piezas para estirarse sin deformar el orbe.

local _, ns = ...
local L = ns.L
local W = {}
ns.Widgets = W

local M = ns.MEDIA
local CAP = 32 / 256 -- ancho de una tapa en coordenadas de textura

local function slice(button, layer)
	local l = button:CreateTexture(nil, layer)
	local m = button:CreateTexture(nil, layer)
	local r = button:CreateTexture(nil, layer)
	l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT")
	r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT")
	m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
	l:SetTexCoord(0, CAP, 0, 1)
	m:SetTexCoord(CAP, 1 - CAP, 0, 1)
	r:SetTexCoord(1 - CAP, 1, 0, 1)
	return { l, m, r }
end

local function setFile(parts, file)
	for _, t in ipairs(parts) do t:SetTexture(file) end
end

local function sizeCaps(parts, h)
	parts[1]:SetWidth(h / 2)
	parts[3]:SetWidth(h / 2)
end

-- W.OrbButton(parent, "Preguntar", 110, 26, onClick)
function W.OrbButton(parent, label, width, height, onClick)
	height = height or 26
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width or 110, height)
	b.face = slice(b, "BACKGROUND")
	b.glow = slice(b, "HIGHLIGHT")
	sizeCaps(b.face, height)
	sizeCaps(b.glow, height)
	setFile(b.glow, M .. "OrbButton-Highlight")
	for _, t in ipairs(b.glow) do t:SetBlendMode("ADD") end

	local text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	text:SetPoint("CENTER", 0, 1)
	text:SetText(label)
	text:SetShadowOffset(1, -1)
	text:SetShadowColor(0, 0, 0, 1)
	for _, t in ipairs(b.face) do t:SetVertexColor(0.72, 0.62, 0.85) end -- más oscuro: el texto resalta
	b.text = text

	local function look()
		if not b:IsEnabled() then
			setFile(b.face, M .. "OrbButton-Disabled")
			text:SetFontObject("GameFontDisable")
		elseif b.down then
			setFile(b.face, M .. "OrbButton-Down")
			text:SetPoint("CENTER", 1, 0)
		else
			setFile(b.face, M .. "OrbButton-Up")
			text:SetFontObject("GameFontHighlight")
			text:SetPoint("CENTER", 0, 1)
		end
	end
	b:SetScript("OnMouseDown", function() if b:IsEnabled() then b.down = true; look() end end)
	b:SetScript("OnMouseUp", function() b.down = false; look() end)
	b:SetScript("OnEnable", look)
	b:SetScript("OnDisable", look)
	b:SetScript("OnShow", look)
	b:SetScript("OnClick", function(self, ...)
		PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 857)
		if onClick then onClick(self, ...) end
	end)
	b:SetScript("OnEnter", function(self)
		if self.tip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function b:SetLabel(s) text:SetText(s) end
	look()
	return b
end

-- Botón del minimapa: el orbe, arrastrable alrededor del borde.
function W.MinimapButton(onClick)
	local b = CreateFrame("Button", "OrbeDeDalaranMinimapButton", Minimap)
	b:SetSize(32, 32)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(M .. "Orb")
	icon:SetSize(22, 22)
	icon:SetPoint("CENTER")
	b.icon = icon
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(54, 54)
	border:SetPoint("TOPLEFT")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local function place()
		local a = math.rad(ns.db.minimap.angle or 200)
		local r = (Minimap:GetWidth() / 2) + 5
		b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
	end
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			ns.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
			self:ClearAllPoints()
			place()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine(ns.COLOR .. L["Orbe de Dalaran|r"])
		GameTooltip:AddLine(L["Clic: abrir o cerrar el orbe"], 1, 1, 1)
		GameTooltip:AddLine(L["Arrastrar: mover el botón"], 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	place()
	if ns.db.minimap.hide then b:Hide() end
	return b
end

-- Una fila de opciones (botones de radio), con su título encima.
-- W.Choice(parent, "Objetivo", { {"nivel", "Subir de nivel"}, ... }, get, set) -> frame
function W.Choice(parent, title, options, get, set)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(40)
	local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	t:SetPoint("TOPLEFT")
	t:SetText(title)
	local buttons, prev = {}, nil
	local function refresh()
		for _, b in ipairs(buttons) do b:SetChecked(get() == b.value) end
	end
	for _, o in ipairs(options) do
		local b = CreateFrame("CheckButton", nil, f, "UIRadioButtonTemplate")
		b.value = o[1]
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4) end
		local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("LEFT", b, "RIGHT", 2, 0)
		label:SetText(o[2])
		b:SetHitRectInsets(0, -label:GetStringWidth() - 4, 0, 0)
		b:SetScript("OnClick", function() set(o[1]); refresh() end)
		buttons[#buttons + 1] = b
		-- la siguiente opción va después del texto de esta
		prev = CreateFrame("Frame", nil, f)
		prev:SetSize(label:GetStringWidth() + 10, 1)
		prev:SetPoint("LEFT", b, "RIGHT", 0, 0)
	end
	f.Refresh = refresh
	refresh()
	return f
end

-- El orbe late mientras piensa: un pulso de brillo en una textura.
function W.Pulse(tex)
	local ag = tex:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(0.35)
	a:SetToAlpha(1)
	a:SetDuration(0.8)
	a:SetSmoothing("IN_OUT")
	return ag
end
