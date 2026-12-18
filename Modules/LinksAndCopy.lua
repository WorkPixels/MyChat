local _, ns = ...

local mod = ns:RegisterModule("LinksAndCopy", {})

local urlCopyFrame
local chatCopyFrame

local CHAT_EVENTS = {
	"CHAT_MSG_SAY",
	"CHAT_MSG_YELL",
	"CHAT_MSG_GUILD",
	"CHAT_MSG_OFFICER",
	"CHAT_MSG_PARTY",
	"CHAT_MSG_PARTY_LEADER",
	"CHAT_MSG_RAID",
	"CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_RAID_WARNING",
	"CHAT_MSG_WHISPER",
	"CHAT_MSG_WHISPER_INFORM",
	"CHAT_MSG_BN_WHISPER",
	"CHAT_MSG_BN_WHISPER_INFORM",
	"CHAT_MSG_CHANNEL",
	"CHAT_MSG_INSTANCE_CHAT",
	"CHAT_MSG_INSTANCE_CHAT_LEADER",
	"CHAT_MSG_EMOTE",
}

local function CreateDarkDialog(name, width, height, titleText)
	local frame = CreateFrame("Frame", name, UIParent)
	frame:SetSize(width, height)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:Hide()

	if UISpecialFrames then
		table.insert(UISpecialFrames, name)
	end

	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.07, 0.08, 0.10, 0.96)

	local top = frame:CreateTexture(nil, "BORDER")
	top:SetHeight(1)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetColorTexture(0.28, 0.32, 0.38, 1)

	local bottom = frame:CreateTexture(nil, "BORDER")
	bottom:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	bottom:SetColorTexture(0.28, 0.32, 0.38, 1)

	local left = frame:CreateTexture(nil, "BORDER")
	left:SetWidth(1)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetColorTexture(0.28, 0.32, 0.38, 1)

	local right = frame:CreateTexture(nil, "BORDER")
	right:SetWidth(1)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetColorTexture(0.28, 0.32, 0.38, 1)

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -10)
	title:SetText(titleText)
	title:SetTextColor(0.30, 0.78, 1.00)
	frame._title = title

	return frame
end

local function CreateDialogButton(parent, text, width, height, onClick)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(width, height)

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.15, 0.17, 0.21, 1)

	local hl = btn:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.25, 0.55, 0.85, 0.25)

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER")
	label:SetText(text)
	label:SetTextColor(0.92, 0.94, 0.98)

	btn:SetScript("OnClick", onClick)
	return btn
end

local function ShowURLPopup(url)
	if not urlCopyFrame then
		urlCopyFrame = CreateDarkDialog("MyChatURLCopyFrame", 420, 96, "Copy URL (Ctrl+C)")

		local editBox = CreateFrame("EditBox", nil, urlCopyFrame)
		editBox:SetSize(396, 24)
		editBox:SetPoint("TOPLEFT", 12, -32)
		editBox:SetFontObject("ChatFontNormal")
		editBox:SetAutoFocus(true)

		local ebBg = editBox:CreateTexture(nil, "BACKGROUND")
		ebBg:SetAllPoints()
		ebBg:SetColorTexture(0.04, 0.05, 0.07, 1)

		editBox:SetScript("OnEscapePressed", function()
			urlCopyFrame:Hide()
		end)
		editBox:SetScript("OnEnterPressed", function()
			urlCopyFrame:Hide()
		end)
		urlCopyFrame._editBox = editBox

		local closeBtn = CreateDialogButton(urlCopyFrame, "Close", 70, 22, function()
			urlCopyFrame:Hide()
		end)
		closeBtn:SetPoint("BOTTOMRIGHT", -12, 10)
	end

	urlCopyFrame:Show()
	urlCopyFrame._editBox:SetText(url or "")
	urlCopyFrame._editBox:SetFocus()
	urlCopyFrame._editBox:HighlightText()
end

local function StripChatEscapes(text)
	if type(text) ~= "string" then
		return ""
	end
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|cn[^:]+:", "")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	text = text:gsub("|T.-|t", "")
	text = text:gsub("|A.-|a", "")
	text = text:gsub("|K.-|k", "")
	text = text:gsub("|", "||")
	return text
