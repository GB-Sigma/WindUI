-- This Source Code Form is subject to the terms of the Mozilla Public
-- License, v. 2.0. If a copy of the MPL was not distributed with this
-- file, You can obtain one at https://mozilla.org/MPL/2.0/.
--
-- Based on the WindUI ConfigManager, Copyright (c) 2026 Footages (MIT).
-- Parts adapted from Rayfield Gen2 (persistenceConfig, persistenceWrite, flagNames),
-- Copyright (c) 2026 Corridon Capital.

local cloneref = (cloneref or clonereference or function(instance) return instance end)

local RunService = cloneref(game:GetService("RunService"))
local HttpService = cloneref(game:GetService("HttpService"))

local Window

local SAVE_DEBOUNCE = 1
local SAVE_MAX_WAIT = 4

-- Dropdown items can hold a Callback, which JSONEncode can't encode.
local function ToPlain(value, depth)
    depth = depth or 0
    local t = typeof(value)
    if t == "string" or t == "number" or t == "boolean" then
        return value
    end
    if t ~= "table" or depth > 4 then
        return nil
    end

    local out = {}
    local isArray = #value > 0
    for k, v in next, value do
        local plain = ToPlain(v, depth + 1)
        if plain ~= nil then
            if isArray and typeof(k) == "number" then
                table.insert(out, plain)
            elseif typeof(k) == "string" then
                out[k] = plain
            end
        end
    end
    return out
end

-- Maps a saved value back to the original item, so callbacks get the item from `Values`.
local function ResolveDropdownItem(element, saved)
    local title = typeof(saved) == "table" and saved.Title or saved
    for _, item in next, (element.Values or {}) do
        if typeof(item) == "table" then
            if item.Title == title then
                return item
            end
        elseif item == title then
            return item
        end
    end
    return saved
end

local function ResolveDropdownValue(element, value)
    if element.Multi and typeof(value) == "table" then
        local resolved = {}
        for _, saved in ipairs(value) do
            table.insert(resolved, ResolveDropdownItem(element, saved))
        end
        return resolved
    elseif value ~= nil then
        return ResolveDropdownItem(element, value)
    end
    return value
end

local function SanitizeName(name)
    name = tostring(name or "")
    name = name:gsub('[\\/:*?"<>|%c]', "")
    name = name:gsub("%.%.+", "")
    name = name:gsub("^%s+", "")
    name = name:gsub("%s+$", "")
    return name
end

local function HashName(name)
    local bxor = bit32 and bit32.bxor
    local hash = 2166136261
    for i = 1, #name do
        local byte = string.byte(name, i)
        if bxor then
            hash = bxor(hash, byte)
            local low = hash % 65536
            local high = (hash - low) / 65536
            hash = (((high * 16777619) % 65536) * 65536 + low * 16777619) % 4294967296
        else
            hash = (hash * 31 + byte) % 4294967296
        end
    end
    return hash
end

local function EnsureDir(dir)
    if isfolder and makefolder and not isfolder(dir) then
        makefolder(dir)
    end
end

-- Writes to a temp file first, so a crash mid-write can't lose the config.
local function AtomicWrite(dir, fullPath, contents)
    if isfile(fullPath) and readfile(fullPath) == contents then
        return
    end
    local tempPath = fullPath .. ".saving"

    EnsureDir(dir)
    writefile(tempPath, contents)

    if readfile(tempPath) ~= contents then
        error("parked copy did not write cleanly")
    end

    writefile(fullPath, contents)
    if delfile then
        pcall(delfile, tempPath)
    end
end

local function DecodeFile(fullPath)
    if not (isfile and isfile(fullPath)) then
        return nil, nil
    end

    local readOk, contents = pcall(readfile, fullPath)
    if not readOk or typeof(contents) ~= "string" then
        warn("[ WindUI.ConfigManager ] Failed to read configuration file")
        return nil, nil
    end

    local decodeOk, parsed = pcall(function()
        return HttpService:JSONDecode(contents)
    end)
    if not decodeOk or typeof(parsed) ~= "table" then
        return nil, contents
    end

    return parsed, contents
end

