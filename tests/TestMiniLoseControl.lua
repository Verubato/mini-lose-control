local fw = require("TestFramework")
local Env = require("Env")
local WowMock = require("WowMock")

local env

local function Build(options)
	if env then
		env.Restore()
	end

	env = Env.Build(options)
end

---A checkbox is drawn with its label as a child font string, so a test finds it the way a
---player does.
---@param text string
---@return table
local function FindCheckbox(text)
	for _, frame in ipairs(WowMock.Frames) do
		if frame.Text and frame.Text.GetText and frame.Text:GetText() == text then
			return frame
		end
	end

	error("no checkbox labelled " .. text)
end

---@param label string
---@return table
local function FindButton(label)
	for _, frame in ipairs(WowMock.Frames) do
		if frame.GetText and frame:GetText() == label and frame.Click then
			return frame
		end
	end

	error("no button labelled " .. label)
end

---Runs the callback behind the confirmation prompt, the way clicking Yes does.
---@param open fun()
local function AcceptConfirm(open)
	local seen
	local real = StaticPopup_Show

	StaticPopup_Show = function(which, _, _, data)
		seen = { Which = which, Data = data }
	end

	open()
	StaticPopup_Show = real

	StaticPopupDialogs[seen.Which].OnAccept(nil, seen.Data)
end

fw.describe("MiniLoseControl - crowd control", function()
	fw.before_each(function()
		Build()
	end)

	fw.it("shows nothing while in control", function()
		fw.falsy(env.Display:IsShown(), "icon")
	end)

	fw.it("shows the icon and its cooldown", function()
		env.Add(1, { iconTexture = 123, duration = 6 })

		fw.truthy(env.Display:IsShown(), "icon")
		fw.eq(env.Display.Icon:GetTexture(), 123, "texture")
		fw.eq(env.Display.Cooldown:GetCooldownDuration(), 6, "duration")
	end)

	fw.it("shows an effect that was already active when entering the world", function()
		env.Effects[1] = env.Effect()
		WowMock.FireEvent("PLAYER_ENTERING_WORLD")

		fw.truthy(env.Display:IsShown(), "icon")
	end)

	fw.it("clears when the effect is removed", function()
		env.Add(1)
		env.Effects[1] = nil
		env.Update()

		fw.falsy(env.Display:IsShown(), "icon")
	end)

	fw.it("clears when the cooldown finishes before the client drops the effect", function()
		env.Add(1, { duration = 6 })
		WowMock.AdvanceTime(6)
		env.FinishCooldown()

		fw.falsy(env.Display:IsShown(), "icon")
	end)

	fw.it("clears when the cooldown finishes just before the end time", function()
		env.Add(1, { duration = 6 })
		WowMock.AdvanceTime(5.97)
		env.FinishCooldown()

		fw.falsy(env.Display:IsShown(), "icon")
	end)

	fw.it("redraws an effect that was extended", function()
		env.Add(1, { duration = 6 })
		env.Effects[1] = env.Effect({ duration = 9 })
		env.Update()

		fw.eq(env.Display.Cooldown:GetCooldownDuration(), 9, "duration")
	end)

	fw.it("replaces the icon when a new effect becomes the active one", function()
		env.Add(1, { iconTexture = 1, duration = 6 })
		env.Add(1, { iconTexture = 2, duration = 4 })

		fw.eq(env.Display.Icon:GetTexture(), 2, "texture")
		fw.eq(env.Display.Cooldown:GetCooldownDuration(), 4, "duration")
	end)

	fw.it("falls back to the next effect when the first ends", function()
		env.Add(1, { iconTexture = 1 })
		env.Effects[1] = env.Effect({ iconTexture = 2 })
		env.Update()

		fw.eq(env.Display.Icon:GetTexture(), 2, "texture")
	end)

	fw.it("ignores an effect that is not the active one", function()
		env.Add(1, { iconTexture = 1 })
		env.Add(2, { iconTexture = 2 })

		fw.eq(env.Display.Icon:GetTexture(), 1, "texture")
	end)

	fw.it("shows an effect with no duration and leaves no old countdown behind", function()
		env.Add(1, { duration = 6 })
		env.Add(1, { iconTexture = 7, NoTimer = true })
		env.Update()

		fw.truthy(env.Display:IsShown(), "icon")
		fw.eq(env.Display.Icon:GetTexture(), 7, "texture")
		fw.eq(env.Display.Cooldown:GetCooldownDuration(), 0, "duration")
	end)

	fw.it("shows the countdown when the times are secret", function()
		env.Add(1, { Secret = true, duration = 6 })

		fw.truthy(env.Display:IsShown(), "icon")
		fw.eq(env.Display.Cooldown.Timer, env.Effects[1].Timer, "timer")
	end)

	fw.it("shows the countdown of an alert when the times are secret", function()
		env.Add(1, { Secret = true, duration = 6 })
		env.Add(2, { Secret = true, duration = 4, priority = 9, displayType = Env.DisplayTypeAlert })

		fw.eq(env.Display.Cooldown.Timer, env.Effects[2].Timer, "timer")
	end)

	fw.it("uses the plain times on a client without duration objects", function()
		Build({ NoDurationObjects = true })
		env.Add(1, { duration = 6 })

		fw.eq(env.Display.Cooldown:GetCooldownDuration(), 6, "duration")
	end)

	fw.it("ignores an effect the player chose not to display", function()
		env.Add(1, { displayType = Env.DisplayTypeNone })

		fw.falsy(env.Display:IsShown(), "icon")
	end)
end)

