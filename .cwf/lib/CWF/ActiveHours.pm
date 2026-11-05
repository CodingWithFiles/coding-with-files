package CWF::ActiveHours;
#
# CWF::ActiveHours - active hours per phase, measured from Claude Code session
# transcripts (Task 280).
#
# ADVISORY ONLY. The figure feeds the retrospective's estimate-versus-actual
# table and nothing else: never a gate, never run or reviewer attribution. The
# transcript format belongs to the harness, so every key this module reads is
# checked on every entry and the run stops at the first one that has moved
# (`shape change:`) rather than measuring something else quietly.
#
# PURE: no git, no environment, no clock. The helper `cwf-active-hours` gathers
# the inputs (repo root, phase set, statuses, checkpoint times, baseline time,
# transcript root) and calls `measure`.
#
# Nothing read from a transcript is ever printed or put in a `die`: the only
# transcript-derived text in any message is a listing name that has passed
# CWF::TaskLayout::clamp_name.
#
# The rules (human-wait gaps, task membership, phase boundaries, discovery,
# shape check) are stated once, in the glossary's "active hours" entry and in
# Task 280's c-design-plan.md (D-A to D-E); the comments below cite them.

use strict;
use warnings;
use utf8;
use Exporter 'import';
use B ();
use CWF::IO qw(decode_text each_line);
use constant { ST_DEV => 0, ST_INO => 1 };    # stat() slots
use JSON::PP ();
use Time::Local qw(timegm);
use CWF::TaskPath ();
use CWF::TaskLayout ();
use CWF::TaskState ();

# Above the 10-minute foreground tool cap and below the observed long-gap
# cluster (D-A). If the harness raises its tool cap, revisit this and the
# glossary's "active hours" entry, which states the value.
use constant GAP_CAP => 15 * 60;

our @EXPORT_OK = qw(GAP_CAP encode_project_dir list_transcripts read_entries
                    plain_abs_path cwd_confined active_intervals merge_intervals clip_intervals
                    total_length parse_boundaries attribute_phases measure);

my %USED_KIND = map { $_ => 1 } qw(user assistant attachment system);
my $TS_RE    = qr/\A([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})(\.[0-9]+)?Z\z/a;
my $UUID_RE  = qr/\A[0-9a-f-]{36}\z/a;
my $MAIN_RE  = qr/\A[0-9a-f-]{36}\.jsonl\z/a;
my $AGENT_RE = qr/\Aagent-[0-9a-f]+\.jsonl\z/a;

# The harness's project-directory name: every non-alphanumeric character
# becomes '-'. Not CWF::Common::scratch_parent, which maps only '/' (D-D).
sub encode_project_dir {
    my ($path) = @_;
    return $path =~ s/[^A-Za-z0-9]/-/gr;
}

sub _is_real_dir {
    my @st = lstat $_[0];
    return @st && -d _;
}

# Main session files, then each session's subagent files, in sorted name order
# so the first shape change reported never depends on readdir order. Every
# directory is lstat-checked before descending: a symlinked session or
# subagents directory is not followed.
#
# Returns: (\@files, $unreadable_dirs) — each file { path, name, subagent }.
#          \@files is undef when $dir itself cannot be listed.
sub list_transcripts {
    my ($dir) = @_;
    opendir(my $dh, $dir) or return (undef, 1);
    my @names = sort readdir $dh;
    closedir $dh;

    my (@files, $unreadable);
    $unreadable = 0;
    for my $name (@names) {
        if ($name =~ $MAIN_RE) {
            push @files, { path => "$dir/$name", name => $name, subagent => 0 };
            next;
        }
        next unless $name =~ $UUID_RE && _is_real_dir("$dir/$name");
        my $sub = "$dir/$name/subagents";
        next unless _is_real_dir($sub);
        my $sh;
        unless (opendir($sh, $sub)) { $unreadable++; next }
        push @files, map { +{ path => "$sub/$_", name => $_, subagent => 1 } }
                     sort grep { $_ =~ $AGENT_RE } readdir $sh;
        closedir $sh;
    }
    return (\@files, $unreadable);
}

# A decoded JSON string, not a number: JSON::PP gives a number an SV with no
# string flag, so a key retyped from string to number is caught here rather
# than read as a string. Same test JSON::PP applies when it encodes.
sub _is_str {
    my ($v) = @_;
    return 0 unless defined $v && !ref $v;
    return (B::svref_2object(\$v)->FLAGS & B::SVp_POK) ? 1 : 0;
}

# Absolute, with no `.` or `..` segment. Lexical only. Used for transcript cwd
# values and, by the helper, for the two environment variables it reads.
sub plain_abs_path {
    my ($p) = @_;
    return 0 unless defined $p && $p =~ m{\A/};
    return grep({ $_ eq '.' || $_ eq '..' } split m{/}, $p) ? 0 : 1;
}

