-- Loads MiniLoseControl into a mocked client whose loss of control effects the tests control.

local harness = require("AddonHarness")
local WowMock = require("WowMock")

local M = {}

M.DisplayTypeNone = 0
M.DisplayTypeAlert = 1
M.DisplayTypeFull = 2

---Stands in for Blizzard's alert, which registers its events again whenever its setting changes.
---@return table
local function CreateBlizzardAlert()
	local frame = CreateFrame("Frame", "LossOfControlFrame", UIParent)

	local function Register()
		frame:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player")
		frame:RegisterUnitEvent("LOSS_OF_CONTROL_UPDATE", "player")
	end

	frame:RegisterEvent("CVAR_UPDATE")
	frame:RegisterEvent("VARIABLES_LOADED")
	frame:SetScript("OnEvent", function(_, event)
		if event == "CVAR_UPDATE" or event == "VARIABLES_LOADED" then
			Register()
		end
	end)
	frame:Hide()

	return frame
end

---Keeps the cooldown settings the shared mock throws away.
---@param cooldown table
local function RecordCooldown(cooldown)
	function cooldown:Clear()
		self.Timer = nil
		self.__cooldownStart = nil
		self.__cooldownDuration = nil
	end

	function cooldown:SetCooldownFromDurationObject(timer)
		self.Timer = timer
		self.__cooldownDuration = timer:GetTotalDuration()
	end

	function cooldown:SetHideCountdownNumbers(hidden)
		self.NumbersHidden = hidden
	end

	function cooldown:SetDrawSwipe(drawn)
		self.SwipeDrawn = drawn
	end

	function cooldown:SetMinimumCountdownDuration(milliseconds)
		self.MinimumCountdown = milliseconds
	end

	local countdown = cooldown:CreateFontString()

	function cooldown:GetCountdownFontString()
		return countdown
	end
end

---@param options { NoApi: boolean?, NoDurationObjects: boolean?, NoBlizzardAlert: boolean?, SavedVars: table? }?
---@return table env
function M.Build(options)
	options = options or {}

	_G.MiniLoseControlDB = options.SavedVars

	local env = {
		-- Active effects by index, the way the client numbers them.
		Effects = {},
		CVarEnabled = true,
	}

	local realApi = _G.C_LossOfControl
	local context = harness.Load("MiniLoseControl")

	_G.C_LossOfControl = {
		GetActiveLossOfControlData = function(index)
			return env.Effects[index]
		end,
		GetActiveLossOfControlDuration = function(unit, index)
			local effect = unit == "player" and env.Effects[index]

			return effect and effect.Timer or nil
		end,
	}

	if options.NoDurationObjects then
		_G.C_LossOfControl.GetActiveLossOfControlDuration = nil
	end

	if options.NoApi then
		_G.C_LossOfControl = nil
	end

	_G.LossOfControlFrame = nil

	if not options.NoBlizzardAlert then
		env.BlizzardAlert = CreateBlizzardAlert()
	end

	_G.GetCVarBool = function(name)
		return name == "lossOfControl" and env.CVarEnabled
	end

	local realCreateFrame = _G.CreateFrame

	_G.CreateFrame = function(objectType, ...)
		local frame = realCreateFrame(objectType, ...)

		if objectType == "Cooldown" then
			RecordCooldown(frame)
		end

		return frame
	end

	harness.Login(context)

	_G.CreateFrame = realCreateFrame

	env.Addon = context.Addon
	env.Display = _G["MiniLoseControlFrame"]
	env.Db = _G["MiniLoseControlDB"]

	---Builds one effect with the client's own field names.
	---@param fields table
	---@return table
	function env.Effect(fields)
		local effect = {
			locType = "STUN",
			spellID = 408,
			displayText = "Stunned",
			iconTexture = 100,
			startTime = GetTime(),
			timeRemaining = 6,
			duration = 6,
			lockoutSchool = 0,
			priority = 5,
			displayType = M.DisplayTypeFull,
		}

		for key, value in pairs(fields or {}) do
			effect[key] = value
		end

		if fields and fields.NoTimer then
			effect.startTime, effect.timeRemaining, effect.duration = nil, nil, nil
		else
			effect.Timer = WowMock.MakeDuration(effect.duration)
		end

		if fields and fields.Secret then
			effect.startTime = WowMock.MakeSecret(effect.startTime)
			effect.timeRemaining = WowMock.MakeSecret(effect.timeRemaining)
			effect.duration = WowMock.MakeSecret(effect.duration)
		end

		return effect
	end

	---@param index number
	---@param fields table?
	function env.Add(index, fields)
		env.Effects[index] = env.Effect(fields)
		WowMock.FireEvent("LOSS_OF_CONTROL_ADDED", "player", index)
	end

	function env.Update()
		WowMock.FireEvent("LOSS_OF_CONTROL_UPDATE", "player")
	end

	function env.FinishCooldown()
		env.Display.Cooldown:GetScript("OnCooldownDone")(env.Display.Cooldown)
	end

	function env.BlizzardListens()
		return env.BlizzardAlert:IsEventRegistered("LOSS_OF_CONTROL_ADDED")
			and env.BlizzardAlert:IsEventRegistered("LOSS_OF_CONTROL_UPDATE")
	end

	function env.Restore()
		_G.C_LossOfControl = realApi
		_G.LossOfControlFrame = nil
	end

	return env
end

return M
