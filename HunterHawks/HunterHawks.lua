-- Hunter Hawks (WoW Forever)
-- Shows the hawk timers from Blizzard's TotemFrame (the round icons under the
-- player frame) as the first icons in your target's nameplate debuff row, with
-- a countdown. Blizzard's own debuffs keep working; they are just pushed right.
--
-- Totem info is "secret" to addons in combat. So this addon never compares or
-- does math on it: Blizzard's TotemFrame decides which slots are active, and
-- we only pass the icon and duration straight to our textures and cooldowns.

local ADDON_NAME = ...

local DEFAULTS = {
	enabled = true,
	shiftDebuffs = true,  -- push Blizzard's debuffs right so the hawks come first
	hideOriginal = true,  -- hide the icons under the player frame while shown on a nameplate
	size = 1.0,           -- size multiplier on top of Blizzard's nameplate aura size
	spacing = 1,          -- pixels between hawk icons and the first debuff
}

local BASE_ICON_SIZE = 25 -- NamePlateConstants.AURA_ITEM_HEIGHT in the Forever UI
local TEST_ICON = "Interface\\Icons\\Spell_Nature_RavenForm"
local TEST_DURATIONS = { 30, 22 }

local issecret = issecretvalue or function() return false end

local db
local holder = CreateFrame("Frame", "HunterHawksHolder", UIParent)
holder:Hide()
holder:EnableMouse(false)

local icons = {}
local activeSlots = {}  -- totem slots in Blizzard's display order; negative = test icon
local testUntil, testStart = 0, 0

local currentUF          -- the nameplate unit frame we are attached to
local layoutKey          -- cache so we only re-anchor when something changed
local shiftedLists = setmetatable({}, { __mode = "k" }) -- DebuffListFrame -> HealthBarsContainer
local originalHidden = false
local reportedError = false

local function Print(msg)
	print("|cff8fd14fHunter Hawks:|r " .. msg)
end

local function ReportError(err)
	if not reportedError then
		reportedError = true
		Print("something went wrong, please send this to the author: " .. tostring(err))
	end
end

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------

local function CreateIcon()
	-- Use Blizzard's own nameplate aura template so the hawks look exactly like
	-- Hunter's Mark and the other debuffs. Fall back to a plain icon if it's missing.
	local ok, f = pcall(CreateFrame, "Frame", nil, holder, "NameplateAuraItemTemplate")
	if not ok or not f or not f.Icon or not f.Cooldown then
		f = CreateFrame("Frame", nil, holder)
		f.Icon = f:CreateTexture(nil, "ARTWORK")
		f.Icon:SetAllPoints()
		f.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		f.Cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
		f.Cooldown:SetAllPoints()
		f.Cooldown:SetReverse(true)
	end
	if f.Cooldown.SetUseAuraDisplayTime then
		f.Cooldown:SetUseAuraDisplayTime(false)
	end
	f.Cooldown:SetHideCountdownNumbers(false) -- this is the seconds counter
	if f.CountFrame then
		f.CountFrame:Hide()
	end
	f:EnableMouse(false) -- never block clicks on the nameplate
	return f
end

local function GetIcon(i)
	if not icons[i] then
		icons[i] = CreateIcon()
	end
	return icons[i]
end

local function ApplySlot(f, slot)
	if slot < 0 then
		local duration = TEST_DURATIONS[-slot] or 20
		f.Icon:SetTexture(TEST_ICON)
		f.Cooldown:SetCooldown(testStart, duration)
		return
	end

	-- These values may be secret in combat; SetTexture accepts secrets from addons.
	local _, _, _, _, icon = GetTotemInfo(slot)
	f.Icon:SetTexture(icon)

	-- Duration objects let the cooldown run without us reading the numbers.
	local durationObject = GetTotemDuration and GetTotemDuration(slot)
	-- (Always ask issecret first: even testing a secret for true/false errors in addon code.)
	local ok = not issecret(durationObject) and durationObject and f.Cooldown.SetCooldownFromDurationObject
		and pcall(f.Cooldown.SetCooldownFromDurationObject, f.Cooldown, durationObject)
	if not ok then
		local _, _, start, duration = GetTotemInfo(slot)
		if not issecret(start) and not issecret(duration) and start and duration then
			f.Cooldown:SetCooldown(start, duration)
		end
	end
end

