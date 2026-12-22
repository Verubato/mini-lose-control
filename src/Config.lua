local addonName, addon = ...
---@type MiniFramework
local mini = addon.Framework
local verticalSpacing = mini.VerticalSpacing
local MIN_SIZE = 20
local MAX_SIZE = 200
---@type Db
local db
---@class Db
local dbDefaults = {
	Point = "CENTER",
	RelativeTo = "UIParent",
	RelativePoint = "CENTER",
	X = 0,
	Y = 0,
	IconSize = 64,
	ShowNumbers = true,
	ShowSwipe = true,
	ShowSilverBorder = true,
	ShowBorder = false,
	BorderColor = {
		R = 0,
		G = 0,
		B = 0,
	},
	HideBlizzardAlert = true,
}
---@class Config
local M = {
	DbDefaults = dbDefaults,
}
addon.Config = M

function M:Init()
	-- A styled button clashes with the stock Blizzard art around it in the settings screen.
	mini:SetCustomStyling(true, { Button = false })

	db = mini:GetSavedVars(dbDefaults)

	local panel = CreateFrame("Frame")
	panel.name = addonName

	local category = mini:AddCategory(panel)

	if not category then
		return
	end

	local columns = 2
	local columnWidth = mini:ColumnWidth(columns, 0, 0)
	local header = mini:PanelHeader({
		Parent = panel,
		Description = "Shows an icon when you are crowd controlled. Click Test for a sample you can drag into place.",
		Divider = true,
		Test = {
			OnClick = function()
				addon:ToggleTest()
			end,
		},
		Reset = {
			OnAccept = function()
				mini:ResetSavedVars(dbDefaults)
				addon:Refresh()
			end,
		},
	})

	local numbersChk = mini:Checkbox({
		Parent = panel,
		LabelText = "Show numbers",
		Tooltip = "Shows the seconds left on the icon.",
		GetValue = function()
			return db.ShowNumbers
		end,
		SetValue = function(enabled)
			db.ShowNumbers = enabled
			addon:Refresh()
		end,
	})

	numbersChk:SetPoint("TOPLEFT", header.Anchor, "BOTTOMLEFT", 0, -verticalSpacing)

	local swipeChk = mini:Checkbox({
		Parent = panel,
		LabelText = "Show swipe",
		Tooltip = "Shows the dark cooldown swipe over the icon.",
		GetValue = function()
			return db.ShowSwipe
		end,
		SetValue = function(enabled)
			db.ShowSwipe = enabled
			addon:Refresh()
		end,
	})

	swipeChk:SetPoint("LEFT", numbersChk, "LEFT", columnWidth, 0)

	local silverChk = mini:Checkbox({
		Parent = panel,
		LabelText = "Silver border",
		Tooltip = "Keeps the silver border Blizzard draws on its icons.",
		GetValue = function()
			return db.ShowSilverBorder
		end,
		SetValue = function(enabled)
			db.ShowSilverBorder = enabled
			addon:Refresh()
		end,
	})

	silverChk:SetPoint("TOPLEFT", numbersChk, "BOTTOMLEFT", 0, -verticalSpacing)

	local hideBlizzardChk = mini:Checkbox({
		Parent = panel,
		LabelText = "Hide Blizzard's alert",
		Tooltip = "Hides the game's own loss of control alert.",
		GetValue = function()
			return db.HideBlizzardAlert
		end,
		SetValue = function(enabled)
			db.HideBlizzardAlert = enabled
			addon:Refresh()
		end,
	})

	hideBlizzardChk:SetPoint("LEFT", silverChk, "LEFT", columnWidth, 0)

	local borderChk = mini:Checkbox({
		Parent = panel,
		LabelText = "Coloured border",
		Tooltip = "Draws a thin border around the icon.",
		GetValue = function()
			return db.ShowBorder
		end,
		SetValue = function(enabled)
			db.ShowBorder = enabled
			addon:Refresh()
		end,
	})

	borderChk:SetPoint("TOPLEFT", silverChk, "BOTTOMLEFT", 0, -verticalSpacing)

	local borderSwatch = mini:ColorSwatch({
		Parent = panel,
		LabelText = "Border colour",
		Tooltip = "Click to change the border colour.",
		HasOpacity = false,
		GetValue = function()
			local color = db.BorderColor
			return color.R, color.G, color.B, 1
		end,
		SetValue = function(r, g, b)
			local color = db.BorderColor
			color.R, color.G, color.B = r, g, b
			addon:Refresh()
		end,
	})

	borderSwatch:SetPoint("LEFT", borderChk, "LEFT", columnWidth, 0)

	local sizeSlider = mini:Slider({
		Parent = panel,
		LabelText = "Icon size",
		Min = MIN_SIZE,
		Max = MAX_SIZE,
		Step = 1,
		Width = columnWidth,
		GetValue = function()
			return db.IconSize
		end,
		SetValue = function(value)
			db.IconSize = mini:ClampInt(value, MIN_SIZE, MAX_SIZE, dbDefaults.IconSize)
			addon:Refresh()
		end,
	})

	sizeSlider.Slider:SetPoint("TOPLEFT", borderChk, "BOTTOMLEFT", 0, -verticalSpacing - mini.SliderChipOverhang)

	mini:RegisterSlashCommand(category, panel, {
		"/minilosecontrol",
		"/mlc",
	})
end
