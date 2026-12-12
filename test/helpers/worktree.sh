# A worktree's copy of ocnus, and a snapshot of the machine, to tell that
# nothing on it changed. Sourced by test/run.sh.

# Make the case's copy of ocnus a worktree's: its .git folder becomes a
# file naming a folder in another repo's worktrees/ folder, as `git worktree
# add` leaves it. The usual copy, with a .git folder, is a main checkout's.
as_worktree() {
  rm -rf "$REPO/.git"
  mkdir -p "$TMP/main/.git/worktrees/repo"
  printf 'gitdir: %s\n' "$TMP/main/.git/worktrees/repo" > "$REPO/.git"
}

# Every folder, file and link under the throwaway HOME, one per line: a file
# with its checksum, a link with where it points. When two snapshots match,
# nothing on the machine changed in between: the projects and their tasks,
# the hand-off store, the env file, Herdr's links, the skills, and Claude
# Code's own file all live under HOME. One perl walks the home and sums each
# file, rather than a cksum or a readlink started for each, so that a
# snapshot starts the same programs however many files there are (LAB-565):
# perl, since macOS's and GNU's stat and readlink differ. The lines keep the
# form they had when find, cksum and readlink made them, kind first, then
# ./path, sorted as LC_ALL=C sorts them, which outside_host in
# test/shared/host.sh and the areas that grep a snapshot rely on.
# The request log is left out: every command that asks Linear adds a line to
# it for each request, a read or one refused after it asked too, since each
# spends the key's requests (linear-usage.sh). A case that checks the log
# reads it itself, as case_guard_runs_the_reads_and_changes_nothing does.
machine_snapshot() {
  (cd "$HOME" && perl -MFile::Find -MDigest::MD5 -e '
    my @paths;
    find({ no_chdir => 1, wanted => sub { push @paths, $File::Find::name } }, ".");
    for my $f (sort @paths) {
      next if $f eq "./.config/ocnus/linear/requests";
      if (-l $f) { printf "link %s -> %s\n", $f, readlink($f) // "" }
      elsif (-f _) {
        my ($size, $sum) = (-s _, "unreadable");
        if (open my $fh, "<:raw", $f) { $sum = Digest::MD5->new->addfile($fh)->hexdigest; close $fh }
        printf "file %s %s %d\n", $f, $sum, $size;
      }
      elsif (-d _) { printf "dir  %s\n", $f }
      else { printf "else %s\n", $f }
    }')
}
