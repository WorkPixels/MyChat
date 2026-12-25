local _, ns = ...

local mod = ns:RegisterModule("WhisperMessenger", {})

local AVATAR_PALETTE = {
	{ 0.20, 0.58, 0.44 },
	{ 0.78, 0.45, 0.16 },
	{ 0.24, 0.52, 0.82 },
	{ 0.68, 0.30, 0.58 },
	{ 0.46, 0.56, 0.22 },
	{ 0.22, 0.62, 0.68 },
}

local threads = {}
local threadOrder = {}
local activeThreadKey = nil

local mainFrame
local SaveThreads
local badgeFrame
local sidebarScroll
local sidebarContent
local threadScroll
local threadContent
local headerTitle
local inviteBtn
local replyBox
local placeholderText
local emptyStateText

local sidebarRows = {}
local bubbleFrames = {}
local startDMFrame
local startDMRows = {}

local function GetDMFont()
	local cfg = ns.db and ns.db.whisperMessenger
	return (cfg and cfg.font) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local function GetDMFontSize()
	local cfg = ns.db and ns.db.whisperMessenger
	return (cfg and tonumber(cfg.fontSize)) or 12
end

local function ApplyStyle(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(bgR or 0.08, bgG or 0.09, bgB or 0.11, bgA or 0.96)
	frame._bg = bg

	local br = borderR or 0.22
	local bgr = borderG or 0.25
	local bb = borderB or 0.30
	local ba = borderA or 1

	local top = frame:CreateTexture(nil, "BORDER")
	top:SetHeight(1)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetColorTexture(br, bgr, bb, ba)

	local bottom = frame:CreateTexture(nil, "BORDER")
	bottom:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	bottom:SetColorTexture(br, bgr, bb, ba)

	local left = frame:CreateTexture(nil, "BORDER")
	left:SetWidth(1)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetColorTexture(br, bgr, bb, ba)

	local right = frame:CreateTexture(nil, "BORDER")
	right:SetWidth(1)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetColorTexture(br, bgr, bb, ba)

	frame._borders = { top, bottom, left, right }
	return frame
end

local function SetFrameColors(frame, bgCol, borderCol)
	if not frame then
		return
	end
	if frame._bg and bgCol then
		frame._bg:SetColorTexture(unpack(bgCol))
	end
	if frame._borders and borderCol then
		for _, edge in ipairs(frame._borders) do
			edge:SetColorTexture(unpack(borderCol))
		end
	end
end

local function CreateBtn(parent, text, width, height, onClick)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(width or 80, height or 22)
	local theme = ns:GetTheme()
	ApplyStyle(btn, theme.buttonBg[1], theme.buttonBg[2], theme.buttonBg[3], theme.buttonBg[4], theme.buttonBorder[1], theme.buttonBorder[2], theme.buttonBorder[3], theme.buttonBorder[4])

	local hl = btn:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(unpack(theme.buttonHighlight))
	btn._hl = hl

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER")
	label:SetText(text)
	label:SetTextColor(unpack(theme.textColor))
	btn._label = label
	btn._label = label

	btn:SetScript("OnClick", function()
		if onClick then
			onClick(btn)
		end
	end)

	return btn
end

local function StripRealm(name)
	if type(name) ~= "string" or name == "" then
		return ""
	end
	return name:match("^([^%-]+)") or name
end

local function IsKString(name)
	return type(name) == "string" and name:find("|K", 1, true) ~= nil
end

local function GetBNetDisplayName(acc, fallbackID)
	if type(acc) == "table" then
		if acc.battleTag and acc.battleTag ~= "" and not IsKString(acc.battleTag) then
			return acc.battleTag:match("^([^#]+)") or acc.battleTag
		end
		if acc.gameAccountInfo and acc.gameAccountInfo.characterName and acc.gameAccountInfo.characterName ~= "" and not IsKString(acc.gameAccountInfo.characterName) then
			return acc.gameAccountInfo.characterName
		end
		if acc.accountName and acc.accountName ~= "" and not IsKString(acc.accountName) then
			return acc.accountName
		end
	end
	if fallbackID then
		return "BNet #" .. tostring(fallbackID)
	end
	return "BNet Friend"
end

local function FindBNetIDByBattleTag(battleTag)
	if not battleTag or battleTag == "" or not BNGetNumFriends then
		return nil
	end
	local target = string.lower(battleTag)
	local ok, numBN = pcall(BNGetNumFriends)
	if not ok or not numBN then
		return nil
	end
	for i = 1, numBN do
		if C_BattleNet and C_BattleNet.GetFriendAccountInfo then
			local acc = C_BattleNet.GetFriendAccountInfo(i)
			if acc and acc.battleTag and string.lower(acc.battleTag) == target and acc.bnetAccountID then
				return acc.bnetAccountID
			end
		elseif BNGetFriendInfo then
			local bnetID, _, bTag = BNGetFriendInfo(i)
			if bTag and string.lower(bTag) == target and bnetID then
				return bnetID
			end
		end
	end
	return nil
end

local function NormalizeThreadKey(rawName, isBNet, bnetID)
	local name = tostring(rawName or ""):match("^%s*(.-)%s*$")
	if isBNet then
		local display = (not IsKString(name) and name ~= "") and name or nil
		local battleTag = nil
		local stableId = nil
		if bnetID and C_BattleNet and C_BattleNet.GetAccountInfoByID then
			local ok, acc = pcall(C_BattleNet.GetAccountInfoByID, bnetID)
			if ok and acc then
				display = GetBNetDisplayName(acc, bnetID)
				if acc.battleTag and acc.battleTag ~= "" then
					battleTag = acc.battleTag
					stableId = string.lower(acc.battleTag)
				end
			end
		elseif bnetID and BNGetFriendInfoByID then
			local ok, _, accName, bTag, _, charName = pcall(BNGetFriendInfoByID, bnetID)
			if ok then
				if bTag and bTag ~= "" and not IsKString(bTag) then
					battleTag = bTag
					stableId = string.lower(bTag)
					display = bTag:match("^([^#]+)") or bTag
				elseif charName and charName ~= "" and not IsKString(charName) then
					display = charName
				elseif accName and accName ~= "" and not IsKString(accName) then
					display = accName
				end
			end
		end
		if not display then
			display = bnetID and ("BNet #" .. tostring(bnetID)) or "BNet Friend"
		end
		if not stableId then
			if not IsKString(display) and display ~= "" then
				stableId = string.lower(display)
			elseif bnetID then
				stableId = tostring(bnetID)
			else
				stableId = string.lower(name)
			end
		end
		return "BN:" .. stableId, display, battleTag
	end

	local short, realm = name:match("^([^%-]+)%-(.+)$")
	if not short then
		return string.lower(name), name, nil
	end

	local myRealm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "")
	local normRealm = realm:gsub("[%s%-]", "")
	if myRealm ~= "" and string.lower(normRealm) == string.lower(myRealm) then
		return string.lower(short), name, nil
	end
	return string.lower(short .. "-" .. normRealm), name, nil
end

