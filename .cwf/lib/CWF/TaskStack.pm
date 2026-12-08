package CWF::TaskStack;
#
# CWF::TaskStack - the task stack: its file format, its rule, its lock and every
# change made to it. The one implementation; every reader and writer of
# .cwf/task-stack calls it (NFR3 of Task 283). The rule is stated once for
# people in .cwf/docs/context/state-tracking.md.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename qw(basename dirname);
use File::Spec;
use Cwd ();
use CWF::Common qw(capture_git);
use CWF::IO qw(read_bytes write_bytes with_flock);
use CWF::TaskPath qw(resolve_any resolve_arg find_base_dir
                     parse_branch parse_dirname format_branch get_parent task_type_of);
use CWF::TaskLayout ();
use CWF::SubtaskGate qw(task_is_terminal);

use constant {
    STACK_FILE => '.cwf/task-stack',
    LOCK_FILE  => '.cwf/task-stack.lock',
    DETACHED   => 'DETACHED',
    STATE_DOC  => '.cwf/docs/context/state-tracking.md',
    # A stack is a handful of dirnames; anything this large is not one.
    STACK_MAX  => 64 * 1024,
    # Hook context never waits on the lock: HOOK_LOCK_TRIES x HOOK_LOCK_WAIT s.
    HOOK_LOCK_TRIES => 20,
    HOOK_LOCK_WAIT  => 0.1,
};

our @EXPORT_OK = qw(
    check checked expected_for_head with_lock read_stack describe_line
    push_task pop_task clear_stack sync_head create_allowed end_guard end_guard_undo
    delete_check delete_pop
    STACK_FILE LOCK_FILE DETACHED STATE_DOC
);

=encoding utf8

=head1 NAME

CWF::TaskStack - the task stack's rule, lock and mutations

=head1 DESCRIPTION

C<.cwf/task-stack> holds task dirnames, bottom first: the top-level task, then
each subtask down to the current one. One C<DETACHED> line may sit on top while
HEAD is detached. The stack is B<valid> when, below any C<DETACHED>, its lines
equal the top task's task-path and the top has not ended (SubtaskGate
terminality). Anything else is B<corrupt>. A valid stack that differs from what
HEAD implies (C<expected_for_head>) is B<out of step>. See
C<.cwf/docs/context/state-tracking.md> for the full statement.

The file and its lock sit at the top of the current worktree, so each worktree
has its own, and its lines resolve against that worktree's task tree. Every
write holds C<LOCK_EX> on C<.cwf/task-stack.lock>, opened without following a
link, and publishes through C<CWF::IO::write_bytes>. A line reaches the filesystem
only through the task resolver; a line that does not resolve is named by its
number, never echoed.

Refusals C<die> with a message ending in a newline; callers print it.

=cut

# The lock is per open file description, so a nested with_lock in this process
# would block on its own lock. The outer hold covers the inner call.
our $HELD = 0;

=head1 FUNCTIONS

=head2 read_stack()

The stack's lines, bottom first, as an arrayref. A missing file, an empty one and
one holding only a newline are all C<[]>. Dies when the file cannot be read or is
not a regular file (a symlink is refused, never followed).

=cut