---------------------------------------------------------------------------
-- Which hawks are up (read from Blizzard's TotemFrame, which can see secrets)
---------------------------------------------------------------------------

local function GetTotemButtons()
	local buttons = {}
	if not TotemFrame then
		return buttons
	end
	for _, child in ipairs({ TotemFrame:GetChildren() }) do
		if type(child.slot) == "number" then
			buttons[#buttons + 1] = child
		end
	end
	return buttons
end

local function CollectActiveSlots()
	wipe(activeSlots)

	if testUntil > GetTime() then
		activeSlots[1], activeSlots[2] = -1, -2
		return
	end

	-- Blizzard hides the whole TotemFrame in some cases (e.g. vehicles); follow it.
	local frameShown = TotemFrame and TotemFrame:IsShown()
	if not (issecret(frameShown) or frameShown) then
		return
	end

	local shownButtons = {}
	for _, button in ipairs(GetTotemButtons()) do
		local shown = button:IsShown()
		if issecret(shown) or shown then
			shownButtons[#shownButtons + 1] = button
		end
	end
	table.sort(shownButtons, function(a, b)
		return (a.layoutIndex or 0) < (b.layoutIndex or 0)
	end)
	for i, button in ipairs(shownButtons) do
		activeSlots[i] = button.slot
	end
end

local function SetOriginalHidden(hide)
	hide = hide and db.hideOriginal and #activeSlots > 0 and activeSlots[1] > 0
	if not TotemFrame then
		return
	end
	if hide ~= originalHidden then
		originalHidden = hide
		TotemFrame:SetAlpha(hide and 0 or 1)
	end
	-- Invisible buttons shouldn't pop tooltips under the player frame.
	for _, button in ipairs(GetTotemButtons()) do
		button:EnableMouse(not hide)
	end
end

---------------------------------------------------------------------------
-- Nameplate placement
---------------------------------------------------------------------------

local function RestoreDebuffList(uf)
	local list = uf and uf.AurasFrame and uf.AurasFrame.DebuffListFrame
	local healthBars = list and shiftedLists[list]
	if healthBars then
		-- Blizzard's default anchor (Blizzard_NamePlates.xml): LEFT to HealthBarsContainer LEFT.
		list:SetPoint("LEFT", healthBars, "LEFT", 0, 0)
		shiftedLists[list] = nil
	end
end

local function Detach()
	if currentUF then
		RestoreDebuffList(currentUF)
		currentUF = nil
	end
	layoutKey = nil
	holder:Hide()
	holder:ClearAllPoints()
	holder:SetParent(UIParent)
	SetOriginalHidden(false)
end

local function GetTargetUnitFrame()
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local uf = plate and plate.UnitFrame
	local auras = uf and uf.AurasFrame
	if not (auras and auras.DebuffListFrame and uf.HealthBarsContainer) then
		return nil
	end
	local shown = auras:IsShown()
	if issecret(shown) or not shown then
		return nil
	end
	return uf
end

local function UpdateLayout()
	local count = #activeSlots
	local uf = (db.enabled and count > 0) and GetTargetUnitFrame() or nil
	if not uf then
		if currentUF or holder:IsShown() then
			Detach()
		end
		return
	end

	local auras = uf.AurasFrame
	local list = auras.DebuffListFrame
	local healthBars = uf.HealthBarsContainer

	local auraScale = auras.auraItemScale
	if type(auraScale) ~= "number" or issecret(auraScale) then
		auraScale = 1
	end
	local size = BASE_ICON_SIZE * auraScale * db.size
	local spacing = db.spacing
	local width = count * size + count * spacing -- includes the gap before the first debuff

	local key = tostring(uf) .. ":" .. count .. ":" .. size .. ":" .. spacing .. ":" .. tostring(db.shiftDebuffs)
	if key == layoutKey then
		return
	end

	if currentUF and currentUF ~= uf then
		RestoreDebuffList(currentUF)
	end
	currentUF = uf
	layoutKey = key

	if db.shiftDebuffs then
		list:SetPoint("LEFT", healthBars, "LEFT", width, 0)
		shiftedLists[list] = healthBars
	else
		RestoreDebuffList(uf)
	end

	-- Parent to the aura frame (not the debuff list, which would try to lay us out).
	holder:SetParent(auras)
	holder:SetFrameLevel(auras:GetFrameLevel() + 10)
	holder:ClearAllPoints()
	holder:SetSize(width, size)
	-- Sit directly in front of the first debuff, on the same baseline.
	holder:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", -width, 0)

	for i = 1, math.max(count, #icons) do
		local f = GetIcon(i)
		if i <= count then
			f:ClearAllPoints()
			f:SetScale(1)
			f:SetSize(size, size)
			f:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", (i - 1) * (size + spacing), 0)
			f:Show()
		else
			f:Hide()
		end
	end

	holder:Show()
	SetOriginalHidden(true)
end

---------------------------------------------------------------------------
-- Updates
---------------------------------------------------------------------------

local function RefreshAll()
	if not db then
		return
	end
	local ok, err = pcall(function()
		CollectActiveSlots()
		for i, slot in ipairs(activeSlots) do
			ApplySlot(GetIcon(i), slot)
		end
		layoutKey = nil -- icon count or order may have changed
		UpdateLayout()
	end)
	if not ok then
		ReportError(err)
	end
end

local function Tick()
	if not db then
		return
	end
	if testUntil > 0 and testUntil <= GetTime() then
		testUntil = 0
		RefreshAll()
		return
	end
	-- Cheap: only re-anchors if the plate, size or count changed.
	local ok, err = pcall(UpdateLayout)
	if not ok then
		ReportError(err)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_LOGIN" then
		HunterHawksDB = HunterHawksDB or {}
		for k, v in pairs(DEFAULTS) do
			if HunterHawksDB[k] == nil then
				HunterHawksDB[k] = v
			end
		end
		db = HunterHawksDB

		if TotemFrame and TotemFrame.Update then
			-- Runs right after Blizzard updates the icons under the player frame.
			hooksecurefunc(TotemFrame, "Update", RefreshAll)
		else
			Print("couldn't find the hawk timers (TotemFrame); the addon won't do anything.")
		end

		events:RegisterEvent("PLAYER_ENTERING_WORLD")
		events:RegisterEvent("PLAYER_TARGET_CHANGED")
		events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
		events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
		events:RegisterEvent("PLAYER_TOTEM_UPDATE")
		C_Timer.NewTicker(0.2, Tick)
		RefreshAll()
	elseif event == "PLAYER_TOTEM_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
		-- The TotemFrame hook normally covers this; run next frame as a backup.
		C_Timer.After(0, RefreshAll)
	else
		-- Target or nameplate changed: detach from the old plate and re-attach.
		if currentUF then
			RestoreDebuffList(currentUF)
			currentUF = nil
		end
		layoutKey = nil
		Tick()
	end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function SafeText(value)
	if issecret(value) then
		return "(hidden in combat)"
	end
	return tostring(value)
end

local function Debug()
	Print(("enabled=%s shiftDebuffs=%s hideOriginal=%s size=%s spacing=%s"):format(
		tostring(db.enabled), tostring(db.shiftDebuffs), tostring(db.hideOriginal), tostring(db.size), tostring(db.spacing)))
	local numSlots = (GetNumTotemSlots and GetNumTotemSlots()) or 4
	for slot = 1, numSlots do
		local haveTotem, name, _, _, icon, _, spellID = GetTotemInfo(slot)
		Print(("slot %d: have=%s name=%s spellID=%s icon=%s"):format(
			slot, SafeText(haveTotem), SafeText(name), SafeText(spellID), SafeText(icon)))
	end
	Print("active in order: " .. (#activeSlots > 0 and table.concat(activeSlots, ", ") or "none"))
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local uf = plate and plate.UnitFrame
	Print(("target plate=%s unitFrame=%s aurasFrame=%s debuffList=%s attached=%s"):format(
		tostring(plate ~= nil), tostring(uf ~= nil),
		tostring(uf and uf.AurasFrame ~= nil), tostring(uf and uf.AurasFrame and uf.AurasFrame.DebuffListFrame ~= nil),
		tostring(holder:IsShown())))
end

SLASH_HUNTERHAWKS1 = "/hawks"
SLASH_HUNTERHAWKS2 = "/hunterhawks"
SlashCmdList.HUNTERHAWKS = function(msg)
	if not db then
		return
	end
	local cmd, arg = strsplit(" ", strtrim(msg or ""):lower(), 2)
	if cmd == "on" or cmd == "off" then
		db.enabled = (cmd == "on")
		Print(db.enabled and "on." or "off. Hawks are back under your player frame.")
	elseif cmd == "shift" then
		db.shiftDebuffs = not db.shiftDebuffs
		Print(db.shiftDebuffs and "debuffs move right to make room for the hawks."
			or "debuffs stay put; hawks sit just left of them.")
	elseif cmd == "original" then
		db.hideOriginal = not db.hideOriginal
		Print(db.hideOriginal and "hiding the icons under your player frame while they're on a nameplate."
			or "keeping the icons under your player frame too.")
	elseif cmd == "size" then
		local n = tonumber(arg)
		if n and n >= 0.5 and n <= 3 then
			db.size = n
			Print("size set to " .. n .. ".")
		else
			Print("usage: /hawks size 0.5-3 (now " .. db.size .. ")")
		end
	elseif cmd == "spacing" then
		local n = tonumber(arg)
		if n and n >= 0 and n <= 20 then
			db.spacing = n
			Print("spacing set to " .. n .. ".")
		else
			Print("usage: /hawks spacing 0-20 (now " .. db.spacing .. ")")
		end
	elseif cmd == "test" then
		testStart = GetTime()
		testUntil = testStart + math.max(unpack(TEST_DURATIONS))
		Print("showing two test hawks on your target's nameplate for 30 seconds.")
	elseif cmd == "debug" then
		Debug()
		return
	elseif cmd == "reset" then
		for k, v in pairs(DEFAULTS) do
			db[k] = v
		end
		Print("settings reset.")
	else
		Print("commands:")
		Print("/hawks test  - show two fake hawks on your target to check the look")
		Print("/hawks on | off  - turn the addon on or off")
		Print("/hawks shift  - toggle pushing debuffs right vs. hawks hanging off the left")
		Print("/hawks original  - toggle hiding the icons under your player frame")
		Print("/hawks size <0.5-3>, /hawks spacing <0-20>, /hawks reset, /hawks debug")
		return
	end
	RefreshAll()
end
