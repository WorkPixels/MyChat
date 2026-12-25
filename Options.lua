local _, ns = ...

local mod = ns:RegisterModule("Options", {})

local mainFrame
local refreshCallbacks = {}
local themeUpdaters = {}
local categoryButtons = {}
local categoryPanels = {}
local activeCategoryKey = "formatting"

local function RegisterRefresh(fn)
	table.insert(refreshCallbacks, fn)
end

local function RegisterTheme(fn)
	table.insert(themeUpdaters, fn)
end

local function SetPanelThemeColors(frame, bgCol, borderCol)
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

local function RefreshUI()
	for _, fn in ipairs(themeUpdaters) do
		fn()
	end
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
end

local function HexToRGB(hex)
	hex = tostring(hex or "ffffff"):gsub("^#", "")
	if #hex ~= 6 then
		return 1, 1, 1
	end
	local r = tonumber(hex:sub(1, 2), 16) or 255
	local g = tonumber(hex:sub(3, 4), 16) or 255
	local b = tonumber(hex:sub(5, 6), 16) or 255
	return r / 255, g / 255, b / 255
end

local function RGBToHex(r, g, b)
	local ri = math.floor(math.max(0, math.min(1, r)) * 255 + 0.5)
	local gi = math.floor(math.max(0, math.min(1, g)) * 255 + 0.5)
	local bi = math.floor(math.max(0, math.min(1, b)) * 255 + 0.5)
	return string.format("%02x%02x%02x", ri, gi, bi)
end

local function ApplyPanelStyle(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(bgR or 0.08, bgG or 0.09, bgB or 0.11, bgA or 0.95)
	frame._bg = bg

	local br = borderR or 0.24
	local bgr = borderG or 0.27
	local bb = borderB or 0.32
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

local function CreatePanel(parent, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
	local frame = CreateFrame("Frame", nil, parent)
	return ApplyPanelStyle(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
end

local function CreateActionButton(parent, text, width, height, onClick)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(width or 120, height or 24)

	ApplyPanelStyle(btn, 0.15, 0.17, 0.21, 1, 0.30, 0.34, 0.40, 1)

	local hl = btn:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(0.25, 0.55, 0.85, 0.20)
	btn._hl = hl

	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER")
	label:SetText(text)
	label:SetTextColor(0.92, 0.94, 0.98)
	btn._label = label

	RegisterTheme(function()
		local t = ns:GetTheme()
		ns:ApplyClassicButtonStyle(btn, t.buttonBg, t.buttonBorder, t.buttonHighlight, t.textColor)
	end)

	btn:SetScript("OnClick", function()
		if onClick then
			onClick(btn)
		end
	end)

	return btn
end

local function CreateCheckbox(parent, labelText, tooltipText, getFn, setFn)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(420, 24)

	local box = CreatePanel(row, 0.12, 0.13, 0.16, 1, 0.35, 0.38, 0.45, 1)
	box:SetSize(18, 18)
	box:SetPoint("LEFT", 0, 0)

	local check = box:CreateTexture(nil, "OVERLAY")
	check:SetSize(18, 18)
	check:SetPoint("CENTER")
	check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")

	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.05)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("LEFT", box, "RIGHT", 8, 0)
	label:SetText(labelText)
	label:SetTextColor(0.90, 0.92, 0.96)

	local function Update()
		local checked = getFn() and true or false
		check:SetShown(checked)
	end

	row:SetScript("OnClick", function()
		setFn(not getFn())
		ns:RefreshAll()
		RefreshUI()
	end)

	if tooltipText and tooltipText ~= "" then
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(labelText, 1, 1, 1)
			GameTooltip:AddLine(tooltipText, 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
	end

	RegisterRefresh(Update)
	Update()
	return row
end

local function CreateSlider(parent, labelText, minVal, maxVal, step, getFn, setFn, formatFn)
	local container = CreateFrame("Frame", nil, parent)
	container:SetSize(420, 44)

	local label = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("TOPLEFT", 0, 0)
	label:SetText(labelText)
	label:SetTextColor(0.90, 0.92, 0.96)

	local valueText = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	valueText:SetPoint("TOPRIGHT", 0, 0)
	valueText:SetTextColor(0.40, 0.80, 1.00)

	local slider = CreateFrame("Slider", nil, container)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(420, 14)
	slider:SetPoint("TOPLEFT", 0, -18)
	slider:SetMinMaxValues(minVal, maxVal)
	slider:SetValueStep(step)
	if slider.SetObeyStepOnDrag then
		slider:SetObeyStepOnDrag(true)
	end

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetHeight(4)
	track:SetPoint("LEFT", 4, 0)
	track:SetPoint("RIGHT", -4, 0)
	track:SetColorTexture(0.22, 0.25, 0.30, 1)

	local thumb = slider:CreateTexture(nil, "OVERLAY")
	thumb:SetSize(12, 16)
	thumb:SetColorTexture(0.30, 0.72, 0.96, 1)
	slider:SetThumbTexture(thumb)

	local minLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	minLabel:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -1)
	minLabel:SetText(tostring(minVal))
	minLabel:SetTextColor(0.55, 0.58, 0.65)

	local maxLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	maxLabel:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -1)
	maxLabel:SetText(tostring(maxVal))
	maxLabel:SetTextColor(0.55, 0.58, 0.65)

	local updating = false

	local function FormatVal(v)
		if formatFn then
			return formatFn(v)
		end
		return tostring(v)
	end

	local function Update()
		updating = true
		local val = tonumber(getFn()) or minVal
		slider:SetValue(val)
		valueText:SetText(FormatVal(val))
		updating = false
	end

	slider:SetScript("OnValueChanged", function(_, val)
		if updating then
			return
		end
		local stepped = math.floor((val - minVal) / step + 0.5) * step + minVal
		stepped = math.max(minVal, math.min(maxVal, stepped))
		valueText:SetText(FormatVal(stepped))
		setFn(stepped)
		ns:RefreshAll()
		RefreshUI()
	end)

	RegisterRefresh(Update)
	Update()
	return container
end

local function CreateOptionCycle(parent, labelText, optionsOrFn, getFn, setFn)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(420, 26)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("LEFT", 0, 0)
	label:SetText(labelText)
	label:SetTextColor(0.90, 0.92, 0.96)

	local nextBtn = CreateActionButton(row, ">", 24, 22)
	nextBtn:SetPoint("RIGHT", 0, 0)

	local valueBox = CreatePanel(row, 0.11, 0.12, 0.15, 1, 0.25, 0.28, 0.34, 1)
	valueBox:SetSize(130, 22)
	valueBox:SetPoint("RIGHT", nextBtn, "LEFT", -4, 0)

	local valueText = valueBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	valueText:SetPoint("CENTER")
	valueText:SetTextColor(0.90, 0.94, 0.98)

	local prevBtn = CreateActionButton(row, "<", 24, 22)
	prevBtn:SetPoint("RIGHT", valueBox, "LEFT", -4, 0)

	local function GetOptions()
		if type(optionsOrFn) == "function" then
			return optionsOrFn()
		end
		return optionsOrFn
	end

	local function FindIndex(options, val)
		for i, opt in ipairs(options) do
			if opt.value == val then
				return i
			end
		end
		return 1
	end

	local function Update()
		local options = GetOptions()
		if #options == 0 then
			valueText:SetText("-")
			return
		end
		local idx = FindIndex(options, getFn())
		valueText:SetText(options[idx].label)
	end

	prevBtn:SetScript("OnClick", function()
		local options = GetOptions()
		if #options == 0 then
			return
		end
		local idx = FindIndex(options, getFn()) - 1
		if idx < 1 then
			idx = #options
		end
		setFn(options[idx].value)
		ns:RefreshAll()
		RefreshUI()
	end)

	nextBtn:SetScript("OnClick", function()
		local options = GetOptions()
		if #options == 0 then
			return
		end
		local idx = FindIndex(options, getFn()) + 1
		if idx > #options then
			idx = 1
		end
		setFn(options[idx].value)
		ns:RefreshAll()
		RefreshUI()
	end)

	RegisterRefresh(Update)
	Update()
	return row
end

local function OpenColorPicker(r, g, b, onColorChanged, onCancel)
	if not ColorPickerFrame then
		return
	end

	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r,
			g = g,
			b = b,
			hasOpacity = false,
			swatchFunc = function()
				local nr, ng, nb = ColorPickerFrame:GetColorRGB()
				onColorChanged(nr, ng, nb)
			end,
			cancelFunc = function(prev)
				local pr = prev and prev.r or r
				local pg = prev and prev.g or g
				local pb = prev and prev.b or b
				onCancel(pr, pg, pb)
			end,
		})
	else
		ColorPickerFrame.func = function()
			local nr, ng, nb = ColorPickerFrame:GetColorRGB()
			onColorChanged(nr, ng, nb)
		end
		ColorPickerFrame.swatchFunc = ColorPickerFrame.func
		ColorPickerFrame.cancelFunc = function()
			onCancel(r, g, b)
		end
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.previousValues = { r, g, b }
		ColorPickerFrame:SetColorRGB(r, g, b)
		if ShowUIPanel then
			ShowUIPanel(ColorPickerFrame)
		else
			ColorPickerFrame:Show()
		end
	end
