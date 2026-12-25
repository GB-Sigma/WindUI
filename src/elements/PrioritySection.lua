local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local CreateInput = require("../components/ui/Input").New

local Element = {}

local LAYOUT_TIME = 0.32
local DROP_TIME = 0.26
local AUTOSCROLL_EDGE = 48 -- px from the scroller edge where auto-scroll starts while dragging
local AUTOSCROLL_SPEED = 520 -- px per second at the very edge
local SEARCH_HEIGHT = 36
local SHARED_VALUE = 0 -- the only priority several items may have at once

local function EscapeRichText(text)
	return (
		tostring(text or "")
			:gsub("&", "&amp;")
			:gsub("<", "&lt;")
			:gsub(">", "&gt;")
			:gsub('"', "&quot;")
	)
end

local function IsPointerInput(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Element:New(Config)
	local PrioritySection = {
		__type = "PrioritySection",
		Title = Config.Title or "Priorities",
		Desc = Config.Desc or nil,
		Opened = Config.Opened ~= false,
		SearchBarEnabled = Config.SearchBarEnabled ~= false,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Min = math.floor(tonumber(Config.Min) or 0),
		Max = math.floor(tonumber(Config.Max) or 9999),
		Toast = Config.Toast ~= false,
		ToastTitle = Config.ToastTitle or "Priority changed",
		ToastIcon = Config.ToastIcon or "arrow-up-down",
		ToastDuration = Config.ToastDuration or 3,
		ToastPosition = Config.ToastPosition or "Top",
		Callback = Config.Callback or function() end,
		OnPriorityChanged = Config.OnPriorityChanged,
		Items = {},
		Value = {},
		UIElements = {},

		ItemGap = Config.ItemGap or 6,
		InputWidth = Config.InputWidth or 56,
		GripWidth = 40,
	}

	if PrioritySection.Min > PrioritySection.Max then
		PrioritySection.Min, PrioritySection.Max = PrioritySection.Max, PrioritySection.Min
	end

	local Window = Config.Window
	local WindUI = Config.WindUI

	local ById = {}
	local Drag = nil
	local Query = ""
	local CurInput = WindUI.GenerateGUID()

	local HasDesc = false
	for _, itemConfig in next, Config.Items or {} do
		if typeof(itemConfig) == "table" and itemConfig.Desc and itemConfig.Desc ~= "" then
			HasDesc = true
			break
		end
	end
	local RowHeight = Config.ItemHeight or ((HasDesc and 56 or 44) + (Window.NewElements and 4 or 0))
	local RowRadius = math.max((Window.ElementConfig.UICorner or 12) - 4, 6)
	local Pitch = RowHeight + PrioritySection.ItemGap

	local UIScaleValue = Config.UIScale or 1
	local BasePadding = Window.ElementConfig.UIPadding or 10
	local Pad = BasePadding + (Window.NewElements and BasePadding / 2 or 0)
	local Corner = Window.ElementConfig.UICorner or 12

	local function CardText(text, isDesc)
		return New("TextLabel", {
			BackgroundTransparency = 1,
			Text = text or "",
			TextSize = isDesc and (Config.DescTextSize or 15) or (Config.TextSize or 17),
			TextXAlignment = "Left",
			TextWrapped = true,
			TextTransparency = isDesc and 0.3 or 0,
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = isDesc and 2 or 1,
			FontFace = Font.new(Creator.Font, isDesc and Enum.FontWeight.Medium or Enum.FontWeight.SemiBold),
			ThemeTag = {
				TextColor3 = isDesc and "ElementDesc" or "ElementTitle",
			},
		})
	end

	local TitleLabel = CardText(PrioritySection.Title, false)
	local DescLabel = CardText(PrioritySection.Desc, true)
	DescLabel.Visible = PrioritySection.Desc ~= nil and PrioritySection.Desc ~= ""

	local HeaderIcon
	if Config.Icon then
		HeaderIcon = Creator.Image(
			Config.Icon,
			Config.Icon .. ":" .. PrioritySection.Title,
			0,
			Window.Folder,
			"PrioritySection",
			true,
			Config.IconThemed
		)
		HeaderIcon.Size = UDim2.new(0, 22, 0, 22)
		HeaderIcon.AnchorPoint = Vector2.new(0, 0.5)
		HeaderIcon.Position = UDim2.new(0, 0, 0.5, 0)
	end

	local ChevronData = Creator.Icon("chevron-down")
	local Chevron = New("ImageLabel", {
		Name = "Chevron",
		Size = UDim2.new(0, 20, 0, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		Image = ChevronData and ChevronData[1],
		ImageRectSize = ChevronData and ChevronData[2] and ChevronData[2].ImageRectSize,
		ImageRectOffset = ChevronData and ChevronData[2] and ChevronData[2].ImageRectPosition,
		ImageTransparency = 0.3,
		ThemeTag = {
			ImageColor3 = "Icon",
		},
	})

	local IconOffset = HeaderIcon and 32 or 0
	local TextColumn = New("Frame", {
		Name = "Text",
		BackgroundTransparency = 1,
		AutomaticSize = "Y",
		Position = UDim2.new(0, IconOffset, 0, 0),
		Size = UDim2.new(1, -IconOffset - 30, 0, 0),
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
		TitleLabel,
		DescLabel,
	})

	local Top = New("TextButton", {
		Name = "Top",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AutomaticSize = "Y",
		Size = UDim2.new(1, 0, 0, 0),
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, Pad),
			PaddingBottom = UDim.new(0, Pad),
			PaddingLeft = UDim.new(0, Pad),
			PaddingRight = UDim.new(0, Pad),
		}),
		New("Frame", {
			Name = "Row",
			BackgroundTransparency = 1,
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
		}, {
			HeaderIcon,
			TextColumn,
			Chevron,
		}),
	})

	local Content = New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		AutomaticSize = "Y",
		Size = UDim2.new(1, 0, 0, 0),
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, Pad),
			PaddingLeft = UDim.new(0, Pad),
			PaddingRight = UDim.new(0, Pad),
			PaddingBottom = UDim.new(0, Pad),
		}),
	})

	local Separator = New("Frame", {
		Name = "Separator",
		BorderSizePixel = 0,
		BackgroundTransparency = 0.92,
		Size = UDim2.new(1, -Pad * 2, 0, 1),
		Position = UDim2.new(0, Pad, 0, 0),
		Visible = false,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	})

	local Outline = New("Frame", {
		Name = "Outline",
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Size = UDim2.new(1, 0, 1, 0),
	}, {
		Top,
		Separator,
		Content,
	})

	local Main, MainShape = Creator.NewRoundFrame(Corner, "Squircle", {
		Name = "PrioritySection",
		Size = UDim2.new(1, 0, 0, 0),
		ImageTransparency = not Window.NewElements and 0.93 or nil,
		ThemeTag = {
			ImageColor3 = Window.NewElements and "ElementBackground" or "Text",
			ImageTransparency = Window.NewElements and "ElementBackgroundTransparency" or nil,
		},
		Parent = Config.Parent,
	}, {
		Outline,
	})

	local Section = { Opened = PrioritySection.Opened }
	PrioritySection.Section = Section
	PrioritySection.ElementFrame = Main
	PrioritySection.UIElements.Main = Main
	PrioritySection.UIElements.Header = Top

	-- AbsoluteSize signals fire after the size changed; the layout signal is one step early.
	local SizeTween
	local function Fit(animate)
		local topHeight = Top.AbsoluteSize.Y / UIScaleValue
		Separator.Position = UDim2.new(0, Pad, 0, topHeight)
		Content.Position = UDim2.new(0, 0, 0, topHeight)
		local height = topHeight + (Section.Opened and Content.AbsoluteSize.Y / UIScaleValue or 0)
		local target = UDim2.new(1, 0, 0, math.ceil(height))
		if SizeTween then
			SizeTween:Cancel()
			SizeTween = nil
		end
		if animate then
			SizeTween = Tween(Main, 0.3, { Size = target }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			local Completed
			Completed = Creator.AddSignal(SizeTween.Completed, function(state)
				Completed:Disconnect()
				if state == Enum.PlaybackState.Completed then
					SizeTween = nil
				end
			end)
			SizeTween:Play()
			Tween(Chevron, 0.2, { Rotation = Section.Opened and 180 or 0 }, Enum.EasingStyle.Quint):Play()
		else
			if Main.Size ~= target then
				Main.Size = target
			end
			Chevron.Rotation = Section.Opened and 180 or 0
		end
		Separator.Visible = Section.Opened
	end

	function Section:Open()
		Section.Opened = true
		Fit(true)
	end
	function Section:Close()
		Section.Opened = false
		Fit(true)
	end
	function Section:SetTitle(text)
		TitleLabel.Text = tostring(text or "")
	end
	function Section:SetDesc(text)
		DescLabel.Text = tostring(text or "")
		DescLabel.Visible = text ~= nil and text ~= ""
	end
	function Section:Destroy()
		Main:Destroy()
	end

	function PrioritySection.UpdateShape(Tab)
		if not Window.NewElements or not MainShape or not Main.Parent then
			return
		end
		local parentType = Config.ParentTable and Config.ParentTable.__type
		local shape = Creator:GetElementPosition(
			Tab.Elements,
			PrioritySection.Index,
			parentType == "HStack" or parentType == "Group"
		)
		if shape then
			MainShape:SetType(shape)
		end
	end

	local LastTopY, LastContentY
	Creator.AddSignal(Top:GetPropertyChangedSignal("AbsoluteSize"), function()
		local y = Top.AbsoluteSize.Y
		if y ~= LastTopY then
			LastTopY = y
			Fit(SizeTween ~= nil)
		end
	end)
	Creator.AddSignal(Content:GetPropertyChangedSignal("AbsoluteSize"), function()
		local y = Content.AbsoluteSize.Y
		if y ~= LastContentY then
			LastContentY = y
			if Section.Opened then
				Fit(SizeTween ~= nil)
			end
		end
	end)
	Creator.AddSignal(Top.MouseButton1Click, function()
		if Section.Opened then
			Section:Close()
		else
			Section:Open()
		end
	end)
	Creator.AddSignal(Top.MouseEnter, function()
		Tween(Chevron, 0.12, { ImageTransparency = 0 }):Play()
	end)
	Creator.AddSignal(Top.MouseLeave, function()
		Tween(Chevron, 0.12, { ImageTransparency = 0.3 }):Play()
	end)
	task.defer(Fit, false)

	local Body = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Parent = Content,
	})

	local Stack = New("Frame", {
		Name = "Stack",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Parent = Body,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 8),
		}),
	})

	local ListFrame = New("Frame", {
		Name = "PriorityList",
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = Stack,
	})
	PrioritySection.UIElements.List = ListFrame

	local EmptyLabel = New("TextLabel", {
		Name = "NoResults",
		Text = "No results",
		TextSize = 15,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		BackgroundTransparency = 1,
		TextTransparency = 0.4,
		Size = UDim2.new(1, 0, 0, 28),
		Visible = false,
		LayoutOrder = 2,
		ThemeTag = {
			TextColor3 = "PrioritySectionDesc",
		},
		Parent = Stack,
	})
	PrioritySection.UIElements.EmptyLabel = EmptyLabel

	local DropIndicator = Creator.NewRoundFrame(RowRadius, "Squircle", {
		Name = "DropIndicator",
		Size = UDim2.new(1, 0, 0, RowHeight),
		ImageTransparency = 0.88,
		Visible = false,
		ZIndex = 0,
		ThemeTag = {
			ImageColor3 = "PrioritySectionDropIndicator",
		},
		Parent = ListFrame,
	}, {
		Creator.NewRoundFrame(RowRadius, "SquircleOutline", {
			Size = UDim2.new(1, 0, 1, 0),
			ImageTransparency = 0.45,
			ThemeTag = {
				ImageColor3 = "PrioritySectionDropIndicator",
			},
		}),
	})
	PrioritySection.UIElements.DropIndicator = DropIndicator

	local LockedIcon = Creator.Image("lock", "lock", 0, Window.Folder, "Lock", false)
	LockedIcon.Size = UDim2.new(0, 20, 0, 20)
	LockedIcon.ImageLabel.ImageColor3 = Color3.new(1, 1, 1)
	LockedIcon.ImageLabel.ImageTransparency = 0.4

	local LockedLabel = New("TextLabel", {
		Text = "Locked",
		TextSize = 18,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		AutomaticSize = "XY",
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		TextTransparency = 0.05,
	})

	local LockedOverlay = Creator.NewRoundFrame(RowRadius, "Squircle", {
		Name = "Locked",
		Size = UDim2.new(1, 0, 1, 0),
		ImageTransparency = 0.25,
		ImageColor3 = Color3.new(0, 0, 0),
		Visible = false,
		Active = false,
		ZIndex = 50,
		Parent = Body,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			Padding = UDim.new(0, 8),
		}),
		LockedIcon,
		LockedLabel,
	})
	PrioritySection.UIElements.LockedOverlay = LockedOverlay

	local function ClampPriority(value)
		value = tonumber(value)
		if value == nil or value ~= value then
			return nil
		end
		if value == math.huge or value == -math.huge then
			value = value > 0 and PrioritySection.Max or PrioritySection.Min
		end
		return math.clamp(math.floor(value + 0.5), PrioritySection.Min, PrioritySection.Max)
	end

	local function HolderOf(value, except)
		for _, other in ipairs(PrioritySection.Items) do
			if other ~= except and other.Priority == value then
				return other
			end
		end
		return nil
	end

	local Reserved = {}

	local function IsFree(value)
		return value == SHARED_VALUE or (not HolderOf(value) and not Reserved[value])
	end

	local function FreePriority(value)
		if value == SHARED_VALUE or not HolderOf(value) then
			return value
		end
		for candidate = value - 1, PrioritySection.Min, -1 do
			if IsFree(candidate) then
				return candidate
			end
		end
		for candidate = value + 1, PrioritySection.Max do
			if IsFree(candidate) then
				return candidate
			end
		end
		return value
	end

	local function ListHeight(count)
		return count > 0 and (count * RowHeight + (count - 1) * PrioritySection.ItemGap) or 0
	end

	local function SlotY(index)
		return (index - 1) * Pitch
	end

	local function Snapshot(item)
		return {
			Id = item.Id,
			Title = item.Title,
			Desc = item.Desc,
			Priority = item.Priority,
		}
	end

	function PrioritySection:GetItems()
		local result = {}
		for i, item in ipairs(PrioritySection.Items) do
			result[i] = Snapshot(item)
		end
		return result
	end

	local function OrderSignature()
		local parts = {}
		for i, item in ipairs(PrioritySection.Items) do
			parts[i] = item.Id .. "=" .. tostring(item.Priority)
		end
		return table.concat(parts, "\0")
	end

	local function SortItems()
		table.sort(PrioritySection.Items, function(a, b)
			if a.Priority ~= b.Priority then
				return a.Priority > b.Priority
			end
			return a.Order < b.Order
		end)
		for i, item in ipairs(PrioritySection.Items) do
			item.Order = i
		end
	end

	local function Matches(item)
		if Query == "" then
			return true
		end
		local text = string.lower(item.Title .. "\n" .. (item.Desc and tostring(item.Desc) or ""))
		return string.find(text, Query, 1, true) ~= nil
	end

	local function VisibleItems()
		local list = {}
		for _, item in ipairs(PrioritySection.Items) do
			if Matches(item) then
				table.insert(list, item)
			end
		end
		return list
	end

	local function DisplayList()
		local visible = VisibleItems()
		if not Drag then
			return visible
		end
		local list = {}
		for _, item in ipairs(visible) do
			if item ~= Drag.Item then
				table.insert(list, item)
			end
		end
		table.insert(list, math.clamp(Drag.Target, 1, #list + 1), Drag.Item)
		return list
	end

	local function MoveRow(item, y, animate)
		if item.PositionTween then
			item.PositionTween:Cancel()
			item.PositionTween = nil
		end
		local target = UDim2.new(0, 0, 0, y)
		if animate then
			item.PositionTween = Tween(item.Row, LAYOUT_TIME, { Position = target }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			item.PositionTween:Play()
		else
			item.Row.Position = target
		end
	end

	local HeightTween
	local function Layout(animate)
		local list = DisplayList()
		local slot = {}
		for i, item in ipairs(list) do
			slot[item] = i
		end

		for _, item in ipairs(PrioritySection.Items) do
			local index = slot[item]
			local wasVisible = item.Row.Visible
			item.Row.Visible = index ~= nil
			if index and (not Drag or item ~= Drag.Item) then
				MoveRow(item, SlotY(index), animate and wasVisible)
			end
		end

		EmptyLabel.Visible = Query ~= "" and #list == 0

		if Drag then
			local y = UDim2.new(0, 0, 0, SlotY(Drag.Target))
			if DropIndicator.Visible then
				Tween(DropIndicator, 0.18, { Position = y }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				DropIndicator.Position = y
				DropIndicator.Visible = true
			end
		else
			DropIndicator.Visible = false
		end

		local height = UDim2.new(1, 0, 0, ListHeight(#list))
		if HeightTween then
			HeightTween:Cancel()
			HeightTween = nil
		end
		if animate then
			HeightTween = Tween(ListFrame, LAYOUT_TIME, { Size = height }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			HeightTween:Play()
		else
			ListFrame.Size = height
		end
	end

	local function Emit()
		PrioritySection.Value = PrioritySection:GetItems()
		Creator.SafeCallback(PrioritySection.Callback, PrioritySection:GetItems())
	end

	local function ShowToast(changes, mainItem)
		if not PrioritySection.Toast or #changes == 0 then
			return
		end
		local shown = changes[1]
		for _, change in ipairs(changes) do
			if change.Item == mainItem then
				shown = change
				break
			end
		end
		WindUI:Toast({
			Title = PrioritySection.ToastTitle,
			Subtitle = EscapeRichText(shown.Item.Title) .. ": " .. tostring(shown.Old) .. " → " .. tostring(shown.New),
			Icon = PrioritySection.ToastIcon,
			Duration = PrioritySection.ToastDuration,
			Position = PrioritySection.ToastPosition,
		})
	end

	local function ApplyPriority(item, value, source, changes)
		local old = item.Priority
		item.Priority = value
		item.Box.Text = tostring(value)
		if old == value then
			return nil
		end
		local change = { Item = item, Old = old, New = value }
		if changes then
			table.insert(changes, change)
		end
		if source ~= "config" and PrioritySection.OnPriorityChanged then
			Creator.SafeCallback(PrioritySection.OnPriorityChanged, Snapshot(item), old, value, source)
		end
		return change
	end

	local function Commit(item, value, source)
		local before = OrderSignature()
		local clamped = ClampPriority(value)
		if clamped == nil then
			item.Box.Text = tostring(item.Priority)
			return false
		end
		local old = item.Priority
		if clamped == old then
			item.Box.Text = tostring(old)
			return false
		end

		-- Several items can only share a value at creation time; swap with the closest one.
		local holder, holderDistance
		if clamped ~= SHARED_VALUE then
			local index = table.find(PrioritySection.Items, item) or 0
			for i, other in ipairs(PrioritySection.Items) do
				if other ~= item and other.Priority == clamped then
					local distance = math.abs(i - index)
					if not holderDistance or distance < holderDistance then
						holder, holderDistance = other, distance
					end
				end
			end
		end

		local changes = {}
		ApplyPriority(item, clamped, source, changes)
		if holder then
			item.Order, holder.Order = holder.Order, item.Order -- take each other's place among ties too
			ApplyPriority(holder, old, source, changes)
		end
		ShowToast(changes, item)

		if not Drag then
			SortItems()
			Layout(true)
		end
		if OrderSignature() ~= before then
			Emit()
		end
		return true
	end

	local ScrollingFrame = Config.Tab and Config.Tab.UIElements and Config.Tab.UIElements.ContainerFrame

	local function SetLifted(item, lifted)
		item.Row.ZIndex = lifted and 10 or 1
		Tween(item.Scale, 0.2, { Scale = lifted and 1.02 or 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(item.Outline, 0.2, { ImageTransparency = lifted and 0.35 or 1 }):Play()
		Tween(item.GripIcon, 0.2, { ImageTransparency = lifted and 0 or 0.35 }):Play()
	end

	local function DisconnectDrag()
		if not Drag then
			return
		end
		for _, connection in next, Drag.Connections do
			connection:Disconnect()
		end
		if ScrollingFrame then
			ScrollingFrame.ScrollingEnabled = Drag.ScrollingWasEnabled
		end
		if WindUI.CurrentInput == CurInput then
			WindUI.CurrentInput = nil
		end
	end

	local function UpdateDrag(dt)
		if not Drag then
			return
		end
		local item = Drag.Item

		if ScrollingFrame and dt then
			local rowCenter = item.Row.AbsolutePosition.Y + item.Row.AbsoluteSize.Y / 2
			local top = ScrollingFrame.AbsolutePosition.Y
			local bottom = top + ScrollingFrame.AbsoluteSize.Y
			local step = 0
			if rowCenter < top + AUTOSCROLL_EDGE then
				step = -math.clamp((top + AUTOSCROLL_EDGE - rowCenter) / AUTOSCROLL_EDGE, 0, 1)
			elseif rowCenter > bottom - AUTOSCROLL_EDGE then
				step = math.clamp((rowCenter - (bottom - AUTOSCROLL_EDGE)) / AUTOSCROLL_EDGE, 0, 1)
			end
			if step ~= 0 then
				local canvas = ScrollingFrame.CanvasPosition
				ScrollingFrame.CanvasPosition =
					Vector2.new(canvas.X, math.max(0, canvas.Y + step * AUTOSCROLL_SPEED * dt))
			end
		end

		-- Only screen-space deltas are used, so GUI insets and UIScale don't matter.
		local desiredAbsY = Drag.RowStartAbsY + (Drag.Pointer.Y - Drag.PointerStart.Y)
		local localY = (desiredAbsY - ListFrame.AbsolutePosition.Y) / Drag.Scale
		localY = math.clamp(localY, 0, SlotY(Drag.Count))
		item.Row.Position = UDim2.new(0, 0, 0, localY)

		local target = math.clamp(math.floor((localY + RowHeight / 2) / Pitch) + 1, 1, Drag.Count)
		if target ~= Drag.Target then
			Drag.Target = target
			Layout(true)
		end
	end

	local function EndDrag(cancelled)
		if not Drag then
			return
		end
		local state = Drag
		DisconnectDrag()

		local item = state.Item
		local list = DisplayList()
		local target = state.Target
		Drag = nil

		local before = state.Signature
		local changes = {}

		if not cancelled and target ~= state.StartIndex then
			-- Values belong to positions: hand them out again, highest first, in the new order.
			local values, orders = {}, {}
			for i, listItem in ipairs(list) do
				values[i] = listItem.Priority
				orders[i] = listItem.Order
			end
			table.sort(values, function(a, b)
				return a > b
			end)
			table.sort(orders)

			for i, listItem in ipairs(list) do
				listItem.Order = orders[i]
				ApplyPriority(listItem, values[i], "drag", changes)
			end
			ShowToast(changes, item)
		end

		SortItems()
		SetLifted(item, false)
		Layout(true)

		local visible = VisibleItems()
		local finalIndex = table.find(visible, item) or target
		if item.PositionTween then
			item.PositionTween:Cancel()
		end
		item.PositionTween = Tween(
			item.Row,
			DROP_TIME,
			{ Position = UDim2.new(0, 0, 0, SlotY(finalIndex)) },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		)
		item.PositionTween:Play()

		if #changes > 0 or OrderSignature() ~= before then
			Emit()
		end
	end

	local function StartDrag(item, input)
		if Drag or PrioritySection.Locked or not Section.Opened then
			return
		end
		if WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
			return
		end

		for _, other in ipairs(PrioritySection.Items) do
			if other.Box:IsFocused() then
				other.Box:ReleaseFocus()
			end
		end

		local visible = VisibleItems()
		local index = table.find(visible, item)
		if not index or #visible < 2 then
			return
		end
		WindUI.CurrentInput = CurInput

		if item.PositionTween then
			item.PositionTween:Cancel()
			item.PositionTween = nil
		end
		item.Row.Position = UDim2.new(0, 0, 0, SlotY(index))

		local scale = (item.Row.AbsoluteSize.Y > 0) and (item.Row.AbsoluteSize.Y / RowHeight) or 1

		Drag = {
			Item = item,
			Input = input,
			StartIndex = index,
			Target = index,
			Count = #visible,
			PointerStart = Vector2.new(input.Position.X, input.Position.Y),
			Pointer = Vector2.new(input.Position.X, input.Position.Y),
			RowStartAbsY = item.Row.AbsolutePosition.Y,
			Scale = scale,
			Signature = OrderSignature(),
			ScrollingWasEnabled = ScrollingFrame and ScrollingFrame.ScrollingEnabled,
			Connections = {},
		}

		if ScrollingFrame then
			ScrollingFrame.ScrollingEnabled = false -- the page must not scroll under the finger
		end

		SetLifted(item, true)
		Layout(true)

		local isTouch = input.UserInputType == Enum.UserInputType.Touch

		table.insert(
			Drag.Connections,
			Creator.AddSignal(UserInputService.InputChanged, function(changed)
				if not Drag then
					return
				end
				if isTouch then
					if changed == Drag.Input then
						Drag.Pointer = Vector2.new(changed.Position.X, changed.Position.Y)
					end
				elseif changed.UserInputType == Enum.UserInputType.MouseMovement then
					Drag.Pointer = Vector2.new(changed.Position.X, changed.Position.Y)
				end
			end)
		)
		table.insert(
			Drag.Connections,
			Creator.AddSignal(UserInputService.InputEnded, function(ended)
				if not Drag then
					return
				end
				if
					ended == Drag.Input
					or (not isTouch and ended.UserInputType == Enum.UserInputType.MouseButton1)
				then
					EndDrag(false)
				end
			end)
		)
		table.insert(Drag.Connections, Creator.AddSignal(RunService.RenderStepped, UpdateDrag))
	end

	Creator.AddSignal(Top.MouseButton1Click, function()
		EndDrag(true)
	end)

	local function SetQuery(text)
		local query = string.lower(tostring(text or ""))
		if query == Query then
			return
		end
		EndDrag(true)
		Query = query
		Layout(true)
	end

	local SearchBar
	local function EnsureSearchBar()
		if SearchBar then
			return
		end
		SearchBar = CreateInput("Search...", "search", Stack, nil, function(text)
			SetQuery(text)
		end, true)
		SearchBar.Name = "SearchBar"
		SearchBar.Size = UDim2.new(1, 0, 0, SEARCH_HEIGHT)
		SearchBar.LayoutOrder = 1
		PrioritySection.UIElements.SearchBar = SearchBar
	end

	function PrioritySection:SetSearchBarEnabled(value)
		PrioritySection.SearchBarEnabled = value == true
		if PrioritySection.SearchBarEnabled then
			EnsureSearchBar()
			SearchBar.Visible = true
		elseif SearchBar then
			SearchBar.Visible = false
			SearchBar.Frame.Frame.TextBox.Text = ""
			SetQuery("")
		end
	end

	local function UniqueId(id)
		id = tostring(id)
		if not ById[id] then
			return id
		end
		local n = 2
		while ById[id .. "_" .. n] do
			n = n + 1
		end
		warn("[ WindUI ] PrioritySection: duplicate item Id '" .. id .. "', using '" .. id .. "_" .. n .. "'")
		return id .. "_" .. n
	end

	local function CreateRow(itemConfig)
		if typeof(itemConfig) == "string" then
			itemConfig = { Title = itemConfig }
		end
		local title = tostring(itemConfig.Title or itemConfig.Id or ("Item " .. (#PrioritySection.Items + 1)))

		local requested = ClampPriority(itemConfig.Priority) or math.clamp(SHARED_VALUE, PrioritySection.Min, PrioritySection.Max)
		local priority = FreePriority(requested)
		if priority ~= requested then
			warn(
				"[ WindUI ] PrioritySection: priority "
					.. requested
					.. " of '"
					.. title
					.. "' is already used (only "
					.. SHARED_VALUE
					.. " can be shared), using "
					.. priority
			)
		end

		local item = {
			Id = UniqueId(itemConfig.Id or title),
			Title = title,
			Desc = itemConfig.Desc,
			Priority = priority,
			Order = #PrioritySection.Items + 1,
		}

		local GripIconData = Creator.Icon("grip-vertical")
		item.GripIcon = New("ImageLabel", {
			Image = GripIconData[1],
			ImageRectSize = GripIconData[2].ImageRectSize,
			ImageRectOffset = GripIconData[2].ImageRectPosition,
			Size = UDim2.new(0, 20, 0, 20),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundTransparency = 1,
			ImageTransparency = 0.35,
			ThemeTag = {
				ImageColor3 = "PrioritySectionGrip",
			},
		})

		local Grip = New("TextButton", {
			Name = "Grip",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, PrioritySection.GripWidth, 1, 0),
		}, {
			item.GripIcon,
		})

		local TextHolder = New("Frame", {
			Name = "Text",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, PrioritySection.GripWidth, 0, 0),
			Size = UDim2.new(1, -PrioritySection.GripWidth - PrioritySection.InputWidth - 18, 1, 0),
		}, {
			New("UIListLayout", {
				FillDirection = "Vertical",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 2),
			}),
		})

		item.TitleLabel = New("TextLabel", {
			BackgroundTransparency = 1,
			Text = item.Title,
			TextSize = 16,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			Size = UDim2.new(1, 0, 0, 18),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			ThemeTag = {
				TextColor3 = "PrioritySectionTitle",
			},
			Parent = TextHolder,
		})

		if item.Desc and item.Desc ~= "" then
			New("TextLabel", {
				BackgroundTransparency = 1,
				Text = tostring(item.Desc),
				TextSize = 14,
				TextXAlignment = "Left",
				TextTruncate = "AtEnd",
				TextTransparency = 0.4,
				Size = UDim2.new(1, 0, 0, 16),
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				ThemeTag = {
					TextColor3 = "PrioritySectionDesc",
				},
				Parent = TextHolder,
			})
		end

		item.Scale = New("UIScale", { Scale = 1 })

		item.Outline = Creator.NewRoundFrame(RowRadius, "SquircleOutline", {
			Size = UDim2.new(1, 0, 1, 0),
			ImageTransparency = 1,
			ThemeTag = {
				ImageColor3 = "PrioritySectionItemActive",
			},
		})

		item.Row = Creator.NewRoundFrame(RowRadius, "Squircle", {
			Name = "Item_" .. item.Id,
			Size = UDim2.new(1, 0, 0, RowHeight),
			ThemeTag = {
				ImageColor3 = "PrioritySectionItem",
				ImageTransparency = "PrioritySectionItemTransparency",
			},
			ZIndex = 1,
			Parent = ListFrame,
		}, {
			item.Scale,
			item.Outline,
			Grip,
			TextHolder,
		})

		local InputFrame = CreateInput(tostring(PrioritySection.Min), false, item.Row, "Input", function(text)
			if PrioritySection.Locked then
				item.Box.Text = tostring(item.Priority)
				return
			end
			Commit(item, text, "input")
		end, nil, math.max(RowRadius - 3, 6), false)
		InputFrame.Name = "PriorityInput"
		InputFrame.Size = UDim2.new(0, PrioritySection.InputWidth, 0, math.max(RowHeight - 16, 26))
		InputFrame.AnchorPoint = Vector2.new(1, 0.5)
		InputFrame.Position = UDim2.new(1, -8, 0.5, 0)

		item.Box = InputFrame.Frame.Frame.TextBox
		item.Box.TextXAlignment = Enum.TextXAlignment.Center
		item.Box.TextSize = 14
		item.Box.Text = tostring(item.Priority)

		local maxLength = math.max(#tostring(PrioritySection.Max), #tostring(PrioritySection.Min)) + 1
		Creator.AddSignal(item.Box:GetPropertyChangedSignal("Text"), function()
			local text = item.Box.Text
			local negative = PrioritySection.Min < 0 and text:sub(1, 1) == "-"
			local filtered = (negative and "-" or "") .. text:gsub("%D", "")
			filtered = filtered:sub(1, maxLength)
			if filtered ~= text then
				item.Box.Text = filtered
			end
		end)

		Creator.AddSignal(Grip.InputBegan, function(input)
			if IsPointerInput(input) then
				StartDrag(item, input)
			end
		end)
		Creator.AddSignal(Grip.MouseEnter, function()
			if not Drag then
				Tween(item.GripIcon, 0.12, { ImageTransparency = 0.1 }):Play()
			end
		end)
		Creator.AddSignal(Grip.MouseLeave, function()
			if not Drag or Drag.Item ~= item then
				Tween(item.GripIcon, 0.12, { ImageTransparency = 0.35 }):Play()
			end
		end)

		ById[item.Id] = item
		table.insert(PrioritySection.Items, item)
		return item
	end

	local function Resolve(target)
		if typeof(target) == "table" then
			target = target.Id
		end
		if typeof(target) == "number" and not ById[tostring(target)] then
			return PrioritySection.Items[target]
		end
		return ById[tostring(target)]
	end

	function PrioritySection:SetPriority(target, value)
		local item = Resolve(target)
		if not item then
			warn("[ WindUI ] PrioritySection:SetPriority: item '" .. tostring(target) .. "' not found")
			return false
		end
		return Commit(item, value, "api")
	end

	function PrioritySection:GetPriority(target)
		local item = Resolve(target)
		return item and item.Priority or nil
	end

	function PrioritySection:AddItem(itemConfig)
		EndDrag(true)
		local before = OrderSignature()
		local item = CreateRow(itemConfig)
		SortItems()
		local visible = VisibleItems()
		item.Row.Visible = table.find(visible, item) ~= nil
		item.Row.Position = UDim2.new(0, 0, 0, SlotY(table.find(visible, item) or 1))
		Layout(true)
		if OrderSignature() ~= before then
			Emit()
		end
		return Snapshot(item)
	end

	function PrioritySection:RemoveItem(target)
		local item = Resolve(target)
		if not item then
			return false
		end
		EndDrag(true)
		table.remove(PrioritySection.Items, table.find(PrioritySection.Items, item))
		ById[item.Id] = nil
		item.Row:Destroy()
		SortItems()
		Layout(true)
		Emit()
		return true
	end

	function PrioritySection:SetToast(value)
		PrioritySection.Toast = value == true
	end

	function PrioritySection:Set(values)
		if typeof(values) ~= "table" then
			return
		end
		EndDrag(true)
		local before = OrderSignature()
		local offset = #values
		for _, item in ipairs(PrioritySection.Items) do
			item.Order = item.Order + offset -- items missing from the save go after the saved ones
		end
		for index, entry in ipairs(values) do
			local item = typeof(entry) == "table" and ById[tostring(entry.Id)]
			if item then
				local priority = ClampPriority(entry.Priority)
				if priority then
					ApplyPriority(item, priority, "config")
				end
				item.Order = index
			end
		end
		SortItems()
		Layout(false)
		if OrderSignature() ~= before then
			Emit()
		end
	end

	function PrioritySection:Open()
		Section:Open()
	end

	function PrioritySection:Close()
		EndDrag(true)
		Section:Close()
	end

	function PrioritySection:IsOpened()
		return Section.Opened == true
	end

	function PrioritySection:SetTitle(title)
		PrioritySection.Title = title
		return Section:SetTitle(title)
	end

	function PrioritySection:SetDesc(desc)
		PrioritySection.Desc = desc
		return Section:SetDesc(desc)
	end

	function PrioritySection:Lock(title)
		PrioritySection.Locked = true
		EndDrag(true)
		for _, item in ipairs(PrioritySection.Items) do
			if item.Box:IsFocused() then
				item.Box:ReleaseFocus()
			end
		end
		LockedLabel.Text = title or PrioritySection.LockedTitle or "Locked"
		LockedOverlay.Visible = true
		LockedOverlay.Active = true
	end

	function PrioritySection:Unlock()
		PrioritySection.Locked = false
		LockedOverlay.Visible = false
		LockedOverlay.Active = false
	end

	local HighlightOutline = Creator.NewRoundFrame(Window.ElementConfig.UICorner, "Squircle-Outline", {
		Size = UDim2.new(1, 0, 1, 0),
		ImageTransparency = 1,
		Active = false,
		ZIndex = 60,
		ThemeTag = {
			ImageColor3 = "Text",
		},
		Parent = Main,
	})

	function PrioritySection:Highlight()
		local Gradient = New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.1, 0.9),
				NumberSequenceKeypoint.new(0.5, 0.3),
				NumberSequenceKeypoint.new(0.9, 0.9),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = Vector2.new(-1, 0),
			Parent = HighlightOutline,
		})
		HighlightOutline.ImageTransparency = 0.65
		local Sweep = Tween(Gradient, 0.75, { Offset = Vector2.new(1, 0) })
		local Completed
		Completed = Creator.AddSignal(Sweep.Completed, function()
			Completed:Disconnect()
			HighlightOutline.ImageTransparency = 1
			Gradient:Destroy()
		end)
		Sweep:Play()
	end

	function PrioritySection:Destroy()
		EndDrag(true)
		local ConfigManager = Window.ConfigManager
		if PrioritySection.Flag and ConfigManager and ConfigManager.Unregister then
			ConfigManager:Unregister(PrioritySection.Flag, PrioritySection)
		end
		Section:Destroy()

		local container = Config.ParentTable
		for _, list in next, { Window.AllElements, container and container.Elements, Config.Tab and Config.Tab.Elements } do
			local at = list and table.find(list, PrioritySection)
			if at then
				table.remove(list, at)
			end
		end
		if container and container.UpdateAllElementShapes then
			container:UpdateAllElementShapes(container)
		end
	end

	if PrioritySection.SearchBarEnabled then
		EnsureSearchBar()
	end

	for _, itemConfig in next, Config.Items or {} do
		local requested = ClampPriority(typeof(itemConfig) == "table" and itemConfig.Priority)
		if requested and requested ~= SHARED_VALUE then
			Reserved[requested] = true
		end
	end
	for _, itemConfig in next, Config.Items or {} do
		CreateRow(itemConfig)
	end
	table.clear(Reserved)
	SortItems()
	Layout(false)
	PrioritySection.Value = PrioritySection:GetItems()

	if PrioritySection.Locked then
		PrioritySection:Lock()
	end

	return PrioritySection.__type, PrioritySection
end

return Element