fw.describe("MiniLoseControl - alerts", function()
	fw.before_each(function()
		Build()
	end)

	fw.it("shows an alert through updates and then hides it", function()
		env.Add(1, { displayType = Env.DisplayTypeAlert })
		env.Update()
		fw.truthy(env.Display:IsShown(), "icon during the alert")

		WowMock.RunTimers()
		fw.falsy(env.Display:IsShown(), "icon after the alert")
	end)

	fw.it("keeps an alert up when its cooldown finishes first", function()
		env.Add(1, { duration = 1, displayType = Env.DisplayTypeAlert })
		WowMock.AdvanceTime(1)
		env.FinishCooldown()

		fw.truthy(env.Display:IsShown(), "icon")
	end)

	fw.it("clears a running alert when entering the world", function()
		env.Add(1, { displayType = Env.DisplayTypeAlert })
		env.Effects[1] = nil
		WowMock.FireEvent("PLAYER_ENTERING_WORLD")

		fw.falsy(env.Display:IsShown(), "icon")
	end)

	fw.it("keeps the current effect over a lower priority alert", function()
		env.Add(1, { iconTexture = 1, priority = 5 })
		env.Add(2, { iconTexture = 2, priority = 4, displayType = Env.DisplayTypeAlert })

		fw.eq(env.Display.Icon:GetTexture(), 1, "texture")
	end)

	fw.it("breaks a priority tie by the time left", function()
		env.Add(1, { iconTexture = 1, duration = 6 })
		env.Add(2, { iconTexture = 2, duration = 3, displayType = Env.DisplayTypeAlert })
		fw.eq(env.Display.Icon:GetTexture(), 1, "a shorter alert loses")

		env.Add(2, { iconTexture = 3, duration = 9, displayType = Env.DisplayTypeAlert })
		fw.eq(env.Display.Icon:GetTexture(), 3, "a longer alert wins")
	end)

	fw.it("returns to the active effect after a higher priority alert", function()
		env.Add(1, { iconTexture = 1, priority = 5 })
		env.Add(2, { iconTexture = 2, priority = 6, displayType = Env.DisplayTypeAlert })
		fw.eq(env.Display.Icon:GetTexture(), 2, "texture during the alert")

		WowMock.RunTimers()
		fw.eq(env.Display.Icon:GetTexture(), 1, "texture after the alert")
	end)

	fw.it("gives way to a full effect", function()
		env.Add(1, { iconTexture = 1, priority = 9, displayType = Env.DisplayTypeAlert })
		env.Add(1, { iconTexture = 2, priority = 5 })
		fw.eq(env.Display.Icon:GetTexture(), 2, "texture")

		env.Effects[1] = nil
		env.Update()
		fw.falsy(env.Display:IsShown(), "icon once the full effect ends")
	end)

	fw.it("gives a newer alert its own full time", function()
		env.Add(1, { iconTexture = 1, priority = 5, displayType = Env.DisplayTypeAlert })
		env.Add(1, { iconTexture = 2, priority = 6, displayType = Env.DisplayTypeAlert })

		fw.eq(env.Display.Icon:GetTexture(), 2, "texture")
		fw.eq(WowMock.RunTimers(), 1, "timers left to hide the icon")
	end)
end)

