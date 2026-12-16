local _, ns = ...

local mod = ns:RegisterModule("Formatting", {})

local CHANNEL_TAG_MAP = {
	GUILD = "[G]",
	OFFICER = "[O]",
	PARTY = "[P]",
	PARTY_LEADER = "[PL]",
	RAID = "[R]",
	RAID_LEADER = "[RL]",
	RAID_WARNING = "[RW]",
	INSTANCE_CHAT = "[I]",
	INSTANCE_CHAT_LEADER = "[IL]",
	BATTLEGROUND = "[BG]",
	BATTLEGROUND_LEADER = "[BGL]",
}

local CLASS_COLOR_GROUPS = {
	"SAY",
	"EMOTE",
	"YELL",
	"GUILD",
	"OFFICER",
	"WHISPER",
	"PARTY",
	"PARTY_LEADER",
	"RAID",
	"RAID_LEADER",
	"RAID_WARNING",
	"INSTANCE_CHAT",
	"INSTANCE_CHAT_LEADER",
	"BATTLEGROUND",
	"BATTLEGROUND_LEADER",
}

for i = 1, 10 do
	table.insert(CLASS_COLOR_GROUPS, "CHANNEL" .. i)
end

local function ShortenChannels(text)
	-- Replace named Blizzard channel hyperlinks such as |Hchannel:GUILD|h[Guild]|h
	text = text:gsub("|Hchannel:([^|]+)|h%[[^%]]+%]|h", function(channelType)
		local upper = string.upper(channelType)
		local short = CHANNEL_TAG_MAP[upper]
		if short then
			return "|Hchannel:" .. channelType .. "|h" .. short .. "|h"
		end
		return nil
	end)

	-- Replace numbered channels such as |Hchannel:channel:1|h[1. General - Elwynn Forest]|h -> [1]
	text = text:gsub("|Hchannel:channel:(%d+)|h%[%d+%. [^%]]+%]|h", "|Hchannel:channel:%1|h[%1]|h")

	-- Shorten whisper prefixes
	text = text:gsub("^(|Hplayer:[^|]+|h%[[^%]]+%]|h) whispers:", "[W] %1:")
	text = text:gsub("^To (|Hplayer:[^|]+|h%[[^%]]+%]|h):", "[W->] %1:")
	text = text:gsub("^(|HBNplayer:[^|]+|h%[[^%]]+%]|h) whispers:", "[BN] %1:")
	text = text:gsub("^To (|HBNplayer:[^|]+|h%[[^%]]+%]|h):", "[BN->] %1:")

	return text
end

local function IsBlizzardTimestampActive()
	if not GetCVar then
		return false
	end
	local val = GetCVar("showTimestamps")
	return val ~= nil and val ~= "" and val ~= "none"
end

local function PrependTimestamp(text, cfg)
	if IsBlizzardTimestampActive() then
		return text
	end
	local formatStr = cfg.timestampFormat or "%H:%M"
	local color = cfg.timestampColor or "888888"
	local stamp = date(formatStr)
	return string.format("|cff%s[%s]|r %s", color, stamp, text)
end

local levelCache = {}

local function StripRealm(name)
	if ns:IsSecret(name) or type(name) ~= "string" or name == "" then
		return nil
	end
	return name:match("^([^%-]+)")
end

local function CacheUnitLevel(unit)
	if not UnitExists or not UnitIsPlayer or not UnitLevel or not UnitName then
		return
	end
	if UnitExists(unit) and UnitIsPlayer(unit) then
		local lvl = UnitLevel(unit)
		local rawName = UnitName(unit)
		local short = StripRealm(rawName)
		if short and not ns:IsSecret(lvl) and type(lvl) == "number" and lvl > 0 then
			levelCache[short] = lvl
		end
	end
end

local function CacheGroupLevels()
	if IsInRaid and IsInRaid() then
		for i = 1, 40 do
			CacheUnitLevel("raid" .. i)
		end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do
			CacheUnitLevel("party" .. i)
		end
	end
end

local function CacheGuildLevels()
	if not GetNumGuildMembers or not GetGuildRosterInfo then
		return
	end
	local ok, numMembers = pcall(GetNumGuildMembers)
	if not ok or not numMembers then
		return
	end
	for i = 1, numMembers do
		local name, _, _, level = GetGuildRosterInfo(i)
		local short = StripRealm(name)
		if short and level and level > 0 then
			levelCache[short] = level
		end
	end
end

local function CacheFriendLevels()
	if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
		local num = C_FriendList.GetNumFriends() or 0
		for i = 1, num do
			local info = C_FriendList.GetFriendInfoByIndex(i)
			if info and info.name and info.level and info.level > 0 then
				local short = StripRealm(info.name)
				if short then
					levelCache[short] = info.level
				end
			end
		end
	elseif GetNumFriends and GetFriendInfo then
		local num = GetNumFriends() or 0
		for i = 1, num do
			local name, level = GetFriendInfo(i)
			local short = StripRealm(name)
			if short and level and level > 0 then
				levelCache[short] = level
			end
		end
	end
end

local function CacheWhoLevels()
	if C_FriendList and C_FriendList.GetNumWhoResults and C_FriendList.GetWhoInfo then
		local num = C_FriendList.GetNumWhoResults() or 0
		for i = 1, num do
			local info = C_FriendList.GetWhoInfo(i)
			if info and info.fullName and info.level and info.level > 0 then
				local short = StripRealm(info.fullName)
				if short then
					levelCache[short] = info.level
				end
			end
		end
	elseif GetNumWhoResults and GetWhoInfo then
		local num = GetNumWhoResults() or 0
		for i = 1, num do
			local name, _, level = GetWhoInfo(i)
			local short = StripRealm(name)
			if short and level and level > 0 then
				levelCache[short] = level
			end
		end
	end
