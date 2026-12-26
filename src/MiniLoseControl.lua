---@type string, Addon
local addonName, addon = ...
---@type MiniFramework
local mini = addon.Framework
local config = addon.Config
-- The client keeps the effect it wants shown at this index.
local ACTIVE_INDEX = 1
local DISPLAY_TYPE_ALERT = 1
local DISPLAY_TYPE_FULL = 2
-- Blizzard holds an alert for one second and then fades it for half a second.
local ALERT_DURATION = 1.5
-- The cooldown can finish a frame before the clock reaches the end time.
local END_TOLERANCE = 0.05
local BORDER_THICKNESS = 2
-- Wide enough to cut off the silver border that is part of the icon art.
local ICON_TRIM = 0.08
local COUNTDOWN_SCALE = 0.5
local COUNTDOWN_COLOR = { R = 1, G = 0.82, B = 0 }
-- The stun icon Blizzard previews its own alert with in Edit Mode.
local SAMPLE_ICON = 135860
local SAMPLE_DURATION = 8
---@type Db
local db
local display
local alertTimer
local shownPriority
local shownEndTime
local testMode = false
local blizzardHooked = false
local blizzardSilenced = false

---@return number? start, number? duration, number? endTime nil when the effect has no readable timer
local function GetTiming(data)
	local start, duration = data.startTime, data.duration

	if mini:IsSecret(start) or mini:IsSecret(duration) then
		return nil
	end

	if not start or not duration or duration <= 0 then
		return nil
	end

	return start, duration, start + duration
end

local function StopAlertTimer()
	if alertTimer then
		alertTimer:Cancel()
		alertTimer = nil
	end
end

local function HideIcon()
	shownPriority = nil
	shownEndTime = nil
	display:Hide()
end

---@return table? timer nil when the effect has no timer or the client has no duration objects
local function GetTimer(index)
	if not C_LossOfControl.GetActiveLossOfControlDuration or not display.Cooldown.SetCooldownFromDurationObject then
		return nil
	end

	return C_LossOfControl.GetActiveLossOfControlDuration("player", index)
end

local function ShowEffect(index, data)
	local start, duration, endTime = GetTiming(data)
	-- Retail and WoW Forever keep these times secret, and only a duration object can still drive the cooldown.
	local timer = GetTimer(index)

	shownPriority = data.priority
	shownEndTime = endTime
	display.Icon:SetTexture(data.iconTexture)

	if timer then
		display.Cooldown:SetCooldownFromDurationObject(timer)
	elseif start then
		display.Cooldown:SetCooldown(start, duration)
	else
		display.Cooldown:Clear()
	end

	display:Show()
end

local function ShowActive()
	StopAlertTimer()

	local data = C_LossOfControl.GetActiveLossOfControlData(ACTIVE_INDEX)

	if not data or data.displayType ~= DISPLAY_TYPE_FULL then
		HideIcon()
		return
	end

	local _, _, endTime = GetTiming(data)

	if endTime and endTime <= GetTime() + END_TOLERANCE then
		HideIcon()
		return
	end

	ShowEffect(ACTIVE_INDEX, data)
end

local function ShowSample()
	StopAlertTimer()
	display.Icon:SetTexture(SAMPLE_ICON)
	display.Cooldown:SetCooldown(GetTime(), SAMPLE_DURATION)
	display:Show()
end

local function OutranksShown(data)
	if not shownPriority then
		return true
	end

	if data.priority ~= shownPriority then
		return data.priority > shownPriority
	end

	local _, _, endTime = GetTiming(data)

	return endTime ~= nil and (not shownEndTime or endTime > shownEndTime)
end

local function OnEffectAdded(index)
	local data = C_LossOfControl.GetActiveLossOfControlData(index)

	if not data then
		return
	end

	if data.displayType == DISPLAY_TYPE_ALERT then
		if OutranksShown(data) then
			StopAlertTimer()
			ShowEffect(index, data)
			alertTimer = C_Timer.NewTimer(ALERT_DURATION, ShowActive)
		end

		return
	end

	if index == ACTIVE_INDEX then
		ShowActive()
	end
end

local function OnEvent(_, event, _, index)
	if event == "PLAYER_REGEN_DISABLED" then
		if testMode then
			addon:ToggleTest()
		end

		return
	end

	if testMode then
		return
	end

	if event == "LOSS_OF_CONTROL_ADDED" then
		OnEffectAdded(index)
	elseif event == "PLAYER_ENTERING_WORLD" or not alertTimer then
		-- An alert is not the active effect, so an update would cut it short.
		ShowActive()
	end
