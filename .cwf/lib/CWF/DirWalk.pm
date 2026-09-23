package CWF::DirWalk;
#
# CWF::DirWalk — run code with the cwd inside a directory reached from a trusted
# anchor by walking one real directory at a time (Task 281).
#
# WHY. A write by path re-resolves every component at the moment of the write, so
# any check made on the path before it is a snapshot a same-uid writer can
# invalidate by swapping a component for a symlink. That matters wherever CwF
# code runs with more reach than the writer who controls the path — above all
# the unsandboxed hooks, whose only bound is the code itself.
#
# WHAT IT GUARANTEES. From the anchor down, each level is lstat'ed (a real
# directory, never a symlink), entered by its one-component name, and the entered
# cwd's dev:ino compared with that lstat. So when $code runs, the cwd is a
# directory that was reached from the anchor through real directories only, and
# a component swapped between the look and the step is caught before anything
# below it is created. Paths $code uses relative to the cwd cannot leave it
# except through a symlink $code itself follows — so $code should open with
# O_NOFOLLOW, or refuse a symlinked name, as it would anywhere.
#
# WHAT IT DOES NOT. The anchor itself is entered by path: choose one the
# adversary cannot move (a primary checkout's git root, whose parent is outside
# the sandbox; a worktree nested inside the repo is not such an anchor). Nor
# does it judge the destination: a real directory the adversary may not write
# is walked into like any other, so the caller bounds $rel. And
# a directory the walk passed through can be renamed while $code runs; the cwd
# then moves with it, which confines $code rather than releasing it.
#
# THE CWD IS RESTORED by fchdir to a handle on the original, not by path, so a
# caller whose own cwd path was renamed meanwhile still returns to the same
# directory. Needs fchdir (Linux, macOS, the BSDs).
#
use strict;
use warnings;
use utf8;
use Exporter 'import';

our @EXPORT_OK = qw(in_dir);

# in_dir($anchor, $rel, $code, %opt)
#
#   $anchor  absolute path of the trusted starting directory
#   $rel     the path below it, '/'-separated; every component a plain name (no
#            empty, '.' or '..' component), so the walk cannot climb
#   $code    called with no arguments, with the cwd at $anchor/$rel
#   %opt     create => N — the LAST N components may be created (mode 0700;
#            EEXIST is accepted, so concurrent creators all succeed). Default 0.
#
# Returns (1, @code_result) once $code has run and the cwd is restored, or
# (0, $why) when the walk refused — $why a human-readable cause naming the
# component; $code is never run after a refusal — or (0, $why, $ran) when the
# cwd could not be restored, $ran true if $code had already run by then.
# An exception from $code propagates, after the cwd is restored. In SCALAR
# context, the success flag alone (a list would bind its last element).
sub in_dir {
    my @r = _in_dir(@_);
    return wantarray ? @r : $r[0];
}

sub _in_dir {
    my ($anchor, $rel, $code, %opt) = @_;
    my @levels = split m{/}, defined $rel ? $rel : '', -1;
    for my $c (@levels) {
        return (0, "'$rel' has an empty, '.' or '..' component")
            if $c eq '' || $c eq '.' || $c eq '..';
    }
    my $create = $opt{create} // 0;
    my $first_created = @levels - $create;

    opendir(my $home, '.') or return (0, "cannot hold the current directory: $!");
    my $ran = 0;
    my ($ok, @r) = eval {
        my $refused = _walk($anchor, \@levels, $first_created);
        defined $refused ? (0, $refused) : do { $ran = 1; (1, $code->()) };
    };
    my $died = $@;
    # Loud, and never success: a caller that went on would resolve its own
    # relative paths from wherever the walk stopped. An exception from $code is
    # never lost to this: a string propagates with the restore failure
    # appended; an exception object propagates unchanged, since folding it into
    # a string would destroy it (the restore failure is then warned).
    unless (chdir $home) {
        my $e = "cannot return to the original directory: $!";
        if ($died) {
            die "$died(and $e)\n" unless ref $died;
            warn "$e\n";
            die $died;
        }
        return (0, $e, $ran);
    }
    closedir $home;
    die $died if $died;
    return ($ok, @r);
}

# Returns undef once the cwd is $anchor/@$levels, else the refusal text.
sub _walk {
    my ($anchor, $levels, $first_created) = @_;
    chdir $anchor or return "cannot enter $anchor: $!";
    my $at = $anchor;
    for my $i (0 .. $#$levels) {
        my $level = $levels->[$i];
        if ($i >= $first_created && !mkdir($level, 0700) && !$!{EEXIST}) {
            return "cannot create $level in $at: $!";
        }
        my @l = lstat $level;
        return "$level in $at is " . (@l ? 'not a directory (or is a symlink)' : "absent ($!)")
            unless @l && -d _;
        chdir $level or return "cannot enter $level in $at: $!";
        my @s = stat '.';
        return "$level in $at was replaced while it was entered"
            unless @s && $s[0] == $l[0] && $s[1] == $l[1];
        $at .= "/$level";
    }
    return;
}

1;
