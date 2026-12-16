local _, ns = ...

local mod = ns:RegisterModule("Navigation", {})

local STICKY_CHANNELS = {
	"SAY",
	"YELL",
	"PARTY",
	"GUILD",
	"OFFICER",
	"RAID",
	"RAID_WARNING",
	"WHISPER",
	"BN_WHISPER",
	"CHANNEL",
	"INSTANCE_CHAT",
}

local DEFAULT_STICKY_OFF = {
	YELL = true,
	RAID_WARNING = true,
	WHISPER = true,
	BN_WHISPER = true,
}

local function UpdateScrollButtonVisibility(frame)
	local btn = frame and frame._myChatScrollBtn
	if not btn then
		return
	end
	local enabled = ns.db and ns.db.navigation and ns.db.navigation.scrollToBottomButton
	local offset = frame.GetScrollOffset and frame:GetScrollOffset() or 0
	btn:SetShown(enabled and offset > 0)
end

local function CreateScrollToBottomButton(frame)
	if frame._myChatScrollBtn then
		return frame._myChatScrollBtn
	end

	local btn = CreateFrame("Button", nil, frame)
	btn:SetSize(22, 22)
	btn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)
	btn:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
	btn:Hide()

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.08, 0.10, 0.13, 0.88)

	local border = btn:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	border:SetColorTexture(0.30, 0.78, 1.00, 0.65)
	border:SetDrawLayer("BORDER", -1)

	local hl = btn:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.30, 0.78, 1.00, 0.25)

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER", 0, -1)
	label:SetText("v")
	label:SetTextColor(0.30, 0.78, 1.00)

	btn:SetScript("OnClick", function()
		if frame.ScrollToBottom then
			frame:ScrollToBottom()
		end
		UpdateScrollButtonVisibility(frame)
	end)

	frame._myChatScrollBtn = btn
	return btn
end

local function HookFrame(frame)
	if not frame or frame == ChatFrame2 or frame._myChatNavHooked then
		return
	end

	CreateScrollToBottomButton(frame)

	if frame.EnableMouseWheel then
		frame:EnableMouseWheel(true)
	end

	frame:SetScript("OnMouseWheel", function(self, delta)
		local cfg = ns.db and ns.db.navigation
		if not cfg or not cfg.mouseWheel then
			return
		end

		if IsShiftKeyDown and IsShiftKeyDown() then
			if delta > 0 and self.ScrollToTop then
				self:ScrollToTop()
			elseif delta < 0 and self.ScrollToBottom then
				self:ScrollToBottom()
			end
		else
			local lines = (IsControlKeyDown and IsControlKeyDown()) and (cfg.ctrlScrollLines or 6) or (cfg.scrollLines or 3)
			if delta > 0 and self.ScrollUp then
				for _ = 1, lines do
					self:ScrollUp()
				end
			elseif delta < 0 and self.ScrollDown then
				for _ = 1, lines do
					self:ScrollDown()
				end
			end
		end

		UpdateScrollButtonVisibility(self)
	end)

	local scrollMethods = {
		"ScrollUp",
		"ScrollDown",
		"ScrollToTop",
		"ScrollToBottom",
		"PageUp",
		"PageDown",
		"SetScrollOffset",
	}
	for _, methodName in ipairs(scrollMethods) do
		if type(frame[methodName]) == "function" then
			hooksecurefunc(frame, methodName, UpdateScrollButtonVisibility)
		end
	end

	frame._myChatNavHooked = true
end

function mod:ApplyStickyChannels()
	if not ChatTypeInfo or not ns.db or not ns.db.navigation then
		return
	end
	local sticky = ns.db.navigation.stickyChannels
	for _, chatType in ipairs(STICKY_CHANNELS) do
		if ChatTypeInfo[chatType] then
			if sticky then
				ChatTypeInfo[chatType].sticky = 1
			else
				ChatTypeInfo[chatType].sticky = DEFAULT_STICKY_OFF[chatType] and 0 or 1
			end
		end
	end
end

function mod:ApplyEditBoxes()
	if not ns.db or not ns.db.navigation then
		return
	end
	local altMode = not ns.db.navigation.altFreeArrows
	local count = NUM_CHAT_WINDOWS or 10
	for i = 1, count do
		local editBox = _G["ChatFrame" .. i .. "EditBox"]
		if editBox and editBox.SetAltArrowKeyMode then
			editBox:SetAltArrowKeyMode(altMode)
		end
	end
end

function mod:Apply()
	ns:ForEachChatFrame(function(frame)
		HookFrame(frame)
		if frame.EnableMouseWheel and ns.db and ns.db.navigation then
			frame:EnableMouseWheel(ns.db.navigation.mouseWheel and true or false)
		end
		UpdateScrollButtonVisibility(frame)
	end)

	self:ApplyStickyChannels()
	self:ApplyEditBoxes()
end

function mod:OnEnable()
	if type(FCF_OpenTemporaryWindow) == "function" then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			self:Apply()
		end)
	end

	self:Apply()
end
