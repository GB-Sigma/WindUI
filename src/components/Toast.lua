-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.
--
-- Adapted from Rayfield Gen2 (src/components/toast.luau), Copyright (c) 2026 Corridon Capital.

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local ToastModule = {
	MaxLive = 6,
	MinWidth = 120,
	MaxWidth = 340,
	EdgeOffset = 14,
	Gap = 8,

	PaddingLeft = 16,
	PaddingRight = 20,
	AvatarPaddingLeft = 8,
	AvatarPaddingRight = 22,
	PaddingY = 11,
	IconGap = 10,
	IconSize = 20,
	AvatarSize = 30,
	TitleSize = 16,
	SubtitleSize = 14,

	Holders = {},
	Live = {},
	Count = 0,
}

-- { theme key, fallback key, default }
local ThemeKeys = {
	Background = { "Toast", "Notification" },
	BackgroundTransparency = { "ToastTransparency", nil, 0.04 },
	Layer = { "Toast2", "Notification2" },
	LayerTransparency = { "Toast2Transparency", "Notification2Transparency" },
	Border = { "ToastBorder", "White" },
	BorderTransparency = { "ToastBorderTransparency", nil, 0.88 },
	Title = { "ToastTitle", "NotificationTitle" },
	TitleTransparency = { "ToastTitleTransparency", "NotificationTitleTransparency" },
	Subtitle = { "ToastSubtitle", "NotificationContent" },
	SubtitleTransparency = { "ToastSubtitleTransparency", "NotificationContentTransparency" },
	Icon = { "ToastIcon", "NotificationTitle" },
}

local function IsGradient(value)
	return typeof(value) == "table" and value.Color ~= nil and value.Transparency ~= nil
end

local function IsValid(name, value)
	if string.find(name, "Transparency") then
		return typeof(value) == "number"
	end
	return typeof(value) == "Color3" or IsGradient(value)
end

local function ThemeValue(name)
	local keys = ThemeKeys[name]
	local themes = { Creator.Theme, Creator.Themes and Creator.Themes.Dark }
	for t = 1, 2 do
		local theme = themes[t]
		if theme then
			for i = 1, 2 do
				if keys[i] then
					local value = Creator.GetThemeProperty(keys[i], theme)
					if IsValid(name, value) then
						return value
					end
				end
			end
		end
		if keys[3] ~= nil then
			return keys[3]
		end
	end
	return string.find(name, "Transparency") and 0 or Color3.new(0.06, 0.06, 0.06)
end

local function SetColor(object, property, value)
	local gradient = object:FindFirstChild("ToastGradient")
	if IsGradient(value) then
		object[property] = Color3.new(1, 1, 1)
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Name = "ToastGradient"
			gradient.Parent = object
		end
		gradient.Color = value.Color
		gradient.Transparency = value.Transparency
		for key, propertyValue in next, value do
			if key ~= "Color" and key ~= "Transparency" then
				pcall(function()
					gradient[key] = propertyValue
				end)
			end
		end
	else
		if gradient then
			gradient:Destroy()
		end
		object[property] = value
	end
end

local function ToColor(value)
	if typeof(value) == "Color3" then
		return value
	end
	if typeof(value) == "string" then
		local hex = Creator.Colors[value] or value
		local ok, color = pcall(Color3.fromHex, hex)
		if ok then
			return color
		end
	end
	return nil
end

local function ResolveIcon(icon)
	if icon == nil or icon == "" or icon == 0 then
		return nil
	end
	if typeof(icon) == "number" then
		return { "rbxassetid://" .. tostring(icon) }
	end
	if typeof(icon) ~= "string" then
		return nil
	end
	if string.find(icon, "^rbxasset") or string.find(icon, "^rbxthumb") then
		return { icon }
	end
	local data = Creator.Icon(icon)
	if typeof(data) == "string" then
		return { data }
	end
	if typeof(data) == "table" and data[1] and data[1] ~= "" then
		return {
			data[1],
			data[2] and data[2].ImageRectSize,
			data[2] and data[2].ImageRectPosition,
		}
	end
	return nil
end

