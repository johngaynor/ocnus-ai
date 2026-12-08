# The hand-off store: a statement against it, and the rows a card has
# there. Sourced by test/run.sh.

# One statement against the hand-off store.
store_q() { sqlite3 -init /dev/null -batch "$HOME/.config/ocnus/ocnus.db" "$1" 2>&1; }
# How many start rows the card $1 has: the rows `task start` records, done
# with build next. The question ocnus's watch asks about a card it could not
# start is no start.
start_rows() { store_q "select count(*) from handoffs where card = '$1' and step = 'start' and status = 'done'"; }