local function GetAvatarColor(thread)
	if thread and thread.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[thread.classFile] then
		local c = RAID_CLASS_COLORS[thread.classFile]
		return c.r, c.g, c.b
	end
	local key = (thread and thread.shortName) or "A"
	local sum = 0
	for i = 1, #key do
		sum = sum + string.byte(key, i)
	end
	local c = AVATAR_PALETTE[(sum % #AVATAR_PALETTE) + 1]
	return c[1], c[2], c[3]
end

local function GetClassHex(classFile)
	if classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
		local c = RAID_CLASS_COLORS[classFile]
		return string.format("%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
	end
	return nil
end

local function FormatTimeShort(ts)
	if not ts or ts <= 0 then
		return ""
	end
	return date("%I:%M %p", ts):gsub("^0", "")
end

local function SortThreads()
	table.sort(threadOrder, function(a, b)
		local ta = threads[a] and threads[a].lastTime or 0
		local tb = threads[b] and threads[b].lastTime or 0
		if ta == tb then
			return a < b
		end
		return ta > tb
	end)
end

local function GetTotalUnread()
	local total = 0
	for _, key in ipairs(threadOrder) do
		local t = threads[key]
		if t and t.unread then
			total = total + t.unread
		end
	end
	return total
end

local function UpdateBadge()
	if not badgeFrame then
		return
	end
	local cfg = ns.db and ns.db.whisperMessenger
	if not (cfg and cfg.enabled) then
		badgeFrame:Hide()
		return
	end

	local sz = cfg.badgeSize or 46
	badgeFrame:SetSize(sz, sz)

	local isOpen = mainFrame and mainFrame:IsShown()
	local unread = GetTotalUnread()
	if badgeFrame._unreadPill then
		if unread > 0 then
			badgeFrame._unreadTxt:SetText(unread > 9 and "9+" or tostring(unread))
			badgeFrame._unreadPill:Show()
		else
			badgeFrame._unreadPill:Hide()
		end
	end

	if unread > 0 then
		badgeFrame:SetShown(not isOpen)
	else
		badgeFrame:SetShown((not isOpen) and (cfg.showBadge or badgeFrame._pinnedVisible))
	end
end

local function EnsureThread(key, displayName, isBNet, bnetID, classFile, battleTag)
	if not threads[key] then
		local cleanName = (not IsKString(displayName) and displayName ~= "") and displayName or (battleTag and (battleTag:match("^([^#]+)") or battleTag)) or "Player"
		threads[key] = {
			key = key,
			name = cleanName,
			shortName = StripRealm(cleanName),
			isBNet = isBNet and true or false,
			bnetID = bnetID,
			battleTag = battleTag,
			classFile = classFile,
			unread = 0,
			lastTime = time(),
			lastText = "",
			messages = {},
		}
		table.insert(threadOrder, key)
	else
		local t = threads[key]
		if bnetID then
			t.bnetID = bnetID
		end
		if battleTag and battleTag ~= "" then
			t.battleTag = battleTag
		end
		if classFile and not t.classFile then
			t.classFile = classFile
		end
		if displayName and displayName ~= "" and not IsKString(displayName) then
			if IsKString(t.name) or not t.name or t.name == "" or (not t.name:find("-", 1, true) and displayName:find("-", 1, true)) then
				t.name = displayName
				t.shortName = StripRealm(displayName)
			end
		end
	end
	return threads[key]
end

local function RefreshSidebar()
	if not sidebarContent then
		return
	end

	for _, row in ipairs(sidebarRows) do
		row:Hide()
	end

	local y = -4
	for i, key in ipairs(threadOrder) do
		local t = threads[key]
		if t then
			local row = sidebarRows[i]
			if not row then
				row = CreateFrame("Button", nil, sidebarContent)
				row:SetSize(184, 50)

				local bg = row:CreateTexture(nil, "BACKGROUND")
				bg:SetAllPoints()
				row._bg = bg

				local hl = row:CreateTexture(nil, "HIGHLIGHT")
				hl:SetAllPoints()
				hl:SetColorTexture(1, 1, 1, 0.06)

				local avatar = CreateFrame("Frame", nil, row)
				avatar:SetSize(30, 30)
				avatar:SetPoint("LEFT", 8, 0)
				local avBg = avatar:CreateTexture(nil, "BACKGROUND")
				avBg:SetAllPoints()
				row._avBg = avBg

				local avChar = avatar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				avChar:SetPoint("CENTER")
				avChar:SetTextColor(1, 1, 1)
				row._avChar = avChar

				local timeText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				timeText:SetPoint("TOPRIGHT", -18, -6)
				timeText:SetJustifyH("RIGHT")
				timeText:SetWordWrap(false)
				timeText:SetTextColor(0.55, 0.60, 0.68)
				row._timeText = timeText

				local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				nameText:SetPoint("TOPLEFT", avatar, "TOPRIGHT", 8, 2)
				nameText:SetPoint("RIGHT", timeText, "LEFT", -4, 0)
				nameText:SetJustifyH("LEFT")
				nameText:SetWordWrap(false)
				if nameText.SetMaxLines then
					nameText:SetMaxLines(1)
				end
				row._nameText = nameText

				local previewText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				previewText:SetPoint("BOTTOMLEFT", avatar, "BOTTOMRIGHT", 8, -2)
				previewText:SetPoint("RIGHT", row, "RIGHT", -36, 0)
				previewText:SetJustifyH("LEFT")
				previewText:SetWordWrap(false)
				row._previewText = previewText

				local unreadBadge = CreateFrame("Frame", nil, row)
				unreadBadge:SetSize(18, 14)
				unreadBadge:SetPoint("RIGHT", -16, -6)
				local ubBg = unreadBadge:CreateTexture(nil, "BACKGROUND")
				ubBg:SetAllPoints()
				ubBg:SetColorTexture(0.20, 0.65, 0.90, 1)
				local ubTxt = unreadBadge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				ubTxt:SetPoint("CENTER")
				ubTxt:SetTextColor(1, 1, 1)
				unreadBadge._txt = ubTxt
				row._unreadBadge = unreadBadge

				local delBtn = CreateFrame("Button", nil, row)
				delBtn:SetSize(14, 14)
				delBtn:SetPoint("TOPRIGHT", -3, -4)
				local delLbl = delBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				delLbl:SetPoint("CENTER")
				delLbl:SetText("x")
				delLbl:SetTextColor(0.55, 0.60, 0.68)
				delBtn:SetScript("OnEnter", function()
					delLbl:SetTextColor(1.0, 0.45, 0.45)
				end)
				delBtn:SetScript("OnLeave", function()
					delLbl:SetTextColor(0.55, 0.60, 0.68)
				end)
				row._delBtn = delBtn

				sidebarRows[i] = row
			end

			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 2, y)
			y = y - 52

			local theme = ns:GetTheme()
			local isSelected = (key == activeThreadKey)
			if isSelected then
				row._bg:SetColorTexture(unpack(theme.selectedRow))
			else
				row._bg:SetColorTexture(unpack(theme.idleRow))
			end

			local ar, ag, ab = GetAvatarColor(t)
			row._avBg:SetColorTexture(ar, ag, ab, 1)
			row._avChar:SetText(string.upper((t.shortName or "?"):sub(1, 1)))

			local fontPath = GetDMFont()
			local fontSize = GetDMFontSize()
			row._nameText:SetFont(fontPath, math.max(10, fontSize - 1), "")
			row._timeText:SetFont(fontPath, math.max(9, fontSize - 2), "")
			row._previewText:SetFont(fontPath, math.max(9, fontSize - 2), "")

			local hex = GetClassHex(t.classFile)
			if hex then
				row._nameText:SetText("|cff" .. hex .. t.shortName .. "|r")
			else
				row._nameText:SetText(t.shortName)
				row._nameText:SetTextColor(0.95, 0.96, 0.98)
			end

			row._timeText:SetText(FormatTimeShort(t.lastTime))
			local prev = t.lastText or ""
			if #prev > 20 then
				prev = prev:sub(1, 19) .. "..."
			end
			row._previewText:SetText(prev)
			if t.unread and t.unread > 0 then
				row._previewText:SetTextColor(0.92, 0.96, 1.00)
				row._unreadBadge._txt:SetText(t.unread > 9 and "9+" or tostring(t.unread))
				row._unreadBadge:Show()
			else
				row._previewText:SetTextColor(0.60, 0.65, 0.72)
				row._unreadBadge:Hide()
			end

			row:SetScript("OnClick", function()
				activeThreadKey = key
				t.unread = 0
				mod:RefreshUI()
			end)

			row._delBtn:SetScript("OnClick", function()
				mod:DeleteThread(key)
			end)

			row:Show()
		end
	end

	sidebarContent:SetHeight(math.max(300, -y + 8))
	if sidebarScroll.UpdateScrollChildRect then
		sidebarScroll:UpdateScrollChildRect()
	end
end

local function InviteThreadPlayer(t)
	if not t then
		return
	end
	if t.isBNet then
		if not t.bnetID and t.battleTag then
			t.bnetID = FindBNetIDByBattleTag(t.battleTag)
		end
		if t.bnetID and C_BattleNet and C_BattleNet.GetAccountInfoByID and BNInviteFriend then
			local ok, acc = pcall(C_BattleNet.GetAccountInfoByID, t.bnetID)
			if ok and acc and acc.gameAccountInfo and acc.gameAccountInfo.gameAccountID then
				pcall(BNInviteFriend, acc.gameAccountInfo.gameAccountID)
			end
		end
	else
		if C_PartyInfo and C_PartyInfo.InviteUnit then
			pcall(C_PartyInfo.InviteUnit, t.name)
		elseif InviteUnit then
			pcall(InviteUnit, t.name)
		end
	end
end

local function RefreshThreadView()
	if not threadContent then
		return
	end

	for _, b in ipairs(bubbleFrames) do
		b:Hide()
	end

	local t = activeThreadKey and threads[activeThreadKey]
	if not t then
		headerTitle:SetText("WoW DMs")
		inviteBtn:Hide()
		replyBox:Hide()
		placeholderText:Hide()
		emptyStateText:Show()
		threadContent:SetHeight(260)
		return
	end

	emptyStateText:Hide()
	replyBox:Show()

	local hex = GetClassHex(t.classFile)
	local titleName = hex and ("|cff" .. hex .. t.name .. "|r") or t.name
	if t.isBNet then
		headerTitle:SetText(titleName .. "  |cff66ccff(Battle.net)|r")
		inviteBtn:SetShown(t.bnetID ~= nil)
	else
		headerTitle:SetText(titleName)
		inviteBtn:Show()
	end

	local fontPath = GetDMFont()
	local fontSize = GetDMFontSize()
	headerTitle:SetFont(fontPath, fontSize + 1, "")
	replyBox:SetFont(fontPath, fontSize, "")
	placeholderText:SetFont(fontPath, fontSize, "")

	local currentText = replyBox:GetText() or ""
	placeholderText:SetText("Whisper " .. t.shortName .. "...")
	placeholderText:SetShown(currentText == "")

	local maxTextW = math.max(140, math.floor((threadContent:GetWidth() or 346) * 0.72))
	local y = -10
	for i, msg in ipairs(t.messages) do
		local bubble = bubbleFrames[i]
		if not bubble then
			bubble = CreateFrame("Frame", nil, threadContent)
			local bg = bubble:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bubble._bg = bg

			local txt = bubble:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			txt:SetPoint("TOPLEFT", 10, -7)
			txt:SetWidth(maxTextW)
			txt:SetJustifyH("LEFT")
			txt:SetWordWrap(true)
			bubble._txt = txt

			local stamp = bubble:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			stamp:SetTextColor(0.50, 0.56, 0.64)
			bubble._stamp = stamp

			bubbleFrames[i] = bubble
		end

		bubble._txt:SetFont(fontPath, fontSize, "")
		bubble._stamp:SetFont(fontPath, math.max(9, fontSize - 2), "")
		bubble._txt:SetWidth(maxTextW)
		bubble._txt:SetText(msg.text or "")
		local textWidth = math.min(maxTextW, math.max(40, bubble._txt:GetStringWidth() or 120))
		bubble._txt:SetWidth(textWidth)
		local textHeight = bubble._txt:GetStringHeight() or 14

		local boxW = textWidth + 20
		local boxH = textHeight + 14
		bubble:SetSize(boxW, boxH)
		bubble:ClearAllPoints()

		bubble._stamp:ClearAllPoints()
		bubble._stamp:SetText(FormatTimeShort(msg.time))

		local theme = ns:GetTheme()
		if msg.outgoing then
			bubble:SetPoint("TOPRIGHT", -12, y)
			ns:ApplyClassicBackdrop(bubble, "tooltip", theme.outgoingBubble, theme.border)
			bubble._txt:SetTextColor(unpack(theme.textColor))
			bubble._stamp:SetTextColor(unpack(theme.mutedText))
			bubble._stamp:SetPoint("TOPRIGHT", bubble, "BOTTOMRIGHT", -2, -2)
		else
			bubble:SetPoint("TOPLEFT", 10, y)
			ns:ApplyClassicBackdrop(bubble, "tooltip", theme.incomingBubble, theme.border)
			bubble._txt:SetTextColor(unpack(theme.textColor))
			bubble._stamp:SetTextColor(unpack(theme.mutedText))
			bubble._stamp:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", 2, -2)
		end

		bubble:Show()
		y = y - (boxH + 18)
	end

	threadContent:SetHeight(math.max(260, -y + 10))
	if threadScroll.UpdateScrollChildRect then
		threadScroll:UpdateScrollChildRect()
	end

	if C_Timer and C_Timer.After then
		C_Timer.After(0, function()
			if mainFrame and mainFrame:IsShown() and threadScroll then
				if threadScroll.UpdateScrollChildRect then
					threadScroll:UpdateScrollChildRect()
				end
				if threadScroll.GetVerticalScrollRange and threadScroll.SetVerticalScroll then
					local maxScroll = threadScroll:GetVerticalScrollRange() or 0
					threadScroll:SetVerticalScroll(math.max(0, maxScroll))
				end
			end
		end)
	end
end

local function ApplyTheme()
	local theme = ns:GetTheme()
	if not mainFrame then
		return
	end
	ns:ApplyClassicBackdrop(mainFrame, "dialog", theme.bg, theme.border)
	ns:ApplyClassicBackdrop(mainFrame._sidebar, "tooltip", theme.sidebarBg, theme.border)
	ns:ApplyClassicBackdrop(mainFrame._header, "tooltip", theme.headerBg, theme.border)
	ns:ApplyClassicBackdrop(mainFrame._inputBar, "tooltip", theme.footerBg, theme.border)
	ns:ApplyClassicBackdrop(replyBox, "tooltip", theme.inputBg, theme.border)
	if mainFrame._brand then
		mainFrame._brand:SetTextColor(unpack(theme.titleColor))
	end
	if emptyStateText then
		emptyStateText:SetTextColor(unpack(theme.mutedText))
	end
	local btns = mainFrame._themeButtons
	if btns then
		for _, btn in ipairs(btns) do
			local bgCol = btn._isPrimary and theme.primaryBtnBg or theme.buttonBg
			ns:ApplyClassicButtonStyle(btn, bgCol, theme.buttonBorder, theme.buttonHighlight, theme.textColor)
		end
	end
end

function mod:RefreshUI()
	ApplyTheme()
	UpdateBadge()
	if mainFrame and mainFrame:IsShown() then
		RefreshSidebar()
		RefreshThreadView()
	end
end

function mod:DeleteThread(key)
	threads[key] = nil
	for i, k in ipairs(threadOrder) do
		if k == key then
			table.remove(threadOrder, i)
			break
		end
	end
	if activeThreadKey == key then
		activeThreadKey = threadOrder[1]
	end
	if SaveThreads then
		SaveThreads()
	end
	self:RefreshUI()
end

function mod:StartWhisper(rawName, isBNet, bnetID, classFile)
	local name = tostring(rawName or ""):match("^%s*(.-)%s*$")
	if name == "" then
		return
	end
	local key, display, battleTag = NormalizeThreadKey(name, isBNet, bnetID)
	local t = EnsureThread(key, display, isBNet, bnetID, classFile, battleTag)
	t.lastTime = time()
	SortThreads()
	activeThreadKey = t.key
	self:Open()
	if replyBox then
		replyBox:SetFocus()
	end
end

local function SendCurrentReply()
	if not replyBox or not activeThreadKey then
		return
	end
	local t = threads[activeThreadKey]
	if not t then
		return
	end
	local msg = (replyBox:GetText() or ""):match("^%s*(.-)%s*$")
	if msg == "" then
		return
	end

	if t.isBNet then
		if not t.bnetID and t.battleTag then
			t.bnetID = FindBNetIDByBattleTag(t.battleTag)
		end
		if t.bnetID and BNSendWhisper then
			pcall(BNSendWhisper, t.bnetID, msg)
		else
			ns:Print("Cannot send Battle.net whisper right now (friend offline or ID unavailable).")
		end
	elseif SendChatMessage then
		pcall(SendChatMessage, msg, "WHISPER", nil, t.name)
	end

	replyBox:SetText("")
	placeholderText:Show()
end

local function CreateBadgeFrame()
	if badgeFrame then
		return badgeFrame
	end

	local initSize = (ns.db and ns.db.whisperMessenger and ns.db.whisperMessenger.badgeSize) or 46
	badgeFrame = CreateFrame("Button", "MyChatWhisperBadge", UIParent)
	badgeFrame:SetSize(initSize, initSize)
	badgeFrame:SetFrameStrata("HIGH")
	badgeFrame:SetMovable(true)
	badgeFrame:EnableMouse(true)
	badgeFrame:SetClampedToScreen(true)
	badgeFrame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	badgeFrame:RegisterForDrag("LeftButton")
	badgeFrame:SetScript("OnDragStart", badgeFrame.StartMoving)
	badgeFrame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if ns.db and ns.db.whisperMessenger then
			local point, _, relPoint, x, y = self:GetPoint(1)
			ns.db.whisperMessenger.badgePos = { point = point, relPoint = relPoint, x = x, y = y }
		end
	end)

	local savedPos = ns.db and ns.db.whisperMessenger and ns.db.whisperMessenger.badgePos
	if type(savedPos) == "table" and savedPos.point then
		badgeFrame:SetPoint(savedPos.point, UIParent, savedPos.relPoint or savedPos.point, savedPos.x or 20, savedPos.y or 290)
	else
		badgeFrame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 290)
	end

	local icon = badgeFrame:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture("Interface\\AddOns\\MyChat\\Media\\DMsIcon.tga")
	badgeFrame._icon = icon

	local hl = badgeFrame:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\AddOns\\MyChat\\Media\\DMsIcon.tga")
	hl:SetBlendMode("ADD")
	hl:SetAlpha(0.25)

	local unreadPill = CreateFrame("Frame", nil, badgeFrame)
	unreadPill:SetSize(18, 16)
	unreadPill:SetPoint("TOPRIGHT", 2, 2)
	unreadPill:SetFrameLevel(badgeFrame:GetFrameLevel() + 2)
	local pillBg = unreadPill:CreateTexture(nil, "BACKGROUND")
	pillBg:SetAllPoints()
	pillBg:SetColorTexture(0.85, 0.16, 0.16, 1)
	local pillTxt = unreadPill:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	pillTxt:SetPoint("CENTER", 0, 0)
	pillTxt:SetTextColor(1, 1, 1)
	unreadPill:Hide()
	badgeFrame._unreadPill = unreadPill
	badgeFrame._unreadTxt = pillTxt

	badgeFrame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local unread = GetTotalUnread()
		if unread > 0 then
			GameTooltip:SetText("WoW DMs (" .. unread .. " unread)", 0.30, 0.78, 1.00)
		else
			GameTooltip:SetText("WoW DMs", 0.30, 0.78, 1.00)
		end
		GameTooltip:AddLine("Left-click: WoW DMs  •  Right-click: Config", 0.90, 0.90, 0.90)
		GameTooltip:AddLine("Drag to move", 0.65, 0.70, 0.78)
		GameTooltip:Show()
	end)
	badgeFrame:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	badgeFrame:SetScript("OnClick", function(_, button)
		if button == "LeftButton" then
			badgeFrame._pinnedVisible = false
			for _, key in ipairs(threadOrder) do
				if threads[key] and threads[key].unread > 0 then
					activeThreadKey = key
					break
				end
			end
			mod:Open()
		elseif button == "RightButton" then
			if type(ns.ToggleConfig) == "function" then
				ns:ToggleConfig()
			end
		end
	end)

	return badgeFrame