local function AutoDuration(text)
	return math.clamp(#text * 0.06 + 3, 3, 9)
end

function ToastModule.Init(Parent)
	local function MakeHolder(position)
		local isBottom = position == "Bottom"
		return New("Frame", {
			Name = "Toasts" .. position,
			AnchorPoint = Vector2.new(0.5, isBottom and 1 or 0),
			Position = UDim2.new(0.5, 0, isBottom and 1 or 0, isBottom and -ToastModule.EdgeOffset or ToastModule.EdgeOffset),
			Size = UDim2.new(0, ToastModule.MaxWidth + 40, 1, -ToastModule.EdgeOffset * 2),
			BackgroundTransparency = 1,
			Parent = Parent,
		}, {
			New("UIListLayout", {
				FillDirection = "Vertical",
				HorizontalAlignment = "Center",
				VerticalAlignment = isBottom and "Bottom" or "Top",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 0),
			}),
		})
	end

	ToastModule.Holders.Top = MakeHolder("Top")
	ToastModule.Holders.Bottom = MakeHolder("Bottom")
	ToastModule.Live.Top = {}
	ToastModule.Live.Bottom = {}

	return ToastModule.Holders
end

function ToastModule.New(Config)
	Config = typeof(Config) == "table" and Config or {}

	local Position = Config.Position == "Bottom" and "Bottom" or "Top"
	local Holder = ToastModule.Holders[Position]
	assert(Holder, "[ WindUI.Toast ] Toast module is not initialised")

	local Toast = {
		__type = "Toast",
		Title = tostring(Config.Title or ""),
		Subtitle = Config.Subtitle,
		Icon = Config.Icon,
		IconColor = ToColor(Config.IconColor),
		Avatar = Config.Avatar,
		SubtitleAbove = Config.SubtitleAbove == true,
		Position = Position,
		Callback = Config.Callback,
		Closed = false,
		UIElements = {},
	}
	if Toast.Subtitle ~= nil then
		Toast.Subtitle = tostring(Toast.Subtitle)
		if Toast.Subtitle == "" then
			Toast.Subtitle = nil
		end
	end

	local Duration = Config.Duration
	if Duration == nil then
		Duration = AutoDuration(Toast.Title .. (Toast.Subtitle or ""))
	end
	Toast.Duration = Duration

	local HasAvatar = Toast.Avatar ~= nil and Toast.Avatar ~= 0
	local IconData = HasAvatar
			and {
				"rbxthumb://type=AvatarHeadShot&id=" .. tostring(Toast.Avatar) .. "&w=150&h=150",
			}
		or ResolveIcon(Toast.Icon)
	local HasSubtitle = Toast.Subtitle ~= nil

	local IconSize = HasAvatar and ToastModule.AvatarSize or ToastModule.IconSize
	local PadLeft = HasAvatar and ToastModule.AvatarPaddingLeft or ToastModule.PaddingLeft
	local PadRight = HasAvatar and ToastModule.AvatarPaddingRight or ToastModule.PaddingRight
	local MinWidth = math.clamp(Config.MinWidth or ToastModule.MinWidth, ToastModule.MinWidth, ToastModule.MaxWidth)

	local TextHeight = HasSubtitle and (ToastModule.TitleSize + 2 + ToastModule.SubtitleSize) or ToastModule.TitleSize
	local Height = math.max(TextHeight, IconData and IconSize or 0) + ToastModule.PaddingY * 2
	local TextMaxWidth = ToastModule.MaxWidth
		- PadLeft
		- PadRight
		- (IconData and (IconSize + ToastModule.IconGap) or 0)

	local Alpha = { Body = 0, Title = 0, Icon = 0, Subtitle = 0 }

	local function MakeLabel(text, size, weight, order)
		local Label = New("TextLabel", {
			Text = text,
			AutomaticSize = "X",
			Size = UDim2.new(0, 0, 0, size),
			BackgroundTransparency = 1,
			TextSize = size,
			TextXAlignment = "Left",
			TextYAlignment = "Center",
			TextTruncate = "AtEnd",
			TextTransparency = 1,
			LayoutOrder = order,
		}, {
			New("UISizeConstraint", {
				MaxSize = Vector2.new(TextMaxWidth, size),
			}),
		})
		Label.FontFace = Font.new(Creator.Font, weight)
		return Label
	end

	local TitleLabel = MakeLabel(Toast.Title, ToastModule.TitleSize, Enum.FontWeight.SemiBold, Toast.SubtitleAbove and 2 or 1)
	local SubtitleLabel = nil
	if HasSubtitle then
		SubtitleLabel = MakeLabel(Toast.Subtitle, ToastModule.SubtitleSize, Enum.FontWeight.Medium, Toast.SubtitleAbove and 1 or 2)
	end

	local IconLabel
	if IconData then
		IconLabel = New("ImageLabel", {
			Image = IconData[1],
			ImageRectSize = IconData[2] or Vector2.new(0, 0),
			ImageRectOffset = IconData[3] or Vector2.new(0, 0),
			Size = UDim2.new(0, IconSize, 0, IconSize),
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.new(1, 1, 1),
			ImageTransparency = 1,
			ScaleType = HasAvatar and "Crop" or "Fit",
			LayoutOrder = 1,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(1, 0),
			}),
		})
	end

	local TextColumn = New("Frame", {
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 0, TextHeight),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 2),
		}),
		TitleLabel,
		SubtitleLabel,
	})

	local Layer = Creator.NewRoundFrame(999, "Squircle", {
		Name = "Layer",
		Size = UDim2.new(1, 0, 1, 0),
		ImageTransparency = 1,
	})
	local Outline = Creator.NewRoundFrame(999, "SquircleGlass", {
		Name = "Outline",
		Size = UDim2.new(1, 1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		ImageTransparency = 1,
	})
	local Scale = New("UIScale", { Scale = 1 })

	local Content = New("Frame", {
		Name = "Content",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
	}, {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, PadLeft),
			PaddingRight = UDim.new(0, PadRight),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, ToastModule.IconGap),
		}),
		IconLabel,
		TextColumn,
	})

	local Body = Creator.NewRoundFrame(999, "Squircle", {
		Name = "Body",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 0, Height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, Position == "Bottom" and 180 or -180),
		ImageTransparency = 1,
	}, {
		New("UISizeConstraint", {
			MinSize = Vector2.new(MinWidth, Height),
			MaxSize = Vector2.new(ToastModule.MaxWidth, Height),
		}),
		Scale,
		Layer,
		Outline,
		Content,
	}, true)

	-- The gap is part of the slot, so it collapses with the toast.
	ToastModule.Count = ToastModule.Count + 1
	local Slot = New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		LayoutOrder = Position == "Bottom" and ToastModule.Count or -ToastModule.Count,
		Parent = Holder,
	}, {
		New("UIPadding", {
			PaddingTop = Position == "Top" and UDim.new(0, ToastModule.Gap) or nil,
			PaddingBottom = Position == "Bottom" and UDim.new(0, ToastModule.Gap) or nil,
		}),
		Body,
	})

	Toast.UIElements = {
		Slot = Slot,
		Main = Body,
		Title = TitleLabel,
		Subtitle = SubtitleLabel,
		Icon = IconLabel,
	}

	local function Fade(base, alpha)
		return 1 - (1 - base) * alpha
	end

	local function Apply()
		if Toast.Destroyed then
			return
		end
		SetColor(Body, "ImageColor3", ThemeValue("Background"))
		Body.ImageTransparency = Fade(ThemeValue("BackgroundTransparency"), Alpha.Body)
		SetColor(Layer, "ImageColor3", ThemeValue("Layer"))
		Layer.ImageTransparency = Fade(ThemeValue("LayerTransparency"), Alpha.Body)
		SetColor(Outline, "ImageColor3", ThemeValue("Border"))
		Outline.ImageTransparency = Fade(ThemeValue("BorderTransparency"), Alpha.Body)

		SetColor(TitleLabel, "TextColor3", ThemeValue("Title"))
		TitleLabel.TextTransparency = Fade(ThemeValue("TitleTransparency"), Alpha.Title)
		if SubtitleLabel then
			SetColor(SubtitleLabel, "TextColor3", ThemeValue("Subtitle"))
			SubtitleLabel.TextTransparency = Fade(ThemeValue("SubtitleTransparency"), Alpha.Subtitle)
		end
		if IconLabel then
			if HasAvatar then
				IconLabel.ImageColor3 = Color3.new(1, 1, 1)
				local plate = ThemeValue("Title")
				IconLabel.BackgroundColor3 = typeof(plate) == "Color3" and plate or Color3.new(1, 1, 1)
				IconLabel.BackgroundTransparency = Fade(0.92, Alpha.Icon)
			else
				SetColor(IconLabel, "ImageColor3", Toast.IconColor or ThemeValue("Icon"))
			end
			IconLabel.ImageTransparency = Fade(0, Alpha.Icon)
		end
	end

	local Drivers = {}
	local function TweenAlpha(part, target, time)
		local driver = Drivers[part]
		if not driver then
			driver = Instance.new("NumberValue")
			driver.Value = Alpha[part]
			Creator.AddSignal(driver.Changed, function(value)
				Alpha[part] = value
				Apply()
			end)
			Drivers[part] = driver
		end
		Tween(driver, time, { Value = target }, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
	end

	Apply()
	local ThemeConnection = Creator:OnThemeChange(Apply)

	local Live = ToastModule.Live[Position]
	table.insert(Live, Toast)
	while #Live > ToastModule.MaxLive do
		local oldest = table.remove(Live, 1)
		if oldest and oldest ~= Toast then
			task.spawn(oldest.Close, oldest)
		end
	end

	local Hovered = false
	local Connections = {}

	local function Cleanup()
		if Toast.Destroyed then
			return
		end
		Toast.Destroyed = true
		for _, connection in next, Connections do
			connection:Disconnect()
		end
		if ThemeConnection then
			ThemeConnection.Disconnect()
		end
		for _, driver in next, Drivers do
			driver:Destroy()
		end
		Slot:Destroy()
	end

	function Toast:Close()
		if Toast.Closed then
			return
		end
		Toast.Closed = true

		local index = table.find(Live, Toast)
		if index then
			table.remove(Live, index)
		end
		if not Slot.Parent then
			return Cleanup()
		end

		TweenAlpha("Body", 0, 0.4)
		TweenAlpha("Title", 0, 0.3)
		TweenAlpha("Icon", 0, 0.3)
		TweenAlpha("Subtitle", 0, 0.3)
		Tween(Scale, 0.5, { Scale = 0.86 }, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()

		local Collapse = Tween(
			Slot,
			0.6,
			{ Size = UDim2.new(1, 0, 0, 0) },
			Enum.EasingStyle.Exponential,
			Enum.EasingDirection.Out
		)
		Collapse:Play()
		Collapse.Completed:Wait()
		Cleanup()
	end

	function Toast:SetTitle(text)
		Toast.Title = tostring(text or "")
		TitleLabel.Text = Toast.Title
	end

	function Toast:SetSubtitle(text)
		if SubtitleLabel then
			Toast.Subtitle = tostring(text or "")
			SubtitleLabel.Text = Toast.Subtitle
		end
	end

	function Toast:SetIcon(icon)
		local data = ResolveIcon(icon)
		if IconLabel and data and not HasAvatar then
			IconLabel.Image = data[1]
			IconLabel.ImageRectSize = data[2] or Vector2.new(0, 0)
			IconLabel.ImageRectOffset = data[3] or Vector2.new(0, 0)
		end
	end

	table.insert(
		Connections,
		Creator.AddSignal(Body.MouseEnter, function()
			Hovered = true
		end)
	)
	table.insert(
		Connections,
		Creator.AddSignal(Body.MouseLeave, function()
			Hovered = false
		end)
	)
	table.insert(
		Connections,
		Creator.AddSignal(Body.MouseButton1Click, function()
			if Toast.Closed then
				return
			end
			if Toast.Callback then
				task.spawn(Creator.SafeCallback, Toast.Callback)
			end
			Toast:Close()
		end)
	)

	task.spawn(function()
		Tween(
			Slot,
			0.6,
			{ Size = UDim2.new(1, 0, 0, Height + ToastModule.Gap) },
			Enum.EasingStyle.Exponential,
			Enum.EasingDirection.Out
		):Play()
		Tween(
			Body,
			0.6,
			{ Position = UDim2.new(0.5, 0, 0.5, 0) },
			Enum.EasingStyle.Exponential,
			Enum.EasingDirection.Out
		):Play()
		TweenAlpha("Body", 1, 0.4)
		TweenAlpha("Title", 1, 0.3)

		task.wait(0.05)
		if Toast.Closed then
			return
		end
		TweenAlpha("Icon", 1, 0.3)

		task.wait(0.05)
		if Toast.Closed then
			return
		end
		TweenAlpha("Subtitle", 1, 0.3)

		if not Toast.Duration or Toast.Duration <= 0 then
			return
		end

		local elapsed = 0
		while elapsed < Toast.Duration and not Toast.Closed and Slot.Parent do
			local dt = RunService.Heartbeat:Wait()
			if not Hovered then
				elapsed = elapsed + dt
			end
		end
		Toast:Close()
	end)

	return Toast
end

return ToastModule
