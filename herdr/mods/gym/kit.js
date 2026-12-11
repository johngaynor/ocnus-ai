// The gym's look, agent-gym's "Black iron": near-black surfaces and white
// text. From agent-gym's kit.js, without its button and its flat-floor sprite.

import { div } from "gpui-kit";

export const C = {
  window: "#0c0c0d",
  panel: "#111213",
  floor: "#1b1c1e",
  tagBg: "#18191b",
  raised: "#26282b",
  divider: "#2a2c2f",
  quiet: "#3a3c40",
  mid: "#5c5f65",
  strong: "#8b8e94",
  text: "#ffffff",
  text2: "#d5d6d8",
  muted: "#a8abb0",
};

// Bundled in fonts/, with their OFL licences beside them: Herdr loads a
// layout's mod fonts. Without them Herdr falls back.
export const PX = "Pixelify Sans";
export const MARK = "Press Start 2P";

// Where the mod's files are, from Herdr's folder, which image() reads from.
export const ASSETS = "mods/gym";

/** Text in the pixel font. */
export function t(s, size, color = C.text, bold = false) {
  let el = div().font_family(PX).text_size(size).text_color(color).whitespace_nowrap().child(String(s ?? ""));
  return bold ? el.font_weight(700) : el;
}