end

local function CreateMainWindow()
	if mainFrame then
		return mainFrame
	end

	CreateBadgeFrame()

	local cfg = ns.db and ns.db.whisperMessenger
	local initW = (cfg and cfg.windowWidth) or 580
	local initH = (cfg and cfg.windowHeight) or 420

	mainFrame = CreateFrame("Frame", "MyChatWhisperFrame", UIParent)
	mainFrame:SetSize(initW, initH)
	if cfg and type(cfg.windowPos) == "table" and cfg.windowPos.point then
		mainFrame:SetPoint(cfg.windowPos.point, UIParent, cfg.windowPos.relPoint or cfg.windowPos.point, cfg.windowPos.x or 0, cfg.windowPos.y or 0)
	else
		mainFrame:SetPoint("CENTER")
	end
	mainFrame:SetFrameStrata("DIALOG")
	mainFrame:SetMovable(true)
	mainFrame:SetResizable(true)
	if mainFrame.SetResizeBounds then
		mainFrame:SetResizeBounds(440, 300, 960, 720)
	elseif mainFrame.SetMinResize and mainFrame.SetMaxResize then
		mainFrame:SetMinResize(440, 300)
		mainFrame:SetMaxResize(960, 720)
	end
	mainFrame:EnableMouse(true)
	mainFrame:SetClampedToScreen(true)
	mainFrame:RegisterForDrag("LeftButton")
	mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
	mainFrame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if ns.db and ns.db.whisperMessenger then
			local point, _, relPoint, x, y = self:GetPoint(1)
			ns.db.whisperMessenger.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
		end
	end)
	mainFrame:Hide()

	if UISpecialFrames then
		table.insert(UISpecialFrames, "MyChatWhisperFrame")
	end

	ApplyStyle(mainFrame, 0.07, 0.08, 0.10, 0.96, 0.25, 0.28, 0.34, 1)

	-- Left Sidebar
	local sidebar = CreateFrame("Frame", nil, mainFrame)
	sidebar:SetWidth(205)
	sidebar:SetPoint("TOPLEFT", 0, 0)
	sidebar:SetPoint("BOTTOMLEFT", 0, 0)
	ApplyStyle(sidebar, 0.08, 0.09, 0.12, 1, 0.22, 0.25, 0.30, 1)
	mainFrame._sidebar = sidebar

	local brand = sidebar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	brand:SetPoint("TOPLEFT", 12, -12)
	brand:SetText("WoW DMs")
	brand:SetTextColor(0.30, 0.78, 1.00)
	mainFrame._brand = brand

	local function CollectPlayerSuggestions()
		local seen = {}
		local list = {}
		local myName = StripRealm(UnitName and UnitName("player") or "")

		local function AddCandidate(name, source, classFile, isBNet, bnetID)
			if ns:IsSecret(name) or type(name) ~= "string" or name == "" then
				return
			end
			local short = StripRealm(name)
			if short == "" or (not isBNet and short == myName) then
				return
			end
			local dedupKey = isBNet and ("BN:" .. name) or short
			if seen[dedupKey] then
				return
			end
			seen[dedupKey] = true
			table.insert(list, {
				name = name,
				short = short,
				source = source,
				classFile = classFile,
				isBNet = isBNet and true or false,
				bnetID = bnetID,
			})
		end

		if UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") and UnitName then
			local tName, tRealm = UnitName("target")
			local full = (tRealm and tRealm ~= "") and (tName .. "-" .. tRealm) or tName
			local _, tCls = UnitClass and UnitClass("target")
			AddCandidate(full, "Target", tCls)
		end

		if IsInRaid and IsInRaid() then
			for i = 1, 40 do
				local u = "raid" .. i
				if UnitExists(u) and UnitIsPlayer(u) then
					local n, r = UnitName(u)
					local full = (r and r ~= "") and (n .. "-" .. r) or n
					local _, cls = UnitClass and UnitClass(u)
					AddCandidate(full, "Raid", cls)
				end
			end
		elseif IsInGroup and IsInGroup() then
			for i = 1, 4 do
				local u = "party" .. i
				if UnitExists(u) and UnitIsPlayer(u) then
					local n, r = UnitName(u)
					local full = (r and r ~= "") and (n .. "-" .. r) or n
					local _, cls = UnitClass and UnitClass(u)
					AddCandidate(full, "Party", cls)
				end
			end
		end

		if GetNumGuildMembers and GetGuildRosterInfo then
			local ok, num = pcall(GetNumGuildMembers)
			if ok and num then
				for i = 1, num do
					local gName, _, _, _, _, _, _, _, isOnline, _, gClass = GetGuildRosterInfo(i)
					if isOnline and gName then
						AddCandidate(gName, "Guild", gClass)
					end
				end
			end
		end

		if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
			local num = C_FriendList.GetNumFriends() or 0
			for i = 1, num do
				local info = C_FriendList.GetFriendInfoByIndex(i)
				if info and info.connected and info.name then
					AddCandidate(info.name, "Friend", nil)
				end
			end
		elseif GetNumFriends and GetFriendInfo then
			local num = GetNumFriends() or 0
			for i = 1, num do
				local fName, _, _, _, connected = GetFriendInfo(i)
				if connected and fName then
					AddCandidate(fName, "Friend", nil)
				end
			end
		end

		if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
			local ok, numBN = pcall(BNGetNumFriends)
			if ok and numBN then
				for i = 1, numBN do
					local acc = C_BattleNet.GetFriendAccountInfo(i)
					if acc and acc.gameAccountInfo and acc.gameAccountInfo.isOnline and acc.bnetAccountID then
						AddCandidate(GetBNetDisplayName(acc, acc.bnetAccountID), "BNet", nil, true, acc.bnetAccountID)
					end
				end
			end
		end

		for _, key in ipairs(threadOrder) do
			local t = threads[key]
			if t then
				AddCandidate(t.name, "Recent", t.classFile, t.isBNet, t.bnetID)
			end
		end

		return list
	end

	local function OpenStartDMPicker()
		if not startDMFrame then
			startDMFrame = CreateFrame("Frame", "MyChatStartDMFrame", UIParent)
			startDMFrame:SetSize(300, 320)
			startDMFrame:SetPoint("CENTER")
			startDMFrame:SetFrameStrata("FULLSCREEN_DIALOG")
			startDMFrame:SetMovable(true)
			startDMFrame:EnableMouse(true)
			startDMFrame:SetClampedToScreen(true)
			startDMFrame:RegisterForDrag("LeftButton")
			startDMFrame:SetScript("OnDragStart", startDMFrame.StartMoving)
			startDMFrame:SetScript("OnDragStop", startDMFrame.StopMovingOrSizing)
			startDMFrame:Hide()

			if UISpecialFrames then
				table.insert(UISpecialFrames, "MyChatStartDMFrame")
			end

			ApplyStyle(startDMFrame, 0.08, 0.09, 0.12, 0.98, 0.30, 0.65, 0.90, 1)

			local title = startDMFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			title:SetPoint("TOPLEFT", 12, -10)
			title:SetText("Start Chat")
			title:SetTextColor(0.30, 0.78, 1.00)

			local xBtn = CreateBtn(startDMFrame, "X", 20, 20, function()
				startDMFrame:Hide()
			end)
			xBtn:SetPoint("TOPRIGHT", -8, -8)

			local searchBox = CreateFrame("EditBox", nil, startDMFrame)
			searchBox:SetSize(276, 26)
			searchBox:SetPoint("TOPLEFT", 12, -34)
			searchBox:SetFontObject(GameFontHighlightSmall)
			searchBox:SetTextColor(1, 1, 1, 1)
			searchBox:SetTextInsets(8, 8, 4, 4)
			searchBox:SetMaxLetters(48)
			searchBox:SetAutoFocus(true)
			ApplyStyle(searchBox, 0.04, 0.05, 0.07, 1, 0.25, 0.30, 0.38, 1)
			startDMFrame._searchBox = searchBox

			local okS, pScroll = pcall(CreateFrame, "ScrollFrame", "MyChatStartDMScroll", startDMFrame, "ScrollFrameTemplate")
			if not okS or not pScroll then
				pScroll = CreateFrame("ScrollFrame", "MyChatStartDMScroll", startDMFrame, "UIPanelScrollFrameTemplate")
			end
			pScroll:SetPoint("TOPLEFT", 10, -68)
			pScroll:SetPoint("BOTTOMRIGHT", -24, 10)
			startDMFrame._scroll = pScroll

			local pContent = CreateFrame("Frame", nil, pScroll)
			pContent:SetWidth(260)
			pContent:SetHeight(230)
			pScroll:SetScrollChild(pContent)
			startDMFrame._content = pContent
			startDMFrame._filtered = {}

			local function RenderSuggestions()
				local query = string.lower((searchBox:GetText() or ""):match("^%s*(.-)%s*$"))
				local all = startDMFrame._all or {}
				local filtered = {}
				for _, entry in ipairs(all) do
					if query == "" or string.find(string.lower(entry.name), query, 1, true) or string.find(string.lower(entry.short), query, 1, true) then
						table.insert(filtered, entry)
					end
				end
				startDMFrame._filtered = filtered

				for _, r in ipairs(startDMRows) do
					r:Hide()
				end

				local y = -2
				for i, entry in ipairs(filtered) do
					local row = startDMRows[i]
					if not row then
						row = CreateFrame("Button", nil, pContent)
						row:SetSize(256, 24)

						local hl = row:CreateTexture(nil, "HIGHLIGHT")
						hl:SetAllPoints()
						hl:SetColorTexture(0.25, 0.55, 0.85, 0.22)

						local nameLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
						nameLbl:SetPoint("LEFT", 6, 0)
						nameLbl:SetWidth(180)
						nameLbl:SetJustifyH("LEFT")
						nameLbl:SetWordWrap(false)
						row._nameLbl = nameLbl

						local srcLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
						srcLbl:SetPoint("RIGHT", -6, 0)
						srcLbl:SetTextColor(0.55, 0.62, 0.70)
						row._srcLbl = srcLbl

						startDMRows[i] = row
					end

					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", 2, y)
					y = y - 26

					local hex = GetClassHex(entry.classFile)
					if hex then
						row._nameLbl:SetText("|cff" .. hex .. entry.name .. "|r")
					else
						row._nameLbl:SetText(entry.name)
						row._nameLbl:SetTextColor(0.92, 0.95, 0.98)
					end
					row._srcLbl:SetText(entry.source)

					row:SetScript("OnClick", function()
						startDMFrame:Hide()
						mod:StartWhisper(entry.name, entry.isBNet, entry.bnetID, entry.classFile)
					end)
					row:Show()
				end

				pContent:SetHeight(math.max(230, -y + 6))
				if pScroll.UpdateScrollChildRect then
					pScroll:UpdateScrollChildRect()
				end
			end
			startDMFrame._render = RenderSuggestions

			searchBox:SetScript("OnTextChanged", RenderSuggestions)
			searchBox:SetScript("OnEscapePressed", function()
				startDMFrame:Hide()
			end)
			searchBox:SetScript("OnEnterPressed", function()
				local typed = (searchBox:GetText() or ""):match("^%s*(.-)%s*$")
				local first = startDMFrame._filtered and startDMFrame._filtered[1]
				startDMFrame:Hide()
				if typed ~= "" then
					if first and string.lower(first.short) == string.lower(typed) then
						mod:StartWhisper(first.name, first.isBNet, first.bnetID, first.classFile)
					else
						mod:StartWhisper(typed)
					end
				elseif first then
					mod:StartWhisper(first.name, first.isBNet, first.bnetID, first.classFile)
				end
			end)
		end

		startDMFrame._all = CollectPlayerSuggestions()
		local targetName = ""
		if UnitExists and UnitIsPlayer and UnitExists("target") and UnitIsPlayer("target") and UnitName then
			targetName = UnitName("target") or ""
		end
		startDMFrame:Show()
		startDMFrame._searchBox:SetText(targetName)
		startDMFrame._searchBox:SetFocus()
		if targetName ~= "" then
			startDMFrame._searchBox:HighlightText()
		end
		startDMFrame._render()
	end

	local startBtn = CreateBtn(sidebar, "+ Start chat", 181, 28, OpenStartDMPicker)
	startBtn:SetPoint("TOPLEFT", 12, -36)
	startBtn._isPrimary = true

	local ok1, sScroll = pcall(CreateFrame, "ScrollFrame", "MyChatWhisperSidebarScroll", sidebar, "ScrollFrameTemplate")
	if not ok1 or not sScroll then
		sScroll = CreateFrame("ScrollFrame", "MyChatWhisperSidebarScroll", sidebar, "UIPanelScrollFrameTemplate")
	end
	sScroll:SetPoint("TOPLEFT", 2, -72)
	sScroll:SetPoint("BOTTOMRIGHT", -18, 6)
	sidebarScroll = sScroll

	sidebarContent = CreateFrame("Frame", nil, sidebarScroll)
	sidebarContent:SetWidth(186)
	sidebarContent:SetHeight(300)
	sidebarScroll:SetScrollChild(sidebarContent)

	-- Right Conversation Pane
	local rightPane = CreateFrame("Frame", nil, mainFrame)
	rightPane:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
	rightPane:SetPoint("BOTTOMRIGHT", 0, 0)

	local header = CreateFrame("Frame", nil, rightPane)
	header:SetHeight(40)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	ApplyStyle(header, 0.10, 0.12, 0.15, 1, 0.22, 0.25, 0.30, 1)
	mainFrame._header = header

	local closeBtn = CreateBtn(header, "X", 22, 22, function()
		mainFrame:Hide()
		UpdateBadge()
	end)
	closeBtn:SetPoint("RIGHT", -8, 0)

	local minBtn = CreateBtn(header, "_", 22, 22, function()
		badgeFrame._pinnedVisible = true
		mainFrame:Hide()
		UpdateBadge()
	end)
	minBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)

	inviteBtn = CreateBtn(header, "Invite", 54, 22, function()
		InviteThreadPlayer(activeThreadKey and threads[activeThreadKey])
	end)
	inviteBtn:SetPoint("RIGHT", minBtn, "LEFT", -6, 0)
	inviteBtn:Hide()

	local headerTitleBtn = CreateFrame("Button", nil, header)
	headerTitleBtn:SetPoint("LEFT", 8, 0)
	headerTitleBtn:SetPoint("RIGHT", inviteBtn, "LEFT", -6, 0)
	headerTitleBtn:SetHeight(32)
	local headerHL = headerTitleBtn:CreateTexture(nil, "HIGHLIGHT")
	headerHL:SetAllPoints()
	headerHL:SetColorTexture(1, 1, 1, 0.06)

	headerTitle = headerTitleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	headerTitle:SetPoint("LEFT", 4, 0)
	headerTitle:SetPoint("RIGHT", -4, 0)
	headerTitle:SetJustifyH("LEFT")
	headerTitle:SetWordWrap(false)
	headerTitle:SetText("WoW DMs")
	headerTitle:SetTextColor(0.95, 0.96, 0.98)

	headerTitleBtn:SetScript("OnClick", function()
		InviteThreadPlayer(activeThreadKey and threads[activeThreadKey])
	end)
	headerTitleBtn:SetScript("OnEnter", function(self)
		local t = activeThreadKey and threads[activeThreadKey]
		if t then
			GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
			GameTooltip:SetText("Click to invite " .. t.shortName .. " to group", 1, 1, 1)
			GameTooltip:Show()
		end
	end)
	headerTitleBtn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	-- Bottom Input Bar
	local inputBar = CreateFrame("Frame", nil, rightPane)
	inputBar:SetHeight(44)
	inputBar:SetPoint("BOTTOMLEFT")
	inputBar:SetPoint("BOTTOMRIGHT")
	ApplyStyle(inputBar, 0.09, 0.10, 0.13, 1, 0.22, 0.25, 0.30, 1)
	mainFrame._inputBar = inputBar

	local sendBtn = CreateBtn(inputBar, "Send", 56, 26, SendCurrentReply)
	sendBtn:SetPoint("RIGHT", -18, 0)
	sendBtn._isPrimary = true
	mainFrame._themeButtons = { startBtn, sendBtn, closeBtn, minBtn, inviteBtn }

	replyBox = CreateFrame("EditBox", "MyChatWhisperReplyBox", inputBar)
	replyBox:SetHeight(26)
	replyBox:SetPoint("LEFT", 10, 0)
	replyBox:SetPoint("RIGHT", sendBtn, "LEFT", -8, 0)
	replyBox:SetFontObject(GameFontHighlightSmall)
	replyBox:SetTextColor(1, 1, 1, 1)
	replyBox:SetTextInsets(8, 8, 4, 4)
	replyBox:SetMaxLetters(255)
	replyBox:SetAutoFocus(false)
	ApplyStyle(replyBox, 0.05, 0.06, 0.08, 1, 0.25, 0.28, 0.35, 1)

	placeholderText = replyBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	placeholderText:SetPoint("LEFT", 8, 0)
	placeholderText:SetTextColor(0.45, 0.50, 0.58)
	placeholderText:SetText("Whisper...")

	replyBox:SetScript("OnTextChanged", function(self)
		placeholderText:SetShown((self:GetText() or "") == "")
	end)
	replyBox:SetScript("OnEnterPressed", SendCurrentReply)
	replyBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	-- Message Thread Scroll Area
	local ok2, tScroll = pcall(CreateFrame, "ScrollFrame", "MyChatWhisperThreadScroll", rightPane, "ScrollFrameTemplate")
	if not ok2 or not tScroll then
		tScroll = CreateFrame("ScrollFrame", "MyChatWhisperThreadScroll", rightPane, "UIPanelScrollFrameTemplate")
	end
	tScroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 4, -4)
	tScroll:SetPoint("BOTTOMRIGHT", inputBar, "TOPRIGHT", -22, 4)
	threadScroll = tScroll

	threadContent = CreateFrame("Frame", nil, threadScroll)
	threadContent:SetWidth(math.max(180, initW - 205 - 34))
	threadContent:SetHeight(260)
	threadScroll:SetScrollChild(threadContent)

	local resizeGrip = CreateFrame("Button", nil, mainFrame)
	resizeGrip:SetSize(16, 16)
	resizeGrip:SetPoint("BOTTOMRIGHT", -2, 2)
	resizeGrip:SetFrameLevel((inputBar:GetFrameLevel() or 1) + 5)
	resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	resizeGrip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			mainFrame:StartSizing("BOTTOMRIGHT")
		end
	end)
	resizeGrip:SetScript("OnMouseUp", function()
		mainFrame:StopMovingOrSizing()
		if ns.db and ns.db.whisperMessenger then
			ns.db.whisperMessenger.windowWidth = math.floor(mainFrame:GetWidth() + 0.5)
			ns.db.whisperMessenger.windowHeight = math.floor(mainFrame:GetHeight() + 0.5)
			local point, _, relPoint, x, y = mainFrame:GetPoint(1)
			ns.db.whisperMessenger.windowPos = { point = point, relPoint = relPoint, x = x, y = y }
		end
	end)

	mainFrame:SetScript("OnSizeChanged", function(self, width)
		if threadContent and width then
			threadContent:SetWidth(math.max(180, width - 205 - 34))
			if self:IsShown() then
				RefreshThreadView()
			end
		end
	end)

	emptyStateText = rightPane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	emptyStateText:SetPoint("CENTER", 0, 10)
	emptyStateText:SetText("No whisper selected.\nClick '+ Start chat' or wait for an incoming whisper.")
	emptyStateText:SetTextColor(0.55, 0.60, 0.68)

	mainFrame:SetScript("OnShow", function()
		if activeThreadKey and threads[activeThreadKey] then
			threads[activeThreadKey].unread = 0
		end
		mod:RefreshUI()
	end)
	mainFrame:SetScript("OnHide", UpdateBadge)

	return mainFrame