local function BackupPathFor(fullPath)
    local stem = fullPath:gsub("%.json$", "")
    local candidate = stem .. " (Incorrect Format).json"
    local index = 2
    while index <= 100 and isfile(candidate) do
        candidate = stem .. " (Incorrect Format " .. index .. ").json"
        index = index + 1
    end
    return candidate
end

local function GetElementValue(element)
    if element.__type == "Slider" then
        return element.Value and element.Value.Default
    elseif element.__type == "Colorpicker" then
        return element.Default
    end
    return element.Value
end

local function SetElementValue(element, value)
    if element.__type == "Dropdown" then
        element:Select(value)
    elseif element.__type == "Colorpicker" then
        element:Set(value, element.Transparency)
    else
        element:Set(value)
    end
end

local ConfigManager
ConfigManager = {
    Folder = nil,
    Path = nil,
    Configs = {},
    Parser = {
        Colorpicker = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Default:ToHex(),
                    transparency = obj.Transparency or nil,
                }
            end,
            Load = function(element, data)
                if element and element.Update then
                    local color = Color3.fromHex(data.value)
                    element:Update(color, data.transparency or nil)

                    if element.Callback then
                        local ok, err = pcall(element.Callback, color, data.transparency or nil)
                        if not ok then
                            warn("[ WindUI.ConfigManager ] Colorpicker callback error: " .. tostring(err))
                        end
                    end
                end
            end
        },
        Dropdown = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = ToPlain(obj.Value),
                }
            end,
            Load = function(element, data)
                if element and element.Select then
                    element:Select(ResolveDropdownValue(element, data.value))
                end
            end
        },
        Input = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
        Keybind = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
        PrioritySection = {
            Save = function(obj)
                local value = {}
                for i, item in ipairs(obj.Items) do
                    value[i] = { Id = item.Id, Priority = item.Priority }
                end
                return {
                    __type = obj.__type,
                    value = value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
        Slider = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value.Default,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(tonumber(data.value))
                end
            end
        },
        Toggle = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
    }
}

function ConfigManager:DeriveFlag(title)
    title = tostring(title or "")
    local flag = title:gsub("(%S+)", function(w)
        return w:sub(1, 1):upper() .. w:sub(2)
    end)
    flag = flag:gsub("[^%w]", "")

    if flag == "" and title ~= "" then
        return string.format("Flag%08x", HashName(title))
    end
    return flag
end

function ConfigManager:Unregister(flag, element)
    if not Window or not flag then
        return
    end
    if Window.PendingFlags and Window.PendingFlags[flag] == element then
        Window.PendingFlags[flag] = nil
    end
    for _, module in next, ConfigManager.Configs do
        if typeof(module) == "table" and module.Elements and module.Elements[flag] == element then
            module.Elements[flag] = nil
        end
    end
end

-- Input and Dropdown run their Callback on creation. Creating them with the saved value avoids
-- a first call with the default one. Toggle, Slider and Colorpicker don't, so Load handles them.
function ConfigManager:Seed(flag, typeName, config)
    local saved = Window and Window._loadedConfig
    local data = saved and flag and saved[flag]
    if not data or data.__type ~= typeName then
        return false
    end

    if typeName == "Input" then
        if typeof(data.value) ~= "string" and typeof(data.value) ~= "number" then
            return false
        end
        if config.OriginalValue == nil then
            config.OriginalValue = config.Value
        end
        config.Value = tostring(data.value)
    elseif typeName == "Dropdown" then
        if data.value == nil then
            return false
        end
        config.Value = ResolveDropdownValue({ Multi = config.Multi, Values = config.Values }, data.value)
    else
        return false
    end

    return true
end

-- For elements created after the config was loaded.
function ConfigManager:RestoreLate(flag, element)
    if not Window or not Window._loadedConfig or not flag then
        return
    end
    if Window._preloaded then
        return
    end
    if element.__seededPath ~= nil then
        local seededFromLoaded = element.__seededPath == Window._loadedConfigPath
        element.__seededPath = nil
        if seededFromLoaded then
            return
        end
    end
    local data = Window._loadedConfig[flag]
    local parser = data and ConfigManager.Parser[data.__type]
    if not parser or data.__type ~= element.__type then
        return
    end

    local wasLoading = Window._loading
    Window._loading = true
    local ok, err = pcall(parser.Load, element, data)
    Window._loading = wasLoading
    if not ok then
        warn("[ WindUI.ConfigManager ] Could not restore '" .. tostring(flag) .. "': " .. tostring(err))
    end