end

local function CreateColorSwatch(parent, labelText, getHexFn, setHexFn)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(420, 24)

	local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("LEFT", 0, 0)
	label:SetText(labelText)
	label:SetTextColor(0.90, 0.92, 0.96)

	local swatch = CreateFrame("Button", nil, row)
	swatch:SetSize(22, 18)
	swatch:SetPoint("RIGHT", 0, 0)

	ApplyPanelStyle(swatch, 0, 0, 0, 1, 0.50, 0.55, 0.65, 1)

	local fill = swatch:CreateTexture(nil, "OVERLAY")
	fill:SetPoint("TOPLEFT", 2, -2)
	fill:SetPoint("BOTTOMRIGHT", -2, 2)

	local hexText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	hexText:SetPoint("RIGHT", swatch, "LEFT", -8, 0)
	hexText:SetTextColor(0.65, 0.70, 0.78)

	local function Update()
		local hex = tostring(getHexFn() or "ffffff"):gsub("^#", "")
		local r, g, b = HexToRGB(hex)
		fill:SetColorTexture(r, g, b, 1)
		hexText:SetText("#" .. string.upper(hex))
	end

	swatch:SetScript("OnClick", function()
		local origHex = tostring(getHexFn() or "ffffff")
		local r, g, b = HexToRGB(origHex)
		OpenColorPicker(
			r,
			g,
			b,
			function(nr, ng, nb)
				setHexFn(RGBToHex(nr, ng, nb))
				ns:RefreshAll()
				RefreshUI()
			end,
			function(pr, pg, pb)
				setHexFn(RGBToHex(pr, pg, pb))
				ns:RefreshAll()
				RefreshUI()
			end
		)
	end)

	RegisterRefresh(Update)
	Update()
	return row
end

local function CreatePendingBadge(parent, moduleName)
	local badge = CreatePanel(parent, 0.18, 0.14, 0.08, 0.90, 0.55, 0.42, 0.18, 1)
	badge:SetSize(420, 26)

	local text = badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	text:SetPoint("LEFT", 10, 0)
	text:SetText("Module pending: settings are saved and will take effect once this module is added.")
	text:SetTextColor(0.95, 0.78, 0.40)

	local function Update()
		badge:SetShown(ns.modules[moduleName] == nil)
	end

	RegisterRefresh(Update)
	Update()
	return badge
end

local function SelectCategory(key)
	activeCategoryKey = key
	local t = ns:GetTheme()
	for k, panel in pairs(categoryPanels) do
		panel:SetShown(k == key)
	end
	for k, btn in pairs(categoryButtons) do
		local selected = (k == key)
		btn._accent:SetColorTexture(unpack(t.accent))
		btn._accent:SetShown(selected)
		if selected then
			btn._bg:SetColorTexture(unpack(t.selectedRow))
			btn._label:SetTextColor(unpack(t.titleColor))
		else
			btn._bg:SetColorTexture(unpack(t.idleRow))
			btn._label:SetTextColor(unpack(t.mutedText))
		end
	end
end

