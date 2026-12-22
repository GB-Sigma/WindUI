<!--<h1 align="center">WindUI</h1> -->

<!--
<picture>
    <source srcset="docs/banner-dark.webp" media="(prefers-color-scheme: dark)">
    <source srcset="docs/banner-light.webp" media="(prefers-color-scheme: light)">
    <img src="docs/banner-light.webp" alt="WindUI Banner">
</picture>-->

<img src="docs/WindUI – Themes.png" alt="WindUI Banner">

> [!NOTE]
> This is a fork of [WindUI](https://github.com/Footagesus/WindUI) by [Footagesus](https://github.com/Footagesus). It adds toasts, `PrioritySection`, an automatic config system and performance fixes. See [what was added](docs/additions.md) and the [changelog](changelog.md).

> [!WARNING]
> This WindUI was not inspired by, and the name has nothing to do with UI Frameworks

> [!WARNING]
> WindUI is currently in Beta.
> This project is still under active development. Bugs, issues, and unstable features may occur. We’re constantly working on improvements, so please be patient and report any problems you encounter.

## Credits

#### Icons (https://github.com/Footagesus/Icons)

- [Lucide-Icons](https://github.com/lucide-icons/lucide)
- [Craft Icons](https://www.figma.com/community/file/1415718327120418204)
- [Geist Icons](https://vercel.com/geist/icons)
- [Solar Icons](https://icones.js.org/collection/solar)
- [SF Symbols](https://sf-symbols-one.vercel.app/)

#### Code

- [WindUI](https://github.com/Footagesus/WindUI) by Footagesus (MIT)
- [Rayfield Gen2](LICENSES/MPL-2.0.txt), parts of the toast and config system (MPL 2.0, see [third-party notices](THIRD_PARTY_NOTICES.md))

## Development

```bash
git submodule update --init   # src/Icons
npm install
aftman install
npm run build                 # writes dist/main.lua
```

`tests/Test.lua` runs in an executor and covers every added feature.

### Links

- [Discord Server](https://discord.gg/ftgs-development-hub-1300692552005189632)
- [Original documentation](https://footagesus.github.io/treehub-web/docs/windui)
- [Installation](https://footagesus.github.io/WindUI-Docs/docs/installation)
- [Example](/main_example.lua) (wip)
    ```luau
    loadstring(game:HttpGet('https://raw.githubusercontent.com/GB-Sigma/WindUI/refs/heads/main/main_example.lua'))()
    ```
