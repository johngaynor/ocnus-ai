# Set up a clean machine

1. Install Herdr:

   ```sh
   curl -fsSL https://releases.herdr.dev/app/install.sh | sh
   ```

   This installs the Herdr app, herdr-core (which runs the terminals, and so is the host of the agent in each tab), and the `herdr-app` and `hc` commands in `~/.local/bin`.

   Put that folder on your `PATH` if it is not there yet; the installer says when it is not.
   ocnus finds both commands in it either way, but these docs have you run `hc` yourself, such as `hc server start`.
   With zsh, the shell macOS starts:

   ```sh
   echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
   ```

   With bash, add the same line to `~/.bashrc` instead.
   Then open a new terminal, where `which hc herdr-app` prints both.

2. Open Herdr once and sign in, now or after the next two steps.
   The first start creates `~/.config/herdr-app` and fills it with Herdr's own mods and layouts.
   ocnus links its own mods and layouts into that folder, so they wait until it is there.

3. Install ocnus (needs Node):

   ```sh
   npm install -g @johngaynor/ocnus
   ```

4. Run the installer:

   ```sh
   ocnus install
   ```

   It links every mod and layout into Herdr, every skill into `~/.claude/skills` and the three phase profiles into `~/.claude/agents`, and refreshes Herdr if the app is open.
   It also makes `~/.config/ocnus/settings.json`, the model and effort each of the five profiles runs on, with every profile on Opus at `xhigh` effort (see [Setting up a machine: the profiles](../../guide/setting-up/profiles.md)).
   It is safe to re-run, and it never replaces a real file or someone else's link that is already there, or a settings file that is there.

   The app does not have to be open.
   With it closed, Herdr reads the links when it starts.
   Before Herdr has been opened, `install` does all of this but the mods and layouts, makes nothing in `~/.config/herdr-app`, and says so on a line of its own:

   ```
     waiting  mods and layouts: Herdr has not been opened yet. Open it once, then run: ocnus update
   ```

   Once Herdr has been opened, `ocnus update` links them.

5. Switch Herdr to the `default` layout, which holds ocnus's panels: press `ctrl-shift-l` until it shows.
   Herdr starts on its own layout, which has no Layout dropdown; on `default` the dropdown is at the top of the sidebar.
   It lists ocnus's other two layouts too, `vibe` and `showcase`.
   `vibe` shows no files, diffs or split terminals (see [The `vibe` layout](layouts/vibe.md)), and has the dropdown in the same place: pick `default` there to come back.
   `showcase` places every mod ocnus ships, each in a block of its own, so that you can see each one working before you choose what to put in a layout of your own.
   It has the dropdown as well, where picking `default` goes back.