local function BuildFormattingPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Formatting")
	title:SetTextColor(0.30, 0.78, 1.00)

	local previewBox = CreatePanel(panel, 0.05, 0.06, 0.08, 1, 0.20, 0.24, 0.30, 1)
	previewBox:SetSize(420, 42)
	previewBox:SetPoint("TOPLEFT", 16, -42)

	local previewLabel = previewBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	previewLabel:SetPoint("TOPLEFT", 10, -6)
	previewLabel:SetText("Live Preview")
	previewLabel:SetTextColor(0.55, 0.60, 0.68)

	local previewText = previewBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	previewText:SetPoint("BOTTOMLEFT", 10, 7)
	previewText:SetPoint("RIGHT", -10, 0)
	previewText:SetJustifyH("LEFT")

	local function UpdatePreview()
		local cfg = ns.db.formatting
		local stamp = ""
		if cfg.timestamps then
			local formatted = date(cfg.timestampFormat or "%H:%M")
			stamp = string.format("|cff%s[%s]|r ", cfg.timestampColor or "888888", formatted)
		end
		local channel = cfg.shortChannels and "[G]" or "[Guild]"
		local nameText = cfg.playerLevel and "|cffd8d8d860:|rMyChat" or "MyChat"
		local sender = cfg.classColors and ("|cff3fc7eb[" .. nameText .. "]|r") or ("[" .. nameText .. "]")
		previewText:SetText(string.format("|cff40ff40%s%s %s: This is a live chat preview.|r", stamp, channel, sender))
	end
	RegisterRefresh(UpdatePreview)
	UpdatePreview()

	local cbTimestamps = CreateCheckbox(
		panel,
		"Enable Timestamps",
		"Prepend a formatted timestamp to incoming chat lines (skipped if Blizzard timestamps are active).",
		function() return ns.db.formatting.timestamps end,
		function(v) ns.db.formatting.timestamps = v end
	)
	cbTimestamps:SetPoint("TOPLEFT", 16, -98)

	local cycFormat = CreateOptionCycle(
		panel,
		"Timestamp Format",
		{
			{ value = "%H:%M", label = "24h (14:32)" },
			{ value = "%H:%M:%S", label = "24h + Sec" },
			{ value = "%I:%M %p", label = "12h (02:32 PM)" },
			{ value = "%I:%M:%S %p", label = "12h + Sec" },
		},
		function() return ns.db.formatting.timestampFormat end,
		function(v) ns.db.formatting.timestampFormat = v end
	)
	cycFormat:SetPoint("TOPLEFT", 16, -130)

	local swColor = CreateColorSwatch(
		panel,
		"Timestamp Color",
		function() return ns.db.formatting.timestampColor end,
		function(v) ns.db.formatting.timestampColor = v end
	)
	swColor:SetPoint("TOPLEFT", 16, -166)

	local cbClassColors = CreateCheckbox(
		panel,
		"Class-Colored Player Names",
		"Color player names by their class across all standard chat channels.",
		function() return ns.db.formatting.classColors end,
		function(v) ns.db.formatting.classColors = v end
	)
	cbClassColors:SetPoint("TOPLEFT", 16, -202)

	local cbShortChannels = CreateCheckbox(
		panel,
		"Shorten Channel Tags",
		"Replace [Guild], [Party], [1. General], and whisper prefixes with compact tags like [G], [P], [1], [W].",
		function() return ns.db.formatting.shortChannels end,
		function(v) ns.db.formatting.shortChannels = v end
	)
	cbShortChannels:SetPoint("TOPLEFT", 16, -234)

	local cbPlayerLevel = CreateCheckbox(
		panel,
		"Show Player Levels",
		"Prefix cached player levels next to names in chat (e.g. [60:Name]) from guild, group, friends, target, or /who.",
		function() return ns.db.formatting.playerLevel end,
		function(v) ns.db.formatting.playerLevel = v end
	)
	cbPlayerLevel:SetPoint("TOPLEFT", 16, -266)

	local cvarNote = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	cvarNote:SetPoint("TOPLEFT", 16, -302)
	cvarNote:SetWidth(420)
	cvarNote:SetJustifyH("LEFT")
	cvarNote:SetTextColor(0.95, 0.78, 0.40)

	local function UpdateCVarNote()
		local val = GetCVar and GetCVar("showTimestamps")
		if val and val ~= "" and val ~= "none" then
			cvarNote:SetText("Note: Blizzard's built-in Chat Timestamps are currently enabled (" .. tostring(val) .. "). MyChat timestamps are paused to prevent duplicates.")
			cvarNote:Show()
		else
			cvarNote:Hide()
		end
	end
	RegisterRefresh(UpdateCVarNote)
	UpdateCVarNote()

	return panel
end

