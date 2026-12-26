package CWF::SubtaskGate;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::Common ();
use CWF::IO ();
use CWF::MarkdownParser ();
use CWF::TaskPath qw(resolve find_children);
use CWF::TaskState qw(state_done status_get status_is_terminal);
use CWF::TaskLayout ();
use CWF::WorkflowFiles ();
use File::Basename ();

our @EXPORT_OK = qw(
    nonterminal_children
    planned_subtasks
    out_of_order
    task_is_terminal
    phase_is_gated
    format_blocked
);

our $VERSION = '1.0.0';

=encoding utf8

=head1 NAME

CWF::SubtaskGate - Refuse a parent task's exec and later phases while any child
or planned subtask is outstanding

=head1 SYNOPSIS

    use CWF::SubtaskGate qw(nonterminal_children phase_is_gated format_blocked);

    if (phase_is_gated($letter)) {
        my @blocked = nonterminal_children($task_num);
        if (@blocked) {
            warn format_blocked($task_num, $letter, \@blocked);
            exit 3;
        }
    }

=head1 DESCRIPTION

A subtask is blocking by definition: work that must not block its parent belongs
in a top-level follow-up task, not a subtask. This module answers one question —
"may task N enter phase L?" — and is the single source of truth for the gated
phase set, for child terminality, and for the operator-facing refusal message.

The gate fires on phase B<entry>, never on subtask creation, so decomposing a
task mid-implementation cannot deadlock it. Creation is only judged for its
order (C<out_of_order>), and is refused for want of a reason, never outright.

=head2 Planned subtasks

A parent's C<d-implementation-plan.md> lists the subtasks it plans, under
C<## Planned Subtasks>: the word C<none>, or one C<- 1.2: what it covers> item
each, in the order they are to be done. The gate also holds the parent for every
one of them that is not in this checkout, so it cannot open before they exist.
A plan without the section, as every plan made before Task 344, adds nothing. A
section that is there but cannot be read for certain holds the parent.

=head2 Terminality

A child is terminal only if all three conditions hold:

=over 4

=item 1. B<Completeness> — every workflow file its task type expects is present.

=item 2. B<Parseability> — each of those files yields a status other than C<Unknown>.

=item 3. B<Closure> — every one of those statuses is terminal.

=back

Conditions 1 and 2 are not redundant with 3: they name what blocks. Since Task
285 C<CWF::TaskState::state_done> also counts an absent or unparseable phase as
0%, so the score and the gate agree, but the gate does not read the score.

=head2 The legacy-directory carve-out

Task 260 added C<b-requirements-plan.md> to the C<bugfix>, C<chore> and
C<hotfix> expected sets. Because the default set is keyed by task type alone, the
change is B<retroactive>: it altered what every already-existing directory of
those types is expected to hold. The rule that answers this now lives in
C<CWF::TaskLayout::resolve> (Task 285), and applies to B<unrecorded> tasks only:
an unrecorded v2.1 C<bugfix>/C<chore>/C<hotfix> directory that holds B<no>
C<b-> entry at all does not have C<b-> in its phase set, so it is never
missing. A partially written C<b-> still blocks, which is what condition 1
exists for. C<feature> and C<discovery> are unaffected: they always had the
phase, so an absent C<b-> there is a genuine gap. A task that B<records> its
phase set gets no carve-out: its record says whether it was given C<b->.

Note the asymmetry this shares with the requirements check in
C<plan-mechanical-check>: neither can distinguish a pre-change directory from
one whose requirements phase was deliberately deleted. The changeset diff is the
remaining control in both cases.

=cut

# Phases that consume a subtask's outcome, and so may not begin before it lands.
my %GATED_PHASES = map { $_ => 1 } qw(f g h i j);

=head1 FUNCTIONS

=head2 phase_is_gated($letter)

