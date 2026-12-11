# The `layout-switch` mod

A dropdown that shows the current layout and switches to another.

- **The menu lists every layout Herdr knows but `win98`**, in the order Herdr gives them: Herdr's own `main` and `terminals`, ocnus's `default`, `gym`, `hive`, `showcase` and `vibe`, and any layout you make.
  It is as tall as the layouts it lists, a row for each.
- **It leaves out `win98`, Herdr 98**, one of Herdr's stock layouts, which is not part of ocnus.
  It is hidden, not deleted, because Herdr writes its layout, mod and theme again on every start, so deleting them would not last.
  Which layouts the menu lists is worked out in `shown.js`, which the tests run with node.
- **When `win98` is the current layout, the button still says so**, and the menu still switches away from it to any layout it lists.
  That happens when it is picked from Herdr's own command palette or settings, which still offer it, since they are Herdr's and not ocnus's.