end

function mod:Open()
	local f = CreateMainWindow()
	if not activeThreadKey then
		activeThreadKey = threadOrder[1]
	end
	f:Show()
	self:RefreshUI()
end

function mod:Toggle()
	local f = CreateMainWindow()
	if f:IsShown() then
		f:Hide()
	else
		self:Open()
	end
end

function mod:ClearHistory()
	threads = {}
	threadOrder = {}
	activeThreadKey = nil
	if MyChatDB then
		MyChatDB.whisperThreads = nil
	end
	if ns.charDB then
		ns.charDB.whisperThreads = nil
	end
	self:RefreshUI()
	ns:Print("WoW DMs history cleared.")
end

local function RecordWhisper(outgoing, isBNet, sender, text, guid, bnetID)
	if not (ns.db and ns.db.whisperMessenger and ns.db.whisperMessenger.enabled) then
		return
	end
	if ns:IsSecret(text) or ns:IsSecret(sender) then
		return
	end
	if type(text) ~= "string" or text == "" or type(sender) ~= "string" or sender == "" then
		return
	end

	local safeBNetID = (not ns:IsSecret(bnetID) and type(bnetID) == "number") and bnetID or nil
	local key, display, battleTag = NormalizeThreadKey(sender, isBNet, safeBNetID)
	local classFile = nil
	if not isBNet and not ns:IsSecret(guid) and type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
		local _, cls = GetPlayerInfoByGUID(guid)
		if not ns:IsSecret(cls) and type(cls) == "string" and cls ~= "" then
			classFile = cls
		end
	end

	local t = EnsureThread(key, display, isBNet, safeBNetID, classFile, battleTag)
	local now = time()
	t.lastTime = now
	t.lastText = outgoing and ("You: " .. text) or text

	table.insert(t.messages, {
		text = text,
		outgoing = outgoing and true or false,
		time = now,
	})

	local maxMsgs = ns.db.whisperMessenger.maxMessagesPerThread or 50
	while #t.messages > maxMsgs do
		table.remove(t.messages, 1)
	end

	SortThreads()
	if SaveThreads then
		SaveThreads()
	end

	local isViewingThis = mainFrame and mainFrame:IsShown() and activeThreadKey == key
	if not outgoing and not isViewingThis then
		t.unread = (t.unread or 0) + 1
	end

	if not outgoing then
		local cfg = ns.db.whisperMessenger
		if cfg.playSound and PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then
			pcall(PlaySound, SOUNDKIT.TELL_MESSAGE, "Master")
		end

		if cfg.autoPopup then
			local inCombat = cfg.suppressInCombat and InCombatLockdown and InCombatLockdown()
			if inCombat then
				CreateBadgeFrame()
			else
				if not (mainFrame and mainFrame:IsShown()) or not activeThreadKey then
					activeThreadKey = key
					t.unread = 0
				end
				mod:Open()
				return
			end
		else
			CreateBadgeFrame()
		end
	else
		if not activeThreadKey then
			activeThreadKey = key
		end
	end

	mod:RefreshUI()
