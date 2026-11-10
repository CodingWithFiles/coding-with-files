package Corpus;
#
# Corpus - the in-scope preserved reports (c- D3): every tracked
# `<task-dir>/{plan,changeset}-reviews/<phase>/<run-key>/<lens>.md` of a task up
# to 303, Task 304 excluded. Also the flat per-lens reports D3 counts as a gap.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::Common qw($RUN_KEY_ATOM);
use Analysis qw(git_records);
use Report qw(@LENSES);

our @EXPORT_OK = qw(report_files task_cmp in_scope_task era_of round_limit_of place_decisions
                    band_of %PHASE_LETTER %WF_FILE);

my $LENS = join '|', map { quotemeta } @LENSES;

# The five reviewed phases; any other directory name under a reviews tree is
# not a phase (inventory.md lists the few that exist).
our %PHASE_LETTER = (requirements => 'b', design => 'c', implementation => 'd',
                     'implementation-exec' => 'f', 'testing-exec' => 'g');
our %WF_FILE = (b => 'b-requirements-plan.md', c => 'c-design-plan.md',
                d => 'd-implementation-plan.md', f => 'f-implementation-exec.md',
                g => 'g-testing-exec.md');

# inventory.md § Eras: by task number, since main is squashed per task.
sub era_of {
    my ($task) = @_;
    my @p = split /\./, $task;
    return 'E1' if $p[0] <= 273;
    return 'E2' if $p[0] <= 301;
    return 'E3' if $p[0] == 302 && (@p == 1 || $p[1] < 6);
    return 'E4';
}

# The round band of c- D4: 1, 2 or 3+.
sub band_of { return $_[0] >= 3 ? '3+' : "$_[0]" }

# inventory.md § Round limit per era × phase: (limit or 'none', source).
# Within E3 the two-round stop exists from 302.4, and the parent 302's own exec
# phases ran after its subtasks.
sub round_limit_of {
    my ($task, $letter, $version) = @_;
    my $era = era_of($task);
    return ('none', 'no-round-count') if $era eq 'E1' || $era eq 'E2';
    if ($era eq 'E3') {
        my (undef, $sub) = split /\./, $task;
        return ('none', 'no-round-count') if defined $sub && $sub < 4;
        return $letter =~ /\A[fg]\z/ ? (2, 'third_round_refusal') : ('none', 'no-round-count');
    }
    return (3, 'round_limit-default') if ($version // '') eq '2.2';
    return $letter =~ /\A[dfg]\z/ ? (2, 'third_round_refusal') : ('none', 'no-round-count');
}

# place_decisions(\@decisions, \@rounds) -> { "task\tphase\tseq" => [round_idx, placed] }:
# the round each owner record decided after. By its run key (`run-key`); else,
# for the k-th Re-review of a phase with a numeric round limit, round
# limit + k - 1, since it opened round limit + k (`inferred`); else, with no
# numeric limit, the k-th of m Re-reviews in an R-round phase opened round
# R - m + k, since every round past the limit needed one (`inferred-end`;
# f- Step 3b records why); else ['-', '-'].
sub place_decisions {
    my ($decs, $rounds) = @_;
    my (%idx, %limit, %by_idx, %nrounds);
    for my $r (@$rounds) {
        my $pk = "$r->{task}\t$r->{phase}";
        $idx{"$pk\t$r->{run_key}"} = $r->{round_idx};
        $limit{$pk} = $r->{round_limit};
        $by_idx{"$pk\t$r->{round_idx}"} = 1;
        $nrounds{$pk}++;
    }
    my (%rank, %placed);
    for my $d (sort { $a->{seq} cmp $b->{seq} } grep { $_->{owner_choice} eq 're-review' } @$decs) {
        $rank{"$d->{task}\t$d->{phase}\t$d->{seq}"} = ++$rank{"$d->{task}\t$d->{phase}"};
    }
    for my $d (@$decs) {
        my $pk = "$d->{task}\t$d->{phase}";
        my $dk = "$pk\t$d->{seq}";
        my $at = $d->{run_key} ne '-' ? $idx{"$pk\t$d->{run_key}"} : undef;
        if (defined $at) { $placed{$dk} = [$at, 'run-key']; next }
        if ($d->{owner_choice} eq 're-review') {
            my ($i, $how);
            if (($limit{$pk} // '') =~ /\A[0-9]+\z/) {
                ($i, $how) = ($limit{$pk} + $rank{$dk} - 1, 'inferred');
            } elsif ($nrounds{$pk} && $nrounds{$pk} > $rank{$pk}) {
                ($i, $how) = ($nrounds{$pk} - $rank{$pk} + $rank{$dk} - 1, 'inferred-end');
            }
            if (defined $i && $by_idx{"$pk\t$i"}) { $placed{$dk} = [$i, $how]; next }
        }
        $placed{$dk} = ['-', '-'];
    }
    return \%placed;
}

sub task_cmp {
    my @a = split /\./, $_[0];
    my @b = split /\./, $_[1];
    while (@a || @b) {
        my $c = (shift(@a) // -1) <=> (shift(@b) // -1);
        return $c if $c;
    }
    return 0;
}

sub in_scope_task {
    my ($task) = @_;
    # The whole value must be a task number: a prefix match let `283x` through,
    # and a non-number gave undef <= 303, which is true.
    my ($top) = ($task // '') =~ /\A([0-9]+)(?:\.[0-9]+)*\z/ or return 0;
    return $top <= 303;
}

# report_files($repo) -> ([ { path, task, task_dir, family, phase, run_key, lens } ],
#                         [ { path, task, family, phase, lens } ] flat)
sub report_files {
    my ($repo) = @_;
    my (@runs, @flat);
    for my $path (git_records($repo, "\0", 'ls-files', '-z', '--', 'implementation-guide')) {
        next unless $path =~ m{\A(implementation-guide/(?:.+/)?(\d+(?:\.\d+)*)-[a-z]+-[^/]+)/(plan|changeset)-reviews/([a-z-]+)/(.+)\z};
        my ($dir, $task, $family, $phase, $rest) = ($1, $2, $3, $4, $5);
        next unless in_scope_task($task);
        if ($rest =~ m{\A($RUN_KEY_ATOM)/($LENS)\.md\z}) {
            push @runs, { path => $path, task => $task, task_dir => $dir, family => $family,
                          phase => $phase, run_key => $1, lens => $2 };
        } elsif ($rest =~ m{\A($LENS)\.md\z}) {
            push @flat, { path => $path, task => $task, family => $family, phase => $phase,
                          lens => $1 };
        }
    }
    return (\@runs, \@flat);
}

1;