end

local lastChange = 0
local firstChange = nil

function ConfigManager:Persist(element)
    local cfg = Window and Window.Configuration
    if not cfg or not cfg.AutoSave or Window._loading or not ConfigManager.Path then
        return
    end

    lastChange = os.clock()
    if firstChange then
        return
    end
    firstChange = lastChange

    task.spawn(function()
        while true do
            local now = os.clock()
            local quietFor = now - lastChange
            if quietFor >= SAVE_DEBOUNCE or now - firstChange >= SAVE_MAX_WAIT then
                break
            end
            task.wait(math.max(SAVE_DEBOUNCE - quietFor, 0.05))
        end
        firstChange = nil
        if Window.Destroyed then
            return
        end
        local ok, err = pcall(function()
            return Window:Save()
        end)
        if not ok then
            warn("[ WindUI.ConfigManager ] AutoSave failed: " .. tostring(err))
        end
    end)
end

local function NewModule(configFilename, autoload, dir)
    if not configFilename then
        return false, "No config file is selected"
    end

    dir = dir or ConfigManager.Path

    local ConfigModule = {
        Path = dir .. configFilename .. ".json",
        Dir = dir,
        Name = configFilename,
        Elements = {},
        CustomData = {},
        AutoLoad = autoload or false,
        Version = 1.2,
    }

    function ConfigModule:SetAsCurrent()
        Window:SetCurrentConfig(ConfigModule)
    end

    function ConfigModule:Register(Name, Element)
        ConfigModule.Elements[Name] = Element
    end

    function ConfigModule:Set(key, value)
        ConfigModule.CustomData[key] = value
    end

    function ConfigModule:Get(key)
        return ConfigModule.CustomData[key]
    end

    function ConfigModule:SetAutoLoad(Value)
        ConfigModule.AutoLoad = Value
    end

    local function MergeRegistry()
        if Window.PendingFlags then
            for flag, element in next, Window.PendingFlags do
                ConfigModule:Register(flag, element)
            end
        end
    end

    function ConfigModule:Save()
        MergeRegistry()

        local saveData = {
            __version = ConfigModule.Version,
            __elements = {},
        }
        if ConfigModule.AutoLoad then
            saveData.__autoload = true
        end
        if next(ConfigModule.CustomData) ~= nil then
            saveData.__custom = ConfigModule.CustomData
        end

        for name, element in next, ConfigModule.Elements do
            if ConfigManager.Parser[element.__type] then
                local ok, result = pcall(ConfigManager.Parser[element.__type].Save, element)
                if ok then
                    saveData.__elements[tostring(name)] = result
                else
                    warn("[ WindUI.ConfigManager ] Could not save '" .. tostring(name) .. "': " .. tostring(result))
                end
            end
        end

        -- Values without an element yet are kept, but only in the file they came from.
        local loaded = Window._loadedConfig
        if loaded and Window._loadedConfigPath == ConfigModule.Path then
            for name, data in next, loaded do
                if saveData.__elements[name] == nil then
                    saveData.__elements[name] = data
                end
            end
        end

        local encodeOk, jsonData = pcall(function()
            return HttpService:JSONEncode(saveData)
        end)
        if not encodeOk then
            warn("[ WindUI.ConfigManager ] Failed to encode configuration - " .. tostring(jsonData))
            return false, "Failed to encode configuration"
        end

        if not writefile then
            return false, "writefile is not available"
        end

        local writeOk, writeErr = pcall(AtomicWrite, ConfigModule.Dir, ConfigModule.Path, jsonData)
        if not writeOk then
            warn("[ WindUI.ConfigManager ] Failed to save configuration - " .. tostring(writeErr))
            return false, "Failed to write configuration"
        end

        if Window._loadedConfigPath == nil or Window._loadedConfigPath == ConfigModule.Path then
            Window._loadedConfig = saveData.__elements
            Window._loadedConfigPath = ConfigModule.Path
        end

        return saveData
    end

    function ConfigModule:Load()
        if not (isfile and readfile) then
            return false, "File functions are not available"
        end

        local loadData, raw = DecodeFile(ConfigModule.Path)

        if not loadData and isfile(ConfigModule.Path) then
            local parked, parkedRaw = DecodeFile(ConfigModule.Path .. ".saving")
            if parked and parkedRaw then
                loadData = parked
                raw = parkedRaw
                pcall(AtomicWrite, ConfigModule.Dir, ConfigModule.Path, parkedRaw)
            end
        end

        if not loadData then
            if raw then
                warn("[ WindUI.ConfigManager ] Config has an invalid format, backing it up and resetting")
                pcall(function()
                    writefile(BackupPathFor(ConfigModule.Path), raw)
                    if delfile then
                        delfile(ConfigModule.Path)
                    end
                end)
                return false, "Failed to parse config file"
            end
            return false, "Config file does not exist"
        end

        if not loadData.__version then
            loadData = {
                __version = ConfigModule.Version,
                __elements = loadData,
                __custom = {}
            }
        end

        MergeRegistry()

        -- Callbacks fired by the load must not autosave. Loads can be nested.
        local wasLoading = Window._loading
        Window._loading = true

        local elements = loadData.__elements or {}
        for name, element in next, ConfigModule.Elements do
            local data = elements[name]
            local parser = data and ConfigManager.Parser[data.__type]
            if element.__seededPath == ConfigModule.Path then
                element.__seededPath = nil
            elseif parser and data.__type == element.__type then
                local ok, err = pcall(parser.Load, element, data)
                if not ok then
                    warn("[ WindUI.ConfigManager ] Could not load '" .. tostring(name) .. "': " .. tostring(err))
                end
            end
        end

        Window._loading = wasLoading

        Window._loadedConfig = elements
        Window._loadedConfigPath = ConfigModule.Path

        ConfigModule.CustomData = loadData.__custom or {}

        return ConfigModule.CustomData
    end

    -- Saved flags without an element. Call it after the whole UI is built.
    function ConfigModule:GetGhostFlags()
        MergeRegistry()

        local data = DecodeFile(ConfigModule.Path)
        if not data then
            return {}
        end

        local elements = data.__version and data.__elements or data
        local ghosts = {}
        for flag in next, (elements or {}) do
            if ConfigModule.Elements[flag] == nil then
                table.insert(ghosts, flag)
            end
        end

        table.sort(ghosts)
        return ghosts
    end

    function ConfigModule:RemoveGhostFlag(dryRun)
        local ghosts = ConfigModule:GetGhostFlags()
        if dryRun or #ghosts == 0 then
            return ghosts
        end

        local data = DecodeFile(ConfigModule.Path)
        if not data then
            return {}, "Config file does not exist"
        end

        local elements = data.__version and data.__elements or data
        for _, flag in ipairs(ghosts) do
            elements[flag] = nil
        end

        local encodeOk, jsonData = pcall(function()
            return HttpService:JSONEncode(data)
        end)
        if not encodeOk then
            return {}, "Failed to encode configuration"
        end

        local writeOk, writeErr = pcall(AtomicWrite, ConfigModule.Dir, ConfigModule.Path, jsonData)
        if not writeOk then
            warn("[ WindUI.ConfigManager ] Failed to remove ghost flags - " .. tostring(writeErr))
            return {}, "Failed to write configuration"
        end

        if Window._loadedConfig and Window._loadedConfigPath == ConfigModule.Path then
            for _, flag in ipairs(ghosts) do
                Window._loadedConfig[flag] = nil
            end
        end

        return ghosts
    end

    function ConfigModule:Delete()
        if not delfile then
            return false, "delfile function is not available"
        end

        if not isfile(ConfigModule.Path) then
            return false, "Config file does not exist"
        end

        local success, err = pcall(function()
            delfile(ConfigModule.Path)
            if isfile(ConfigModule.Path .. ".saving") then
                delfile(ConfigModule.Path .. ".saving")
            end
        end)

        if not success then
            return false, "Failed to delete config file: " .. tostring(err)
        end

        ConfigManager.Configs[configFilename] = nil

        if Window.CurrentConfig == ConfigModule then
            Window.CurrentConfig = nil
        end

        return true, "Config deleted successfully"
    end

    function ConfigModule:GetData()
        return {
            elements = ConfigModule.Elements,
            custom = ConfigModule.CustomData,
            autoload = ConfigModule.AutoLoad
        }
    end

    return ConfigModule