fw.describe("MiniLoseControl - Blizzard's alert", function()
	fw.it("is silent by default and stays silent when its setting changes", function()
		Build()
		fw.falsy(env.BlizzardListens(), "events after login")

		WowMock.FireEvent("CVAR_UPDATE", "lossOfControl", "1")
		fw.falsy(env.BlizzardListens(), "events after the setting changed")
	end)

	fw.it("comes back when the option is turned off", function()
		Build()
		FindCheckbox("Hide Blizzard's alert"):Click()
		fw.eq(env.Db.HideBlizzardAlert, false, "setting")
		fw.truthy(env.BlizzardListens(), "events")

		FindCheckbox("Hide Blizzard's alert"):Click()
		fw.falsy(env.BlizzardListens(), "events after turning it on again")
	end)

	fw.it("stays off when the player disabled it in the game's options", function()
		Build()
		env.CVarEnabled = false
		env.Db.HideBlizzardAlert = false
		env.Addon:Refresh()

		fw.falsy(env.BlizzardAlert:IsEventRegistered("LOSS_OF_CONTROL_ADDED"), "added event")
	end)

	fw.it("is left alone when the option starts off", function()
		Build({ SavedVars = { HideBlizzardAlert = false } })

		fw.truthy(env.BlizzardListens(), "events")
	end)

	fw.it("is never hidden by the addon while it is up", function()
		Build({ SavedVars = { HideBlizzardAlert = false } })

		local hides = 0

		env.BlizzardAlert:Show()
		function env.BlizzardAlert:Hide()
			hides = hides + 1
		end

		FindCheckbox("Hide Blizzard's alert"):Click()
		fw.falsy(env.BlizzardListens(), "events")
		fw.eq(hides, 0, "calls to Hide")
	end)

	fw.it("can be missing", function()
		Build({ NoBlizzardAlert = true })
		env.Add(1)

		fw.truthy(env.Display:IsShown(), "icon")
	end)
end)

fw.describe("MiniLoseControl - options", function()
	fw.before_each(function()
		Build()
	end)

	fw.it("starts with numbers, a swipe, and no coloured border", function()
		fw.eq(env.Display:GetWidth(), 64, "size")
		fw.falsy(env.Display.Border:IsShown(), "border")
		fw.eq(env.Display.Cooldown.NumbersHidden, false, "numbers hidden")
		fw.eq(env.Display.Cooldown.SwipeDrawn, true, "swipe drawn")
		fw.eq(env.Display.Cooldown.MinimumCountdown, 0, "shortest countdown with numbers")
	end)

	fw.it("applies the checkboxes", function()
		FindCheckbox("Show numbers"):Click()
		FindCheckbox("Show swipe"):Click()
		FindCheckbox("Coloured border"):Click()

		fw.eq(env.Display.Cooldown.NumbersHidden, true, "numbers hidden")
		fw.eq(env.Display.Cooldown.SwipeDrawn, false, "swipe drawn")
		fw.truthy(env.Display.Border:IsShown(), "border")
	end)

	fw.it("applies the size and border colour", function()
		env.Db.IconSize = 100
		env.Db.BorderColor.R = 0.5
		env.Addon:Refresh()

		local _, fontSize = env.Display.Cooldown:GetCountdownFontString():GetFont()

		fw.eq(env.Display:GetWidth(), 100, "width")
		fw.eq(env.Display:GetHeight(), 100, "height")
		fw.eq(fontSize, 50, "countdown size")
		fw.eq(env.Display.Border.__color[1], 0.5, "border red")
	end)

	fw.it("keeps the silver border unless it is turned off", function()
		local function Left()
			return (env.Display.Icon:GetTexCoord())
		end

		fw.eq(Left(), 0, "by default")

		FindCheckbox("Silver border"):Click()
		fw.eq(env.Db.ShowSilverBorder, false, "saved setting")
		fw.eq(Left(), 0.08, "off")

		FindCheckbox("Silver border"):Click()
		fw.eq(Left(), 0, "on again")
	end)

	fw.it("goes back to the defaults on reset", function()
		-- The client only reports a slider change when the value differs, but the mock always does.
		for _, frame in ipairs(WowMock.Frames) do
			if frame:GetObjectType() == "Slider" then
				frame.SetValue = function() end
			end
		end

		env.Db.ShowBorder = true
		env.Db.X = 50
		env.Addon:Refresh()

		AcceptConfirm(function()
			FindButton("Reset to Defaults"):Click()
		end)

		local _, _, _, x = env.Display:GetPoint()

		fw.eq(env.Db.ShowBorder, false, "saved border")
		fw.falsy(env.Display.Border:IsShown(), "border")
		fw.eq(x, 0, "x")
	end)
end)

