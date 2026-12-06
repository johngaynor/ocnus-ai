// The Ocnus banner: the banner README.md opens with, OCNUS in block letters
// beside Ocnus on his rock, plaiting a rope that his donkey eats as fast as
// he makes it. The vibe layout places it at the left of the banner strip, at
// the top of its right column, with the settings button at the strip's
// right, and the showcase above Needs you.
//
// It draws the dark banner on a dark theme and the light one on a light
// theme, as pick.js says, which the tests run with node. render() reads the
// theme each time it draws, and Herdr draws the mod again when the theme
// changes, so switching the theme switches the banner. The two GIFs are
// copies of README.md's, in assets/, kept in this folder: image() reads from
// Herdr's own folder, where this folder is linked, and the npm package ships
// herdr/ but leaves assets/ out.
//
// Herdr's image() plays a GIF on its own, looping as the GIF does, and Herdr
// says to animate natively, never with a timer. So the mod starts no timer
// and runs nothing. Were Herdr to draw a GIF's first frame alone, that frame
// is the whole banner, standing still.
import { View, div, image } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { theme, checking } from "herdr";
import { DARK, LIGHT, pick } from "./pick.js";

// Both GIFs are 822 by 492 px.
const GIF_WIDTH = 822;
const GIF_HEIGHT = 492;
// The banner's height: vibe's strip of 121px, less the line under it.
const HEIGHT = 120;
// As wide as the GIF's own ratio makes that height, about 200px, so that the
// banner is neither stretched nor cropped.
const WIDTH = (HEIGHT * GIF_WIDTH) / GIF_HEIGHT;

export default class OcnusBanner extends View {
  render() {
    const t = theme();
    if (checking()) {
      // Both banners, so that a check draws each of them once.
      return v_flex().size_full()
        .child(div().h(HEIGHT + 1).child(this.strip(t, DARK)))
        .child(div().h(HEIGHT + 1).child(this.strip(t, LIGHT)));
    }
    return this.strip(t, pick(t));
  }

  // The banner, flush left, drawn as the settings button beside it on vibe
  // draws itself: on the theme's chrome, with the border's line under it, so
  // that the strip reads as one bar, as default's tab bar does.
  strip(t, gif) {
    return h_flex().size_full().justify_start().bg(t.chrome).border_b(1).border_color(t.border)
      .child(image(gif).w(WIDTH).h(HEIGHT).flex_none());
  }
}