True when phase C<$letter> may not begin while a child subtask is non-terminal.
The planning phases (a-e) are ungated: a parent must be free to plan the work
that its subtasks will carry out.

=cut

sub phase_is_gated {
    my ($letter) = @_;
    return 0 unless defined $letter;
    return $GATED_PHASES{$letter} ? 1 : 0;
}

=head2 nonterminal_children($num, $base_dir)

Returns the list of direct children of task C<$num> that are not terminal, each
as a hashref of C<num>, C<type>, C<percent>, C<undeterminable>, and
C<blocking_phases> (an arrayref of C<[ filename, status ]> pairs, where status is
the literal C<missing> for an absent file, or C<not a regular file> for one
present in some other form — a symlink, a directory).

C<undeterminable> is true when the child's phase set could not be determined at
all:

=over

=item * C<blocking_phases> carries one explanatory pair whose first element is
B<not a filename>. Render the flag, not the pair; C<format_blocked> does.

=back

C<percent> is C<undef> whenever there was nothing to measure — which is B<not>
the same set of cases as C<undeterminable>, and the difference is why they are
two fields rather than one. An undeterminable set has no denominator; but a
directory whose phase set resolved and whose files are all present, with not one
parseable status among them, also has nothing to measure and is B<not>
undeterminable. Check C<defined> on C<percent> in its own right.

The planned subtasks add two more kinds of item: C<{ damaged =E<gt> $cause }> when the
list cannot be read, and C<{ num, absent =E<gt> 1, branch }> for one not in this
checkout, C<branch> being 1, 0, or undef when the branches could not be read. The
order is that in which to deal with them: the damaged list, the children, the
absent ones that have or may have a branch, then those to create.

An empty list means the gate permits entry. Dies when C<$num> cannot be resolved —
an unresolvable task must fail closed, never read as "no children".

Only direct children are examined. Each child's own gate is what holds back its
grandchildren, so the invariant propagates by induction.

=cut