end

local function HookFrameCopyBuffer(frame)
	if not frame or frame == ChatFrame2 or frame._myChatCopyBufferHooked then
		return
	end
	if type(frame.AddMessage) ~= "function" then
		return
	end

	frame._myChatCopyLines = frame._myChatCopyLines or {}
	hooksecurefunc(frame, "AddMessage", function(self, text)
		if ns:IsSecret(text) or type(text) ~= "string" or text == "" then
			return
		end
		local buf = self._myChatCopyLines
		if not buf then
			buf = {}
			self._myChatCopyLines = buf
		end
		table.insert(buf, text)
		if #buf > 200 then
			table.remove(buf, 1)
		end
	end)

	frame._myChatCopyBufferHooked = true
end

local function ShowCopyChatPopup(chatFrame)
	if not chatCopyFrame then
		chatCopyFrame = CreateDarkDialog("MyChatCopyFrame", 540, 360, "Copy Chat")

		local innerTex = chatCopyFrame:CreateTexture(nil, "BORDER")
		innerTex:SetPoint("TOPLEFT", 12, -32)
		innerTex:SetPoint("BOTTOMRIGHT", -28, 42)
		innerTex:SetColorTexture(0.04, 0.05, 0.07, 0.95)

		local ok, scrollFrame = pcall(CreateFrame, "ScrollFrame", "MyChatCopyScrollFrame", chatCopyFrame, "ScrollFrameTemplate")
		if not ok or not scrollFrame then
			scrollFrame = CreateFrame("ScrollFrame", "MyChatCopyScrollFrame", chatCopyFrame, "UIPanelScrollFrameTemplate")
		end
		scrollFrame:SetPoint("TOPLEFT", 12, -32)
		scrollFrame:SetPoint("BOTTOMRIGHT", -28, 42)
		scrollFrame:EnableMouse(true)

		local editBox = CreateFrame("EditBox", "MyChatCopyEditBox", scrollFrame)
		scrollFrame:SetScrollChild(editBox)
		editBox:SetTextColor(1, 1, 1, 1)
		editBox:SetAutoFocus(false)
		editBox:SetMultiLine(true)
		editBox:SetFontObject(GameFontHighlightSmall)
		editBox:SetMaxLetters(99999)
		editBox:EnableMouse(true)
		editBox:SetWidth(476)
		editBox:SetScript("OnEscapePressed", function()
			chatCopyFrame:Hide()
		end)

		scrollFrame:SetScript("OnMouseDown", function()
			editBox:SetFocus()
		end)

		chatCopyFrame._scrollFrame = scrollFrame
		chatCopyFrame._editBox = editBox

		local selectBtn = CreateDialogButton(chatCopyFrame, "Select All", 90, 22, function()
			editBox:SetFocus()
			editBox:HighlightText()
		end)
		selectBtn:SetPoint("BOTTOMLEFT", 12, 10)

		local closeBtn = CreateDialogButton(chatCopyFrame, "Close", 80, 22, function()
			chatCopyFrame:Hide()
		end)
		closeBtn:SetPoint("BOTTOMRIGHT", -12, 10)
	end

	local lines = {}
	if chatFrame and chatFrame.GetNumMessages and chatFrame.GetMessageInfo then
		local count = chatFrame:GetNumMessages() or 0
		local startIdx = math.max(1, count - 149)
		for i = startIdx, count do
			local msg = chatFrame:GetMessageInfo(i)
			if not ns:IsSecret(msg) and type(msg) == "string" and msg ~= "" then
				table.insert(lines, StripChatEscapes(msg))
			end
		end
	end

	if #lines == 0 and chatFrame and type(chatFrame._myChatCopyLines) == "table" then
		for _, msg in ipairs(chatFrame._myChatCopyLines) do
			if not ns:IsSecret(msg) and type(msg) == "string" and msg ~= "" then
				table.insert(lines, StripChatEscapes(msg))
			end
		end
	end

	local content = (#lines > 0) and table.concat(lines, "\n") or "(No copyable messages in this chat tab yet.)"

	if chatCopyFrame._title then
		chatCopyFrame._title:SetText("Copy Chat (" .. #lines .. " lines)")
	end
	chatCopyFrame:Show()
	chatCopyFrame._editBox:SetText(content)
	if chatCopyFrame._editBox.SetCursorPosition then
		chatCopyFrame._editBox:SetCursorPosition(0)
	end
	if chatCopyFrame._scrollFrame.UpdateScrollChildRect then
		chatCopyFrame._scrollFrame:UpdateScrollChildRect()
	end
	if chatCopyFrame._scrollFrame.SetVerticalScroll then
		chatCopyFrame._scrollFrame:SetVerticalScroll(0)
	end
	chatCopyFrame._editBox:SetFocus()

	if C_Timer and C_Timer.After then
		C_Timer.After(0, function()
			if chatCopyFrame and chatCopyFrame:IsShown() then
				if chatCopyFrame._scrollFrame.UpdateScrollChildRect then
					chatCopyFrame._scrollFrame:UpdateScrollChildRect()
				end
				if chatCopyFrame._scrollFrame.GetVerticalScrollRange and chatCopyFrame._scrollFrame.SetVerticalScroll then
					local maxScroll = chatCopyFrame._scrollFrame:GetVerticalScrollRange() or 0
					chatCopyFrame._scrollFrame:SetVerticalScroll(math.max(0, maxScroll))
				end
				if chatCopyFrame._editBox.SetCursorPosition then
					chatCopyFrame._editBox:SetCursorPosition(#content)
				end
			end
		end)
	end
end

local function CreateCopyButton(frame)
	if not frame or frame == ChatFrame2 then
		return
	end
	HookFrameCopyBuffer(frame)
	if frame._myChatCopyBtn then
		return
	end

	local btn = CreateFrame("Button", nil, frame)
	btn:SetSize(38, 18)
	btn:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
	btn:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
	btn:SetAlpha(0.35)

	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.08, 0.10, 0.13, 0.85)

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER")
	label:SetText("Copy")
	label:SetTextColor(0.80, 0.88, 0.96)

	btn:SetScript("OnEnter", function(self)
		self:SetAlpha(1)
	end)
	btn:SetScript("OnLeave", function(self)
		self:SetAlpha(0.35)
	end)
	btn:SetScript("OnClick", function()
		ShowCopyChatPopup(frame)
	end)

	frame._myChatCopyBtn = btn
end

local function FormatURL(url, color)
	return string.format("|cff%s|Hmychaturl:%s|h[%s]|h|r", color, url, url)
end

local function URLFilter(_, _, msg, ...)
	if not (ns.db and ns.db.linksAndCopy and ns.db.linksAndCopy.clickableURLs) then
		return false, msg, ...
	end
	if ns:IsSecret(msg) or type(msg) ~= "string" or msg:find("|Hmychaturl:", 1, true) then
		return false, msg, ...
	end

	local color = ns.db.linksAndCopy.urlColor or "66ccff"
	msg = msg:gsub("(https?://%S+)", function(url)
		return FormatURL(url, color)
	end)
	msg = msg:gsub("(%f[%S]www%.%S+)", function(url)
		return FormatURL(url, color)
	end)

	return false, msg, ...
end

function mod:Apply()
	local showCopy = ns.db and ns.db.linksAndCopy and ns.db.linksAndCopy.copyButton
	ns:ForEachChatFrame(function(frame)
		CreateCopyButton(frame)
		if frame._myChatCopyBtn then
			frame._myChatCopyBtn:SetShown(showCopy and true or false)
		end
	end)
end

function mod:OnEnable()
	if ChatFrame_AddMessageEventFilter then
		for _, eventName in ipairs(CHAT_EVENTS) do
			ChatFrame_AddMessageEventFilter(eventName, URLFilter)
		end
	end

	if type(SetItemRef) == "function" then
		hooksecurefunc("SetItemRef", function(link)
			if not ns:IsSecret(link) and type(link) == "string" and link:sub(1, 10) == "mychaturl:" then
				local url = link:sub(11)
				ShowURLPopup(url)
			end
		end)
	end

	if type(FCF_OpenTemporaryWindow) == "function" then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			self:Apply()
		end)
	end

	self:Apply()
end