end

local function AddPlayerLevels(text)
	return text:gsub("(|Hplayer:([^:|]+)[^|]*|h)%[(.-)%]|h", function(linkPrefix, rawName, innerText)
		local short = StripRealm(rawName)
		local lvl = short and levelCache[short]
		if lvl and lvl > 0 then
			return string.format("%s[|cffd8d8d8%d:|r%s]|h", linkPrefix, lvl, innerText)
		end
		return nil
	end)
end

local function GetTabName(frame)
	if frame and frame.GetID and GetChatWindowInfo then
		local id = frame:GetID()
		if id and id > 0 then
			local name = GetChatWindowInfo(id)
			if name and name ~= "" then
				return name
			end
		end
	end
	return (frame and frame.name) or "General"
end

local function GetEffectiveConfig(frame)
	local globalCfg = ns.db.formatting
	local overrides = globalCfg.tabOverrides
	local tabOverride = overrides and overrides[GetTabName(frame)]
	if not tabOverride then
		return globalCfg
	end

	local function Resolve(key)
		if tabOverride[key] ~= nil then
			return tabOverride[key]
		end
		return globalCfg[key]
	end

	return {
		timestamps = Resolve("timestamps"),
		timestampFormat = Resolve("timestampFormat"),
		timestampColor = globalCfg.timestampColor,
		shortChannels = Resolve("shortChannels"),
		playerLevel = Resolve("playerLevel"),
	}
end

local function HookChatFrame(frame)
	if not frame or frame == ChatFrame2 or frame._myChatFormattingHooked then
		return
	end
	if type(frame.AddMessage) ~= "function" then
		return
	end

	local origAddMessage = frame.AddMessage
	frame.AddMessage = function(self, text, ...)
		if not ns.bypassFormatting and not ns:IsSecret(text) and type(text) == "string" and text ~= "" and ns.db and ns.db.formatting then
			local cfg = GetEffectiveConfig(self)
			if cfg.shortChannels then
				text = ShortenChannels(text)
			end
			if cfg.playerLevel then
				text = AddPlayerLevels(text)
			end
			if cfg.timestamps then
				text = PrependTimestamp(text, cfg)
			end
		end
		return origAddMessage(self, text, ...)
	end

	frame._myChatFormattingHooked = true
end

function mod:ApplyClassColors()
	if not ToggleChatColorNamesByClassGroup or not ns.db or not ns.db.formatting then
		return
	end
	local enabled = ns.db.formatting.classColors and true or false
	for _, group in ipairs(CLASS_COLOR_GROUPS) do
		pcall(ToggleChatColorNamesByClassGroup, enabled, group)
	end
end

function mod:Apply()
	self:ApplyClassColors()
end

function mod:OnInitialize()
	ns:RegisterSlashHandler("timestamps", "Toggle chat timestamps", function()
		ns.db.formatting.timestamps = not ns.db.formatting.timestamps
		ns:Print("Timestamps " .. (ns.db.formatting.timestamps and "enabled." or "disabled."))
	end)

	ns:RegisterSlashHandler("classcolors", "Toggle class-colored player names", function()
		ns.db.formatting.classColors = not ns.db.formatting.classColors
		self:Apply()
		ns:Print("Class colors " .. (ns.db.formatting.classColors and "enabled." or "disabled."))
	end)

	ns:RegisterSlashHandler("shortchannels", "Toggle shortened channel tags", function()
		ns.db.formatting.shortChannels = not ns.db.formatting.shortChannels
		ns:Print("Short channel tags " .. (ns.db.formatting.shortChannels and "enabled." or "disabled."))
	end)

	ns:RegisterSlashHandler("levels", "Toggle player level display in chat", function()
		ns.db.formatting.playerLevel = not ns.db.formatting.playerLevel
		ns:Print("Player levels " .. (ns.db.formatting.playerLevel and "enabled." or "disabled."))
	end)
end

function mod:OnEnable()
	ns:ForEachChatFrame(HookChatFrame)

	if type(FCF_OpenTemporaryWindow) == "function" then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			ns:ForEachChatFrame(HookChatFrame)
		end)
	end

	local levelFrame = CreateFrame("Frame")
	local events = {
		"PLAYER_LEVEL_UP",
		"GROUP_ROSTER_UPDATE",
		"GUILD_ROSTER_UPDATE",
		"FRIENDLIST_UPDATE",
		"WHO_LIST_UPDATE",
		"PLAYER_TARGET_CHANGED",
		"UPDATE_MOUSEOVER_UNIT",
	}
	for _, evt in ipairs(events) do
		pcall(levelFrame.RegisterEvent, levelFrame, evt)
	end

	levelFrame:SetScript("OnEvent", function(_, event, newLevel)
		if event == "PLAYER_LEVEL_UP" then
			local short = StripRealm(UnitName and UnitName("player"))
			if short and newLevel and newLevel > 0 then
				levelCache[short] = newLevel
			else
				CacheUnitLevel("player")
			end
		elseif event == "GROUP_ROSTER_UPDATE" then
			CacheGroupLevels()
		elseif event == "GUILD_ROSTER_UPDATE" then
			CacheGuildLevels()
		elseif event == "FRIENDLIST_UPDATE" then
			CacheFriendLevels()
		elseif event == "WHO_LIST_UPDATE" then
			CacheWhoLevels()
		elseif event == "PLAYER_TARGET_CHANGED" then
			CacheUnitLevel("target")
		elseif event == "UPDATE_MOUSEOVER_UNIT" then
			CacheUnitLevel("mouseover")
		end
	end)

	CacheUnitLevel("player")
	CacheGroupLevels()
	CacheGuildLevels()
	CacheFriendLevels()

	self:Apply()
end