sub nonterminal_children {
    my ($num, $base_dir) = @_;

    my $task = resolve($num, $base_dir)
        or die "CWF::SubtaskGate: cannot resolve task: $num\n";

    my $plan = planned_subtasks($task) // { nums => [] };
    my @blocked = defined $plan->{damaged} ? ({ damaged => $plan->{damaged} }) : ();
    my %here;
    for my $child (find_children($task->{num}, $base_dir)) {
        $here{ $child->{num} } = 1;
        # A v2.0 child is not read and does not block (Task 308): one notice.
        if (CWF::TaskPath::is_v20_record($child)) {
            my $name = CWF::TaskLayout::clamp_name(File::Basename::basename($child->{full_path})) // '(withheld)';
            warn "[CWF] notice: subtask $name uses $CWF::TaskPath::V20_NAMES; "
               . "it is not read and does not block this task\n";
            next;
        }
        # Out of band, not encoded into the payload. The contract two layers
        # down chose `determined => 0|1` precisely so this fact never has to be
        # read back out of the value's content; signalling it here as a magic
        # [ '(phase set)', 'undeterminable' ] pair and matching on the spelling
        # would reintroduce that shape inside the function being fixed.
        my ($undeterminable, @blocking) = _blocking_phases($child);
        next unless @blocking;

        push @blocked, {
            num             => $child->{num},
            type            => $child->{type},
            # The hand-rolled pre-check that used to sit here — `$undeterminable
            # ? undef : state_done(...)` — is gone (Task 265). state_done now
            # answers undef itself when there is nothing to measure against, so
            # asking it and reading the answer is the whole of it. Scalar
            # context, per that function's contract.
            percent         => scalar state_done($child->{full_path}),
            undeterminable  => $undeterminable,
            blocking_phases => \@blocking,
        };
    }

    # git is asked only when there is something to ask about.
    if (my @absent = grep { !$here{$_} } @{ $plan->{nums} // [] }) {
        my $branches = _branch_nums($task->{full_path});
        my @items = map { { num => $_, absent => 1,
                            branch => $branches ? ($branches->{$_} ? 1 : 0) : undef } } @absent;
        push @blocked, (grep { $_->{branch} // 1 } @items), (grep { !($_->{branch} // 1) } @items);
    }

    return @blocked;
}

=head2 planned_subtasks($task)

Reads the list of planned subtasks from the plan of C<$task>, a C<CWF::TaskPath>
record. Returns C<undef> when the plan has no such section (or there is no plan),
C<{ nums =E<gt> [...] }>, or C<{ damaged =E<gt> $cause }>. The cause is fixed words and at
most a line number: the plan's own text never reaches it.

=cut

my $PLAN_FILE = 'd-implementation-plan.md';
my $SECTION   = 'Planned Subtasks';

sub planned_subtasks {
    my ($task) = @_;
    return undef if CWF::TaskPath::is_v20_record($task);

    my ($text, $why) = CWF::IO::read_text("$task->{full_path}/$PLAN_FILE");
    unless (defined $text) {
        return $why eq 'absent' ? undef : { damaged => "$PLAN_FILE cannot be read as a plain text file" };
    }
    my @lines = split /^/, $text;
    my $heads = CWF::MarkdownParser::headings(\@lines, scalar CWF::MarkdownParser::fence_map(\@lines));
    my @at = grep { $heads->[$_]{level} == 2 && $heads->[$_]{title} eq $SECTION } 0 .. $#$heads;
    return { damaged => "the section \"## $SECTION\" is there twice (line " . ($heads->[ $at[1] ]{idx} + 1) . ')' }
        if @at > 1;

    unless (@at) {
        # A heading meant to be the section must not read as "no section": that
        # opens the gate.
        my $near = sub { (lc($_[0] // '') =~ s/[\s-]+//gr) =~ /\Aplannedsubtasks?\z/ };
        for my $h (@$heads) {
            return { damaged => 'the heading on line ' . ($h->{idx} + 1) . " is not exactly \"## $SECTION\"" }
                if $near->($h->{title});
        }
        # What is left is in a code fence. A forgotten closing fence can be closed
        # by the next block's, so whether the fences pair up proves nothing.
        for my $i (0 .. $#lines) {
            return { damaged => "\"## $SECTION\" is only there inside a code fence (line " . ($i + 1)
                              . '): close the fence above it, or add the section' }
                if $near->((CWF::MarkdownParser::heading_of($lines[$i]))[1]);
        }
        return undef;
    }

    my $start = $heads->[ $at[0] ]{idx};
    my $end   = CWF::MarkdownParser::heading_extent($heads, $at[0], $#lines);
    my (@nums, %seen, $none);
    for my $i ($start + 1 .. $end) {
        (my $line = $lines[$i]) =~ s/[ \t]*\r?\n?\z//;
        my $at = 'line ' . ($i + 1);
        return { damaged => "$at holds a control character" } if $line =~ /(?!\t)\p{Cc}/;
        next if $line eq '';
        return { damaged => "it is not filled in ($at still holds the template's text)" } if $line =~ /\A</;
        if ($line eq 'none' && !$none && !@nums) { $none = 1; next }
        if (!$none && $line =~ /\A- ($CWF::TaskPath::TASK_NUM_RE):[ \t]+\S/a) {
            my $n = $1;
            return { damaged => "the number on $at is not one of a subtask directly under task $task->{num}" }
                unless $n =~ /\A\Q$task->{num}\E\.[0-9]+\z/a;
            return { damaged => "$at lists a subtask a second time" } if $seen{$n}++;
            push @nums, $n;
            next;
        }
        next if @nums && $line =~ /\A[ \t]/;
        return { damaged => "$at is neither \"none\" alone nor an item like \"- $task->{num}.1: what it covers\"" };
    }
    return { damaged => "the section \"## $SECTION\" is empty" } unless $none || @nums;
    return { nums => \@nums };
}

# The task numbers that have a local branch, as a set; undef when git cannot say.
# Not TaskPath::branch_exists: it needs a full branch name and matches a glob. A
# checkpoints branch counts: alone, it is a subtask that was made and not merged.
sub _branch_nums {
    my ($dir) = @_;
    my ($out, $code) = CWF::Common::capture_git({ chdir => $dir, stderr => 'discard' },
                                                'for-each-ref', '--format=%(refname)', 'refs/heads/');
    return undef if $code;
    return { map { my ($n) = CWF::TaskPath::parse_branch($_); defined $n ? ($n => 1) : () }
             $out =~ m{^refs/heads/(.+)$}mg };
}

=head2 out_of_order($num, $base_dir)

Why creating subtask C<$num> now would be out of order: a list of causes, as text
ready to print, empty when it is in order. The order is the parent's planning
first, then its subtasks one at a time, each ended and merged before the next.
Whatever cannot be judged is a cause. Dies when the parent cannot be resolved.

=cut

sub out_of_order {
    my ($num, $base_dir) = @_;
    my $parent = resolve(CWF::TaskPath::get_parent($num), $base_dir)
        or die "CWF::SubtaskGate: cannot resolve the parent of task: $num\n";
    my $p   = $parent->{num};
    my @why = _open_planning($parent);

    my %said = ($num => 1);
    my %here;
    for my $child (find_children($p, $base_dir)) {
        my $n = $child->{num};
        $here{$n} = 1;
        next if CWF::TaskPath::is_v20_record($child) || task_is_terminal($child) || $said{$n}++;
        push @why, "subtask $n is unfinished: end it and merge it first";
    }

    my $branches = _branch_nums($parent->{full_path});
    for my $n (sort { CWF::TaskPath::version_compare($a, $b) } keys %{ $branches // {} }) {
        next if $here{$n} || $n !~ /\A\Q$p\E\.[0-9]+\z/a || $said{$n}++;
        push @why, "subtask $n is on its own branch and not in this checkout: end it there, then merge it";
    }

    # The new branch would start from a sibling's, whose work is not merged yet.
    my ($head) = CWF::Common::capture_git({ chdir => $parent->{full_path}, stderr => 'discard' },
                                          'symbolic-ref', '--short', '-q', 'HEAD');
    my ($on) = CWF::TaskPath::parse_branch(($head // '') =~ s/\n\z//r);
    if (defined $on && $on =~ /\A(\Q$p\E\.[0-9]+)(?:\.|\z)/a && !$said{$1}++) {
        push @why, "the branch of subtask $1 is checked out: merge it and check out the branch of task $p first";
    }
    push @why, 'the local branches could not be read, so another subtask may be under way' unless $branches;
    return @why;
}

# The planning phases (the ungated ones) of $parent that are not closed. Closed is
# what `workflow-manager control` calls it: Finished and committed as such.
sub _open_planning {
    my ($parent) = @_;
    my $p      = $parent->{num};
    my $layout = CWF::TaskLayout::resolve($parent->{full_path}, $parent->{type});
    # Before the loop: with no list there is nothing to loop over, which would
    # read as "all closed".
    return "the phases of task $p cannot be determined, so its planning counts as open"
        unless $layout->{determined};

    require CWF::Seal;    # only creation needs it, and the gate runs in hooks
    my @open;
    for my $file (@{ $layout->{files} }) {
        next if phase_is_gated(CWF::WorkflowFiles::phase_letter_of($file));
        my $closed = eval {
            my $status = status_get("$parent->{full_path}/$file");
            $status eq 'Finished' ? defined CWF::Seal::phase_closed($parent, $file) ? 1 : 0
                                  : status_is_terminal($status) ? 1 : 0;
        };
        next if $closed;
        (my $phase = $file) =~ s/\.md\z//;
        push @open, "$file of task $p "
            . (defined $closed ? 'is not closed' : 'cannot be judged closed or not')
            . " (see `workflow-manager control --current-phase=$phase --task-num=$p`)";
    }
    return @open;
}

=head2 task_is_terminal($task, \%override)

True when the task C<$task> (a C<CWF::TaskPath> record) is terminal by the rule
above: its phase set determinable and nothing blocking. C<\%override>, optional,
maps a workflow file's basename to a status read in place of the file's own, so a
caller can ask whether a status write B<would> end the task without making it.
C<CWF::TaskStack> uses both forms; "ended" and "does not block its parent" are
one judgement.

=cut

sub task_is_terminal {
    my ($task, $override) = @_;
    my ($undeterminable, @blocking) = _blocking_phases($task, $override);
    return !$undeterminable && !@blocking ? 1 : 0;
}

=head2 format_blocked($num, $letter, \@blocked)

Renders the refusal message shown to the operator. Call sites print it verbatim,
so statuses — which C<status_get> returns unvalidated — are clamped first.

=cut

sub format_blocked {
    my ($num, $letter, $blocked) = @_;

    my @children = grep { !$_->{absent} && !defined $_->{damaged} } @$blocked;
    my @planned  = grep {  $_->{absent} ||  defined $_->{damaged} } @$blocked;
    my $msg = "[CWF] BLOCKED: task $num cannot enter phase $letter\n";
    $msg .= _format_children(\@children) if @children;
    $msg .= "\n" if @children && @planned;
    $msg .= _format_planned($num, $letter, \@planned) if @planned;
    return $msg;
}

sub _format_planned {
    my ($num, $letter, $planned) = @_;
    my $msg = '';
    for my $item (@$planned) {
        $msg .= defined $item->{damaged}
            ? "  the list of planned subtasks cannot be used: $item->{damaged}\n"
            : "  planned subtask $item->{num} is not in this checkout: "
              . (!defined $item->{branch} ? 'merge its branch if it has one, otherwise create it '
                                            . '(the local branches could not be read)'
                 : $item->{branch}        ? 'end it on its branch, then merge it'
                 : "create it, or drop it: remove its line from the list,\n"
                   . '    or write "none" if it is the only one') . "\n";
    }
    # f, g and j are the reviewed phases from exec on; an edit is committed with one.
    my $with = $letter =~ /\A[gj]\z/ ? $letter : 'f';
    return $msg
        . "\nThe list is \"## $SECTION\" in $PLAN_FILE of task $num. To change it, edit it on\n"
        . "that task's branch, then commit the edit:\n"
        . "  .cwf/scripts/command-helpers/cwf-seal work $num $with --co-developed-by='<Model> <model-id>'\n"
        . "Parent plans first, then subtasks in turn: .cwf/docs/workflow/decomposition-guide.md\n";
}

sub _format_children {
    my ($children) = @_;
    my $count = scalar @$children;
    my $noun  = $count == 1 ? 'subtask' : 'subtasks';

    my $msg = "  $count $noun not in a terminal status:\n";

    for my $child (@$children) {
        # One statement per fact. For an undeterminable child the substituted
        # text replaces BOTH the percentage and the phase detail — the detail
        # would otherwise render the same fact a second time as
        # "(phase set): undeterminable".
        if ($child->{undeterminable}) {
            $msg .= "    $child->{num} ($child->{type}) — phase set undeterminable\n";
            next;
        }

        # Statuses are read unvalidated and printed verbatim into model context:
        # a value the status clamp cannot vouch for is withheld, never repaired.
        my $detail = join ', ',
            map { "$_->[0]: " . (CWF::TaskLayout::clamp_status_value($_->[1]) // '(withheld)') }
            @{ $child->{blocking_phases} };

        # percent can be undef WITHOUT the phase set being undeterminable
        # (Task 265): the set resolved, the files are on disk, and not one of
        # their statuses could be parsed. That is a third state, and printing
        # "%" after nothing — or worse, letting an uninitialised value render as
        # "0%" — would report the most damaged directory in the tree as the
        # least progressed one.
        my $pct = defined $child->{percent} ? "$child->{percent}%"
                                            : 'completion unknown';
        $msg .= "    $child->{num} ($child->{type}) — $pct — $detail\n";
    }

    $msg .= "\nA subtask blocks its parent until it is Finished, Skipped, or Cancelled.\n"
          . "Work that should not block the parent belongs in a top-level follow-up\n"
          . "task, not a subtask.\n";

    return $msg;
}

=head1 PRIVATE FUNCTIONS

=cut

# Returns ($undeterminable, @blocking): a flag, then every expected workflow
# file that keeps this child from being terminal, as [ filename, status ] pairs.
# An empty @blocking means the child is terminal.
#
# The flag is a separate return value rather than a distinguished entry in
# @blocking, so no caller has to recognise the condition by the spelling of a
# sentinel. When it is set, @blocking carries a single explanatory pair whose
# first element is not a filename — format_blocked renders the flag and does not
# read that pair.
#
# The expected set comes from CWF::TaskLayout — the same owner state_done
# aggregates over, so the completeness check and the closure check can never
# disagree about which files should be present.
#
# It takes compare()'s answer rather than running its own -f loop, and the
# difference is a fail-open this consumer could not afford: -f FOLLOWS SYMLINKS,
# so a symlinked a-task-plan.md pointing at any readable Finished file would
# have satisfied the check here and let the child stop blocking its parent.
# compare() classifies on lstat, so a symlink of an expected name is malformed,
# not present.
#
# "Empty list means terminal" is why this consumer, of the twelve, is the one
# the phase-set contract was written for: before Task 264 an undeterminable set
# arrived here as an empty arrayref, produced no blocking phases, and opened the
# gate. An answer nobody could compute read as an answer of "nothing left to do".
#
# \%override (optional) maps a present file's basename to the status to judge in
# place of status_get's: task_is_terminal's hypothetical write. An overridden file
# must still be present and regular, as the write it stands for requires.
sub _blocking_phases {
    my ($child, $override) = @_;
    $override //= {};

    my $task_dir = $child->{full_path};
    my $cmp = CWF::TaskLayout::compare($task_dir, $child->{type});

    # Fail closed. There is no denominator here, so there is nothing to check
    # the child against — and the one thing that must not happen is for that to
    # be reported as a clean bill of health.
    return (1, [ '(phase set)', 'undeterminable' ]) unless $cmp->{determined};

    # No carve-out here: the Task 260 legacy-directory rule lives in
    # CWF::TaskLayout::resolve since Task 285, so compare()'s `missing` already
    # leaves out a b- the task was never given. See the POD section above.
    my @blocking;

    # Missing carries its reason so the operator is not told that a file they
    # can see in `ls` is absent. Both reasons block identically — the split is
    # diagnostic, not dispositional.
    for my $miss (@{ $cmp->{missing} }) {
        push @blocking, [ $miss->{name}, $miss->{reason} eq 'absent'
                                       ? 'missing'
                                       : 'not a regular file' ];
    }

    for my $file_name (@{ $cmp->{present} }) {
        my $status = $override->{$file_name} // status_get("$task_dir/$file_name");
        push @blocking, [ $file_name, $status ] unless status_is_terminal($status);
    }

    # Set order, not the order the two loops above happen to produce: the
    # message lists phases and an operator reads it as a sequence.
    my %rank;
    my $files = $cmp->{layout}{files};
    $rank{ $files->[$_] } = $_ for 0 .. $#$files;
    @blocking = sort { ($rank{ $a->[0] } // 0) <=> ($rank{ $b->[0] } // 0) } @blocking;

    return (0, @blocking);
}

1;

__END__

=head1 AUTHOR

Coding with Files (CWF) System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