end

SaveThreads = function()
	if not MyChatDB then
		return
	end
	if not (ns.db and ns.db.whisperMessenger and ns.db.whisperMessenger.saveHistory) then
		MyChatDB.whisperThreads = nil
		if ns.charDB then
			ns.charDB.whisperThreads = nil
		end
		return
	end

	local saved = {}
	for _, key in ipairs(threadOrder) do
		local t = threads[key]
		if t and #t.messages > 0 and not IsKString(t.name) then
			table.insert(saved, {
				key = t.key,
				name = t.name,
				isBNet = t.isBNet,
				battleTag = t.battleTag,
				classFile = t.classFile,
				lastTime = t.lastTime,
				lastText = t.lastText,
				messages = t.messages,
			})
		end
	end
	MyChatDB.whisperThreads = saved
end

local function RestoreFromList(saved)
	if type(saved) ~= "table" then
		return
	end
	for _, item in ipairs(saved) do
		if type(item) == "table" and type(item.key) == "string" and type(item.name) == "string" and type(item.messages) == "table" then
			local corruptedBNet = item.isBNet and IsKString(item.name) and not item.battleTag
			if not corruptedBNet then
				local liveBNetID = item.isBNet and item.battleTag and FindBNetIDByBattleTag(item.battleTag) or nil
				local key, display, bTag = NormalizeThreadKey(item.name, item.isBNet, liveBNetID)
				if item.isBNet and item.battleTag then
					key = "BN:" .. string.lower(item.battleTag)
					bTag = item.battleTag
				elseif item.isBNet and item.key:sub(1, 3) == "BN:" and not IsKString(item.key) then
					key = item.key
				end
				local existed = threads[key] ~= nil
				local t = EnsureThread(key, display, item.isBNet, liveBNetID, item.classFile, bTag)
				if existed then
					for _, m in ipairs(item.messages) do
						table.insert(t.messages, m)
					end
					table.sort(t.messages, function(a, b)
						return (a.time or 0) < (b.time or 0)
					end)
					if (tonumber(item.lastTime) or 0) >= (t.lastTime or 0) then
						t.lastTime = tonumber(item.lastTime) or t.lastTime
						t.lastText = tostring(item.lastText or t.lastText)
					end
				else
					t.lastTime = tonumber(item.lastTime) or time()
					t.lastText = tostring(item.lastText or "")
					t.messages = item.messages
				end
			end
		end
	end
