return {
	Elements = {
		Paragraph = require("./Paragraph"),
		Button = require("./Button"),
		Toggle = require("./Toggle"),
		Slider = require("./Slider"),
		ProgressBar = require("./ProgressBar"),
		Keybind = require("./Keybind"),
		Input = require("./Input"),
		Dropdown = require("./Dropdown"),
		Code = require("./Code"),
		Colorpicker = require("./Colorpicker"),
		Section = require("./Section"),
		Divider = require("./Divider"),
		Space = require("./Space"),
		Image = require("./Image"),
		Group = require("./Group"),
		HStack = require("./HStack"),
		VStack = require("./VStack"),
		Viewport = require("./Viewport"),
		PrioritySection = require("./PrioritySection"),
		--Video       = require("./Video"),
	},
	Load = function(tbl, Container, Elements, Window, WindUI, OnElementCreateFunction, ElementsModule, UIScale, Tab)
		for name, module in next, Elements do
			tbl[name] = function(self, config)
				config = config or {}
				config.Tab = Tab or tbl
				config.ParentType = tbl.__type
				config.ParentTable = tbl
				config.Index = #tbl.Elements + 1
				config.GlobalIndex = #Window.AllElements + 1
				config.Parent = Container
				config.Window = Window
				config.WindUI = WindUI
				config.UIScale = UIScale
				config.ElementsModule = ElementsModule

				local ConfigManager = Window.ConfigManager
				local persistable = ConfigManager and ConfigManager.Parser[name] ~= nil
				local autoConfig = persistable and Window.Configuration ~= nil

				if config.ForgetState then
					config.Flag = nil
				elseif
					persistable
					and typeof(config.Flag) ~= "string"
					and autoConfig
					and typeof(config.Title) == "string"
					and config.Title ~= ""
					-- a Dropdown without Callback is a Menu: it never holds a value
					and (name ~= "Dropdown" or config.Callback)
				then
					config.Flag = ConfigManager:DeriveFlag(config.Title)
				end

				if persistable and typeof(config.Flag) == "string" and config.Flag ~= "" then
					Window.PendingFlags = Window.PendingFlags or {}
					if Window.PendingFlags[config.Flag] then
						local base, n = config.Flag, 2
						while Window.PendingFlags[base .. n] do
							n = n + 1
						end
						warn(
							"[ WindUI ] Duplicate Flag '"
								.. base
								.. "', saving this one as '"
								.. base
								.. n
								.. "'. Set a unique Flag to keep it stable across sessions."
						)
						config.Flag = base .. n
					end
				end

				local seeded = false
				if
					persistable
					and typeof(config.Flag) == "string"
					and (name == "Input" or name == "Dropdown")
				then
					seeded = ConfigManager:Seed(config.Flag, name, config)
				end

				-- Keybind reports through OnChange below.
				local persistTarget
				if
					autoConfig
					and typeof(config.Flag) == "string"
					and name ~= "Keybind"
					and (name ~= "Dropdown" or config.Callback)
				then
					local userCallback = config.Callback
					config.Callback = function(...)
						local ok, err
						if userCallback then
							ok, err = pcall(userCallback, ...)
						else
							ok = true
						end
						if persistTarget then
							ConfigManager:Persist(persistTarget)
						end
						if not ok then
							error(err, 0)
						end
					end
				end

				local _elementInstance, content = module:New(config)

				if config.Flag and typeof(config.Flag) == "string" and persistable then
					local flag = config.Flag
					content.Flag = flag
					persistTarget = content
					if seeded then
						content.__seededPath = Window._loadedConfigPath
					end

					Window.PendingFlags = Window.PendingFlags or {}
					Window.PendingFlags[flag] = content

					if Window.CurrentConfig then
						Window.CurrentConfig:Register(flag, content)
					end

					if autoConfig then
						if name == "Colorpicker" then
							-- Update/Set don't run the Callback; hook them so AutoSave sees programmatic changes
							local originalUpdate = content.Update
							content.Update = function(self, ...)
								originalUpdate(self, ...)
								ConfigManager:Persist(content)
							end
						elseif name == "Keybind" then
							content.OnChange = function()
								ConfigManager:Persist(content)
							end
						end
					end

					ConfigManager:RestoreLate(flag, content)
				end

				local frame
				for key, value in next, content do
					if typeof(value) == "table" and key ~= "ElementFrame" and key:match("Frame$") then
						frame = value
						break
					end
				end

				if frame then
					content.ElementFrame = frame.UIElements.Main
					function content:SetTitle(title)
						return frame.SetTitle and frame:SetTitle(title)
					end
					function content:SetDesc(desc)
						return frame.SetDesc and frame:SetDesc(desc)
					end
					function content:SetImage(image, size)
						return frame.SetImage and frame:SetImage(image, size)
					end
					function content:SetThumbnail(image, size)
						return frame.SetThumbnail and frame:SetThumbnail(image, size)
					end
					function content:Highlight()
						frame:Highlight()
					end
					function content:Destroy()
						if content.Flag and ConfigManager then
							ConfigManager:Unregister(content.Flag, content)
						end
						frame:Destroy()

						-- by identity: indexes go stale, and Tab.Elements can be tbl.Elements
						local function removeFrom(list)
							local at = list and table.find(list, content)
							if at then
								table.remove(list, at)
							end
						end
						removeFrom(Window.AllElements)
						removeFrom(tbl.Elements)
						if Tab and Tab.Elements ~= tbl.Elements then
							removeFrom(Tab.Elements)
						end
						tbl:UpdateAllElementShapes(tbl)
					end
				end

				Window.AllElements[config.GlobalIndex] = content
				tbl.Elements[config.Index] = content
				if Tab then
					Tab.Elements[config.Index] = content
				end

				if Window.NewElements then
					tbl:UpdateAllElementShapes(tbl)
				end

				if OnElementCreateFunction then
					OnElementCreateFunction(content, tbl.Elements)
				end
				return content
			end
		end
		function tbl:UpdateAllElementShapes(bbb)
			for i, element in next, bbb.Elements do
				local frame
				for key, value in pairs(element) do
					if typeof(value) == "table" and key:match("Frame$") then
						frame = value
						break
					end
				end

				if not frame and element.UpdateShape then
					frame = element
				end

				if frame then
					--print("idx changed : " .. i .. " " .. (element.Title or "not found"))
					frame.Index = i
					if frame.UpdateShape then
						--print(" .changed: " .. i)
						frame.UpdateShape(bbb)
					end
				end
			end
		end
	end,
}