sub read_stack {
    my ($octets, $why, undef, $detail) = read_bytes(_at(STACK_FILE), max => STACK_MAX);
    unless (defined $octets) {
        return [] if $why eq 'absent';
        $detail = 'a symlink or not a regular file'
            if ($detail // '') =~ /symbolic links|not a regular file/;
        die "task stack: cannot read " . STACK_FILE . " ($detail); remove it and run "
          . "`task-stack sync` on your task's branch\n";
    }
    return [] if $octets eq '' || $octets eq "\n";
    # Each line's own "\n" only: a "\r" stays, so check() can name a CRLF line.
    return [ map { s/\n\z//r } split /^/, $octets ];
}

=head2 check(\@lines)

One verdict for the stack (read when C<\@lines> is omitted), as a hashref:
C<verdict> (C<empty>, C<valid>, C<out_of_step>, C<clean_return>, C<corrupt>),
C<lines>, C<frame> (the lines below any C<DETACHED>), C<top> (the frame's top
task record, when it resolves), C<line_no> and C<class> (corrupt only),
C<expected> and C<head> (from C<expected_for_head>), and C<message>.

=cut

sub check {
    my ($lines) = @_;
    $lines //= read_stack();
    my %v = (lines => $lines);
    my $base = _base();

    for my $i (0 .. $#$lines) {
        my $l = $lines->[$i];
        my $class = $l eq ''                                 ? 'a blank line'
                  : $l =~ /\r\z/                             ? 'a CRLF line ending'
                  : $l =~ /\s/                               ? 'whitespace in the line'
                  : $l eq DETACHED && $i != $#$lines         ? 'DETACHED below the top'
                  :                                            undef;
        return _corrupt(\%v, $i + 1, $class) if defined $class;
    }

    my @frame = @$lines;
    pop @frame if @frame && $frame[-1] eq DETACHED;
    $v{frame} = \@frame;
    if (@frame) {
        my $top = _resolve_line($frame[-1], $base)
            or return _corrupt(\%v, scalar @frame, 'the top does not name a task');
        $v{top} = $top;
        # Task 308: never resolved, so pop still works; push and sync refuse.
        return _corrupt(\%v, scalar @frame, "the top task uses $CWF::TaskPath::V20_NAMES")
            if CWF::TaskPath::is_v20_record($top);
        my @chain = _chain($top, $base);
        for my $i (0 .. ($#frame > $#chain ? $#frame : $#chain)) {
            next if defined $frame[$i] && defined $chain[$i] && $frame[$i] eq $chain[$i];
            my %earlier = map { $_ => 1 } @frame[0 .. $i - 1];
            my $class = $earlier{ $frame[$i] // '' } ? 'a duplicate line'
                      : @frame > @chain              ? 'an extra line below the chain'
                      : @frame < @chain              ? 'a missing ancestor'
                      :                                'a line out of order';
            return _corrupt(\%v, $i + 1, $class);
        }
        return _corrupt(\%v, scalar @frame, 'the top task has ended')
            if task_is_terminal($top);
    }

    my ($expected, $head) = expected_for_head($lines);
    @v{qw(expected head)} = ($expected, $head);
    my $same = sub { my ($x, $y) = @_; join("\n", @$x) eq join("\n", @$y) && @$x == @$y };
    if (!defined $expected || $same->($lines, $expected)) {
        $v{verdict} = @$lines ? 'valid' : 'empty';
    } elsif ($head->{head} ne 'detached' && @$lines && $lines->[-1] eq DETACHED
             && $same->(\@frame, $expected)) {
        $v{verdict} = 'clean_return';
    } else {
        $v{verdict} = 'out_of_step';
        $v{message} = 'the task stack is out of step with HEAD: its top is '
            . _describe_top($lines) . ', and ' . _describe_head($head)
            . '; switch to the task\'s branch, or run `task-stack sync` to follow HEAD';
    }
    return \%v;
}

=head2 expected_for_head(\@lines)

What the stack should be for HEAD, as C<(\@lines, \%head)>. C<head> is
C<detached> (the stack given, or read, with C<DETACHED> on top), C<task> (a task
branch: that task's task-path cut after its deepest task that has not ended;
C<task> holds the record), C<unresolved> (a task-shaped branch whose task does not
resolve here: empty), C<other> (empty) or C<unknown> (git could not say; the
lines are C<undef>).

=cut

sub expected_for_head {
    my ($lines) = @_;
    my ($out, $code) = capture_git({ stderr => 'discard' }, 'symbolic-ref', '-q', '--short', 'HEAD');
    if ($code == 1) {
        my @e = @{ $lines // read_stack() };
        push @e, DETACHED unless @e && $e[-1] eq DETACHED;
        return (\@e, { head => 'detached' });
    }
    return (undef, { head => 'unknown' }) unless $code == 0;
    $out =~ s/\n\z//;

    return ([], { head => 'other' }) unless parse_branch($out);
    my $base = _base();
    my ($task) = resolve_any($out, $base);
    # A v2.0 task's branch is unresolved (Task 308): an empty stack, no refusal.
    return ([], { head => 'unresolved' })
        unless $task && (format_branch(@$task{qw(num type slug)}) // '') eq $out
            && !CWF::TaskPath::is_v20_record($task);

    my @chain = _chain($task, $base);
    for my $i (reverse 0 .. $#chain) {
        my $dir = join '/', $base, @chain[0 .. $i];
        next if task_is_terminal({ full_path => $dir, type => task_type_of($dir) });
        return ([ @chain[0 .. $i] ], { head => 'task', task => $task });
    }
    return ([], { head => 'task', task => $task });
}

=head2 with_lock(\&code, nonblocking => 1)

Runs C<code> holding C<LOCK_EX> on C<.cwf/task-stack.lock> and returns its
result. The lock file is opened with C<O_NOFOLLOW>, so a link there is refused
and its target never created. C<nonblocking> (hook context) retries for about two
seconds and then dies naming C<task-stack sync>; otherwise it waits.

=cut

sub with_lock {
    my ($code, %opt) = @_;
    return $code->() if $HELD;

    my $lock = _at(LOCK_FILE);
    # As atomic_write_text does for the stack itself, the directory is made
    # when absent; an existing link there is not followed by the open.
    mkdir dirname($lock), 0700 unless -e dirname($lock) || -l dirname($lock);

    # The code's result is carried out through the closure, in the caller's
    # context, because with_flock returns only the lock outcome.
    my $want = wantarray;
    my (@r, $r);
    my ($got, $why) = with_flock($lock, 'ex',
        $opt{nonblocking} ? HOOK_LOCK_TRIES * HOOK_LOCK_WAIT : undef,
        sub {
            local $HELD = 1;
            if ($want) { @r = $code->() } elsif (defined $want) { $r = $code->() } else { $code->() }
        });
    if ($got eq 'timeout') {
        die "task stack: the lock is held by another operation; run `task-stack sync` "
          . "once it has finished\n";
    }
    if ($got eq 'unlockable') {
        die "task stack: cannot open the lock " . LOCK_FILE . " (it is a symlink; remove it)\n"
            if $why eq 'symlink';
        die "task stack: the lock " . LOCK_FILE . " is not a regular file; remove it\n"
            if $why eq 'not-regular';
        die "task stack: cannot lock " . LOCK_FILE . " ($why)\n";
    }
    return $want ? @r : $r;
}

=head2 describe_line($line, $n)

A line as it may be printed: the canonical dirname when it names a task,
C<DETACHED>, or C<line N> with the reason. Never the line's own bytes otherwise.

=cut

sub describe_line {
    my ($line, $n) = @_;
    return DETACHED if $line eq DETACHED;
    return $line if _resolve_line($line, _base());
    return "line $n (does not name a task)";
}

=head2 push_task($id)

Pushes the task C<$id> names (any task-id) where creation would put it: a
top-level task onto an empty stack, a subtask onto its parent. Writes the
resolver's dirname, never C<$id>. Returns the dirname; dies on refusal.

=cut

sub push_task {
    my ($id) = @_;
    return with_lock(sub {
        my $v = checked();
        my ($task, $err) = resolve_arg(undef, undef, $id, _base());
        die "task stack: cannot push: $err\n" unless $task;
        my $name  = basename($task->{full_path});
        my @frame = @{ $v->{frame} };
        my $why = _placement_refusal($task->{num}, \@frame, $v->{top});
        $why //= 'it is a subtask of a different task directory'
            if @frame && dirname($task->{full_path}) ne $v->{top}{full_path}
               && $task->{num} =~ /\./;
        $why //= 'it has ended' if task_is_terminal($task);
        die "task stack: cannot push $name: $why\n" if defined $why;
        my @lines = (@frame, $name, (@{ $v->{lines} } > @frame ? DETACHED : ()));
        _write(\@lines);
        return $name;
    });
}

=head2 pop_task()

Removes the top line, whatever it is, without checking the rule: pop is a
repair. Returns the popped line as C<describe_line> prints it; dies when the
stack is empty.

=cut

sub pop_task {
    return with_lock(sub {
        my @lines = @{ read_stack() };
        die "task stack: the stack is empty\n" unless @lines;
        my $shown = describe_line($lines[-1], scalar @lines);
        pop @lines;
        _write(\@lines);
        return $shown;
    });
}

=head2 clear_stack()

Empties the stack without checking the rule (a repair). Returns the number of
lines removed.

=cut

sub clear_stack {
    return with_lock(sub {
        my $n = @{ read_stack() };
        _write([]);
        return $n;
    });
}

=head2 sync_head(@hook_args)

Makes the stack what HEAD implies. Called by the post-checkout part with git's
three arguments (a file checkout, flag C<0>, changes nothing; the lock is not
waited for), and by C<task-stack sync> with none (the lock is waited for). The
hook call does nothing when C<CWF_STACK_OP> is set: a CwF operation moving HEAD
owns the stack. A manual sync ignores it, so a stray export cannot silence the
repair.

HEAD attached: the stack becomes C<expected_for_head>; a corrupt stack is
replaced, with a warning naming what was replaced (this is its repair). HEAD
detached: C<DETACHED> is pushed unless already on top, over whatever is there.
When the stack changed and tracked files are modified, a warning names the old
and new top and the files. Returns 1 when the stack changed, else 0.

=cut

sub sync_head {
    my @args = @_;
    my $hook = @args >= 3;
    return 0 if $hook && ($ENV{CWF_STACK_OP} || $args[2] eq '0');

    return with_lock(sub {
        my $old = read_stack();
        my $v = check($old);
        my ($new, $head) = expected_for_head($old);
        return 0 unless defined $new;
        if ($head->{head} eq 'unresolved') {
            _warn('the checked-out branch looks like a task branch, but no task in this '
                . 'checkout matches it, so the task stack is now empty');
        }
        if ($v->{verdict} eq 'corrupt' && $head->{head} ne 'detached') {
            _warn("replaced a corrupt task stack (line $v->{line_no}: $v->{class}) "
                . 'with the stack for the checked-out branch');
        }
        return 0 if join("\n", @$old) eq join("\n", @$new) && @$old == @$new;
        _write($new);
        _warn_dirty($old, $new);
        return 1;
    }, nonblocking => $hook);
}

=head2 create_allowed($num)

Dies unless task C<$num> may be created now: a top-level task onto an empty
stack, a subtask onto its parent on top. Checks the rule first. Called before
anything is created, so a refusal leaves nothing behind.

=cut

sub create_allowed {
    my ($num) = @_;
    return with_lock(sub {
        my $v = checked();
        my $why = _placement_refusal($num, $v->{frame}, $v->{top});
        die "task stack: cannot create task $num: $why\n" if defined $why;
        return 1;
    });
}

=head2 end_guard($file, $new_status, \&write)

Wraps the status write C<write> of C<$new_status> into C<$file>. When the write
would end the file's task (SubtaskGate, asked with the write as an override), the
task must be the top: otherwise it dies and nothing is written. The write runs
under the lock; the task is popped only once the file on disk says it has ended.
A write on a task that has already ended pops it if it is still on top (the rerun
of an interrupted end). Any other write runs unguarded. Returns C<write>'s result.

=cut

sub end_guard {
    my ($file, $new_status, $write) = @_;
    my $task = _task_of_file($file);
    return $write->() unless $task;

    my $name   = basename($task->{full_path});
    my $before = task_is_terminal($task);
    my $after  = task_is_terminal($task, { basename($file) => $new_status });

    if (!$before && $after) {
        return with_lock(sub {
            my $v = checked();
            my @frame = @{ $v->{frame} };
            unless (@frame && $frame[-1] eq $name) {
                my $where = @frame ? 'the top is ' . _describe_top($v->{lines})
                                   : 'the stack is empty';
                die "task stack: task $task->{num} is not the top of the task stack ($where), "
                  . "so it cannot end here; switch to its branch (or run `task-stack sync` "
                  . "there) and retry\n";
            }
            my $result = $write->();
            _pop_frame_top($v->{lines}) if task_is_terminal($task);
            return $result;
        });
    }

    my $result = $write->();
    with_lock(sub {
        my $lines = read_stack();
        my @frame = @$lines;
        pop @frame if @frame && $frame[-1] eq DETACHED;
        _pop_frame_top($lines) if @frame && $frame[-1] eq $name && task_is_terminal($task);
    }) if $before;
    return $result;
}

=head2 end_guard_undo($file, \&restore)

Undoes an C<end_guard> write whose commit then failed (Task 317): C<restore>
writes the old status back first, so the task has not ended, and only then is it
pushed back if C<end_guard> had popped it (C<push_task> refuses an ended task).
Returns 1; dies, naming the step, when either fails.

=cut

sub end_guard_undo {
    my ($file, $restore) = @_;
    eval { $restore->(); 1 } or die "restoring the status failed: $@";
    my $task = _task_of_file($file);
    return 1 unless $task && !task_is_terminal($task);
    my $name = basename($task->{full_path});
    # Read and pushed under one lock, as end_guard decides and acts; push_task
    # takes it re-entrantly.
    eval {
        with_lock(sub {
            push_task($task->{num}) unless grep { $_ eq $name } @{ checked()->{frame} };
        });
        1;
    } or die "the status was restored, but pushing the task back failed: $@";
    return 1;
}

=head2 delete_check($dirname, $num)

Delete's stack check (FR5), under the lock: the stack's top below any
C<DETACHED> must be C<$dirname>, whether or not it still resolves (a rerun after
the directory was removed). Otherwise the rule is checked and the delete refused.

=cut

sub delete_check {
    my ($dirname, $num) = @_;
    return with_lock(sub {
        my $lines = read_stack();
        my @frame = @$lines;
        pop @frame if @frame && $frame[-1] eq DETACHED;
        return 1 if @frame && $frame[-1] eq $dirname;
        my $v = checked();
        my $where = @{ $v->{frame} } ? 'the top is ' . _describe_top($v->{lines})
                                     : 'the stack is empty';
        die "task stack: task $num is not the top of the task stack ($where); only the "
          . "task on top can be deleted\n";
    });
}

=head2 delete_pop($dirname)

Delete's last step: pops C<$dirname> when it is the top below any C<DETACHED>,
then pushes C<DETACHED> when HEAD is detached, as delete leaves it. Returns 1 when
the stack changed.

=cut

sub delete_pop {
    my ($dirname) = @_;
    return with_lock(sub {
        my @lines = @{ read_stack() };
        my @was = @lines;
        pop @lines if @lines && $lines[-1] eq DETACHED;
        pop @lines if @lines && $lines[-1] eq $dirname;
        my (undef, $code) = capture_git({ stderr => 'discard' }, 'symbolic-ref', '-q', 'HEAD');
        push @lines, DETACHED if $code == 1;
        return 0 if join("\n", @lines) eq join("\n", @was) && @lines == @was;
        _write(\@lines);
        return 1;
    });
}

=head2 checked()

A checking operation's check (FR1), under the lock the caller holds: a corrupt
stack dies with the line and the repair, an out-of-step one warns, and a clean
return drops the sentinel before the operation goes on. Returns C<check>'s
verdict, updated for the drop.

=cut

sub checked {
    my $v = check();
    die "task stack: $v->{message}\n" if $v->{verdict} eq 'corrupt';
    if ($v->{verdict} eq 'clean_return') {
        my @lines = @{ $v->{frame} };
        _write(\@lines);
        $v->{lines}   = \@lines;
        $v->{verdict} = @lines ? 'valid' : 'empty';
    }
    _warn($v->{message}) if $v->{verdict} eq 'out_of_step';
    return $v;
}

# --- private ---------------------------------------------------------------

sub _corrupt {
    my ($v, $n, $class) = @_;
    @$v{qw(verdict line_no class)} = ('corrupt', $n, $class);
    $v->{message} = "the task stack is corrupt at line $n ($class). Repair it: switch to "
        . "your task's branch (or run `task-stack sync` on it), or `task-stack clear` and "
        . "then `task-stack push <task>`; see " . STATE_DOC;
    return $v;
}

# The record for a line only when the line is exactly that task's dirname: a
# task-num, slug or near-miss that resolve_any would also accept is not a line.
sub _resolve_line {
    my ($line, $base) = @_;
    return undef unless defined $base && CWF::TaskLayout::clamp_name($line);
    return undef unless parse_dirname($line);
    my ($t) = resolve_any($line, $base);
    return $t && basename($t->{full_path}) eq $line ? $t : undef;
}

# The task's task-path elements, top-level first.
sub _chain {
    my ($task, $base) = @_;
    return split m{/}, File::Spec->abs2rel($task->{full_path}, $base);
}

# Why task $num cannot go on the frame, or undef. $top is the frame top's record.
sub _placement_refusal {
    my ($num, $frame, $top) = @_;
    my $parent = get_parent($num);
    unless (defined $parent) {
        return undef unless @$frame;
        return 'a top-level task starts on an empty stack, and the top is '
            . basename($top->{full_path}) . '; end or delete it first';
    }
    return "its parent task $parent is not on the task stack; switch to $parent\'s branch first"
        unless @$frame;
    return "its parent task $parent is not the top of the task stack (the top is "
        . basename($top->{full_path}) . ')' unless $top->{num} eq $parent;
    return undef;
}

sub _pop_frame_top {
    my ($lines) = @_;
    my @l = @$lines;
    my $detached = @l && $l[-1] eq DETACHED ? pop @l : undef;
    pop @l;
    push @l, DETACHED if $detached;
    _write(\@l);
    return;
}

# A stack path at the top of the current worktree, so each worktree has its own
# and a helper run from a subdirectory finds it; the relative name outside git.
sub _at {
    my ($rel) = @_;
    my ($top, $code) = capture_git({ stderr => 'discard' }, 'rev-parse', '--show-toplevel');
    $top =~ s/\n\z//;
    return $code == 0 && length $top ? "$top/$rel" : $rel;
}

# The task tree the stack's lines name: the current worktree's, like the stack
# itself. find_base_dir answers the main tree's, so in a linked worktree a
# workflow file there would match no task and its end would go unguarded.
sub _base {
    my $here = _at('implementation-guide');
    return -d $here ? $here : find_base_dir();
}

sub _write {
    my ($lines) = @_;
    my $path = _at(STACK_FILE);
    my @st = lstat $path;
    die "task stack: " . STACK_FILE . " is a symlink or not a regular file; remove it\n"
        if @st && (-l _ || !-f _);
    write_bytes($path, @$lines ? join("\n", @$lines) . "\n" : '', mode => 0600);
    return;
}

# The task owning a workflow file, or undef when the file is not in one.
sub _task_of_file {
    my ($file) = @_;
    my $dir  = Cwd::realpath(dirname(File::Spec->rel2abs($file))) // return undef;
    my $base = _base() // return undef;
    my ($t)  = resolve_any(basename($dir), $base);
    return undef unless $t;
    my $real = Cwd::realpath($t->{full_path});
    return defined $real && $real eq $dir ? $t : undef;
}

sub _describe_top {
    my ($lines) = @_;
    return 'empty' unless @$lines;
    return describe_line($lines->[-1], scalar @$lines);
}

sub _describe_head {
    my ($head) = @_;
    return 'HEAD is detached'                                  if $head->{head} eq 'detached';
    return 'the branch is task ' . basename($head->{task}{full_path}) . "'s"
        if $head->{head} eq 'task';
    return 'the branch names no task in this checkout'         if $head->{head} eq 'unresolved';
    return 'the branch is not a task branch';
}

sub _warn { warn "[CWF] WARNING: $_[0]\n"; return }

# Tracked files modified when the stack changed. A path prints only when every
# segment passes clamp_name; the rest are counted.
sub _warn_dirty {
    my ($old, $new) = @_;
    my ($out, $code) = capture_git({ stderr => 'discard', env => { GIT_OPTIONAL_LOCKS => '0' } },
        'status', '--porcelain', '-z', '--untracked-files=no');
    return unless $code == 0 && length $out;
    my @fields = split /\0/, $out;
    my (@shown, $hidden);
    while (defined(my $f = shift @fields)) {
        next unless length $f > 3;
        my ($xy, $path) = (substr($f, 0, 2), substr($f, 3));
        shift @fields if $xy =~ /[RC]/;       # the rename's source follows
        if (grep { !defined CWF::TaskLayout::clamp_name($_) } split m{/}, $path) { $hidden++ }
        else { push @shown, $path }
    }
    return unless @shown || $hidden;
    _warn('the task stack changed from ' . _describe_top($old) . ' to ' . _describe_top($new)
        . ' with uncommitted changes: ' . join(', ', @shown)
        . ($hidden ? (@shown ? ' and ' : '') . "$hidden file(s) with unprintable names" : ''));
    return;
}

1;