end

local function RestoreThreads()
	if not (ns.db and ns.db.whisperMessenger and ns.db.whisperMessenger.saveHistory) then
		return
	end
	if MyChatDB and type(MyChatDB.whisperThreads) == "table" then
		RestoreFromList(MyChatDB.whisperThreads)
	end
	if ns.charDB and type(ns.charDB.whisperThreads) == "table" then
		RestoreFromList(ns.charDB.whisperThreads)
		ns.charDB.whisperThreads = nil
		SaveThreads()
	end
	SortThreads()
	activeThreadKey = threadOrder[1]
end

local function WhisperChatFilter(_, _, msg)
	local cfg = ns.db and ns.db.whisperMessenger
	if cfg and cfg.enabled and cfg.hideFromDefaultChat and not ns:IsSecret(msg) then
		return true
	end
	return false
end

function mod:Apply()
	self:RefreshUI()
end

function mod:OnInitialize()
	SLASH_MYCHATWHISPER1 = "/mw"
	SlashCmdList["MYCHATWHISPER"] = function(arg)
		local name = tostring(arg or ""):match("^%s*(.-)%s*$")
		if name ~= "" then
			mod:StartWhisper(name)
		else
			mod:Toggle()
		end
	end

	ns:RegisterSlashHandler("whispers", "Toggle the WoW DMs whisper window", function()
		mod:Toggle()
	end)
