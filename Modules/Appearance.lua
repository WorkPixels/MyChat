local _, ns = ...

local mod = ns:RegisterModule("Appearance", {})

local GLOBAL_CLUTTER_BUTTONS = {
	"ChatFrameMenuButton",
	"QuickJoinToastButton",
	"ChatFrameChannelButton",
	"ChatFrameToggleVoiceDeafenButton",
	"ChatFrameToggleVoiceMuteButton",
	"FriendsMicroButton",
}

local function SetWidgetVisible(widget, visible)
	if not widget then
		return
	end
	if visible then
		widget:SetAlpha(1)
		widget:Show()
	else
		widget:SetAlpha(0)
		widget:Hide()
	end
end

function mod:ApplyButtons()
	local hide = ns.db and ns.db.appearance and ns.db.appearance.hideButtons

	for _, globalName in ipairs(GLOBAL_CLUTTER_BUTTONS) do
		SetWidgetVisible(_G[globalName], not hide)
	end

	local count = NUM_CHAT_WINDOWS or 10
	for i = 1, count do
		local frame = _G["ChatFrame" .. i]
		if frame then
			SetWidgetVisible(_G["ChatFrame" .. i .. "ButtonFrame"], not hide)
			SetWidgetVisible(frame.ScrollBar, not hide)
			SetWidgetVisible(frame.ScrollToBottomButton, not hide)
			SetWidgetVisible(_G["ChatFrame" .. i .. "ButtonFrameUpButton"], not hide)
			SetWidgetVisible(_G["ChatFrame" .. i .. "ButtonFrameDownButton"], not hide)
			SetWidgetVisible(_G["ChatFrame" .. i .. "ButtonFrameBottomButton"], not hide)
		end
	end
end

function mod:ApplyClamping()
	local unclamp = ns.db and ns.db.appearance and ns.db.appearance.unclampFrames
	ns:ForEachChatFrame(function(frame)
		if frame.SetClampedToScreen then
			frame:SetClampedToScreen(not unclamp)
		end
		if unclamp and frame.SetClampRectInsets then
			frame:SetClampRectInsets(0, 0, 0, 0)
		end
	end)
end

function mod:ApplyEditBoxPosition()
	local onTop = ns.db and ns.db.appearance and ns.db.appearance.editBoxOnTop
	local count = NUM_CHAT_WINDOWS or 10
	for i = 1, count do
		local frame = _G["ChatFrame" .. i]
		local editBox = _G["ChatFrame" .. i .. "EditBox"]
		if frame and editBox then
			editBox:ClearAllPoints()
			if onTop then
				editBox:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -5, 22)
				editBox:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 5, 22)
			else
				editBox:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -5, -2)
				editBox:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 5, -2)
			end
		end
	end
end

function mod:ApplyFonts()
	local cfg = ns.db and ns.db.appearance
	if not cfg then
		return
	end
	local overrides = ns.db.formatting and ns.db.formatting.tabOverrides

	ns:ForEachChatFrame(function(frame, i)
		if i == 2 or not frame.GetFont or not frame.SetFont then
			return
		end

		if not frame._myChatOrigFont then
			local fontPath, fontSize, fontFlags = frame:GetFont()
			if fontPath then
				frame._myChatOrigFont = {
					path = fontPath,
					size = fontSize or 13,
					flags = fontFlags or "",
				}
			end
		end

		local orig = frame._myChatOrigFont
		if not orig then
			return
		end

		local tabName = GetChatWindowInfo and GetChatWindowInfo(i)
		local tabOverride = tabName and overrides and overrides[tabName]
		local perTabSize = tabOverride and type(tabOverride.fontSize) == "number" and tabOverride.fontSize or nil

		if cfg.customFont then
			local fontPath = cfg.font or orig.path
			local size = perTabSize or cfg.fontSize or orig.size
			local outline = cfg.fontOutline or ""
			frame:SetFont(fontPath, size, outline)
		else
			local size = perTabSize or orig.size
			frame:SetFont(orig.path, size, orig.flags)
		end
	end)
end

function mod:Apply()
	self:ApplyButtons()
	self:ApplyClamping()
	self:ApplyEditBoxPosition()
	self:ApplyFonts()
end

function mod:OnEnable()
	if type(FCF_OpenTemporaryWindow) == "function" then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			self:Apply()
		end)
	end

	self:Apply()
end