end

function ConfigManager:CreateConfig(configFilename, autoload)
    local ConfigModule, err = NewModule(configFilename, autoload)
    if not ConfigModule then
        return false, err
    end

    if isfile and isfile(ConfigModule.Path) then
        local configData = DecodeFile(ConfigModule.Path)

        if configData and configData.__autoload then
            ConfigModule.AutoLoad = true

            task.spawn(function()
                task.wait(0.5)
                local success, result = pcall(function()
                    return ConfigModule:Load()
                end)
                if success then
                    if Window.Debug then print("[ WindUI.ConfigManager ] AutoLoaded config: " .. configFilename) end
                else
                    warn("[ WindUI.ConfigManager ] Failed to AutoLoad config: " .. configFilename .. " - " .. tostring(result))
                end
            end)
        end
    end

    ConfigModule:SetAsCurrent()
    ConfigManager.Configs[configFilename] = ConfigModule
    return ConfigModule
end

function ConfigManager:Config(configFilename, autoload)
    return ConfigManager:CreateConfig(configFilename, autoload)
end

local function ConfigDir()
    local dir = ConfigManager.Path
    local cfg = Window and Window.Configuration
    if dir and cfg and cfg.CustomFolder then
        local custom = SanitizeName(cfg.CustomFolder)
        if custom ~= "" then
            dir = dir .. custom .. "/"
            EnsureDir(dir)
        end
    end
    return dir
