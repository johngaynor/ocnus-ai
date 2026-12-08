# Setting up a machine: the layouts

ocnus ships three Herdr layouts, `default`, `showcase` and `vibe`, and `ocnus install` links each one into Herdr's layouts folder, with its picture where it has one, so that Herdr's Layout dropdown lists it.
You can leave out the ones you do not use, so that the dropdown holds only the rest.

```sh
ocnus install --leave-out vibe            # leave vibe out
ocnus install --leave-out showcase,vibe   # leave both out
ocnus install --leave-out none            # link every layout again
```

- **`default` is always linked.**
  It holds ocnus's panels, and `install` ends by telling you to switch to it, so `--leave-out default` is refused.
- **`--leave-out` takes the layouts to leave out, with a comma between each, or `none`.**
  A name that is not a layout ocnus ships is refused too, with a message that names the layouts that can be left out, and nothing is changed.
  So is any other option.
- **A layout left out is unlinked.**
  `install` removes its link and its picture's link from Herdr's layouts folder, even when they were linked before, and says so.
  When Herdr is showing it, `install` switches Herdr to `default`, since it cannot switch back to a layout that is gone.
  `--leave-out none` links each one again.
- **The choice is kept in the [settings file](profiles.md)**, as the layouts left out: `"layouts": {"off": ["vibe"]}`.
  `install` with no `--leave-out` keeps it as it is, and says which layouts it leaves out.
  `--leave-out none` keeps an empty list.
  The file can name `default`, or a layout ocnus does not ship, and neither is left out.
  A `"layouts"` that is not an object whose `"off"` is a list of strings makes the file not valid settings, which `ocnus status` reports, and `install` and `update` then link every layout, saying why.
- **`ocnus update` leaves them out too.**
  It never links a layout left out again.
  Since the file names the layouts left out, not the ones linked, a layout ocnus ships later is linked by the next `update`, as any new layout is.
- **`ocnus status` lists each one as `left out`**, with its picture, and does not count it as a problem.
  Before Herdr's first run it lists them as `left out` too, while the rest of the layouts are `waiting`.
- **Herdr's settings button does not show the choice**, which only `ocnus install --leave-out` changes.
