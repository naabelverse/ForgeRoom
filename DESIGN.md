# ForgeRoom design system

The world is **linen and clay**: a warm linen ground, espresso ink, a
terracotta (clay) accent and an olive second accent. Real room photographs
carry the mood. Chosen by the user on 2026-11-28 from three Home mockups,
after an earlier neutral "paint chip" pass read as too flat.

## Tokens (`lib/utils/theme.dart`)

| Role | Token | Value | Use |
|---|---|---|---|
| Ground | `ForgeColors.chalk` | `#EFE6D8` | Scaffold background (linen) |
| Surface | `ForgeColors.paper` | `#F8F3EA` | Cards, sheets, fields |
| Ink | `ForgeColors.ink` | `#2B211A` | Text, bottom nav, dark surfaces |
| Ink soft | `ForgeColors.inkSoft` | `#6E5F52` | Secondary text (4.9:1 on linen) |
| Line | `ForgeColors.line` | `#E0D4C2` | Borders, dividers |
| Accent | `ForgeColors.clay` | `#A84E2A` | Primary buttons, links, focus |
| Accent tint | `ForgeColors.clayTint` | `#F2E0D3` | Soft fills, selection |
| Second accent | `ForgeColors.olive` | `#5D6B3B` | Avatar, success |
| Danger | `ForgeColors.danger` | `#B42318` | Errors |

The legacy names (`forgeBlack`, `forgeAmber`, `green`, ...) are aliases of
these roles. New code uses the role names.

- **Type:** `ForgeType.display` (Young Serif) for titles of 20sp and up. It
  has one weight, so `display` ignores `fontWeight` and caps negative
  tracking. `ForgeType.ui` (Albert Sans) is for everything else. Use the
  theme's text roles before hand-picking sizes. Prices, sizes and codes use
  `ForgeType.tabular`.
- **Shape:** buttons are pills (`StadiumBorder`). `ForgeRadius` gives chip
  12, control 14, card 20 and sheet 26. Photo cards use 22.
- **Space:** `ForgeSpace` uses a 4pt grid. Screen gutter is 20.
- **Motion:** `ForgeMotion` provides the ease-out `Cubic(0.23, 1, 0.32, 1)`,
  with press 120ms, fast 180ms, base 240ms and page 300ms. Every tappable
  thing presses to 0.97 through `Pressable`. Reduce Motion shows content at
  rest.

## Signature pieces

- **Splash:** a full-bleed room photo under a soft espresso wash, with the
  house logo and serif wordmark in cream.
- **Home:** a big room-photo card with a palette pill (overlapping colour
  dots), a serif headline, a full-width clay button, and style chips with
  thumbnails.
- **Bottom nav:** a floating espresso pill with a clay "+" circle.

## Rules

- No glows, glass or decorative shadows. Gradients only as a legibility
  wash over photos.
- Nothing sits above a heading: no eyebrows and no tracked uppercase labels.
- Touch targets are at least 48dp. Text inputs are 16sp.
- Colour never carries meaning alone.