end

local function DefaultName()
    local cfg = Window.Configuration
    local name = SanitizeName(cfg and cfg.FileName or Window.Title)
    if name == "" then
        name = SanitizeName(Window.Title)
    end
    if name == "" then
        name = "Configuration"
    end
    return name
end

local function GetModule(name)
    local dir = ConfigDir()
    if not dir then
        return nil
    end

    name = (name ~= nil) and SanitizeName(name) or DefaultName()
    if name == "" then
        return nil
    end

    local cached = ConfigManager.Configs[name]
    if typeof(cached) == "table" and cached.Dir == dir then
        return cached
    end

    local module = NewModule(name, false, dir)
    ConfigManager.Configs[name] = module
    return module
end

local function AttachWindowAPI(WindowTable)
    local panels = {}

    local function RefreshPanels()
        for _, refresh in ipairs(panels) do
            refresh()
        end
    end

    WindowTable.Flags = setmetatable({}, {
        __index = function(_, flag)
            local element = WindowTable.PendingFlags and WindowTable.PendingFlags[flag]
            return element and GetElementValue(element)
        end,
        __newindex = function(_, flag, value)
            local element = WindowTable.PendingFlags and WindowTable.PendingFlags[flag]
            if not element then
                warn("[ WindUI.ConfigManager ] no flag '" .. tostring(flag) .. "' to set")
                return
            end
            SetElementValue(element, value)
        end,
    })

    function WindowTable:Save(name)
        local module = GetModule(name)
        if not module then
            return false
        end
        local isNew = isfile and not isfile(module.Path)
        local ok, result = pcall(module.Save, module)
        local saved = ok and result and true or false
        if saved and isNew then
            RefreshPanels()
        end
        return saved
    end

    function WindowTable:Load(name)
        local module = GetModule(name)
        if not module then
            return false
        end
        local ok, result = pcall(module.Load, module)
        return ok and typeof(result) == "table"
    end

    function WindowTable:GetGhostFlags(name)
        local module = GetModule(name)
        return module and module:GetGhostFlags() or {}
    end

    function WindowTable:RemoveGhostFlag(name, dryRun)
        local module = GetModule(name)
        if not module then
            return {}
        end
        local ok, removed = pcall(module.RemoveGhostFlag, module, dryRun)
        return ok and removed or {}
    end

    function WindowTable:ListConfigs()
        local dir = ConfigDir()
        return dir and ConfigManager:AllConfigs(dir) or {}
    end

    function WindowTable:DeleteConfig(name)
        if typeof(name) ~= "string" or name == "" then
            return false
        end
        local module = GetModule(name)
        if not module then
            return false
        end
        local ok, result = pcall(module.Delete, module)
        local deleted = ok and result == true
        if deleted then
            RefreshPanels()
        end
        return deleted
    end

    -- AutoLoad reads the default file, so the loaded values are written there too.
    function WindowTable:_applyNamedConfig(name)
        if not WindowTable:Load(name) then
            return false
        end
        local cfg = WindowTable.Configuration
        local default = cfg and (cfg.AutoLoad or cfg.AutoSave) and GetModule()
        if default then
            Window._loadedConfigPath = default.Path
            WindowTable:Save()
        end
        return true
    end

    function WindowTable:ConfigPanel(Tab)
        local function notify(title, content, icon)
            if WindowTable.WindUI and WindowTable.WindUI.Notify then
                WindowTable.WindUI:Notify({ Title = title, Content = content, Icon = icon, Duration = 3 })
            end
        end

        local initial = WindowTable:ListConfigs()
        local selected = table.find(initial, DefaultName()) and DefaultName() or initial[1]
        local dropdown, nameInput

        -- Dropdown:Refresh runs the Callback with the old value, so `selected` is only set at the end
        local function refresh(name)
            local names = WindowTable:ListConfigs()
            local target = name or selected
            if not table.find(names, target) then
                target = names[1]
            end
            dropdown:Refresh(names)
            dropdown:Select(target)
            selected = target
        end

        -- file names are case-insensitive on Windows
        local function exists(name)
            for _, other in ipairs(WindowTable:ListConfigs()) do
                if other:lower() == name:lower() then
                    return other
                end
            end
        end

        dropdown = Tab:Dropdown({
            Title = "Saved Configurations",
            Values = initial,
            Value = selected,
            AllowNone = true,
            ForgetState = true,
            Callback = function(value)
                selected = value
            end,
        })

        nameInput = Tab:Input({
            Title = "Configuration Name",
            Desc = "Name for a new configuration (used by Create Config).",
            Placeholder = "e.g. PvP Loadout",
            Value = "",
            ForgetState = true,
        })

        local buttons = {}

        buttons.Create = Tab:Button({
            Title = "Create Config",
            Icon = "plus",
            Justify = "Center",
            Callback = function()
                local name = SanitizeName(nameInput.Value)
                if name == "" then
                    return notify("Create Config", "Type a name for the new configuration first", "x")
                end
                local taken = exists(name)
                if taken then
                    return notify("Create Config", "'" .. taken .. "' already exists, select it and use Save", "x")
                end
                if WindowTable:Save(name) then
                    nameInput:Set("")
                    refresh(name)
                    notify("Created configuration", name, "check")
                else
                    notify("Create Config", "Couldn't create configuration", "x")
                end
            end,
        })

        buttons.Save = Tab:Button({
            Title = "Save",
            Icon = "save",
            Justify = "Center",
            Callback = function()
                if not selected or selected == "" then
                    return notify("Save", "Select a configuration, or use Create Config", "x")
                end
                if WindowTable:Save(selected) then
                    notify("Saved configuration", selected, "check")
                else
                    notify("Save", "Couldn't save configuration", "x")
                end
            end,
        })

        buttons.Load = Tab:Button({
            Title = "Load",
            Icon = "folder",
            Justify = "Center",
            Callback = function()
                if not selected or selected == "" then
                    return notify("Load", "Pick a configuration to load", "x")
                end
                if WindowTable:_applyNamedConfig(selected) then
                    notify("Loaded configuration", selected, "refresh-cw")
                else
                    notify("Load", "Couldn't load configuration", "x")
                end
            end,
        })

        buttons.Delete = Tab:Button({
            Title = "Delete",
            Icon = "trash",
            Justify = "Center",
            Callback = function()
                local deleting = selected
                if not deleting or deleting == "" then
                    return notify("Delete", "Pick a configuration to delete", "x")
                end
                if WindowTable:DeleteConfig(deleting) then
                    notify("Deleted configuration", deleting, "check")
                else
                    notify("Delete", "Couldn't delete configuration", "x")
                end
            end,
        })

        table.insert(panels, refresh)

        return { Dropdown = dropdown, Input = nameInput, Buttons = buttons, Refresh = refresh }
    end
