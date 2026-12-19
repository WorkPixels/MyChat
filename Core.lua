local addonName, ns = ...

ns.name = addonName
ns.modules = {}
ns.moduleOrder = {}
ns.slashHandlers = {}
ns.bypassFormatting = false

ns.FONT_OPTIONS = {
	{ value = "Fonts\\FRIZQT__.TTF", label = "Friz Quadrata" },
	{ value = "Fonts\\ARIALN.TTF", label = "Arial Narrow" },
	{ value = "Fonts\\MORPHEUS.TTF", label = "Morpheus" },
	{ value = "Fonts\\SKURRI.TTF", label = "Skurri" },
}

ns.DEFAULTS = {
	formatting = {
		timestamps = true,
		timestampFormat = "%H:%M",
		timestampColor = "888888",
		classColors = true,
		shortChannels = true,
		playerLevel = true,
		tabOverrides = {},
	},
	tabs = {
		autoCreate = true,
		customGroups = {},
	},
	navigation = {
		mouseWheel = true,
		scrollLines = 3,
		ctrlScrollLines = 6,
		scrollToBottomButton = true,
		stickyChannels = true,
		altFreeArrows = true,
	},
	linksAndCopy = {
		clickableURLs = true,
		urlColor = "66ccff",
		copyButton = true,
	},
	appearance = {
		hideButtons = true,
		unclampFrames = true,
		editBoxOnTop = false,
		customFont = false,
		font = "Fonts\\FRIZQT__.TTF",
		fontSize = 13,
		fontOutline = "",
	},
	history = {
		enabled = true,
		maxLines = 100,
	},
	whisperMessenger = {
		enabled = true,
		autoPopup = true,
		suppressInCombat = true,
		hideFromDefaultChat = true,
		showBadge = true,
		badgePos = nil,
		windowWidth = 580,
		windowHeight = 420,
		windowPos = nil,
		font = "Fonts\\FRIZQT__.TTF",
		fontSize = 12,
		playSound = true,
		saveHistory = true,
		maxMessagesPerThread = 50,
	},
}

local function MergeDefaults(target, defaults)
	if type(target) ~= "table" then
		target = {}
	end
	for key, defaultVal in pairs(defaults) do
		if type(defaultVal) == "table" then
			target[key] = MergeDefaults(target[key], defaultVal)
		elseif target[key] == nil then
			target[key] = defaultVal
		end
	end
	return target
end

local function CopyTable(src)
	local copy = {}
	for key, val in pairs(src) do
		if type(val) == "table" then
			copy[key] = CopyTable(val)
		else
			copy[key] = val
		end
	end
	return copy
end

function ns:RegisterModule(name, mod)
	if not self.modules[name] then
		table.insert(self.moduleOrder, name)
	end
	self.modules[name] = mod
	return mod
end

function ns:IsSecret(val)
	return issecretvalue ~= nil and issecretvalue(val)
end

function ns:Print(msg)
	local frame = DEFAULT_CHAT_FRAME or ChatFrame1
	if frame and frame.AddMessage then
		local prevBypass = self.bypassFormatting
		self.bypassFormatting = true
		frame:AddMessage("|cff33ccff[MyChat]|r " .. tostring(msg))
		self.bypassFormatting = prevBypass
	end
end

function ns:ForEachChatFrame(fn)
	local count = NUM_CHAT_WINDOWS or 10
	for i = 1, count do
		local frame = _G["ChatFrame" .. i]
		if frame then
			fn(frame, i)
		end
	end
end

function ns:RefreshAll()
	for _, name in ipairs(self.moduleOrder) do
		local mod = self.modules[name]
		if mod and type(mod.Apply) == "function" then
			mod:Apply()
		end
	end
end

function ns:RegisterSlashHandler(cmd, desc, fn)
	local key = string.lower(cmd)
	self.slashHandlers[key] = {
		cmd = key,
		desc = desc or "",
		fn = fn,
	}
end

local function PrintHelp()
	ns:Print("Commands:")
	ns:Print("  /mychat help - Show this help message")
	ns:Print("  /mychat status - Show current Formatting settings")
	ns:Print("  /mychat reset - Reset all MyChat settings to defaults")

	local keys = {}
	for key in pairs(ns.slashHandlers) do
		table.insert(keys, key)
	end
	table.sort(keys)

	for _, key in ipairs(keys) do
		local handler = ns.slashHandlers[key]
		ns:Print("  /mychat " .. handler.cmd .. " - " .. handler.desc)
	end
