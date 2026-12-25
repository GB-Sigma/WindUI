# 1.6.66-gb.2

## Changelog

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

- memory leak: destroying a window now releases the whole library, its elements and callbacks
- a slider kept running, with an error on every frame, when the window was destroyed while dragging it
- freeze while creating many elements (the font was applied again to every label)
- destroyed elements stayed in the theme and font lists
- `Destroy` removed two elements from the list instead of one
- `LockAll` and `UnlockAll` skipped elements of other tabs and sections
- closed sections started an animation on every resize
- config system: lost elements, duplicate flags, `Dropdown` and `Colorpicker` saving