end

local function NormalizeConfiguration(cfg)
    if typeof(cfg) ~= "table" then
        return nil
    end
    return {
        AutoSave = cfg.AutoSave or cfg.autoSave or false,
        AutoLoad = cfg.AutoLoad or cfg.autoLoad or false,
        FileName = cfg.FileName or cfg.fileName,
        CustomFolder = cfg.CustomFolder or cfg.customFolder,
    }
end

function ConfigManager:Init(WindowTable)
    if ConfigManager._window == WindowTable and ConfigManager.Path then
        return ConfigManager
    end

    Window = WindowTable
    Window.PendingFlags = Window.PendingFlags or {}
    Window.Configuration = NormalizeConfiguration(Window.Configuration)
    AttachWindowAPI(Window)

    if not WindowTable.Folder then
        warn("[ WindUI.ConfigManager ] Window.Folder is not specified.")
        return false
    end
    if RunService:IsStudio() or not writefile then
        warn("[ WindUI.ConfigManager ] The config system doesn't work in the studio.")
        return false
    end

    ConfigManager.Folder = Window.Folder
    ConfigManager.Path = "WindUI/" .. tostring(ConfigManager.Folder) .. "/config/"
    ConfigManager._window = WindowTable

    EnsureDir(ConfigManager.Path)

    local cfg = Window.Configuration

    if cfg and cfg.AutoLoad then
        local default = GetModule()
        local data = default and DecodeFile(default.Path)
        if data then
            Window._loadedConfig = data.__version and data.__elements or data
            Window._loadedConfigPath = default.Path
            Window._preloaded = true
        end
    end

    if cfg and (cfg.AutoLoad or cfg.AutoSave) then
        -- Deferred until the script has built its elements.
        task.defer(function()
            local loaded = false
            Window._preloaded = nil
            if cfg.AutoLoad then
                loaded = WindowTable:Load()
            end

            local default = GetModule()
            if cfg.AutoSave and not loaded and default and not (isfile and isfile(default.Path)) then
                WindowTable:Save()
            end
        end)
    end

    return ConfigManager
