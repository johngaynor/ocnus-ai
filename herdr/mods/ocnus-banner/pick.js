// Which of the two banners the Ocnus banner mod draws for a theme: the light
// one on a light theme, and the dark one on a dark theme. It is apart from
// main.js, and imports nothing, so that the tests can run it with node
// (test/ocnus-banner.sh). So it uses only what any JavaScript has: nothing of
// Herdr's, and nothing of node's.

// The two banners, each by the path image() takes: from Herdr's own folder,
// where install links the mod's folder as mods/ocnus-banner.
export const DARK = "mods/ocnus-banner/banner-dark.gif";
export const LIGHT = "mods/ocnus-banner/banner-light.gif";

// How light a colour is: its relative luminance, from 0 for black to 1 for
// white, as WCAG works it out from sRGB. The colour is written as Herdr's
// themes write theirs, #rrggbb, or as #rgb, either with an alpha after it,
// which is left out. Null for anything else.
export function luminance(color) {
  if (typeof color !== "string") return null;
  let hex = color.trim().match(/^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i)?.[1];
  if (!hex) return null;
  if (hex.length <= 4) hex = [...hex].map((c) => c + c).join("");
  const [r, g, b] = [0, 2, 4].map((at) => {
    const s = parseInt(hex.slice(at, at + 2), 16) / 255;
    return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

// The banner for a theme, from its colours as theme() gives them: the light
// one when its background, the terminals' colour, has a relative luminance
// over 0.5, and the dark one otherwise, as for a background it cannot read.
export function pick(colors) {
  const light = luminance(colors?.background);
  return light !== null && light > 0.5 ? LIGHT : DARK;
}
