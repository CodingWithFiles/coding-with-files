package CWF::PhaseBaseline;
#
# CWF::PhaseBaseline - the phase baseline (Task 287): the owner's committed
# acknowledgement of validate's known warnings about a task's historical shape,
# so a plain `cwf-manage validate` stops repeating them. Specific to validate:
# which kinds can be baselined, how validate's rows become records, the store
# file, when an entry may be called stale, and the update-phase-baseline body.
# The matching itself is CWF::WarningBaseline; the HEAD-only store is
# CWF::CommittedStore.
#
# This module returns data and renders no validate line: every format string
# for validate's output stays in cwf-manage.
#
# Loaded by cwf-manage with `require`, inside an eval in both validate and
# update-phase-baseline: in validate a fault degrades to today's unfiltered
# output, never to hidden warnings.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::ArtefactHelpers qw(atomic_write_json);
use CWF::CommittedStore ();
use CWF::TaskLayout ();
use CWF::WarningBaseline ();

our @EXPORT_OK = qw(baselinable_kinds store_file records report update);

# THE ALLOWLIST, and the only one: the filter and the command both read it.
# Per-task report lines about a task's fixed history, and nothing else.
#
# NEVER add: a SECURITY line; any approvals-store line (stale, unreadable,
# uncommitted, naming no task); the owner-approved-difference line (the
# approvals control is that every applied approval is listed on every run); the
# repo-wide "history not checked" lines; not-committed (transient); SECTION_REFS
# coverage lines; retired CONFIG keys; the unrecorded and malformed-header
# counts; any row whose names were withheld. None of these may be squelched,
# whatever the store holds: a store naming another kind is malformed, and
# nothing in it is applied.
my %KINDS = ('off-set' => 'item', 'no-templates' => 'none', 'root-commit' => 'none');
my %HISTORY_KIND = map { $_ => 1 } qw(no-templates root-commit);

my $FILE = 'phase-baseline.json';

sub baselinable_kinds { return { %KINDS } }
sub store_file        { return $FILE }

sub _parse { return CWF::WarningBaseline::parse($_[0], \%KINDS) }