# The lexical confinement check (D-D). A transcript's cwd is only compared,
# never resolved, stat'ed or opened — so not CWF::Common::path_contained, which
# resolves both paths on the live filesystem.
sub cwd_confined {
    my ($cwd, $root) = @_;
    return 0 unless plain_abs_path($cwd);
    return 1 if $cwd eq $root;
    return index($cwd, "$root/") == 0 ? 1 : 0;
}

# One file's used-kind entries, reduced to { t, i, branch, turn_end, prompt }
# (D-D reading, D-E shape check).
#
# $ctx: { root, marker, baseline, counts }. `marker` is "/<num>-" and `baseline`
# an epoch or undef; either pre-filter skips a file that cannot hold task
# activity, and returns undef without counting it as read.
#
# Dies `shape change: <key> on <kind> (<file> line <n>)` at the first used-kind
# entry whose used key is missing or of the wrong type.
sub read_entries {
    my ($file, $ctx) = @_;
    my $c = $ctx->{counts};

    # each_line: a swap to a symlink or FIFO after listing cannot redirect or
    # block the read, and the mtime is the descriptor's. Streamed, not slurped:
    # a transcript can be far larger than memory should hold twice. The first
    # pass takes the stat and looks for the marker, stopping at the first line
    # that has it (or at once when there is no marker); lines stay bytes and
    # are decoded one at a time below, so one bad line is counted, not fatal.
    my $marker = $ctx->{marker};
    my $found  = !defined $marker;
    my ($ok, undef, $st) = each_line($file->{path}, sub {
        return 0 if $found;
        $found = index($_[0], $marker) >= 0;
        return !$found;
    });
    unless ($ok) {
        $c->{unreadable}++;
        return undef;
    }

    if (defined $ctx->{baseline}) {
        my $mtime = $st->[9];
        return undef if defined $mtime && $mtime < $ctx->{baseline};
    }
    return undef unless $found;

    my $json  = JSON::PP->new;
    my $label = CWF::TaskLayout::clamp_name($file->{name}) // '(unnamed)';
    my ($n, @out) = (0);
    my $st2;
    ($ok, undef, $st2) = each_line($file->{path}, sub {
        my ($line) = @_;
        $n++;
        $line =~ s/\r?\n\z//;
        return 1 unless length $line;

        # $@ is never read: JSON::PP quotes the input in it, and the input is
        # transcript content. A bad line is counted, not echoed.
        my $e;
        unless (eval { $e = $json->decode(decode_text($line, $label)); 1 }) { $c->{malformed}++; return 1 }
        unless (ref $e eq 'HASH')                      { $c->{malformed}++; return 1 }

        my $kind = $e->{type};
        return 1 unless _is_str($kind) && $USED_KIND{$kind};
        $c->{entries}++;

        my $shape = sub { die "shape change: $_[0] on $kind ($label line $n)\n" };
        # cwd first, and confinement before the other keys: an entry from a
        # prefix-sharing sibling project is never used, so its shape must not
        # refuse the run.
        $shape->('cwd') unless _is_str($e->{cwd});
        unless (cwd_confined($e->{cwd}, $ctx->{root})) { $c->{cwd_excluded}++; return 1 }
        for my $k (qw(timestamp gitBranch)) {
            $shape->($k) unless _is_str($e->{$k});
        }

        my ($prompt, $turn_end) = (0, 0);
        if ($kind eq 'user' || $kind eq 'assistant') {
            # Type-checked before anything reaches into it.
            $shape->('message') unless ref $e->{message} eq 'HASH';
        }
        if ($kind eq 'user') {
            my $content = $e->{message}{content};
            $shape->('message.content')
                unless _is_str($content) || ref $content eq 'ARRAY';
            $shape->('isMeta')
                if exists $e->{isMeta} && !JSON::PP::is_bool($e->{isMeta});
            $prompt = !$file->{subagent} && !ref $content && !$e->{isMeta};
        }
        elsif ($kind eq 'assistant') {
            my $sr = $e->{message}{stop_reason};
            $shape->('message.stop_reason') if defined $sr && !_is_str($sr);
            $turn_end = $file->{subagent} && defined $sr && $sr eq 'end_turn';
        }
        elsif ($kind eq 'system') {
            $shape->('subtype') unless _is_str($e->{subtype});
            $turn_end = !$file->{subagent} && $e->{subtype} eq 'turn_duration';
        }

        my @p = $e->{timestamp} =~ $TS_RE or $shape->('timestamp');
        # timegm croaks on an impossible date (month 13, day 40); its message
        # is replaced, not passed on.
        my $t = eval { timegm($p[5], $p[4], $p[3], $p[2], $p[1] - 1, $p[0]) };
        $shape->('timestamp') unless defined $t;
        $t += $p[6] if defined $p[6];

        push @out, { t => $t, i => $n, branch => $e->{gitBranch},
                     turn_end => $turn_end ? 1 : 0, prompt => $prompt ? 1 : 0 };
        return 1;
    });
    # Two opens: the file measured must be the one whose stat and marker the
    # first pass checked. Replaced between them (another device or inode), it
    # is not read; appended to, as the live session's transcript is, it still is.
    my $same_file = $ok && $st2->[ST_DEV] == $st->[ST_DEV] && $st2->[ST_INO] == $st->[ST_INO];
    unless ($same_file) {
        $c->{unreadable}++;
        return undef;
    }
    $c->{files}++;
    return \@out;
}