end

local function PrintStatus()
	local fmt = ns.db and ns.db.formatting
	if not fmt then
		ns:Print("Database not initialized yet.")
		return
	end

	local function Flag(val)
		return val and "|cff44ff44ON|r" or "|cffff5555OFF|r"
	end

	ns:Print("Formatting status:")
	ns:Print("  Timestamps: " .. Flag(fmt.timestamps) .. " (" .. tostring(fmt.timestampFormat) .. ")")
	ns:Print("  Class Colors: " .. Flag(fmt.classColors))
	ns:Print("  Short Channels: " .. Flag(fmt.shortChannels))
	ns:Print("  Player Levels: " .. Flag(fmt.playerLevel))

	if GetCVar then
		local blizzTS = GetCVar("showTimestamps")
		if blizzTS and blizzTS ~= "" and blizzTS ~= "none" then
			ns:Print("  Note: Blizzard's built-in timestamps are active (" .. tostring(blizzTS) .. "), so MyChat timestamps are skipped to avoid duplicates.")
		end
	end
end

local function ComputeCharKey()
	local name = UnitName and UnitName("player") or "Unknown"
	local realm = GetRealmName and GetRealmName() or "Realm"
	if realm == "" then
		realm = "Realm"
	end
	return name .. " - " .. realm
end

local function InitProfiles()
	if type(MyChatDB) ~= "table" then
		MyChatDB = {}
	end

	-- Migrate legacy flat MyChatDB into MyChatDB.profiles["Default"]
	if type(MyChatDB.profiles) ~= "table" then
		local legacy = {}
		local legacyKeys = { "formatting", "tabs", "navigation", "linksAndCopy", "appearance", "history" }
		for _, k in ipairs(legacyKeys) do
			if type(MyChatDB[k]) == "table" then
				legacy[k] = MyChatDB[k]
				MyChatDB[k] = nil
			end
		end
		MyChatDB.profiles = {
			["Default"] = legacy,
		}
	end

	if type(MyChatDB.profileKeys) ~= "table" then
		MyChatDB.profileKeys = {}
	end

	MyChatDB.profiles["Default"] = MergeDefaults(MyChatDB.profiles["Default"], ns.DEFAULTS)

	ns.charKey = ComputeCharKey()
	local activeName = MyChatDB.profileKeys[ns.charKey]
	if not activeName or type(MyChatDB.profiles[activeName]) ~= "table" then
		activeName = "Default"
		MyChatDB.profileKeys[ns.charKey] = activeName
	end

	MyChatDB.profiles[activeName] = MergeDefaults(MyChatDB.profiles[activeName], ns.DEFAULTS)
	ns.activeProfileName = activeName
	ns.db = MyChatDB.profiles[activeName]
end

function ns:GetCharKey()
	return self.charKey or ComputeCharKey()
end

function ns:GetActiveProfileName()
	return self.activeProfileName or "Default"
end

function ns:GetProfileNames()
	local names = {}
	if MyChatDB and type(MyChatDB.profiles) == "table" then
		for name in pairs(MyChatDB.profiles) do
			if name ~= "Default" then
				table.insert(names, name)
			end
		end
	end
	table.sort(names)
	table.insert(names, 1, "Default")
	return names
end

function ns:SetProfile(name)
	if not (MyChatDB and MyChatDB.profiles and MyChatDB.profiles[name]) then
		ns:Print("Profile '" .. tostring(name) .. "' does not exist.")
		return false
	end

	local charKey = self:GetCharKey()
	MyChatDB.profileKeys[charKey] = name
	MyChatDB.profiles[name] = MergeDefaults(MyChatDB.profiles[name], ns.DEFAULTS)
	self.activeProfileName = name
	self.db = MyChatDB.profiles[name]
	self:RefreshAll()
	self:Print("Switched to profile '" .. name .. "'.")
	return true
end

function ns:CreateProfile(rawName, copyCurrent)
	local name = tostring(rawName or ""):match("^%s*(.-)%s*$")
	if name == "" then
		self:Print("Please enter a valid profile name.")
		return false, nil
	end
	if MyChatDB.profiles[name] then
		self:Print("Profile '" .. name .. "' already exists.")
		return false, name
	end

	local source = copyCurrent and self.db or ns.DEFAULTS
	MyChatDB.profiles[name] = MergeDefaults(CopyTable(source), ns.DEFAULTS)
	self:SetProfile(name)
	return true, name