end

function mod:OnEnable()
	RestoreThreads()
	CreateBadgeFrame()

	if ChatFrame_AddMessageEventFilter then
		ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", WhisperChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", WhisperChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_BN_WHISPER", WhisperChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_BN_WHISPER_INFORM", WhisperChatFilter)
	end

	local eventFrame = CreateFrame("Frame")
	local events = {
		"CHAT_MSG_WHISPER",
		"CHAT_MSG_WHISPER_INFORM",
		"CHAT_MSG_BN_WHISPER",
		"CHAT_MSG_BN_WHISPER_INFORM",
		"PLAYER_LOGOUT",
	}
	for _, evt in ipairs(events) do
		pcall(eventFrame.RegisterEvent, eventFrame, evt)
	end

	eventFrame:SetScript("OnEvent", function(_, event, text, sender, ...)
		if event == "PLAYER_LOGOUT" then
			SaveThreads()
			return
		end

		local guid = select(10, ...)
		local bnSenderID = select(11, ...)
		if event == "CHAT_MSG_WHISPER" then
			RecordWhisper(false, false, sender, text, guid, nil)
		elseif event == "CHAT_MSG_WHISPER_INFORM" then
			RecordWhisper(true, false, sender, text, guid, nil)
		elseif event == "CHAT_MSG_BN_WHISPER" then
			RecordWhisper(false, true, sender, text, guid, bnSenderID)
		elseif event == "CHAT_MSG_BN_WHISPER_INFORM" then
			RecordWhisper(true, true, sender, text, guid, bnSenderID)
		end
	end)

	self:Apply()
end
