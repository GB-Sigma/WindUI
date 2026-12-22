# Additions to WindUI

Everything the original WindUI has works the same. These are the features added by this fork.

## Toast

```lua
local toast = WindUI:Toast({
    Title = "Saved",
    Subtitle = "Config written",
    Icon = "check",         -- icon name, "rbxassetid://..." or asset id
    IconColor = "Green",    -- color name, "#hex" or Color3
    Avatar = 1,             -- user id, replaces Icon
    SubtitleAbove = false,
    Position = "Top",       -- "Top" | "Bottom"
    Duration = 4,           -- false = until clicked; default depends on the text length
    MinWidth = 120,
    Callback = function() end,
})

toast:SetTitle("Done")
toast:SetSubtitle("100%")
toast:SetIcon("x")
toast:Close()
```

Hovering pauses the timer, clicking closes it, and at most 6 stay on screen per position.

Theme keys: `Toast`, `ToastTransparency`, `Toast2`, `Toast2Transparency`, `ToastBorder`, `ToastBorderTransparency`, `ToastTitle`, `ToastTitleTransparency`, `ToastSubtitle`, `ToastSubtitleTransparency`, `ToastIcon`. Missing keys use the `Notification` ones.

## PrioritySection

A list ordered by numeric priority, highest first. Rows can be dragged or given a number.

```lua
local tasks = Tab:PrioritySection({
    Title = "Tasks",
    Desc = "Drag or type a priority",
    Opened = true,
    SearchBarEnabled = true,
    Items = {
        { Id = "deploy", Title = "Deploy", Priority = 100 },
        { Id = "docs", Title = "Write docs", Desc = "README", Priority = 10 },
        "Backlog",
    },
    Min = 0,
    Max = 9999,
    Toast = true,
    ToastTitle = "Priority changed",
    ToastIcon = "arrow-up-down",
    ToastDuration = 3,
    ToastPosition = "Top",
    Callback = function(items) end,
    OnPriorityChanged = function(item, old, new, source) end, -- "input" | "drag" | "api"
})
```

- Setting a value another item has swaps the two. `0` can be shared.
- Dragging hands the same values out again in the new order.

Methods: `SetPriority(id, value)`, `GetPriority(id)`, `GetItems()`, `AddItem(item)`, `RemoveItem(id)`, `SetToast(bool)`, `SetSearchBarEnabled(bool)`, `Open()`, `Close()`, `IsOpened()`, `SetTitle(text)`, `SetDesc(text)`, `Highlight()`, `Lock()`, `Unlock()`, `Destroy()`.

## Configuration

```lua
local Window = WindUI:CreateWindow({
    Title = "My Hub",
    Folder = "MyHub",
    Configuration = {
        AutoSave = true,
        AutoLoad = true,
        FileName = "Main",
        CustomFolder = nil,
    },
})

Window:ConfigPanel(Tab)
```

Elements are saved by `Flag`, which defaults to their `Title`. Use `ForgetState = true` to leave one out. Files are stored in `WindUI/<Folder>/config/`.

- `Window:Save(name)`, `Window:Load(name)`, `Window:DeleteConfig(name)`, `Window:ListConfigs()`
- `Window.Flags.MyFlag` reads or sets a value
- `Window:GetGhostFlags(name)`, `Window:RemoveGhostFlag(name, dryRun)` for saved flags without an element

`ConfigManager:CreateConfig()` still works.

## Input

`Numeric = true` only accepts numbers. `Value` is still a string.