end

local function OnCooldownDone()
	if testMode then
		ShowSample()
	elseif not alertTimer then
		ShowActive()
	end
end

local function SilenceBlizzardAlert(frame)
	if db.HideBlizzardAlert then
		frame:UnregisterEvent("LOSS_OF_CONTROL_ADDED")
		frame:UnregisterEvent("LOSS_OF_CONTROL_UPDATE")
	end
end

local function UpdateBlizzardAlert()
	local frame = LossOfControlFrame

	if not frame or db.HideBlizzardAlert == blizzardSilenced then
		return
	end

	blizzardSilenced = db.HideBlizzardAlert

	if not blizzardSilenced then
		-- The player may have turned the alert off in the game's own options.
		if GetCVarBool("lossOfControl") then
			frame:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player")
			frame:RegisterUnitEvent("LOSS_OF_CONTROL_UPDATE", "player")
		end

		return
	end

	if not blizzardHooked then
		blizzardHooked = true
		-- Blizzard registers the events again at login and whenever its setting changes.
		frame:HookScript("OnEvent", SilenceBlizzardAlert)
	end

	SilenceBlizzardAlert(frame)
end

local function UpdateCountdownFont()
	local cooldown = display.Cooldown
	local text = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()

	if not text then
		return
	end

	local font = text:GetFont()

	text:SetFont(font or STANDARD_TEXT_FONT, math.floor(db.IconSize * COUNTDOWN_SCALE), "OUTLINE")
	text:SetTextColor(COUNTDOWN_COLOR.R, COUNTDOWN_COLOR.G, COUNTDOWN_COLOR.B)
end

local function CreateDisplay()
	local frame = CreateFrame("Frame", addonName .. "Frame", UIParent)
	frame:SetFrameStrata("HIGH")
	frame:Hide()

	local border = frame:CreateTexture(nil, "BACKGROUND")
	border:SetPoint("TOPLEFT", frame, "TOPLEFT", -BORDER_THICKNESS, BORDER_THICKNESS)
	border:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", BORDER_THICKNESS, -BORDER_THICKNESS)

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()

	local cooldown = CreateFrame("Cooldown", addonName .. "Cooldown", frame, "CooldownFrameTemplate")
	cooldown:SetAllPoints()
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetScript("OnCooldownDone", OnCooldownDone)

	-- The client leaves the numbers off short cooldowns, and many stuns are short.
	if cooldown.SetMinimumCountdownDuration then
		cooldown:SetMinimumCountdownDuration(0)
	end

	frame.Border = border
	frame.Icon = icon
	frame.Cooldown = cooldown

	mini:MakeMovable(frame, db, {
		IsLocked = function()
			return not testMode
		end,
	})

	return frame
end

local function OnAddonLoaded()
	if not C_LossOfControl or not C_LossOfControl.GetActiveLossOfControlData then
		return
	end

	config:Init()

	db = mini:GetSavedVars()
	display = CreateDisplay()

	addon:Refresh()

	local eventsFrame = CreateFrame("Frame")
	eventsFrame:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player")
	eventsFrame:RegisterUnitEvent("LOSS_OF_CONTROL_UPDATE", "player")
	eventsFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	eventsFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	eventsFrame:SetScript("OnEvent", OnEvent)
end

---Applies every setting to the icon.
function addon:Refresh()
	local color = db.BorderColor
	local trim = db.ShowSilverBorder and 0 or ICON_TRIM

	display:SetSize(db.IconSize, db.IconSize)
	display.Icon:SetTexCoord(trim, 1 - trim, trim, 1 - trim)
	display.Border:SetColorTexture(color.R, color.G, color.B, 1)
	display.Border:SetShown(db.ShowBorder)
	display.Cooldown:SetHideCountdownNumbers(not db.ShowNumbers)
	display.Cooldown:SetDrawSwipe(db.ShowSwipe)
	UpdateCountdownFont()

	mini:ApplyPosition(display, db, config.DbDefaults)
	mini:SetPositionLocked(display, not testMode)
	UpdateBlizzardAlert()
end

function addon:ToggleTest()
	if not testMode and InCombatLockdown() then
		mini:NotifyCombatLockdown()
		return
	end

	testMode = not testMode
	mini:SetPositionLocked(display, not testMode)

	if testMode then
		ShowSample()
	else
		ShowActive()
	end
end

mini:WaitForAddonLoad(OnAddonLoaded)

---@class Addon
---@field Config Config
---@field Framework MiniFramework
---@field Refresh fun(self: Addon)
---@field ToggleTest fun(self: Addon)
