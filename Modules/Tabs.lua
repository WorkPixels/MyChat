local _, ns = ...

local mod = ns:RegisterModule("Tabs", {})

local TAB_SPECS = {
	{
		name = "G",
		groups = { "GUILD", "OFFICER" },
	},
	{
		name = "P",
		groups = { "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING" },
	},
	{
		name = "W",
		groups = { "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM" },
	},
}

local function FindSpecByName(tabName)
	for _, spec in ipairs(TAB_SPECS) do
		if spec.name == tabName then
			return spec
		end
	end
	return nil
end

function mod:GetTabFrame(tabName)
	if not GetChatWindowInfo or not tabName or tabName == "" then
		return nil, nil
	end
	local count = NUM_CHAT_WINDOWS or 10
	for i = 1, count do
		if i ~= 2 then
			local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
			if name == tabName and (shown or docked) then
				local frame = _G["ChatFrame" .. i]
				if frame then
					return frame, i
				end
			end
		end
	end
	return nil, nil
end

function mod:GetActiveTabNames()
	local seen = {}
	local list = {}
	local function Add(name)
		if name and name ~= "" and not seen[name] then
			seen[name] = true
			table.insert(list, name)
		end
	end

	if GetChatWindowInfo then
		local count = NUM_CHAT_WINDOWS or 10
		for i = 1, count do
			if i ~= 2 then
				local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)
				if name and name ~= "" and (shown or docked) then
					Add(name)
				end
			end
		end
	end

	Add("General")
	Add("G")
	Add("P")
	Add("W")
	return list
end

local function FindExistingTab(targetName)
	local frame = mod:GetTabFrame(targetName)
	if frame and frame ~= ChatFrame1 and frame ~= ChatFrame2 then
		return frame
	end
	return nil
end

local function ConfigureTab(frame, spec)
	if not frame then
		return
	end

	if FCF_SetWindowName then
		FCF_SetWindowName(frame, spec.name)
	end

	if ChatFrame_RemoveAllMessageGroups then
		ChatFrame_RemoveAllMessageGroups(frame)
	end

	if ChatFrame_RemoveAllChannels then
		ChatFrame_RemoveAllChannels(frame)
	end

	local customGroups = ns.db and ns.db.tabs and ns.db.tabs.customGroups and ns.db.tabs.customGroups[spec.name]
	local groupsToAdd = (type(customGroups) == "table") and customGroups or spec.groups

	if ChatFrame_AddMessageGroup then
		for _, group in ipairs(groupsToAdd) do
			pcall(ChatFrame_AddMessageGroup, frame, group)
		end
	end
end

function mod:IsTabGroupEnabled(tabName, group)
	local _, id = self:GetTabFrame(tabName)
	if id and GetChatWindowMessages then
		local messages = { GetChatWindowMessages(id) }
		for _, msgGroup in ipairs(messages) do
			if msgGroup == group then
				return true
			end
		end
		return false
	end

	local customGroups = ns.db and ns.db.tabs and ns.db.tabs.customGroups and ns.db.tabs.customGroups[tabName]
	local list = (type(customGroups) == "table") and customGroups or nil
	if not list then
		local spec = FindSpecByName(tabName)
		list = spec and spec.groups
	end
	if list then
		for _, g in ipairs(list) do
			if g == group then
				return true
			end
		end
	end
	return false
end

function mod:SetTabGroupEnabled(tabName, groupList, enabled)
	local frame, id = self:GetTabFrame(tabName)
	if not frame and FindSpecByName(tabName) then
		self:SyncTabs(false)
		frame, id = self:GetTabFrame(tabName)
	end
	if not frame then
		return
	end

	for _, g in ipairs(groupList) do
		if enabled then
			if ChatFrame_AddMessageGroup then
				pcall(ChatFrame_AddMessageGroup, frame, g)
			end
		else
			if ChatFrame_RemoveMessageGroup then
				pcall(ChatFrame_RemoveMessageGroup, frame, g)
			end
		end
	end

	if id and GetChatWindowMessages and ns.db and ns.db.tabs then
		ns.db.tabs.customGroups = ns.db.tabs.customGroups or {}
		ns.db.tabs.customGroups[tabName] = { GetChatWindowMessages(id) }
	end
end

function mod:ResetTab(tabName)
	if ns.db and ns.db.formatting and ns.db.formatting.tabOverrides then
		ns.db.formatting.tabOverrides[tabName] = nil
	end
	if ns.db and ns.db.tabs and ns.db.tabs.customGroups then
		ns.db.tabs.customGroups[tabName] = nil
	end

	local spec = FindSpecByName(tabName)
	if spec then
		local frame = self:GetTabFrame(tabName)
		if frame then
			ConfigureTab(frame, spec)
		end
	end

	ns:RefreshAll()
