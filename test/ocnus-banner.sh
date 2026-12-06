# Tests for the Ocnus banner mod (herdr/mods/ocnus-banner): which banner it
# picks for a theme, what it draws, the GIFs it holds, and what the docs say
# of it. Which banner a theme gets is worked out in pick.js, which imports
# nothing, so node runs it here. What main.js draws is read from its source,
# since only Herdr can run it. Where vibe and the showcase place it, and that
# install, update and status link it, is in test/install.sh. Sourced by
# test/run.sh.

OCNUS_BANNER=$ROOT/herdr/mods/ocnus-banner

# node, which runs pick.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it. setup narrows the PATH to /usr/bin and
# /bin, where node rarely is. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# pick_js <checks>: what node prints for the checks, which are JavaScript run
# after pick.js as one module, so they call what it exports by name. Fails,
# saying why, when there is no node or no pick.js.
pick_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run pick.js"; return 1; }
  [ -f "$OCNUS_BANNER/pick.js" ] || { echo "there is no herdr/mods/ocnus-banner/pick.js"; return 1; }
  { cat "$OCNUS_BANNER/pick.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# The mod's code in the files named, without the lines that are comments.
ocnus_banner_code() {
  local f
  for f in "$@"; do grep -v '^ *//' "$OCNUS_BANNER/$f"; done
}

# The width and height of the GIF $1, in px, as its header gives them right
# after GIF89a: two bytes each, the low one first. od may end its bytes with
# an empty line, so they are read as one list, whatever its lines.
gif_size() {
  od -An -v -tu1 -j6 -N4 "$1" |
    awk '{ for (i = 1; i <= NF; i++) b[n++] = $i } END { print b[0] + 256 * b[1], b[2] + 256 * b[3] }'
}

# --- the banner a theme gets ------------------------------------------------

# A theme gets the light banner when its background, the terminals' colour
# that theme() gives, is light: its relative luminance, as WCAG works it out,
# is over 0.5. So white and the near-white of a light theme get it, and black,
# #0d1117, the dark banner's own background, #21252b, Atom One Dark's, and
# mid-grey get the dark one. The line falls between #bbbbbb and #bcbcbc, and
# green is lighter than red or blue, as the eye sees them, which an average
# of the three would not give. An alpha after the colour is left out. A colour
# pick.js cannot read, or none, gets the dark banner. Each banner is a path
# image() takes, from Herdr's own folder, where the mod's folder is linked as
# mods/ocnus-banner, so it names a GIF in that folder.
case_banner_mod_picks_the_gif_for_the_theme() {
  local out want path
  out=$(pick_js '
    const name = (gif) => (gif === LIGHT ? "light" : gif === DARK ? "dark" : JSON.stringify(gif));
    console.log(DARK, LIGHT);
    for (const c of ["#ffffff", "#FFFFFF", "#fff", "#f6f8fa", "#fafafa", "#bcbcbc", "#00ff00", "#f6f8fa80",
      "#000000", "#000", "#0d1117", "#21252b", "#808080", "#bbbbbb", "#ff0000", "#0000ff", "#0d1117ff"])
      console.log(c, name(pick({ background: c })));
    console.log("unreadable", [undefined, null, "", "white", "#12345", "#gggggg", "rgb(255, 255, 255)", 16777215]
      .map((c) => name(pick({ background: c }))).join(" "), name(pick({})), name(pick(null)), name(pick()));') ||
    { fail "$out"; return; }
  want='mods/ocnus-banner/banner-dark.gif mods/ocnus-banner/banner-light.gif
#ffffff light
#FFFFFF light
#fff light
#f6f8fa light
#fafafa light
#bcbcbc light
#00ff00 light
#f6f8fa80 light
#000000 dark
#000 dark
#0d1117 dark
#21252b dark
#808080 dark
#bbbbbb dark
#ff0000 dark
#0000ff dark
#0d1117ff dark
unreadable dark dark dark dark dark dark dark dark dark dark dark'
  [ "$out" = "$want" ] || fail "pick.js does not give each background the banner it should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  for path in $(head -n 1 <<<"$out"); do
    [ -f "$ROOT/herdr/$path" ] || fail "pick.js names $path, which is not in herdr/, where Herdr's own folder links it from"
  done
}

# --- what it draws ----------------------------------------------------------

# main.js draws the banner pick.js picks for the theme, with image(), which
# Herdr reads from its own folder: 104px tall with 8px around it, which is
# vibe's strip of 121px less the line under it, and as wide as the GIF's own
# ratio makes that, about 174px, so that it is neither stretched nor cropped,
# at the left. vibe's block for it is that width and 8px on each side,
# rounded up, 190px. It draws it on the theme's chrome with the border's line
# under it, as the settings mod's strip beside it draws itself, so that the
# strip reads as one bar. render() reads the theme each time it draws, and
# Herdr draws the mod again when the theme changes, so switching the theme
# switches the banner. Herdr's image() plays a GIF on its own, so the mod
# starts no timer and runs nothing: any motion is Herdr playing the GIF. A
# check by `herdr-app check` draws both banners.
case_banner_mod_draws_the_banner_it_picks() {
  local f=$OCNUS_BANNER/main.js code render want gif size px from
  [ -f "$f" ] || { fail "there is no herdr/mods/ocnus-banner/main.js"; return; }
  [ -f "$OCNUS_BANNER/pick.js" ] || { fail "there is no herdr/mods/ocnus-banner/pick.js"; return; }
  code=$(ocnus_banner_code main.js)
  for want in 'const GIF_WIDTH = 822;' 'const GIF_HEIGHT = 492;' 'const HEIGHT = 104;' 'const PAD = 8;' \
    'const WIDTH = (HEIGHT * GIF_WIDTH) / GIF_HEIGHT;' 'image(gif).w(WIDTH).h(HEIGHT).flex_none()' \
    'h_flex().size_full().p(PAD).justify_start().bg(t.chrome).border_b(1).border_color(t.border)'; do
    grep -qF -- "$want" <<<"$code" || fail "main.js does not have: $want"
  done
  # The GIFs are the size main.js says they are.
  for gif in banner-dark.gif banner-light.gif; do
    [ -f "$OCNUS_BANNER/$gif" ] || { fail "there is no herdr/mods/ocnus-banner/$gif"; continue; }
    size=$(gif_size "$OCNUS_BANNER/$gif")
    [ "$size" = '822 492' ] || fail "herdr/mods/ocnus-banner/$gif is not 822 by 492 px, as main.js says: $size"
  done
  # vibe's strip is the banner's height, the room above and below it, and the
  # line under it. Its block is the banner's width and the room on each side,
  # rounded up.
  px=$(jq '[.. | objects | select(.id? == "banner-strip")][0].size.px' "$ROOT/herdr/layouts/vibe.json" 2>&1)
  [ "$px" = 121 ] || fail "vibe.json's banner-strip is not 121px, the banner's 104, 8px above and below it and the line under it: $px"
  want=$(awk 'BEGIN { w = 104 * 822 / 492 + 2 * 8; print (w == int(w)) ? w : int(w) + 1 }')
  px=$(jq '[.. | objects | select(.content.mod? == "ocnus-banner")][0].size.px' "$ROOT/herdr/layouts/vibe.json" 2>&1)
  [ "$px" = "$want" ] || fail "vibe.json's ocnus-banner block is not ${want}px, the banner's width and 8px on each side, rounded up: $px"
  # Nothing pads the banner or moves it but the room around it.
  px=$(grep -oE '\.(p|px|pl|pr|pt|pb|py|m|mx|ml|mr|mt|mb|my)\([^)]*\)' <<<"$code" | tr '\n' ' ')
  [ "$px" = '.p(PAD) ' ] || fail "main.js pads or moves the banner other than by PAD all round: $px"
  render=$(awk '/^  render\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$render" ] || { fail "main.js has no render()"; return; }
  case $render in *'const t = theme();'*'this.strip(t, pick(t))'*) ;;
    *) fail "render() does not read the theme each time it draws, and draw the banner pick() gives for it: $render" ;; esac
  case $render in *'if (checking())'*'this.strip(t, DARK)'*'this.strip(t, LIGHT)'*) ;;
    *) fail "render() does not draw both banners for herdr-app check: $render" ;; esac
  # It draws, and does nothing else: no timer and no command.
  for want in 'cx.timer' 'setTimeout' 'setInterval' 'exec(' 'hc(' 'run(' '.frames(' '.loop('; do
    ! grep -qF -- "$want" <<<"$code" || fail "main.js has $want, though Herdr plays the GIF and the mod has nothing else to do"
  done
  from=$(sed -n 's/^import .* from "\(.*\)";$/\1/p' <<<"$code" | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './pick.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules and pick.js: $from"
  ! grep -qE '^import |require\(|process\.' <<<"$(ocnus_banner_code pick.js)" ||
    fail "pick.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# --- the GIFs it holds ------------------------------------------------------

# The mod's folder holds the two banners README.md opens with, byte for byte
# the same as assets/'s, so the banner in Herdr is README.md's. The folder is
# linked into Herdr's own folder, where image() reads, as every mod's folder
# is, and the npm package ships herdr/ whole, though it leaves assets/ out
# (case_package_leaves_out_the_banner in test/release.sh), so a machine installed
# through npm has them too.
case_banner_mod_holds_the_readme_banners() {
  local gif
  for gif in banner-dark.gif banner-light.gif; do
    [ -f "$OCNUS_BANNER/$gif" ] || { fail "there is no herdr/mods/ocnus-banner/$gif"; continue; }
    cmp -s "$OCNUS_BANNER/$gif" "$ROOT/assets/$gif" ||
      fail "herdr/mods/ocnus-banner/$gif is not the same, byte for byte, as assets/$gif, the banner README.md opens with"
  done
  jq -e '(.files | type) == "array" and any(.files[]; sub("^(\\./|/)+"; "") | sub("/+$"; "") == "herdr")' \
    "$ROOT/package.json" >/dev/null 2>&1 ||
    fail "\"files\" in package.json does not ship herdr/, so the package would leave out the mod and its banners: $(jq -c .files "$ROOT/package.json" 2>&1)"
}

# --- the docs ---------------------------------------------------------------

# herdr/README.md's What's here has a row for the mod, which links to its docs
# file. That file says where it shows, on vibe beside the settings button and
# on the showcase, which banner each theme gets, that it moves as its GIF
# does, and that its GIFs are copies of assets/'s, which a test keeps the
# same. A sentence may wrap onto the next line, so each docs file is read as
# one.
case_readmes_describe_the_banner_mod() {
  local f=$ROOT/herdr/guide/mods/ocnus-banner.md text want
  grep -qF '| [`mods/ocnus-banner/`](guide/mods/ocnus-banner.md) |' "$ROOT/herdr/README.md" ||
    fail "herdr/README.md's What's here has no row for mods/ocnus-banner/ that links to its docs file"
  [ -f "$f" ] || { fail "there is no herdr/guide/mods/ocnus-banner.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in '`vibe`' 'banner strip' 'settings button' '`showcase`' 'dark theme' 'light theme' \
    '`banner-dark.gif`' '`banner-light.gif`' '`assets/`' 'byte for byte' 'loops'; do
    case $text in *"$want"*) ;; *) fail "herdr/guide/mods/ocnus-banner.md does not say: $want" ;; esac
  done
}