local function BuildTabsPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -12)
	title:SetText("Chat Tabs & Per-Tab Customization")
	title:SetTextColor(0.30, 0.78, 1.00)

	local cbAuto = CreateCheckbox(
		panel,
		"Auto-populate G, P, and W tabs",
		"Ensures G, P, and W tabs exist on login without duplicating tabs.",
		function() return ns.db.tabs.autoCreate end,
		function(v) ns.db.tabs.autoCreate = v end
	)
	cbAuto:SetWidth(290)
	cbAuto:SetPoint("TOPLEFT", 16, -38)

	local syncBtn = CreateActionButton(panel, "Sync G / P / W", 120, 24, function()
		if ns.modules.Tabs and type(ns.modules.Tabs.SyncTabs) == "function" then
			ns.modules.Tabs:SyncTabs(true)
			RefreshUI()
		end
	end)
	syncBtn:SetPoint("TOPLEFT", 350, -38)

	local divider = panel:CreateTexture(nil, "BORDER")
	divider:SetHeight(1)
	divider:SetPoint("TOPLEFT", 16, -68)
	divider:SetWidth(454)
	divider:SetColorTexture(0.24, 0.27, 0.32, 1)

	local selectedTab = "General"
	local INHERIT = "__INHERIT__"
	local tabStripButtons = {}

	local function HasTabCustomization(tabName)
		local fmtOv = ns.db.formatting.tabOverrides and ns.db.formatting.tabOverrides[tabName]
		local grpOv = ns.db.tabs.customGroups and ns.db.tabs.customGroups[tabName]
		return (fmtOv ~= nil) or (grpOv ~= nil)
	end

	local function RefreshTabStrip()
		local tabsMod = ns.modules.Tabs
		local names = (tabsMod and tabsMod.GetActiveTabNames) and tabsMod:GetActiveTabNames() or { "General", "G", "P", "W" }

		for _, btn in ipairs(tabStripButtons) do
			btn:Hide()
		end

		local xOffset = 16
		for i, tabName in ipairs(names) do
			local btn = tabStripButtons[i]
			if not btn then
				btn = CreateFrame("Button", nil, panel)
				btn:SetHeight(24)

				local bg = btn:CreateTexture(nil, "BACKGROUND")
				bg:SetAllPoints()
				btn._bg = bg

				local accent = btn:CreateTexture(nil, "OVERLAY")
				accent:SetHeight(2)
				accent:SetPoint("BOTTOMLEFT")
				accent:SetPoint("BOTTOMRIGHT")
				accent:SetColorTexture(0.30, 0.78, 1.00, 1)
				btn._accent = accent

				local hl = btn:CreateTexture(nil, "HIGHLIGHT")
				hl:SetAllPoints()
				hl:SetColorTexture(1, 1, 1, 0.08)

				local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				lbl:SetPoint("CENTER")
				btn._label = lbl

				tabStripButtons[i] = btn
			end

			local display = HasTabCustomization(tabName) and (tabName .. " *") or tabName
			local width = math.max(44, math.min(90, #display * 7 + 16))
			btn:SetWidth(width)
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", xOffset, -76)
			xOffset = xOffset + width + 4

			btn._label:SetText(display)
			local isSelected = (tabName == selectedTab)
			btn._accent:SetShown(isSelected)
			if isSelected then
				btn._bg:SetColorTexture(0.18, 0.25, 0.34, 1)
				btn._label:SetTextColor(1, 1, 1)
			else
				btn._bg:SetColorTexture(0.11, 0.12, 0.15, 1)
				btn._label:SetTextColor(0.72, 0.76, 0.82)
			end

			btn:SetScript("OnClick", function()
				selectedTab = tabName
				RefreshUI()
			end)
			btn:Show()
		end
	end
	RegisterRefresh(RefreshTabStrip)

	local formattingHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	formattingHeader:SetPoint("TOPLEFT", 16, -108)
	formattingHeader:SetTextColor(0.30, 0.78, 1.00)

	local channelsHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	channelsHeader:SetPoint("TOPLEFT", 16, -264)
	channelsHeader:SetTextColor(0.30, 0.78, 1.00)

	local resetTabBtn = CreateActionButton(panel, "Reset Tab to Defaults", 175, 24, function()
		if ns.modules.Tabs and type(ns.modules.Tabs.ResetTab) == "function" then
			ns.modules.Tabs:ResetTab(selectedTab)
		elseif ns.db.formatting.tabOverrides then
			ns.db.formatting.tabOverrides[selectedTab] = nil
		end
		RefreshUI()
	end)
	resetTabBtn:SetPoint("TOPLEFT", 16, -408)

	StaticPopupDialogs["MYCHAT_ADD_TAB"] = {
		text = "Enter a name for the new chat tab:",
		button1 = CREATE or ACCEPT,
		button2 = CANCEL,
		hasEditBox = true,
		maxLetters = 24,
		OnShow = function(self)
			local eb = self.editBox or self.EditBox
			if eb then
				eb:SetText("")
				eb:SetFocus()
			end
		end,
		OnAccept = function(self)
			local eb = self.editBox or self.EditBox
			local text = eb and eb:GetText() or ""
			if ns.modules.Tabs and type(ns.modules.Tabs.CreateTab) == "function" then
				local ok, createdName = ns.modules.Tabs:CreateTab(text)
				if ok and createdName then
					selectedTab = createdName
				end
				RefreshUI()
			end
		end,
		EditBoxOnEnterPressed = function(self)
			local parentPopup = self:GetParent()
			local text = self:GetText() or ""
			if ns.modules.Tabs and type(ns.modules.Tabs.CreateTab) == "function" then
				local ok, createdName = ns.modules.Tabs:CreateTab(text)
				if ok and createdName then
					selectedTab = createdName
				end
				RefreshUI()
			end
			if parentPopup then
				parentPopup:Hide()
			end
		end,
		EditBoxOnEscapePressed = function(self)
			local parentPopup = self:GetParent()
			if parentPopup then
				parentPopup:Hide()
			end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}

	StaticPopupDialogs["MYCHAT_DELETE_TAB"] = {
		text = "Delete chat tab '%s'?",
		button1 = YES,
		button2 = NO,
		OnAccept = function()
			if ns.modules.Tabs and type(ns.modules.Tabs.DeleteTab) == "function" then
				if ns.modules.Tabs:DeleteTab(selectedTab) then
					selectedTab = "General"
				end
				RefreshUI()
			end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}

	local addTabBtn = CreateActionButton(panel, "+ New Tab", 100, 24, function()
		StaticPopup_Show("MYCHAT_ADD_TAB")
	end)
	addTabBtn:SetPoint("TOPLEFT", 200, -408)

	local deleteTabBtn = CreateActionButton(panel, "Delete Tab", 110, 24, function()
		StaticPopup_Show("MYCHAT_DELETE_TAB", selectedTab)
	end)
	deleteTabBtn:SetPoint("TOPLEFT", 360, -408)

	RegisterRefresh(function()
		formattingHeader:SetText("Formatting for: " .. selectedTab)
		channelsHeader:SetText("Chat Channels in: " .. selectedTab)
		resetTabBtn._label:SetText("Reset '" .. selectedTab .. "' to Defaults")
		deleteTabBtn:SetShown(selectedTab ~= "General")
	end)

	local function GetOverrideVal(key)
		local overrides = ns.db.formatting.tabOverrides
		local tabCfg = overrides and overrides[selectedTab]
		if not tabCfg or tabCfg[key] == nil then
			return INHERIT
		end
		return tabCfg[key]
	end

	local function SetOverrideVal(key, val)
		ns.db.formatting.tabOverrides = ns.db.formatting.tabOverrides or {}
		if val == INHERIT then
			local tabCfg = ns.db.formatting.tabOverrides[selectedTab]
			if tabCfg then
				tabCfg[key] = nil
				if next(tabCfg) == nil then
					ns.db.formatting.tabOverrides[selectedTab] = nil
				end
			end
		else
			ns.db.formatting.tabOverrides[selectedTab] = ns.db.formatting.tabOverrides[selectedTab] or {}
			ns.db.formatting.tabOverrides[selectedTab][key] = val
		end
	end

	local boolOptions = {
		{ value = INHERIT, label = "Default (Global)" },
		{ value = true, label = "Force ON" },
		{ value = false, label = "Force OFF" },
	}

	local cycTabTimestamps = CreateOptionCycle(
		panel,
		"Timestamps",
		boolOptions,
		function() return GetOverrideVal("timestamps") end,
		function(v) SetOverrideVal("timestamps", v) end
	)
	cycTabTimestamps:SetSize(454, 24)
	cycTabTimestamps:SetPoint("TOPLEFT", 16, -130)

	local cycTabFormat = CreateOptionCycle(
		panel,
		"Timestamp Format",
		{
			{ value = INHERIT, label = "Default (Global)" },
			{ value = "%H:%M", label = "24h (14:32)" },
			{ value = "%H:%M:%S", label = "24h + Sec" },
			{ value = "%I:%M %p", label = "12h (02:32 PM)" },
			{ value = "%I:%M:%S %p", label = "12h + Sec" },
		},
		function() return GetOverrideVal("timestampFormat") end,
		function(v) SetOverrideVal("timestampFormat", v) end
	)
	cycTabFormat:SetSize(454, 24)
	cycTabFormat:SetPoint("TOPLEFT", 16, -156)

	local cycTabShort = CreateOptionCycle(
		panel,
		"Short Channel Tags",
		boolOptions,
		function() return GetOverrideVal("shortChannels") end,
		function(v) SetOverrideVal("shortChannels", v) end
	)
	cycTabShort:SetSize(454, 24)
	cycTabShort:SetPoint("TOPLEFT", 16, -182)

	local cycTabLevels = CreateOptionCycle(
		panel,
		"Player Levels",
		boolOptions,
		function() return GetOverrideVal("playerLevel") end,
		function(v) SetOverrideVal("playerLevel", v) end
	)
	cycTabLevels:SetSize(454, 24)
	cycTabLevels:SetPoint("TOPLEFT", 16, -208)

	local cycTabFontSize = CreateOptionCycle(
		panel,
		"Font Size",
		{
			{ value = INHERIT, label = "Default" },
			{ value = 10, label = "10 pt" },
			{ value = 11, label = "11 pt" },
			{ value = 12, label = "12 pt" },
			{ value = 13, label = "13 pt" },
			{ value = 14, label = "14 pt" },
			{ value = 15, label = "15 pt" },
			{ value = 16, label = "16 pt" },
			{ value = 18, label = "18 pt" },
			{ value = 20, label = "20 pt" },
			{ value = 22, label = "22 pt" },
		},
		function() return GetOverrideVal("fontSize") end,
		function(v) SetOverrideVal("fontSize", v) end
	)
	cycTabFontSize:SetSize(454, 24)
	cycTabFontSize:SetPoint("TOPLEFT", 16, -234)

	local channelDefs = {
		{ label = "Say", groups = { "SAY" } },
		{ label = "Yell", groups = { "YELL" } },
		{ label = "Guild", groups = { "GUILD" } },
		{ label = "Officer", groups = { "OFFICER" } },
		{ label = "Party", groups = { "PARTY", "PARTY_LEADER" } },
		{ label = "Raid", groups = { "RAID", "RAID_LEADER", "RAID_WARNING" } },
		{ label = "Whisper", groups = { "WHISPER", "WHISPER_INFORM" } },
		{ label = "BNet Whisper", groups = { "BN_WHISPER", "BN_WHISPER_INFORM" } },
		{ label = "Emote", groups = { "EMOTE", "TEXT_EMOTE" } },
		{ label = "System", groups = { "SYSTEM" } },
		{ label = "Loot", groups = { "LOOT" } },
		{ label = "BG / Instance", groups = { "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "BATTLEGROUND", "BATTLEGROUND_LEADER" } },
	}

	for idx, def in ipairs(channelDefs) do
		local col = (idx <= 6) and 0 or 1
		local rowIdx = (idx <= 6) and (idx - 1) or (idx - 7)
		local cb = CreateCheckbox(
			panel,
			def.label,
			nil,
			function()
				if ns.modules.Tabs and ns.modules.Tabs.IsTabGroupEnabled then
					return ns.modules.Tabs:IsTabGroupEnabled(selectedTab, def.groups[1])
				end
				return false
			end,
			function(enabled)
				if ns.modules.Tabs and ns.modules.Tabs.SetTabGroupEnabled then
					ns.modules.Tabs:SetTabGroupEnabled(selectedTab, def.groups, enabled)
				end
			end
		)
		cb:SetSize(210, 20)
		cb:SetPoint("TOPLEFT", 16 + col * 230, -284 - rowIdx * 20)
	end

	RefreshTabStrip()
	return panel
end

local function BuildNavigationPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Navigation & Edit Box")
	title:SetTextColor(0.30, 0.78, 1.00)

	local cbWheel = CreateCheckbox(
		panel,
		"Mousewheel Scrolling",
		"Scroll chat frames with the mousewheel (Shift = top/bottom, Ctrl = fast scroll).",
		function() return ns.db.navigation.mouseWheel end,
		function(v) ns.db.navigation.mouseWheel = v end
	)
	cbWheel:SetPoint("TOPLEFT", 16, -46)

	local slLines = CreateSlider(
		panel,
		"Normal Scroll Lines",
		1,
		10,
		1,
		function() return ns.db.navigation.scrollLines end,
		function(v) ns.db.navigation.scrollLines = v end
	)
	slLines:SetPoint("TOPLEFT", 16, -82)

	local slCtrl = CreateSlider(
		panel,
		"Ctrl + Scroll Lines",
		2,
		20,
		1,
		function() return ns.db.navigation.ctrlScrollLines end,
		function(v) ns.db.navigation.ctrlScrollLines = v end
	)
	slCtrl:SetPoint("TOPLEFT", 16, -134)

	local cbBottom = CreateCheckbox(
		panel,
		"Floating Scroll-to-Bottom Button",
		"Show a quick button when scrolled up in chat.",
		function() return ns.db.navigation.scrollToBottomButton end,
		function(v) ns.db.navigation.scrollToBottomButton = v end
	)
	cbBottom:SetPoint("TOPLEFT", 16, -190)

	local cbSticky = CreateCheckbox(
		panel,
		"Sticky Channels",
		"Remember your last-used chat channel (Say, Guild, Party, Raid, Whisper, etc.).",
		function() return ns.db.navigation.stickyChannels end,
		function(v) ns.db.navigation.stickyChannels = v end
	)
	cbSticky:SetPoint("TOPLEFT", 16, -222)

	local cbArrows = CreateCheckbox(
		panel,
		"Arrow Keys Without Holding Alt",
		"Move the cursor left/right inside the chat edit box without pressing Alt.",
		function() return ns.db.navigation.altFreeArrows end,
		function(v) ns.db.navigation.altFreeArrows = v end
	)
	cbArrows:SetPoint("TOPLEFT", 16, -254)

	local badge = CreatePendingBadge(panel, "Navigation")
	badge:SetPoint("BOTTOMLEFT", 16, 16)

	return panel
end

local function BuildLinksAndCopyPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Links & Copy Chat")
	title:SetTextColor(0.30, 0.78, 1.00)

	local cbURLs = CreateCheckbox(
		panel,
		"Clickable URLs",
		"Highlight URLs in chat so clicking them opens a pre-selected copy box.",
		function() return ns.db.linksAndCopy.clickableURLs end,
		function(v) ns.db.linksAndCopy.clickableURLs = v end
	)
	cbURLs:SetPoint("TOPLEFT", 16, -46)

	local swURL = CreateColorSwatch(
		panel,
		"URL Highlight Color",
		function() return ns.db.linksAndCopy.urlColor end,
		function(v) ns.db.linksAndCopy.urlColor = v end
	)
	swURL:SetPoint("TOPLEFT", 16, -82)

	local cbCopy = CreateCheckbox(
		panel,
		"Show Copy Chat Button",
		"Display a subtle Copy button on chat frames to copy recent lines.",
		function() return ns.db.linksAndCopy.copyButton end,
		function(v) ns.db.linksAndCopy.copyButton = v end
	)
	cbCopy:SetPoint("TOPLEFT", 16, -118)

	local cbInvite = CreateCheckbox(
		panel,
		"Left-Click Player Name to Invite",
		"Left-clicking a player's name in chat invites them to your group (Right-click still opens the menu; Shift+Left-click still does /who).",
		function() return ns.db.linksAndCopy.leftClickInvite end,
		function(v) ns.db.linksAndCopy.leftClickInvite = v end
	)
	cbInvite:SetPoint("TOPLEFT", 16, -150)

	local badge = CreatePendingBadge(panel, "LinksAndCopy")
	badge:SetPoint("BOTTOMLEFT", 16, 16)

	return panel
end

local function BuildAppearancePanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Appearance & Layout")
	title:SetTextColor(0.30, 0.78, 1.00)

	local cbHide = CreateCheckbox(
		panel,
		"Hide Clutter Buttons",
		"Hide default scroll arrows, chat menu, and social/voice buttons.",
		function() return ns.db.appearance.hideButtons end,
		function(v) ns.db.appearance.hideButtons = v end
	)
	cbHide:SetPoint("TOPLEFT", 16, -46)

	local cbUnclamp = CreateCheckbox(
		panel,
		"Unclamp Chat Frames to Screen Edges",
		"Allow dragging chat frames all the way to the edges of your screen.",
		function() return ns.db.appearance.unclampFrames end,
		function(v) ns.db.appearance.unclampFrames = v end
	)
	cbUnclamp:SetPoint("TOPLEFT", 16, -78)

	local cbTop = CreateCheckbox(
		panel,
		"Move Edit Box to Top of Chat Frame",
		"Anchor the chat input box above the chat frame instead of below.",
		function() return ns.db.appearance.editBoxOnTop end,
		function(v) ns.db.appearance.editBoxOnTop = v end
	)
	cbTop:SetPoint("TOPLEFT", 16, -110)

	local cbFont = CreateCheckbox(
		panel,
		"Override Chat Font Size & Outline",
		"Apply custom font size and outline settings across chat frames.",
		function() return ns.db.appearance.customFont end,
		function(v) ns.db.appearance.customFont = v end
	)
	cbFont:SetPoint("TOPLEFT", 16, -142)

	local slFontSize = CreateSlider(
		panel,
		"Font Size",
		10,
		22,
		1,
		function() return ns.db.appearance.fontSize end,
		function(v) ns.db.appearance.fontSize = v end
	)
	slFontSize:SetPoint("TOPLEFT", 16, -178)

	local cycOutline = CreateOptionCycle(
		panel,
		"Font Outline",
		{
			{ value = "", label = "None" },
			{ value = "OUTLINE", label = "Outline" },
			{ value = "THICKOUTLINE", label = "Thick Outline" },
		},
		function() return ns.db.appearance.fontOutline end,
		function(v) ns.db.appearance.fontOutline = v end
	)
	cycOutline:SetPoint("TOPLEFT", 16, -234)

	local cycChatFont = CreateOptionCycle(
		panel,
		"Chat Font",
		ns.FONT_OPTIONS,
		function() return ns.db.appearance.font end,
		function(v) ns.db.appearance.font = v end
	)
	cycChatFont:SetPoint("TOPLEFT", 16, -268)

	local cycTheme = CreateOptionCycle(
		panel,
		"UI Theme",
		{
			{ value = "modern", label = "Modern Dark" },
			{ value = "classic", label = "Classic WoW" },
		},
		function() return ns.db.appearance.theme or "modern" end,
		function(v) ns.db.appearance.theme = v end
	)
	cycTheme:SetPoint("TOPLEFT", 16, -302)

	local badge = CreatePendingBadge(panel, "Appearance")
	badge:SetPoint("BOTTOMLEFT", 16, 16)

	return panel
end

local function BuildHistoryPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Chat History")
	title:SetTextColor(0.30, 0.78, 1.00)

	local cbEnabled = CreateCheckbox(
		panel,
		"Persist Chat History Across /reload & Relogs",
		"Save recent lines per chat frame in per-character SavedVariables and restore them on login.",
		function() return ns.db.history.enabled end,
		function(v) ns.db.history.enabled = v end
	)
	cbEnabled:SetPoint("TOPLEFT", 16, -46)

	local slMax = CreateSlider(
		panel,
		"Max Saved Lines per Frame",
		20,
		300,
		10,
		function() return ns.db.history.maxLines end,
		function(v) ns.db.history.maxLines = v end
	)
	slMax:SetPoint("TOPLEFT", 16, -84)

	local badge = CreatePendingBadge(panel, "History")
	badge:SetPoint("BOTTOMLEFT", 16, 16)

	return panel
end

local function BuildProfilesPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("Profiles")
	title:SetTextColor(0.30, 0.78, 1.00)

	local statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	statusText:SetPoint("TOPLEFT", 16, -42)
	statusText:SetWidth(454)
	statusText:SetJustifyH("LEFT")
	statusText:SetTextColor(0.80, 0.85, 0.92)

	local copySource = ""
	local deleteTarget = ""

	local function GetAllProfileOptions()
		local list = {}
		for _, name in ipairs(ns:GetProfileNames()) do
			table.insert(list, { value = name, label = name })
		end
		return list
	end

	local function GetCopyOptions()
		local active = ns:GetActiveProfileName()
		local list = {}
		for _, name in ipairs(ns:GetProfileNames()) do
			if name ~= active then
				table.insert(list, { value = name, label = name })
			end
		end
		if #list == 0 then
			table.insert(list, { value = "", label = "(None)" })
		end
		return list
	end

	local function GetDeleteOptions()
		local active = ns:GetActiveProfileName()
		local list = {}
		for _, name in ipairs(ns:GetProfileNames()) do
			if name ~= "Default" and name ~= active then
				table.insert(list, { value = name, label = name })
			end
		end
		if #list == 0 then
			table.insert(list, { value = "", label = "(None)" })
		end
		return list
	end

	local function SyncSelection(val, options)
		for _, opt in ipairs(options) do
			if opt.value == val then
				return val
			end
		end
		return options[1] and options[1].value or ""
	end

	local cycActive = CreateOptionCycle(
		panel,
		"Active Profile",
		GetAllProfileOptions,
		function() return ns:GetActiveProfileName() end,
		function(v) ns:SetProfile(v) end
	)
	cycActive:SetSize(454, 24)
	cycActive:SetPoint("TOPLEFT", 16, -82)

	local charBtn = CreateActionButton(panel, "Use Character Profile", 280, 24, function()
		ns:UseCharacterProfile()
		RefreshUI()
	end)
	charBtn:SetPoint("TOPLEFT", 16, -116)

	local div1 = panel:CreateTexture(nil, "BORDER")
	div1:SetHeight(1)
	div1:SetPoint("TOPLEFT", 16, -152)
	div1:SetWidth(454)
	div1:SetColorTexture(0.24, 0.27, 0.32, 1)

	local createHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	createHeader:SetPoint("TOPLEFT", 16, -164)
	createHeader:SetText("Create Profile")
	createHeader:SetTextColor(0.30, 0.78, 1.00)

	local function MakeCreateProfilePopup(dialogKey, promptText, copyCurrent)
		StaticPopupDialogs[dialogKey] = {
			text = promptText,
			button1 = CREATE or ACCEPT,
			button2 = CANCEL,
			hasEditBox = true,
			maxLetters = 40,
			OnShow = function(self)
				local eb = self.editBox or self.EditBox
				if eb then
					eb:SetText("")
					eb:SetFocus()
				end
			end,
			OnAccept = function(self)
				local eb = self.editBox or self.EditBox
				local text = eb and eb:GetText() or ""
				ns:CreateProfile(text, copyCurrent)
				RefreshUI()
			end,
			EditBoxOnEnterPressed = function(self)
				local parentPopup = self:GetParent()
				ns:CreateProfile(self:GetText() or "", copyCurrent)
				RefreshUI()
				if parentPopup then
					parentPopup:Hide()
				end
			end,
			EditBoxOnEscapePressed = function(self)
				local parentPopup = self:GetParent()
				if parentPopup then
					parentPopup:Hide()
				end
			end,
			timeout = 0,
			whileDead = true,
			hideOnEscape = true,
			preferredIndex = 3,
		}
	end

	MakeCreateProfilePopup("MYCHAT_NEW_PROFILE", "Enter a name for the new blank profile:", false)
	MakeCreateProfilePopup("MYCHAT_CLONE_PROFILE", "Enter a name for the cloned profile:", true)

	local newBlankBtn = CreateActionButton(panel, "+ New Blank Profile", 150, 24, function()
		StaticPopup_Show("MYCHAT_NEW_PROFILE")
	end)
	newBlankBtn:SetPoint("TOPLEFT", 16, -188)

	local cloneBtn = CreateActionButton(panel, "+ Clone Current", 150, 24, function()
		StaticPopup_Show("MYCHAT_CLONE_PROFILE")
	end)
	cloneBtn:SetPoint("TOPLEFT", 178, -188)

	local div2 = panel:CreateTexture(nil, "BORDER")
	div2:SetHeight(1)
	div2:SetPoint("TOPLEFT", 16, -226)
	div2:SetWidth(454)
	div2:SetColorTexture(0.24, 0.27, 0.32, 1)

	local copyHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	copyHeader:SetPoint("TOPLEFT", 16, -238)
	copyHeader:SetText("Copy From Another Profile")
	copyHeader:SetTextColor(0.30, 0.78, 1.00)

	local cycCopy = CreateOptionCycle(
		panel,
		"Source Profile",
		GetCopyOptions,
		function()
			copySource = SyncSelection(copySource, GetCopyOptions())
			return copySource
		end,
		function(v) copySource = v end
	)
	cycCopy:SetSize(454, 24)
	cycCopy:SetPoint("TOPLEFT", 16, -262)

	StaticPopupDialogs["MYCHAT_COPY_PROFILE"] = {
		text = "Overwrite the active profile with settings from '%s'?",
		button1 = YES,
		button2 = NO,
		OnAccept = function()
			if copySource ~= "" then
				ns:CopyProfile(copySource)
				RefreshUI()
			end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}

	local copyBtn = CreateActionButton(panel, "Copy Into Active", 150, 24, function()
		copySource = SyncSelection(copySource, GetCopyOptions())
		if copySource ~= "" then
			StaticPopup_Show("MYCHAT_COPY_PROFILE", copySource)
		else
			ns:Print("No other profile available to copy from.")
		end
	end)
	copyBtn:SetPoint("TOPLEFT", 16, -296)

	local div3 = panel:CreateTexture(nil, "BORDER")
	div3:SetHeight(1)
	div3:SetPoint("TOPLEFT", 16, -334)
	div3:SetWidth(454)
	div3:SetColorTexture(0.24, 0.27, 0.32, 1)

	local deleteHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	deleteHeader:SetPoint("TOPLEFT", 16, -346)
	deleteHeader:SetText("Delete Profile")
	deleteHeader:SetTextColor(0.30, 0.78, 1.00)

	local cycDelete = CreateOptionCycle(
		panel,
		"Profile to Delete",
		GetDeleteOptions,
		function()
			deleteTarget = SyncSelection(deleteTarget, GetDeleteOptions())
			return deleteTarget
		end,
		function(v) deleteTarget = v end
	)
	cycDelete:SetSize(454, 24)
	cycDelete:SetPoint("TOPLEFT", 16, -370)

	StaticPopupDialogs["MYCHAT_DELETE_PROFILE"] = {
		text = "Permanently delete profile '%s'?",
		button1 = YES,
		button2 = NO,
		OnAccept = function()
			if deleteTarget ~= "" then
				ns:DeleteProfile(deleteTarget)
				deleteTarget = ""
				RefreshUI()
			end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}

	local deleteBtn = CreateActionButton(panel, "Delete Profile", 150, 24, function()
		deleteTarget = SyncSelection(deleteTarget, GetDeleteOptions())
		if deleteTarget ~= "" then
			StaticPopup_Show("MYCHAT_DELETE_PROFILE", deleteTarget)
		else
			ns:Print("No deletable profile available (Default and active profile cannot be deleted).")
		end
	end)
	deleteBtn:SetPoint("TOPLEFT", 16, -404)

	RegisterRefresh(function()
		local charKey = ns:GetCharKey()
		local active = ns:GetActiveProfileName()
		statusText:SetText("Character: " .. charKey .. "\nActive Profile: |cff44ff44" .. active .. "|r")
		if active == charKey then
			charBtn._label:SetText("Using Character Profile")
		else
			charBtn._label:SetText("Use Character Profile (" .. charKey .. ")")
		end
		copySource = SyncSelection(copySource, GetCopyOptions())
		deleteTarget = SyncSelection(deleteTarget, GetDeleteOptions())
	end)

	return panel
end

local function BuildWhispersPanel(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetAllPoints()

	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -12)
	title:SetText("WoW DMs")
	title:SetTextColor(0.30, 0.78, 1.00)

	local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	desc:SetPoint("TOPLEFT", 16, -36)
	desc:SetWidth(454)
	desc:SetJustifyH("LEFT")
	desc:SetText("Dedicated DM conversation window (/mw). Left-click icon for DMs, Right-click for Config.")
	desc:SetTextColor(0.75, 0.80, 0.86)

	local cbEnabled = CreateCheckbox(
		panel,
		"Enable WoW DMs",
		"Track regular and Battle.net whispers in the WoW DMs window.",
		function() return ns.db.whisperMessenger.enabled end,
		function(v) ns.db.whisperMessenger.enabled = v end
	)
	cbEnabled:SetPoint("TOPLEFT", 16, -58)

	local cbAutoPopup = CreateCheckbox(
		panel,
		"Auto-popup on incoming whisper",
		"Automatically open WoW DMs when someone whispers you.",
		function() return ns.db.whisperMessenger.autoPopup end,
		function(v) ns.db.whisperMessenger.autoPopup = v end
	)
	cbAutoPopup:SetPoint("TOPLEFT", 16, -82)

	local cbCombat = CreateCheckbox(
		panel,
		"Suppress popup during combat (show unread badge)",
		"In combat, show the unread count on the DMs icon instead of popping up the full window.",
		function() return ns.db.whisperMessenger.suppressInCombat end,
		function(v) ns.db.whisperMessenger.suppressInCombat = v end
	)
	cbCombat:SetPoint("TOPLEFT", 16, -106)

	local cbHideDefault = CreateCheckbox(
		panel,
		"Hide whispers from default chat / W tab",
		"Keep whispers inside WoW DMs instead of echoing them into regular chat frames.",
		function() return ns.db.whisperMessenger.hideFromDefaultChat end,
		function(v) ns.db.whisperMessenger.hideFromDefaultChat = v end
	)
	cbHideDefault:SetPoint("TOPLEFT", 16, -130)

	local cbBadge = CreateCheckbox(
		panel,
		"Show floating DMs icon",
		"Keep the draggable DMs icon visible on screen when the window is closed.",
		function() return ns.db.whisperMessenger.showBadge end,
		function(v) ns.db.whisperMessenger.showBadge = v end
	)
	cbBadge:SetPoint("TOPLEFT", 16, -154)

	local cbSound = CreateCheckbox(
		panel,
		"Play sound on incoming whisper",
		"Play a subtle tell alert when a new whisper arrives.",
		function() return ns.db.whisperMessenger.playSound end,
		function(v) ns.db.whisperMessenger.playSound = v end
	)
	cbSound:SetPoint("TOPLEFT", 16, -178)

	local cbSave = CreateCheckbox(
		panel,
		"Save whisper conversations across /reload",
		"Persist recent whisper threads across reloads and alts.",
		function() return ns.db.whisperMessenger.saveHistory end,
		function(v) ns.db.whisperMessenger.saveHistory = v end
	)
	cbSave:SetPoint("TOPLEFT", 16, -202)

	local slFontSize = CreateSlider(
		panel,
		"DM Font Size",
		10,
		20,
		1,
		function() return ns.db.whisperMessenger.fontSize or 12 end,
		function(v) ns.db.whisperMessenger.fontSize = v end
	)
	slFontSize:SetPoint("TOPLEFT", 16, -232)

	local slBadgeSize = CreateSlider(
		panel,
		"DMs Icon Size",
		24,
		80,
		2,
		function() return ns.db.whisperMessenger.badgeSize or 46 end,
		function(v) ns.db.whisperMessenger.badgeSize = v end
	)
	slBadgeSize:SetPoint("TOPLEFT", 16, -282)

	local cycDMFont = CreateOptionCycle(
		panel,
		"DM Font",
		ns.FONT_OPTIONS,
		function() return ns.db.whisperMessenger.font end,
		function(v) ns.db.whisperMessenger.font = v end
	)
	cycDMFont:SetPoint("TOPLEFT", 16, -334)

	local openBtn = CreateActionButton(panel, "Open WoW DMs", 160, 26, function()
		if ns.modules.WhisperMessenger and ns.modules.WhisperMessenger.Open then
			ns.modules.WhisperMessenger:Open()
		end
	end)
	openBtn:SetPoint("TOPLEFT", 16, -372)

	local clearBtn = CreateActionButton(panel, "Clear DM History", 160, 26, function()
		if ns.modules.WhisperMessenger and ns.modules.WhisperMessenger.ClearHistory then
			ns.modules.WhisperMessenger:ClearHistory()
		end
	end)
	clearBtn:SetPoint("TOPLEFT", 188, -372)

	return panel
end

local function CreateMainFrame()
	if mainFrame then
		return mainFrame
	end

	mainFrame = CreateFrame("Frame", "MyChatConfigFrame", UIParent)
	mainFrame:SetSize(660, 520)
	mainFrame:SetPoint("CENTER")
	mainFrame:SetFrameStrata("DIALOG")
	mainFrame:SetMovable(true)
	mainFrame:EnableMouse(true)
	mainFrame:SetClampedToScreen(true)
	mainFrame:RegisterForDrag("LeftButton")
	mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
	mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
	mainFrame:Hide()

	if UISpecialFrames then
		table.insert(UISpecialFrames, "MyChatConfigFrame")
	end

	local rootBg = CreatePanel(mainFrame, 0.07, 0.08, 0.10, 0.96, 0.25, 0.28, 0.34, 1)
	rootBg:SetAllPoints()

	local header = CreatePanel(mainFrame, 0.10, 0.12, 0.15, 1, 0.25, 0.28, 0.34, 1)
	header:SetHeight(36)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")

	local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("LEFT", 14, 0)
	title:SetText("MyChat Configuration")
	title:SetTextColor(0.30, 0.78, 1.00)

	local versionText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	versionText:SetPoint("LEFT", title, "RIGHT", 8, -1)
	versionText:SetText("v0.1.7")
	versionText:SetTextColor(0.55, 0.60, 0.68)

	local closeBtn = CreateActionButton(header, "X", 24, 22, function()
		mainFrame:Hide()
	end)
	closeBtn:SetPoint("RIGHT", -8, 0)

	local sidebar = CreatePanel(mainFrame, 0.08, 0.09, 0.12, 1, 0.22, 0.25, 0.30, 1)
	sidebar:SetWidth(155)
	sidebar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
	sidebar:SetPoint("BOTTOMLEFT", 0, 42)

	local content = CreatePanel(mainFrame, 0.09, 0.10, 0.13, 1, 0.22, 0.25, 0.30, 1)
	content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
	content:SetPoint("BOTTOMRIGHT", 0, 42)

	local footer = CreatePanel(mainFrame, 0.10, 0.11, 0.14, 1, 0.25, 0.28, 0.34, 1)
	footer:SetHeight(42)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")

	StaticPopupDialogs["MYCHAT_RESET_DEFAULTS"] = {
		text = "Reset the active MyChat profile to default settings?",
		button1 = YES,
		button2 = NO,
		OnAccept = function()
			if ns.ResetDefaults then
				ns:ResetDefaults()
			end
			RefreshUI()
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}

	local resetBtn = CreateActionButton(footer, "Reset Defaults", 120, 24, function()
		StaticPopup_Show("MYCHAT_RESET_DEFAULTS")
	end)
	resetBtn:SetPoint("LEFT", 12, 0)

	local reloadBtn = CreateActionButton(footer, "Reload UI", 100, 24, function()
		ReloadUI()
	end)
	reloadBtn:SetPoint("RIGHT", -12, 0)

	local categories = {
		{ key = "formatting", label = "Formatting", build = BuildFormattingPanel },
		{ key = "tabs", label = "Tabs (G/P/W)", build = BuildTabsPanel },
		{ key = "navigation", label = "Navigation", build = BuildNavigationPanel },
		{ key = "links", label = "Links & Copy", build = BuildLinksAndCopyPanel },
		{ key = "appearance", label = "Appearance", build = BuildAppearancePanel },
		{ key = "history", label = "History", build = BuildHistoryPanel },
		{ key = "whispers", label = "WoW DMs", build = BuildWhispersPanel },
		{ key = "profiles", label = "Profiles", build = BuildProfilesPanel },
	}

	for i, cat in ipairs(categories) do
		local btn = CreateFrame("Button", nil, sidebar)
		btn:SetSize(145, 30)
		btn:SetPoint("TOPLEFT", 5, -8 - (i - 1) * 34)

		local bg = btn:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.10, 0.11, 0.14, 0.8)
		btn._bg = bg

		local accent = btn:CreateTexture(nil, "OVERLAY")
		accent:SetWidth(3)
		accent:SetPoint("TOPLEFT")
		accent:SetPoint("BOTTOMLEFT")
		accent:SetColorTexture(0.30, 0.78, 1.00, 1)
		btn._accent = accent

		local hl = btn:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.06)

		local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		lbl:SetPoint("LEFT", 12, 0)
		lbl:SetText(cat.label)
		btn._label = lbl

		btn:SetScript("OnClick", function()
			SelectCategory(cat.key)
		end)

		categoryButtons[cat.key] = btn
		categoryPanels[cat.key] = cat.build(content)
	end

	SelectCategory(activeCategoryKey)
	RegisterTheme(function()
		local t = ns:GetTheme()
		ns:ApplyClassicBackdrop(rootBg, "dialog", t.bg, t.border)
		ns:ApplyClassicBackdrop(header, "tooltip", t.headerBg, t.border)
		ns:ApplyClassicBackdrop(sidebar, "tooltip", t.sidebarBg, t.border)
		ns:ApplyClassicBackdrop(content, "tooltip", t.contentBg, t.border)
		ns:ApplyClassicBackdrop(footer, "tooltip", t.footerBg, t.border)
		title:SetTextColor(unpack(t.titleColor))
		versionText:SetTextColor(unpack(t.mutedText))
		SelectCategory(activeCategoryKey)
	end)
	mainFrame:SetScript("OnShow", RefreshUI)

	return mainFrame
end

local function RegisterBlizzardSettings()
	local launcher = CreateFrame("Frame")
	launcher.name = "MyChat"

	local title = launcher:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("MyChat")

	local subtitle = launcher:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	subtitle:SetText("Open the full MyChat configuration window using the button below or by typing /mychat.")

	local openBtn = CreateFrame("Button", nil, launcher, "UIPanelButtonTemplate")
	openBtn:SetSize(200, 28)
	openBtn:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -16)
	openBtn:SetText("Open MyChat Configuration")
	openBtn:SetScript("OnClick", function()
		ns:OpenConfig()
	end)

	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		local category = Settings.RegisterCanvasLayoutCategory(launcher, "MyChat")
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(launcher)
	end
end

function ns:OpenConfig()
	local frame = CreateMainFrame()
	RefreshUI()
	frame:Show()
end

function ns:ToggleConfig()
	local frame = CreateMainFrame()
	if frame:IsShown() then
		frame:Hide()
	else
		RefreshUI()
		frame:Show()
	end
end

function mod:Apply()
	if mainFrame and mainFrame:IsShown() then
		RefreshUI()
	end
end

function mod:OnInitialize()
	ns:RegisterSlashHandler("config", "Open the MyChat configuration window", function()
		ns:ToggleConfig()
	end)
end

function mod:OnEnable()
	RegisterBlizzardSettings()
end
