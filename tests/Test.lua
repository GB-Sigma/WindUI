-- Copy dist/main.lua to the executor's workspace as "main.lua" and run this script.
-- Check results are printed to the console (F9).

local WindUI = loadstring(readfile("main.lua"))()

local RunService = game:GetService("RunService")
local LocalPlayer = game:GetService("Players").LocalPlayer

local Window = WindUI:CreateWindow({
	Title = "WindUI Test",
	Author = "v" .. tostring(WindUI.Version),
	Folder = "WindUITest",
	Icon = "flask-conical",
	NewElements = true,
	Size = UDim2.fromOffset(640, 520),
	Configuration = { AutoSave = true, AutoLoad = true, FileName = "Main" },
	OpenButton = { Title = "Open test", Enabled = true, Draggable = true, OnlyMobile = false },
})

local ToastPosition = "Top"
local function Toast(config)
	config.Position = config.Position or ToastPosition
	return WindUI:Toast(config)
end

-- Elements

local ElementsTab = Window:Tab({ Title = "Elements", Icon = "layout-grid" })

ElementsTab:Paragraph({ Title = "Paragraph", Desc = "Every element below reports through a toast." })

ElementsTab:Button({
	Title = "Button",
	Callback = function()
		Toast({ Title = "Button", Icon = "mouse-pointer-click" })
	end,
})

ElementsTab:Toggle({
	Title = "Toggle",
	Value = false,
	Callback = function(state)
		Toast({ Title = "Toggle " .. (state and "on" or "off"), IconColor = state and "Green" or nil, Icon = "toggle-right" })
	end,
})

local SliderVersion = 0
ElementsTab:Slider({
	Title = "Slider",
	Value = { Min = 0, Max = 100, Default = 50 },
	Callback = function(value)
		SliderVersion = SliderVersion + 1
		local version = SliderVersion
		task.delay(0.4, function()
			if version == SliderVersion then
				Toast({ Title = "Slider", Subtitle = tostring(value), Icon = "sliders-horizontal" })
			end
		end)
	end,
})

ElementsTab:Input({
	Title = "Input",
	Callback = function(text)
		if text ~= "" then
			Toast({ Title = "Input", Subtitle = text, Icon = "text-cursor-input" })
		end
	end,
})

ElementsTab:Input({ Title = "Numeric input", Numeric = true, Value = "10", Callback = function() end })

ElementsTab:Dropdown({
	Title = "Dropdown",
	Values = { "Apple", "Banana", "Cherry" },
	Value = "Apple",
	Callback = function(value)
		print("[Dropdown]", value)
	end,
})