# D-A. Sorted on the explicit key (t, line index): file order is not time
# order, and sort stability is not relied on. A gap is wait when the earlier
# entry ends a turn, the later one is a human prompt, or it exceeds GAP_CAP;
# otherwise it is active and belongs to the earlier entry's branch.
#
# Returns: [ [start, end, branch], ... ]
sub active_intervals {
    my ($entries, $is_subagent) = @_;
    my @s = sort { $a->{t} <=> $b->{t} || $a->{i} <=> $b->{i} } @$entries;
    my @out;
    for my $k (1 .. $#s) {
        my ($p, $q) = @s[$k - 1, $k];
        next if $p->{turn_end};
        next if !$is_subagent && $q->{prompt};
        next if $q->{t} - $p->{t} > GAP_CAP;
        push @out, [ $p->{t}, $q->{t}, $p->{branch} ];
    }
    return \@out;
}

# Union of [start, end] pairs; touching intervals join. Extra elements (a
# branch tag) are dropped.
sub merge_intervals {
    my ($iv) = @_;
    my @out;
    for my $x (sort { $a->[0] <=> $b->[0] || $a->[1] <=> $b->[1] } @$iv) {
        if (@out && $x->[0] <= $out[-1][1]) {
            $out[-1][1] = $x->[1] if $x->[1] > $out[-1][1];
        }
        else {
            push @out, [ $x->[0], $x->[1] ];
        }
    }
    return \@out;
}

sub clip_intervals {
    my ($iv, $lo, $hi) = @_;
    my @out;
    for my $x (@$iv) {
        my $s = $x->[0] > $lo ? $x->[0] : $lo;
        my $e = $x->[1] < $hi ? $x->[1] : $hi;
        push @out, [ $s, $e ] if $s < $e;
    }
    return \@out;
}

# Expects merged (non-overlapping) intervals.
sub total_length {
    my ($iv) = @_;
    my $sum = 0;
    $sum += $_->[1] - $_->[0] for @$iv;
    return $sum;
}

# D-C. `git log --all --format=%at%x09%s` text to boundaries.
#
# The subject is a contract with cwf-checkpoint-commit (writer) and
# task-workflow.d/delete (the other reader). The stem goes through
# TaskLayout::index_of, not a new inverse.
#
# Returns: (\@boundaries, $unknown_stems) — boundaries [epoch, phase index],
#          sorted, each (index, epoch) pair once.
sub parse_boundaries {
    my ($log, $num, $layout) = @_;
    my $q = quotemeta $num;
    my $phase_re = qr/\ATask $q: Complete (.+) phase\z/;
    my $retro_re = qr/\ATask $q: Complete retrospective\b/;

    my (%seen, @out);
    my $unknown = 0;
    for my $line (split /^/, $log) {
        my ($t, $subject) = $line =~ /\A([0-9]+)\t([^\n]*)\n?\z/ or next;
        my $stem;
        if    ($subject =~ $phase_re) { $stem = $1 =~ s/ /-/gr }
        elsif ($subject =~ $retro_re) { $stem = 'retrospective' }
        else                          { next }

        my $at = CWF::TaskLayout::index_of($layout, $stem);
        unless (exists $at->{index}) { $unknown++; next }
        push @out, [ $t + 0, $at->{index} ] unless $seen{"$at->{index}:$t"}++;
    }
    @out = sort { $a->[0] <=> $b->[0] || $a->[1] <=> $b->[1] } @out;
    return (\@out, $unknown);
}

sub _overlap {
    my ($s, $e, $lo, $hi) = @_;
    $s = $lo if defined $lo && $lo > $s;
    $e = $hi if defined $hi && $hi < $e;
    return $e > $s ? $e - $s : 0;
}