end

function ConfigManager:SetPath(customPath)
    if not customPath then
        warn("[ WindUI.ConfigManager ] Custom path is not specified.")
        return false
    end

    ConfigManager.Path = customPath
    if not customPath:match("/$") then
        ConfigManager.Path = customPath .. "/"
    end

    EnsureDir(ConfigManager.Path)

    return true
end

function ConfigManager:GetAutoLoadConfigs()
    local autoloadConfigs = {}

    for configName, configModule in pairs(ConfigManager.Configs) do
        if typeof(configModule) == "table" and configModule.AutoLoad then
            table.insert(autoloadConfigs, configName)
        end
    end

    return autoloadConfigs
end

function ConfigManager:DeleteConfig(configName)
    if not delfile then
        return false, "delfile function is not available"
    end

    local configPath = ConfigManager.Path .. configName .. ".json"

    if not isfile(configPath) then
        return false, "Config file does not exist"
    end

    local success, err = pcall(function()
        delfile(configPath)
    end)

    if not success then
        return false, "Failed to delete config file: " .. tostring(err)
    end

    ConfigManager.Configs[configName] = nil

    if Window.CurrentConfig and Window.CurrentConfig.Path == configPath then
        Window.CurrentConfig = nil
    end

    return true, "Config deleted successfully"
end

function ConfigManager:AllConfigs(dir)
    if not listfiles then return {} end

    dir = dir or ConfigManager.Path

    local files = {}
    if not isfolder(dir) then
        makefolder(dir)
        return files
    end

    for _, file in next, listfiles(dir) do
        local name = file:match("([^\\/]+)%.json$")
        if name and not name:find(" %(Incorrect Format[^%)]*%)$") then
            table.insert(files, name)
        end
    end

    table.sort(files)
    return files
end

function ConfigManager:GetConfig(configName)
    return ConfigManager.Configs[configName]
end

return ConfigManager