end

function mod:ApplyTabFontSizes()
	if not (ns.db and ns.db.formatting and ns.db.formatting.tabOverrides) then
		return
	end
	local overrides = ns.db.formatting.tabOverrides
	ns:ForEachChatFrame(function(frame, i)
		if i == 2 or not GetChatWindowInfo then
			return
		end
		local tabName = GetChatWindowInfo(i)
		local tabCfg = tabName and overrides[tabName]
		if tabCfg and type(tabCfg.fontSize) == "number" then
			if FCF_SetChatWindowFontSize then
				pcall(FCF_SetChatWindowFontSize, nil, frame, tabCfg.fontSize)
			elseif frame.GetFont and frame.SetFont then
				local fontPath, _, flags = frame:GetFont()
				if fontPath then
					frame:SetFont(fontPath, tabCfg.fontSize, flags)
				end
			end
		end
	end)
end

function mod:CreateTab(rawName)
	local name = tostring(rawName or ""):match("^%s*(.-)%s*$")
	if name == "" or name == "Combat Log" then
		ns:Print("Please enter a valid chat tab name.")
		return false, nil
	end

	if self:GetTabFrame(name) then
		ns:Print("Tab '" .. name .. "' already exists.")
		return false, name
	end

	local frame = FCF_OpenNewWindow and FCF_OpenNewWindow(name)
	if not frame then
		frame = self:GetTabFrame(name)
	end
	if not frame then
		ns:Print("Could not create tab '" .. name .. "' (maximum number of chat windows reached).")
		return false, nil
	end

	if FCF_SetWindowName then
		FCF_SetWindowName(frame, name)
	end
	if FCF_DockUpdate then
		FCF_DockUpdate()
	end

	ns:Print("Created chat tab '" .. name .. "'.")
	return true, name
end

function mod:DeleteTab(tabName)
	if not tabName or tabName == "" or tabName == "General" or tabName == "Combat Log" then
		ns:Print("Cannot delete the '" .. tostring(tabName) .. "' tab.")
		return false
	end

	local frame = self:GetTabFrame(tabName)
	if frame and FCF_Close then
		FCF_Close(frame)
	end

	if ns.db and ns.db.formatting and ns.db.formatting.tabOverrides then
		ns.db.formatting.tabOverrides[tabName] = nil
	end
	if ns.db and ns.db.tabs and ns.db.tabs.customGroups then
		ns.db.tabs.customGroups[tabName] = nil
	end

	if FCF_DockUpdate then
		FCF_DockUpdate()
	end

	ns:Print("Deleted chat tab '" .. tabName .. "'.")
	return true
end

function mod:SyncTabs(verbose)
	local createdCount = 0
	local syncedCount = 0

	for _, spec in ipairs(TAB_SPECS) do
		local frame = FindExistingTab(spec.name)
		if not frame and FCF_OpenNewWindow then
			frame = FCF_OpenNewWindow(spec.name)
			if not frame then
				frame = FindExistingTab(spec.name)
			end
			if frame then
				createdCount = createdCount + 1
			end
		end

		if frame then
			ConfigureTab(frame, spec)
			syncedCount = syncedCount + 1
		end
	end

	if createdCount > 0 and FCF_SelectDockFrame and ChatFrame1 then
		FCF_SelectDockFrame(ChatFrame1)
	end

	if FCF_DockUpdate then
		FCF_DockUpdate()
	end

	self:ApplyTabFontSizes()

	if verbose or createdCount > 0 then
		if createdCount > 0 then
			ns:Print(string.format("Created %d tab(s) and synced G, P, W.", createdCount))
		elseif syncedCount > 0 then
			ns:Print("Synced G, P, and W tabs.")
		else
			ns:Print("Could not create or find any G, P, or W tabs (no free chat window slots?).")
		end
	end
end

function mod:Apply()
	if ns.db and ns.db.tabs and ns.db.tabs.autoCreate then
		self:SyncTabs(false)
	else
		self:ApplyTabFontSizes()
	end
end

function mod:OnInitialize()
	ns:RegisterSlashHandler("tabs", "Create or re-sync G, P, and W chat tabs", function()
		self:SyncTabs(true)
	end)

	ns:RegisterSlashHandler("addtab", "Create a new chat tab (/mychat addtab <name>)", function(args)
		self:CreateTab(args)
	end)
end

function mod:OnEnable()
	if ns.db and ns.db.tabs and ns.db.tabs.autoCreate then
		if C_Timer and C_Timer.After then
			C_Timer.After(1, function()
				if ns.db and ns.db.tabs and ns.db.tabs.autoCreate then
					self:SyncTabs(false)
				end
			end)
		else
			self:SyncTabs(false)
		end
	else
		self:ApplyTabFontSizes()
	end
end