# records(off_set => \@rows, history => $h | undef) -> the baselinable records.
# Off-set rows are CWF::Validate::Workflow::off_set_files(): one record per
# printable name, and none for a row whose directory was withheld (path undef).
# History rows are CWF::PhaseSetHistory::check's tasks: one per `unverifiable`
# no-templates or root-commit task whose task-path is printable.
sub records {
    my (%a) = @_;
    my @r;
    for my $row (@{ $a{off_set} // [] }) {
        next unless defined $row->{path};
        push @r, map { { kind => 'off-set', task => $row->{path}, item => $_ } } @{ $row->{names} };
    }
    my $h = $a{history};
    for my $t (@{ $h ? $h->{tasks} : [] }) {
        next unless ($t->{class} // '') eq 'unverifiable' && $HISTORY_KIND{ $t->{token} // '' };
        next unless defined CWF::TaskLayout::clamp_task_path($t->{task});
        push @r, { kind => $t->{token}, task => $t->{task} };
    }
    return \@r;
}

# report($git_root, base_rel => ..., off_set => \@rows, scan => off_set_scan(),
#        history => $h | undef) ->
#   { covered_list => [ records ],
#     stale        => { named => [ { kind, task } ], withheld => n },
#     store        => { state, uncommitted, why, path } }
# $h undef means the history check did not run: no history entry is stale.
sub report {
    my ($git_root, %a) = @_;
    my $rel = "$a{base_rel}/$FILE";
    my $st  = CWF::CommittedStore::load($git_root, $rel, \&_parse);
    my $res = { covered_list => [],
                stale => { named => [], withheld => 0 },
                store => { state => $st->{state}, uncommitted => $st->{uncommitted},
                           why => $st->{why}, path => $rel } };
    return $res unless $st->{state} eq 'ok';

    my $src = _sources($a{scan}, $a{history});
    my $recs = records(off_set => $a{off_set}, history => $a{history});
    my $ap = CWF::WarningBaseline::apply($recs, $st->{entries}, $src->{complete});
    $res->{covered_list} = CWF::WarningBaseline::compute($ap->{covered}, \%KINDS);   # sorted
    $res->{stale} = _name($ap->{stale_candidates}, $src->{known});
    return $res;
}

# Per kind: whether an entry may be called stale (its source ran completely for
# that task), and whether its task is known to that source, so it may be named.
# The known-task rule is CWF::PhaseSetHistory::_apply_approvals's: exact lookup,
# the store's text never parsed.
sub _sources {
    my ($scan, $h) = @_;
    my $hist_ok = $h && !@{ $h->{repo_wide} };
    my %row = $hist_ok ? (map { $_->{task} => $_ } @{ $h->{tasks} }) : ();
    my $known = sub {
        my ($e) = @_;
        return $scan && $scan->{dirs}{ $e->{task} } if $e->{kind} eq 'off-set';
        return exists $row{ $e->{task} };
    };
    my $complete = sub {
        my ($e) = @_;
        if ($e->{kind} eq 'off-set') {
            return $scan && $scan->{listed} && !$scan->{unchecked}{ $e->{task} };
        }
        return 0 unless $hist_ok;
        my $r = $row{ $e->{task} };
        return !$r || ($r->{class} // '') ne 'failed';
    };
    return { known => $known, complete => $complete };
}

# Named by clamped task-path and kind when its task is known; otherwise
# counted. An entry's item is never named.
sub _name {
    my ($entries, $known) = @_;
    my $out = { named => [], withheld => 0 };
    for my $e (@$entries) {
        my $task = $known->($e) ? CWF::TaskLayout::clamp_task_path($e->{task}) : undef;
        if (defined $task) { push @{ $out->{named} }, { kind => $e->{kind}, task => $task } }
        else               { $out->{withheld}++ }
    }
    return $out;
}

# update($git_root, $out) - the update-phase-baseline body: lists the adds and
# drops on $out, then writes. Returns when written or unchanged; dies with the
# reason when it refuses or fails, having written nothing. The terminal guard
# and the error report are cwf-manage's.
sub update {
    my ($git_root, $out) = @_;
    require CWF::Validate::Workflow;
    require CWF::PhaseSetHistory;
    my $base_rel = 'implementation-guide';

    # FR10: a partial source must never drop an entry, so any gap refuses.
    CWF::Validate::Workflow::validate($git_root);
    my $scan = CWF::Validate::Workflow::off_set_scan();
    my $h = CWF::PhaseSetHistory::check($git_root, base => "$git_root/$base_rel");
    die "the phase-set history check could not run ($h->{repo_wide}[0]{token})\n"
        if @{ $h->{repo_wide} };
    die "the task tree could not be listed\n" unless $scan->{listed};
    if (my @u = sort keys %{ $scan->{unchecked} }) {
        # Named, so the owner can find them: the refusal lasts until they do.
        my @named = grep { defined } map { CWF::TaskLayout::clamp_task_path($_) } @u;
        my $withheld = @u - @named;
        die sprintf "%d task director(ies) could not be checked for off-set files: %s%s\n",
            scalar @u, join(', ', @named),
            $withheld ? sprintf('%s%d withheld as unprintable', (@named ? '; ' : ''), $withheld) : '';
    }
    if (my $n = grep { ($_->{class} // '') eq 'failed' } @{ $h->{tasks} }) {
        die "git failed while checking $n task(s) against history\n";
    }

    my $recs = records(off_set => [ CWF::Validate::Workflow::off_set_files() ], history => $h);
    my $new  = CWF::WarningBaseline::compute($recs, \%KINDS);
    my $path = "$git_root/$base_rel/$FILE";
    my $old  = CWF::CommittedStore::load_worktree($path, \&_parse);
    my $d    = CWF::WarningBaseline::diff($old, $new);

    # Adds render from the live records, clamped when they were collected;
    # drops come from the store, so they follow the stale-entry naming rule.
    for my $e (@{ $d->{added} }) {
        printf {$out} "adding: %s %s%s\n", $e->{kind}, CWF::TaskLayout::clamp_task_path($e->{task}),
            defined $e->{item} ? ' (' . CWF::TaskLayout::clamp_name($e->{item}) . ')' : '';
    }
    my $dropped = _name($d->{dropped}, _sources($scan, $h)->{known});
    printf {$out} "dropping: %s %s\n", $_->{kind}, $_->{task} for @{ $dropped->{named} };
    printf {$out} "dropping: %d entr%s naming no task (withheld)\n",
        $dropped->{withheld}, $dropped->{withheld} == 1 ? 'y' : 'ies'
        if $dropped->{withheld};

    unless (@{ $d->{added} } || @{ $d->{dropped} }) {
        print {$out} "phase baseline unchanged; nothing written\n";
        return;
    }
    atomic_write_json($path, { baseline => $new }, mode => 'preserve');
    print {$out} "Written to $base_rel/$FILE. It applies only once committed.\n";
    return;
}

1;
