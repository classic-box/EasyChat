local surface_SetMaterial = _G.surface.SetMaterial
local surface_SetDrawColor = _G.surface.SetDrawColor
local surface_DrawTexturedRect = _G.surface.DrawTexturedRect

local render_SetScissorRect = _G.render.SetScissorRect
local render_UpdateScreenEffectTexture = _G.render.UpdateScreenEffectTexture

local ScrW, ScrH = _G.ScrW, _G.ScrH

local BLUR_CVAR = GetConVar("easychat_background_blur")
local RADIUS = 3

function EasyChat.DrawWindowBox(x, y, w, h, fill, border, tl, tr, bl, br, thickness)
	local rndx = not EasyChat.UseDermaSkin and classicbox and classicbox.rndx

	if rndx then
		local flags = bit.bor(tl and 0 or rndx.NO_TL, tr and 0 or rndx.NO_TR, bl and 0 or rndx.NO_BL, br and 0 or rndx.NO_BR)

		if fill then
			rndx.Draw(RADIUS, x, y, w, h, fill, flags)
		end

		if border then
			rndx.DrawOutlined(RADIUS, x, y, w, h, border, thickness or 1, flags)
		end

		return
	end

	if fill then
		surface_SetDrawColor(fill)
		surface.DrawRect(x, y, w, h)
	end

	if border then
		surface_SetDrawColor(border)
		surface.DrawOutlinedRect(x, y, w, h, thickness or 1)
	end
end

function EasyChat.DrawControlBox(w, h, fill, border, thickness)
	EasyChat.DrawWindowBox(0, 0, w, h, fill, border, true, true, true, true, thickness)
end

function EasyChat.PaintPicker(self, w, h)
	local border = EasyChat.OutlayOutlineColor
	EasyChat.DrawControlBox(w, h, EasyChat.TabColor, border.a == 0 and EasyChat.OutlayColor or border)
end

function EasyChat.PaintWindow(self, w, h, header_border)
	EasyChat.DrawWindowBox(0, 0, w, 25, EasyChat.OutlayColor, header_border, true, true)
	EasyChat.DrawWindowBox(0, 25, w, h - 25, EasyChat.TabColor, nil, false, false, true, true)
	EasyChat.DrawWindowBox(0, 0, w, h, nil, EasyChat.OutlayOutlineColor, true, true, true, true)
end

local blur = Material("pp/blurscreen")

local function blur_rect(x, y, w, h, layers, quality)
	if not BLUR_CVAR then
		BLUR_CVAR = GetConVar("easychat_background_blur")
	end

	if not BLUR_CVAR:GetBool() then return end
	local rndx = classicbox and classicbox.rndx

	if rndx then
		rndx.Rect(x, y, w, h):Rad(RADIUS):Blur(0.4):Draw()
		return
	end

	surface_SetMaterial(blur)
	surface_SetDrawColor(255, 255, 255)

	render_SetScissorRect(x, y, x + w, y + h, true)
		for i = 1, layers do
			blur:SetFloat("$blur", (i / layers) * quality)
			blur:Recompute()

			render_UpdateScreenEffectTexture()
			surface_DrawTexturedRect(0, 0, ScrW(), ScrH())
		end
	render_SetScissorRect(0, 0, 0, 0, false)
end

-- we cant use weak keys here because gmod crashes when it calls IsValid when a key gets gcd
local blur_panels = {}
hook.Add("HUDPaint", "EasyChatBlur", function()
	for panel, data in pairs(blur_panels) do
		if not IsValid(panel) then
			blur_panels[panel] = nil
		elseif panel:IsVisible() and EasyChat.OutlayColor.a < 255 then
			local x, y = panel:LocalToScreen(0, 0)
			local w, h = panel:GetSize()
			blur_rect(x + data.OffsetX, y + data.OffsetY, w + data.OffsetW, h + data.OffsetH, 10, 2)
		end
	end
end)

function EasyChat.BlurPanel(panel, offset_x, offset_y, offset_w, offset_h)
	blur_panels[panel] = { OffsetX = offset_x, OffsetY = offset_y, OffsetW = offset_w, OffsetH = offset_h }
end