fw.describe("MiniLoseControl - test mode", function()
	fw.before_each(function()
		Build()
	end)

	fw.it("shows a sample that takes the mouse only while it is on", function()
		fw.falsy(env.Display:IsMouseEnabled(), "mouse before")

		FindButton("Test"):Click()
		fw.truthy(env.Display:IsShown(), "icon")
		fw.truthy(env.Display:IsMouseEnabled(), "mouse during")

		FindButton("Test"):Click()
		fw.falsy(env.Display:IsShown(), "icon after")
		fw.falsy(env.Display:IsMouseEnabled(), "mouse after")
	end)

	fw.it("ends in combat and shows the real effect", function()
		FindButton("Test"):Click()
		env.Effects[1] = env.Effect({ iconTexture = 55 })
		WowMock.FireEvent("PLAYER_REGEN_DISABLED")

		fw.eq(env.Display.Icon:GetTexture(), 55, "texture")
		fw.falsy(env.Display:IsMouseEnabled(), "mouse")
	end)

	fw.it("does not start in combat and still shows a real stun", function()
		local notices = 0

		env.Addon.Framework.NotifyCombatLockdown = function()
			notices = notices + 1
		end

		WowMock.State.InCombat = true
		FindButton("Test"):Click()
		fw.falsy(env.Display:IsShown(), "sample")
		fw.falsy(env.Display:IsMouseEnabled(), "mouse")
		fw.eq(notices, 1, "combat notices")

		env.Add(1, { iconTexture = 55 })
		fw.truthy(env.Display:IsShown(), "icon")
		fw.eq(env.Display.Icon:GetTexture(), 55, "texture")
	end)

	fw.it("can be ended in combat", function()
		FindButton("Test"):Click()
		WowMock.State.InCombat = true
		FindButton("Test"):Click()

		fw.falsy(env.Display:IsShown(), "icon")
		fw.falsy(env.Display:IsMouseEnabled(), "mouse")
	end)

	fw.it("restarts the sample when its cooldown finishes", function()
		FindButton("Test"):Click()

		local first = env.Display.Cooldown.__cooldownStart

		WowMock.AdvanceTime(8)
		env.FinishCooldown()

		fw.truthy(env.Display:IsShown(), "icon")
		fw.eq(env.Display.Cooldown.__cooldownStart, first + 8, "start")
	end)

	fw.it("saves where the icon is dropped", function()
		FindButton("Test"):Click()
		env.Display:ClearAllPoints()
		env.Display:SetPoint("TOP", UIParent, "TOP", 30, -40)
		env.Display:GetScript("OnDragStop")(env.Display)

		fw.eq(env.Db.Point, "TOP", "point")
		fw.eq(env.Db.X, 30, "x")
		fw.eq(env.Db.Y, -40, "y")
	end)
end)

fw.describe("MiniLoseControl - missing API", function()
	fw.it("does nothing on a client without loss of control data", function()
		Build({ NoApi = true })

		fw.is_nil(env.Display, "icon")
		fw.truthy(env.BlizzardListens(), "events")
	end)
end)

env.Restore()