ElementsTab:Dropdown({
	Title = "Dropdown (multi)",
	Values = { "Apple", "Banana", "Cherry" },
	Value = {},
	Multi = true,
	AllowNone = true,
	Callback = function(values)
		print("[Dropdown multi]", #values)
	end,
})

ElementsTab:Colorpicker({
	Title = "Colorpicker",
	Default = Color3.fromHex("#0091FF"),
	Callback = function(color)
		Toast({ Title = "Colorpicker", Subtitle = "#" .. color:ToHex(), Icon = "palette", IconColor = color })
	end,
})

ElementsTab:Keybind({
	Title = "Keybind",
	Value = "T",
	Callback = function(key)
		Toast({ Title = "Keybind", Subtitle = tostring(key), Icon = "keyboard" })
	end,
})

local Bar = ElementsTab:ProgressBar({ Title = "ProgressBar", Value = { Min = 0, Max = 100, Default = 25 } })
ElementsTab:Code({ Title = "Code", Code = 'print("Hello")' })

local Section = ElementsTab:Section({ Title = "Section", Box = true, Opened = true })
Section:Toggle({ Title = "First", ForgetState = true, Callback = function() end })
Section:PrioritySection({ Title = "Last", Items = { "One", "Two" }, SearchBarEnabled = false, ForgetState = true })

-- Toast

local ToastTab = Window:Tab({ Title = "Toast", Icon = "bell-ring" })

ToastTab:Dropdown({
	Title = "Position",
	Values = { "Top", "Bottom" },
	Value = "Top",
	ForgetState = true,
	Callback = function(value)
		ToastPosition = value
	end,
})

ToastTab:Button({
	Title = "Variants",
	Callback = function()
		Toast({ Title = "Title only" })
		task.wait(0.25)
		Toast({ Title = "Saved", Subtitle = "With subtitle and icon", Icon = "check", IconColor = "Green" })
		task.wait(0.25)
		Toast({ Title = LocalPlayer.DisplayName, Subtitle = "Signed in as", SubtitleAbove = true, Avatar = LocalPlayer.UserId })
		task.wait(0.25)
		Toast({ Title = "A title that is far too long to fit inside the toast", Subtitle = "It gets truncated", Icon = "text" })
	end,
})

ToastTab:Button({
	Title = "Spam 10",
	Desc = "Only 6 stay on screen",
	Callback = function()
		for i = 1, 10 do
			Toast({ Title = "Toast " .. i, Icon = "layers", Duration = 6 })
			task.wait(0.1)
		end
	end,
})

ToastTab:Button({
	Title = "Live update",
	Callback = function()
		local toast = Toast({ Title = "Downloading", Subtitle = "0%", Icon = "download", Duration = false })
		for progress = 10, 100, 10 do
			task.wait(0.2)
			toast:SetSubtitle(progress .. "%")
		end
		toast:SetTitle("Done")
		toast:SetIcon("check")
		task.wait(1)
		toast:Close()
	end,
})

ToastTab:Button({
	Title = "Click to run Callback",
	Callback = function()
		Toast({
			Title = "Click me",
			Icon = "mouse-pointer-click",
			Duration = false,
			Callback = function()
				Toast({ Title = "Callback ran", Icon = "check", IconColor = "Green" })
			end,
		})
	end,
})

-- PrioritySection

local PriorityTab = Window:Tab({ Title = "PrioritySection", Icon = "list-ordered" })

PriorityTab:Button({ Title = "Element above", Callback = function() end })

local Tasks = PriorityTab:PrioritySection({
	Title = "Tasks",
	Desc = "Drag the grip or type a priority",
	Items = {
		{ Id = "login", Title = "Fix login bug", Desc = "Crash on mobile", Priority = 100 },
		{ Id = "docs", Title = "Write docs", Priority = 40 },
		{ Id = "themes", Title = "Refactor themes", Priority = 30 },
		"Backlog",
	},
	Max = 999,
	OnPriorityChanged = function(item, old, new, source)
		print("[PrioritySection]", item.Title, old, "->", new, source)
	end,
})

PriorityTab:Toggle({
	Title = "Toasts",
	Value = true,
	ForgetState = true,
	Callback = function(state)
		Tasks:SetToast(state)
	end,
})

PriorityTab:Button({
	Title = "Add item",
	Callback = function()
		Tasks:AddItem({ Title = "Task " .. (#Tasks:GetItems() + 1), Priority = 50 })
	end,
})

PriorityTab:Toggle({
	Title = "Lock",
	Value = false,
	ForgetState = true,
	Callback = function(state)
		if state then
			Tasks:Lock()
		else
			Tasks:Unlock()
		end
	end,
})

-- Config

local ConfigTab = Window:Tab({ Title = "Config", Icon = "save" })
local Panel = Window:ConfigPanel(ConfigTab)

-- Theme

local ThemeTab = Window:Tab({ Title = "Theme", Icon = "paintbrush" })

local Themes = {}
for name in next, WindUI:GetThemes() do
	table.insert(Themes, name)
end
table.sort(Themes)

ThemeTab:Dropdown({
	Title = "Theme",
	Values = Themes,
	Value = WindUI:GetCurrentTheme(),
	ForgetState = true,
	Callback = function(name)
		WindUI:SetTheme(name)
	end,
})

ThemeTab:Button({
	Title = "Persistent toast",
	Desc = "Switch themes while it is open",
	Callback = function()
		Toast({ Title = "Follows the theme", Subtitle = "Click to dismiss", Icon = "sparkles", Duration = false })
	end,
})

-- Performance

local PerformanceTab = Window:Tab({ Title = "Performance", Icon = "gauge" })

local function MeasureFrames(duration)
	local count, worst, start = 0, 0, os.clock()
	while os.clock() - start < duration do
		worst = math.max(worst, RunService.RenderStepped:Wait())
		count = count + 1
	end
	return count / (os.clock() - start), worst * 1000
end

local FpsLabel = PerformanceTab:Paragraph({ Title = "FPS", Desc = "..." })

local HeavyTabs = 0
PerformanceTab:Button({
	Title = "Add a heavy tab",
	Desc = "About 90 elements. Add a few, then resize, close and open the window.",
	Callback = function()
		HeavyTabs = HeavyTabs + 1
		local tab = Window:Tab({ Title = "Heavy " .. HeavyTabs, Icon = "box" })
		for s = 1, 4 do
			local section = tab:Section({ Title = "Section " .. s, Box = true, Opened = s ~= 4 })
			for i = 1, 12 do
				section:Toggle({ Title = "Toggle " .. i, Desc = "Long enough to wrap in a narrow window", ForgetState = true, Callback = function() end })
			end
			section:Slider({ Title = "Slider", Value = { Min = 0, Max = 100, Default = 50 }, ForgetState = true, Callback = function() end })
			section:Dropdown({ Title = "Dropdown", Values = { "A", "B" }, Value = "A", ForgetState = true, Callback = function() end })
		end
		for i = 1, 30 do
			tab:Button({ Title = "Button " .. i, Callback = function() end })
		end
	end,
})

PerformanceTab:Button({
	Title = "Measure close / open",
	Callback = function()
		local _, idle = MeasureFrames(1)
		Window:Close()
		local _, close = MeasureFrames(1)
		Window:Open()
		local _, open = MeasureFrames(1)
		local text = string.format("idle %.0f ms, close %.0f ms, open %.0f ms", idle, close, open)
		print("[Worst frame]", text)
		Toast({ Title = "Worst frame", Subtitle = text, Icon = "gauge", Duration = 8 })
	end,
})

local StressValues, StressDropdowns = {}, {}
for i = 1, 12 do
	StressValues[i] = "Option " .. i
end
for i = 1, 8 do
	StressDropdowns[i] = PerformanceTab:Dropdown({
		Title = "Dropdown " .. i,
		Values = StressValues,
		Value = StressValues[1],
		ForgetState = true,
		Callback = function() end,
	})
end

PerformanceTab:Button({
	Title = "Update all dropdowns",
	Callback = function()
		local start = os.clock()
		for round = 1, 30 do
			for i, dropdown in ipairs(StressDropdowns) do
				dropdown:Select(StressValues[(round + i) % #StressValues + 1])
				dropdown:Refresh(StressValues)
			end
			task.wait()
		end
		Toast({ Title = "480 updates", Subtitle = string.format("%.2f s", os.clock() - start), Icon = "gauge" })
	end,
})

Window:SelectTab(1)

task.spawn(function()
	while not Window.Destroyed do
		local fps, worst = MeasureFrames(0.5)
		FpsLabel:SetDesc(string.format("%d fps, worst frame %.0f ms", fps, worst))
	end
end)

-- Checks

local Passed, Failed = 0, 0
local function Check(name, condition)
	if condition then
		Passed = Passed + 1
	else
		Failed = Failed + 1
		warn("[FAIL] " .. name)
	end
end

task.wait(1)

Check("ProgressBar default", Bar:Get() == 25 and Bar:GetPercentage() == 25)
Bar:Set(150)
Check("ProgressBar clamps to Max", Bar:Get() == 100)

local List = ToastTab:PrioritySection({
	Title = "Checks",
	Items = { { Id = "a", Title = "A", Priority = 4 }, { Id = "b", Title = "B", Priority = 1 } },
	Toast = false,
	ForgetState = true,
})
List:SetPriority("a", 1)
Check("PrioritySection swaps taken values", List:GetPriority("a") == 1 and List:GetPriority("b") == 4)
Check("PrioritySection sorts high to low", List:GetItems()[1].Id == "b")
local Count = #ToastTab.Elements
List:Destroy()
Check("Destroy removes one element", #ToastTab.Elements == Count - 1)

local Name = "WindUI check"
local Buttons = Panel.Buttons
Window:DeleteConfig(Name)
for _ = 1, 2 do
	Panel.Input:Set(Name)
	Buttons.Create.Callback()
	Check("ConfigPanel creates the file", table.find(Window:ListConfigs(), Name) ~= nil)
	Check("ConfigPanel selects the new config", Panel.Dropdown.Value == Name)
	Buttons.Delete.Callback()
	Check("ConfigPanel deletes the file", table.find(Window:ListConfigs(), Name) == nil)
	Check("ConfigPanel clears the deleted config", Panel.Dropdown.Value ~= Name)
end

print(string.format("[WindUI Test] %d passed, %d failed", Passed, Failed))
Toast({
	Title = Failed == 0 and "All checks passed" or Failed .. " checks failed",
	Subtitle = Passed .. " passed",
	Icon = Failed == 0 and "check" or "x",
	IconColor = Failed == 0 and "Green" or "Red",
})