# D-C. Time up to and including a boundary belongs to that boundary's phase;
# time after the last one goes to $open_idx, or is unattributed when undef.
#
# Returns: (\%seconds_by_phase_index, $unattributed_after_last_boundary)
sub attribute_phases {
    my ($union, $boundaries, $open_idx) = @_;
    my (%sec, $after);
    $after = 0;
    for my $iv (@$union) {
        my ($s, $e) = @$iv;
        my $lo;
        for my $boundary (@$boundaries) {
            my $len = _overlap($s, $e, $lo, $boundary->[0]);
            $sec{ $boundary->[1] } += $len if $len > 0;
            $lo = $boundary->[0];
        }
        my $len = _overlap($s, $e, $lo, undef);
        next unless $len > 0;
        if (defined $open_idx) { $sec{$open_idx} += $len }
        else                   { $after += $len }
    }
    return (\%sec, $after);
}

# The whole pipeline.
#
# $in: { projects_root, repo_root, task_num,
#        phases     => [ { name, status } ] in phase-set order,
#        boundaries => [ [epoch, phase index] ] from parse_boundaries,
#        baseline   => epoch or undef,
#        unknown_stems => count from parse_boundaries }
#
# Returns: { phases => [ { name, state, seconds } ], unattributed, total,
#            counts => { files, entries, unreadable, malformed, cwd_excluded,
#                        unknown_stems } }
# unattributed and total are undef when no task activity was found.
# state is one of hours | open | unmeasured | n/a.
sub measure {
    my ($in) = @_;
    my $num = $in->{task_num};
    my %counts = (files => 0, entries => 0, unreadable => 0, malformed => 0,
                  cwd_excluded => 0, unknown_stems => $in->{unknown_stems} // 0);
    my $ctx = { root => $in->{repo_root}, marker => "/$num-",
                baseline => $in->{baseline}, counts => \%counts };

    my $prefix = encode_project_dir($in->{repo_root});
    # The helper checks this first and refuses; reaching it means the directory
    # went away in between, which is not a refusal class.
    opendir(my $dh, $in->{projects_root})
        or die "CWF::ActiveHours: cannot read the transcript directory\n";
    my @dirs = sort grep { $_ eq $prefix || index($_, "$prefix-") == 0 } readdir $dh;
    closedir $dh;

    my (@task, @other);
    for my $d (@dirs) {
        my $path = "$in->{projects_root}/$d";
        next unless _is_real_dir($path);
        my ($files, $bad) = list_transcripts($path);
        $counts{unreadable} += $bad;
        for my $f (@{ $files // [] }) {
            my $entries = read_entries($f, $ctx) or next;
            my (@t, @o);
            for my $iv (@{ active_intervals($entries, $f->{subagent}) }) {
                my ($n) = CWF::TaskPath::parse_branch($iv->[2]);
                if (defined $n && $n eq $num) { push @t, $iv } else { push @o, $iv }
            }
            # Other-branch time counts only from files that also hold task time.
            next unless @t;
            push @task, @t;
            push @other, @o;
        }
    }
    die "shape change: no recognised entry kinds\n" if $counts{files} && !$counts{entries};

    my @b = @{ $in->{boundaries} };
    my @phase_in = @{ $in->{phases} };
    my $start = @b ? $b[-1][1] : 0;
    my ($open_idx) = grep { !CWF::TaskState::status_is_terminal($phase_in[$_]{status}) }
                     $start .. $#phase_in;

    my $task_u = merge_intervals(\@task);
    my ($unattr, $sec, $after) = (0, {}, 0);
    if (@$task_u) {
        my ($lo, $hi) = ($task_u->[0][0], $task_u->[-1][1]);
        my $other = clip_intervals(merge_intervals(\@other), $lo, $hi);
        $unattr = total_length(merge_intervals([ @$task_u, @$other ]))
                - total_length($task_u);
        ($sec, $after) = attribute_phases($task_u, \@b, $open_idx);
    }

    my %has_boundary = map { $_->[1] => 1 } @b;
    my (@phases, $total);
    $total = $unattr + $after;
    for my $i (0 .. $#phase_in) {
        my $status = $phase_in[$i]{status};
        my $s = $sec->{$i} // 0;
        $total += $s;
        my $state = defined $open_idx && $i == $open_idx ? 'open'
                  : $s > 0                               ? 'hours'
                  : $status eq 'Skipped'                 ? 'n/a'
                  : $has_boundary{$i}
                    || CWF::TaskState::status_is_terminal($status) ? 'unmeasured'
                  :                                          'n/a';
        push @phases, { name => $phase_in[$i]{name}, state => $state, seconds => $s };
    }

    # No task activity found at all is not zero hours: pruned sessions, another
    # machine, or a config root that is not where the transcripts are. The
    # totals are undef so no caller can print them as 0.
    return { phases => \@phases,
             unattributed => @$task_u ? $unattr + $after : undef,
             total        => @$task_u ? $total : undef,
             counts => \%counts };
}

1;
