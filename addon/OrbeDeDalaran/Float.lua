-- El orbe flotante: lo que queda en pantalla con la ventana minimizada. Se
-- arrastra a donde quieras; un clic abre la ventana. Su etiqueta dice en qué
-- anda el orbe ("Pensando…", "¡Respuesta!") y la insignia cuenta las respuestas
-- que llegaron sin que las leyeras.

local _, ns = ...
local L = ns.L
local F = {}
ns.Float = F
local M = ns.MEDIA

local frame, glow, pulse, tag, tagText, badge, badgeText
local state, unread = "idle", 0

local LABEL = {
	thinking = L["|cffd9c2ffPensando…|r"],
	answer = L["|cffffd200¡Respuesta!|r"],
	waiting = L["|cff9d9d9d¿Programa abierto?|r"],
}

local function save()
	local p, _, _, x, y = frame:GetPoint()
	local f = ns.db.float
	f.point, f.x, f.y = p, x, y
end

local function build()
	local f = CreateFrame("Button", "OrbeDeDalaranFloat", UIParent)
	frame = f
	f:SetSize(56, 56)
	local pos = ns.db.float
	f:SetPoint(pos.point or "TOPLEFT", UIParent, pos.point or "TOPLEFT", pos.x or 70, pos.y or -140)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local orb = f:CreateTexture(nil, "ARTWORK")
	orb:SetTexture(M .. "Orb")
	orb:SetAllPoints()
	glow = f:CreateTexture(nil, "OVERLAY")
	glow:SetTexture(M .. "Orb")
	glow:SetBlendMode("ADD")
	glow:SetAllPoints()
	glow:SetAlpha(0)
	pulse = ns.Widgets.Pulse(glow)
	local hl = f:CreateTexture(nil, "HIGHLIGHT")
	hl:SetTexture(M .. "Orb")
	hl:SetBlendMode("ADD")
	hl:SetAlpha(0.35)
	hl:SetAllPoints()

	tag = f:CreateTexture(nil, "BACKGROUND")
	tag:SetTexture(M .. "Tag")
	tag:SetSize(104, 22)
	tag:SetPoint("TOP", f, "BOTTOM", 0, 4)
	tagText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	tagText:SetPoint("CENTER", tag, "CENTER", 0, 0)

	badge = f:CreateTexture(nil, "OVERLAY", nil, 2)
	badge:SetTexture(M .. "Badge")
	badge:SetSize(22, 22)
	badge:SetPoint("TOPRIGHT", 4, 4)
	badgeText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	badgeText:SetPoint("CENTER", badge, "CENTER", 0, 0)
	badgeText:SetDrawLayer("OVERLAY", 3)

	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	f:SetScript("OnClick", function() ns.Window.Show() end)
	f:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(ns.COLOR .. L["Orbe de Dalaran|r"])
		if state == "thinking" then GameTooltip:AddLine(L["Pensando tu pregunta…"], 0.85, 0.76, 1) end
		if unread > 0 then GameTooltip:AddLine((L["%d respuesta%s sin leer"]):format(unread, unread == 1 and "" or "s"), 1, 0.82, 0) end
		GameTooltip:AddLine(L["Clic: abrir el orbe"], 1, 1, 1)
		GameTooltip:AddLine(L["Arrastrar: mover"], 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function F.Refresh()
	if not frame then return end
	local label = LABEL[state]
	tag:SetShown(label ~= nil)
	tagText:SetText(label or "")
	if state == "thinking" then
		pulse:Play()
	else
		pulse:Stop()
		glow:SetAlpha(state == "answer" and 0.55 or 0)
	end
	badge:SetShown(unread > 0)
	badgeText:SetText(unread > 9 and "9+" or (unread > 0 and tostring(unread) or ""))
end

function F.SetState(s)
	state = s
	F.Refresh()
end

-- Una respuesta que llegó con la ventana cerrada.
function F.AddUnread()
	unread = unread + 1
	F.SetState("answer")
	PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081)
end

function F.ClearUnread()
	unread = 0
	if state == "answer" then state = "idle" end
	F.Refresh()
end

function F.Show()
	if ns.db.float.off then return end
	if not frame then build() end
	frame:Show()
	F.Refresh()
end

function F.Hide()
	if frame then frame:Hide() end
end

ns.Command("flotante", function()
	ns.db.float.off = not ns.db.float.off
	if ns.db.float.off then F.Hide() else F.Show() end
	ns.Print(L["Orbe flotante %s."], ns.db.float.off and L["apagado (queda el botón del minimapa)"] or "encendido")
end, L["muestra u oculta el orbe flotante"])
