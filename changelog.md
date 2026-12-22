# 1.6.66-gb.1

## Changelog

- added `CodeSize: number`, `CodeTheme: table`, `CanCopied: boolean` and `Height: UDim` to [Code](https://footagesus.github.io/treehub-web/docs/windui/code) element (#91)
- changed PandaDev API url in [Key System](https://footagesus.github.io/treehub-web/docs/windui/keysystem) (#92)
- fixed [Section](https://footagesus.github.io/treehub-web/docs/windui/sections) bg (in custom themes)
- fixed [Colorpicker](https://footagesus.github.io/treehub-web/docs/windui/colorpicker) issue
- fixed `Viewport` bug when u can pinch it outside
- fixed [Window](https://footagesus.github.io/treehub-web/docs/windui/window) Drag with multiple fingers (#79)
- added `ProgressBar` element (#95 by [BitRevenant](https://github.com/BitRevenant)) [Github PR](https://github.com/Footagesus/WindUI/pull/95)
- fixed `Dropdown.Locked` (#94 by [BitRevenant](https://github.com/BitRevenant)) [Github PR](https://github.com/Footagesus/WindUI/pull/94)

## Fork

### Added

- `WindUI:Toast`
- `PrioritySection` element
- `Configuration` in `CreateWindow`, `Window:ConfigPanel(Tab)`, `Window:Save/Load/ListConfigs/DeleteConfig` and `Window.Flags`
- `Numeric` option for `Input`
- `Expandable` option for `Section`

See [docs/additions.md](docs/additions.md).

### Changed

- all files are stored in `WindUI/<Folder>/`; saved keys are copied from the old location
- hidden tabs are kept outside of the window frame, so opening, closing, dragging and resizing no longer update their layout
- `Dropdown:Select` updates the selection without rebuilding the list
- images loaded from a URL are downloaded once

### Fixed

- freeze while creating many elements (the font was applied again to every label)
- destroyed elements stayed in the theme and font lists
- `Destroy` removed two elements from the list instead of one
- `LockAll` and `UnlockAll` skipped elements of other tabs and sections
- closed sections started an animation on every resize
- config system: lost elements, duplicate flags, `Dropdown` and `Colorpicker` saving