end

function ns:UseCharacterProfile()
	local charKey = self:GetCharKey()
	if self:GetActiveProfileName() == charKey then
		self:Print("Already using character profile '" .. charKey .. "'.")
		return false
	end
	if MyChatDB.profiles[charKey] then
		return self:SetProfile(charKey)
	end
	return self:CreateProfile(charKey, true)
end

function ns:CopyProfile(sourceName)
	if not (MyChatDB and MyChatDB.profiles and MyChatDB.profiles[sourceName]) then
		self:Print("Source profile '" .. tostring(sourceName) .. "' does not exist.")
		return false
	end
	local activeName = self:GetActiveProfileName()
	if sourceName == activeName then
		self:Print("Cannot copy the active profile onto itself.")
		return false
	end

	MyChatDB.profiles[activeName] = MergeDefaults(CopyTable(MyChatDB.profiles[sourceName]), ns.DEFAULTS)
	self.db = MyChatDB.profiles[activeName]
	self:RefreshAll()
	self:Print("Copied settings from '" .. sourceName .. "' into '" .. activeName .. "'.")
	return true
end

function ns:DeleteProfile(name)
	if name == "Default" then
		self:Print("Cannot delete the Default profile.")
		return false
	end
	if name == self:GetActiveProfileName() then
		self:Print("Cannot delete the currently active profile.")
		return false
	end
	if not (MyChatDB and MyChatDB.profiles and MyChatDB.profiles[name]) then
		self:Print("Profile '" .. tostring(name) .. "' does not exist.")
		return false
	end

	MyChatDB.profiles[name] = nil
	if type(MyChatDB.profileKeys) == "table" then
		for charKey, profileName in pairs(MyChatDB.profileKeys) do
			if profileName == name then
				MyChatDB.profileKeys[charKey] = "Default"
			end
		end
	end

	self:Print("Deleted profile '" .. name .. "'.")
	return true
end

function ns:ResetDefaults()
	local activeName = self:GetActiveProfileName()
	MyChatDB.profiles[activeName] = CopyTable(ns.DEFAULTS)
	ns.db = MyChatDB.profiles[activeName]
	ns:RefreshAll()
	ns:Print("Profile '" .. activeName .. "' reset to defaults.")
end

SLASH_MYCHAT1 = "/mychat"
SLASH_MYCHAT2 = "/mc"
SlashCmdList["MYCHAT"] = function(msg)
	local trimmed = tostring(msg or ""):match("^%s*(.-)%s*$")
	if trimmed == "" then
		if type(ns.ToggleConfig) == "function" then
			ns:ToggleConfig()
		else
			PrintHelp()
		end
		return
	end

	local cmd, rest = trimmed:match("^(%S+)%s*(.-)$")
	cmd = string.lower(cmd or "")

	if cmd == "help" then
		PrintHelp()
	elseif cmd == "status" then
		PrintStatus()
	elseif cmd == "reset" then
		ns:ResetDefaults()
	elseif cmd == "profile" then
		local target = tostring(rest or ""):match("^%s*(.-)%s*$")
		if target == "" then
			ns:Print("Active profile: '" .. ns:GetActiveProfileName() .. "' (Character: " .. ns:GetCharKey() .. ")")
		else
			ns:SetProfile(target)
		end
	elseif ns.slashHandlers[cmd] then
		ns.slashHandlers[cmd].fn(rest)
	else
		ns:Print("Unknown command '" .. cmd .. "'. Type /mychat help for a list of commands.")
	end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == addonName then
		InitProfiles()
		MyChatCharDB = MergeDefaults(MyChatCharDB, {})
		ns.charDB = MyChatCharDB

		for _, name in ipairs(ns.moduleOrder) do
			local mod = ns.modules[name]
			if mod and type(mod.OnInitialize) == "function" then
				mod:OnInitialize(ns.db, ns.charDB)
			end
		end
	elseif event == "PLAYER_LOGIN" then
		for _, name in ipairs(ns.moduleOrder) do
			local mod = ns.modules[name]
			if mod and type(mod.OnEnable) == "function" then
				mod:OnEnable(ns.db, ns.charDB)
			end
		end
	end
end)
