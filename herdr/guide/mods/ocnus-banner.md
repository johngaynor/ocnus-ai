# The `ocnus-banner` mod

The Ocnus banner: the banner `README.md` opens with, OCNUS in block letters beside Ocnus on his rock, plaiting a rope that his donkey eats as fast as he makes it.
On the `vibe` layout it is at the left of the banner strip, the row 121px tall at the top of the right column, in a block 190px wide, with the settings mod's strip right of it, the settings button at its right end (see [The strip on `vibe`](agent-settings.md#the-strip-on-vibe)), and Needs you under it.
The `showcase` layout places it above Needs you, in the column right of the terminals.

- **It is 104px tall, with 8px around it**, which is the strip's height less the line under it, and as wide as the banner's own shape makes that, about 174px, so it keeps its shape and shows whole.
  On `vibe`, its block is that width and 8px on each side, rounded up: 190px.
  It sits at the left, on the theme's chrome, with the line of the theme's border under it, as the settings mod's strip draws itself, so the strip reads as one bar.
  The `showcase` layout's block for it is 121px tall too, so it shows the same there.
- **A dark theme gets the dark banner, and a light theme the light one.**
  The light one shows when the terminals' background, as `theme()` gives it, is light: its relative luminance, as WCAG works it out, is over 0.5.
  Any other background, or one that cannot be read, gets the dark one.
  Switching Herdr's theme switches the banner, since Herdr draws the mod again when the theme changes.
  Which banner a theme gets is worked out in `pick.js`, which the tests run with node.
- **The banner moves, and loops as its GIF does**, for as long as it shows: Herdr plays a GIF on its own, so the mod starts no timer and runs nothing.
  Were Herdr to draw only a GIF's first frame, that frame is the whole banner, standing still.
- **Its GIFs are `banner-dark.gif` and `banner-light.gif`**, in the mod's own folder, which holds the repo's only copy of each.
  `README.md` shows them from this folder too: on GitHub, each theme gets its own, and npmjs.com gets the light one, from `main`.
  Herdr reads them from its own folder, where `ocnus install` and `ocnus update` link the mod's folder as they link every mod's, and `ocnus status` lists it, so the GIFs need no link of their own.
  The npm package ships `herdr/` whole, so a machine installed through npm has them too.
