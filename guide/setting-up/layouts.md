# Setting up a machine: the layouts

ocnus ships five Herdr layouts, `default`, `gym`, `hive`, `showcase` and `vibe`, and `ocnus install` links each one into Herdr's layouts folder, with its picture where it has one, so that Herdr's Layout dropdown lists it.
You can leave out the ones you do not use, so that the dropdown holds only the rest.
In a terminal, `ocnus install` asks which with a checklist, and `--leave-out` names them anywhere, as when `install` is piped.

## The checklist

Run in a terminal with no `--leave-out`, `ocnus install` shows a checklist of the layouts, after it has asked for the machine's name, on a machine with none yet, and before it links anything:

```
Choose which of ocnus's Herdr layouts install links:
   1 [x] default (always installed: it holds ocnus's panels)
   2 [x] gym
   3 [x] hive
   4 [x] showcase
   5 [ ] vibe
Type a layout's number to tick or untick it, or press Enter to link the ticked ones:
```

- **Each layout is ticked unless the choice kept leaves it out**, so the first time, every layout is ticked.
- **Typing a layout's number ticks or unticks it**, and the checklist shows again.
  `default`'s number is refused, since `default` is always linked, and so is anything else that is not a layout's number, saying what the checklist takes.
- **Enter links the ticked layouts and leaves out the rest**, as `--leave-out` does, and keeps that choice.
  The end of input does the same.
  A checklist confirmed as it first showed leaves the settings file as it is.
- **Running `ocnus install` again is how you change your mind.**
  The checklist shows the choice kept, and ticking a layout that was left out links it again.
- **There is no checklist when `install` is piped, or given `--leave-out`.**
  Piped, it keeps the choice as it is.
  Nor is there one while the settings file is not valid settings, since no choice could be kept, and `install` then links every layout, saying why.

## The flag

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

## What leaving a layout out does

- **A layout left out is unlinked.**
  `install` removes its link and its picture's link from Herdr's layouts folder, even when they were linked before, and says so.
  When Herdr is showing it, `install` switches Herdr to `default`, since it cannot switch back to a layout that is gone.
  Ticking it in the checklist, or `--leave-out none`, links it again.
- **The choice is kept in the [settings file](profiles.md)**, as the layouts left out: `"layouts": {"off": ["vibe"]}`.
  `install` with no `--leave-out` keeps it as it is, unless the checklist changes it, and says which layouts it leaves out.
  `--leave-out none` keeps an empty list.
  The file can name `default`, or a layout ocnus does not ship, and neither is left out.
  A `"layouts"` that is not an object whose `"off"` is a list of strings makes the file not valid settings, which `ocnus status` reports, and `install` and `update` then link every layout, saying why.
- **`ocnus update` leaves them out too.**
  It never links a layout left out again, and shows no checklist.
  Since the file names the layouts left out, not the ones linked, a layout ocnus ships later is linked by the next `update`, as any new layout is.
- **`ocnus status` lists each one as `left out`**, with its picture, and does not count it as a problem.
  Before Herdr's first run it lists them as `left out` too, while the rest of the layouts are `waiting`.
- **Herdr's settings button does not show the choice**, which only `ocnus install` changes, with its checklist or with `--leave-out`.
