# Brand: example

A starting point for your own brand kit. Copy the folder, then change the `:root` block (colors, fonts) and the
`CONTENT` blocks in each template:

```bash
cp -r ~/CreativeStudio/Templates/Brands/example ~/CreativeStudio/Templates/Brands/my-brand
creative-studio render-brand my-brand              # intro, lower-third, outro in 16:9 and 9:16
creative-studio render-brand my-brand intro --format 9x16
```

Renders land in `Templates/Brands/<brand>/renders/` (`lower-third` as ProRes 4444 with alpha, the rest as MP4).
Drop them into a Drift or Resolve project as your channel's intro, name card and end screen.

Keep in this file what a collaborator (or an agent) needs to stay on brand:

| | |
|---|---|
| Colors | background, text, accent 1, accent 2 (hex) |
| Fonts | titles / body (license of each, and the file path if it is not a system font) |
| Logo | path to the SVG/PNG files |
| Tone | a few words on how the brand sounds and moves |

**Fonts that are not installed on the system:** put the file in the template's `assets/` and declare it with
`@font-face` (HyperFrames' linter refuses an unknown font family otherwise).
