local _, ns = ...

local mod = ns:RegisterModule("History", {})

local SEPARATOR_TEXT = "|cff555555--- Previous Session ---|r"
local restored = false

local function SaveHistory()
	if not ns.charDB then
		return
	end
	if not (ns.db and ns.db.history and ns.db.history.enabled) then
		ns.charDB.history = nil
		return
	end

	local maxLines = ns.db.history.maxLines or 100
	local saved = {}

	ns:ForEachChatFrame(function(frame, i)
		if i == 2 or not frame.GetNumMessages or not frame.GetMessageInfo then
			return
		end

		local total = frame:GetNumMessages() or 0
		if total <= 0 then
			return
		end

		local startIdx = math.max(1, total - maxLines + 1)
		local entries = {}
		for idx = startIdx, total do
			local text, r, g, b = frame:GetMessageInfo(idx)
			if not ns:IsSecret(text) and type(text) == "string" and text ~= "" and text ~= SEPARATOR_TEXT then
				table.insert(entries, {
					text = text,
					r = (not ns:IsSecret(r) and type(r) == "number") and r or 1,
					g = (not ns:IsSecret(g) and type(g) == "number") and g or 1,
					b = (not ns:IsSecret(b) and type(b) == "number") and b or 1,
				})
			end
		end

		if #entries > 0 then
			saved[tostring(i)] = entries
		end
	end)

	ns.charDB.history = saved
end

local function RestoreHistory()
	if restored then
		return
	end
	restored = true

	if not (ns.db and ns.db.history and ns.db.history.enabled) then
		return
	end

	local saved = ns.charDB and ns.charDB.history
	if type(saved) ~= "table" then
		return
	end

	local prevBypass = ns.bypassFormatting
	ns.bypassFormatting = true

	ns:ForEachChatFrame(function(frame, i)
		if i == 2 or not frame.AddMessage then
			return
		end
		local entries = saved[tostring(i)]
		if type(entries) == "table" and #entries > 0 then
			for _, entry in ipairs(entries) do
				if type(entry.text) == "string" and entry.text ~= "" then
					frame:AddMessage(entry.text, entry.r or 1, entry.g or 1, entry.b or 1)
				end
			end
			frame:AddMessage(SEPARATOR_TEXT)
		end
	end)

	ns.bypassFormatting = prevBypass
end

function mod:OnInitialize()
	ns:RegisterSlashHandler("clearhistory", "Clear saved per-character chat history", function()
		if ns.charDB then
			ns.charDB.history = nil
		end
		ns:Print("Saved chat history cleared.")
	end)
end

function mod:OnEnable()
	local eventFrame = CreateFrame("Frame")
	eventFrame:RegisterEvent("PLAYER_LOGOUT")
	eventFrame:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_LOGOUT" then
			SaveHistory()
		end
	end)

	RestoreHistory()
end
