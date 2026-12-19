package CWF::TaskLayout;
#
# CWF::TaskLayout - what a task directory is expected to hold, and where a
# phase sits in that expectation.
#
# THE SUBJECT IS THE PAIR (task directory, phase set), not either alone.
# CWF::WorkflowFiles owns the NAMING — what a phase entry is called, what its
# stem is, which names a type's templates yield. This module owns everything
# that needs a directory as well as a set: which of the expected files are
# actually there, which phase-shaped files are there that should not be, and
# what comes next.
#
# It exists because eleven consumers had each assembled that pair themselves,
# out of four ingredients — a type sniffed from the directory name, a format
# detected from the files, a backend chosen from the format, and a membership
# test written by hand. Every one of those four had drifted somewhere.
#
# THE PHASE-SET CONTRACT IS NOT RESTATED HERE. Its condition space (C1-C5), the
# reason every answer is a hashref, and the reason `files` is undef rather than
# [] are stated once, above phase_set_from_dir in .cwf/lib/CWF/WorkflowFiles.pm.
# This module adds the directory half and inherits that contract unchanged:
# every function returns a hashref, none throws, and `determined` is the first
# field a caller reads. Since Task 285 a task's RECORDED phase set, when
# well-formed, precedes that per-type set (resolve, below). Since Task 286 the
# record is self-contained — the recorded type header and the phase set, checked
# against the version's vocabulary and never against the type's current
# templates — and no git is read here: the history check is
# CWF::PhaseSetHistory's, run by `cwf-manage validate`.
#
# NOT CWF::TaskPath::detect_format, and the two answer different questions.
# detect_format gives a task's FORMAT version (its header: which review rules
# apply, e.g. 2.2); this module gives its LAYOUT version (its file names and
# phase set, for aggregation), which a format maps to through
# CWF::WorkflowFiles::layout_version_of — v2.2 keeps the v2.1 layout. Their
# file-name rules differ too, and making them agree would change one answer to
# suit the other. The one place this module asks the detector is the fallback's
# "is this v2.0" question (CWF::TaskPath::dir_is_v20, Task 308), so that a
# directory the refusal would not refuse is never read with the v2.0 names.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp);
use File::Basename ();
use CWF::WorkflowFiles ();
use CWF::WorkflowFiles::V20 ();
use CWF::WorkflowFiles::V21 ();
use CWF::TaskPath ();
use CWF::Common ();

our @EXPORT_OK = qw(resolve compare index_of next_phase phases_before
                    phase_names_union clamp_name clamp_task_path clamp_status_value
                    report_label record_candidate
                    plan_file_of version_vocabulary
                    known_phase_stems review_token_of stem_of_review_token
                    phase_group_of phase_groups resolve_phase_selector
                    phase_group_from_flags checkpoint_subject checkpoint_stem);

# The types Task 260 gave b-requirements-plan.md retroactively (see resolve).
my %B_CARVE_OUT_TYPES = map { $_ => 1 } qw(bugfix chore hotfix);

# The plan file that carries a record, and the format version it implies.
my %CARRIER_VERSION = ('a-task-plan.md' => '2.1', 'a-plan.md' => '2.0');

# Directories already warned about, keyed by path. Same shape and the same
# reason as CWF::WorkflowFiles' %_warned_dirs: a whole-tree sweep touches every
# task directory, and one unreadable directory warning 265 times is how a real
# signal gets learned as noise.
#
# A warned-SET, not a result cache. It holds nothing that is returned, so it
# cannot serve a stale layout to a caller.
my %_warned_dirs;

# The clamp for anything filesystem-derived that reaches a diagnostic.
#
# It is EXPORTED, and that is deliberate rather than incidental: off_set names
# come from readdir and end up in operator- and model-visible violation text at
# CWF::Validate::Workflow. Leaving the obligation with the consumer is how it
# gets forgotten by the second consumer. The owner that produces the names
# ships the clamp that makes them safe to print.
#
# A name that fails is NEVER echoed — not truncated, not escaped, not rendered
# with the bad bytes stripped. The caller reports it by count and class. An
# escaped rendering still puts attacker-chosen structure in front of whoever
# reads the report, and the count is the whole of what the operator needs to go
# and look.
#
# Args: $name - a filesystem-derived name
# Returns: $name if it is safe to interpolate, otherwise undef
#
sub clamp_name {
    my ($name) = @_;
    return undef unless defined $name && length $name;
    return undef if length($name) > 255;             # POSIX NAME_MAX
    return undef unless $name =~ /\A[A-Za-z0-9._-]+\z/;
    return $name;
}

# clamp_name for a task-path (`275-feature-x/275.1-bugfix-y`), one segment at a
# time: clamp_name refuses `/`, so clamping the whole path would withhold every
# subtask. Same contract — the path, or undef, never a repaired rendering.
sub clamp_task_path {
    my ($path) = @_;
    return undef unless defined $path && length $path;
    my @segments = split m{/}, $path, -1;
    return undef if grep { !defined clamp_name($_) } @segments;
    return $path;
}

# The clamp for a **Status** value read from a wf file (Task 288). Same contract
# as clamp_name — the value, or nothing, never a repaired rendering — but an
# allowlist sized to status values: every configured one passes, and ESC, a bidi
# override, punctuation or a sentence does not. `[[:print:]]` would pass
# arbitrary printable text of any length, which is still attacker-chosen.
#
# A bare `return` on refusal: undef in scalar context, as clamp_name gives, and
# no spurious element in list context.
sub clamp_status_value {
    my ($v) = @_;
    return unless defined $v;
    return $v if $v =~ /\A[A-Za-z0-9][A-Za-z0-9 -]{0,31}\z/;
    return;
}

# The operator-visible name for $rel_dir (relative to implementation-guide/),
# plus $file when given: the label a task-tree violation carries (Task
# 289.4). A path that fails the clamp is never echoed: the placeholder carries
# the task numbers that parse, so two withheld violations still differ and can
# be found.
#
# Returns: the label, never undef
#
sub report_label {
    my ($rel_dir, $file) = @_;
    my $p = clamp_task_path($rel_dir);
    unless (defined $p) {
        my @n = map { my ($n) = CWF::TaskPath::parse_dirname($_); defined $n ? $n : () }
                split m{/}, $rel_dir;
        $p = '(unprintable task path)' . (@n ? ' [' . join('/', @n) . ']' : '');
    }
    return $p unless defined $file;
    # Clamped here, not trusted to a caller's file-name filter: a `$` in one
    # admits a trailing newline, and the label contract should not rest on
    # another function's regex.
    return "$p/" . (clamp_name($file) // '(unprintable file name)');
}

# Every workflow file name any supported type gets, in either format version.
#
# Two callers ask the union question — is this name a workflow file at all —
# rather than the per-directory question the rest of this module answers:
# CWF::Validate::TemplateRefs and `workflow-manager control`'s --current-phase
# allowlist (Task 306). TemplateRefs previously called both backends'
# get_workflow_files directly, which is the shape D7's validator rule forbids,
# so it would have shipped as a standing violation of a rule added in the same
# task.
#
# BOTH backends, deliberately. TemplateRefs asserts a minimum from each era
# (a-task-plan.md, f-implementation-exec.md, e-testing.md) and refuses to run if
# the derivation under-populates, so a v2.1-only union would take the validator
# down rather than quietly narrow it. That fail-closed check is why this is safe
# to derive rather than list.
#
# It lives HERE and not in CWF::WorkflowFiles — a deviation from
# d-implementation-plan.md, recorded in f-implementation-exec.md — because
# CWF::WorkflowFiles::V21 uses CWF::WorkflowFiles, so the base module cannot
# reach the backend that knows where the templates directory is without either
# a circular use or a second copy of that path resolution. This module already
# uses both backends for the version dispatch, and a cross-version union is a
# question about the pair of backends rather than about naming.
#
# Returns: arrayref of names, sorted, deduped
#
sub phase_names_union {
    my %seen;

    for my $type (CWF::WorkflowFiles::supported_types()) {
        for my $set (CWF::WorkflowFiles::V21::phase_set($type),
                     CWF::WorkflowFiles::V20::phase_set($type)) {
            next unless $set->{determined};
            $seen{$_}++ for @{ $set->{files} };
        }
    }

    return [ sort keys %seen ];
}

# --- Phase stems and phase groups (Task 306, D2) ----------------------------
#
# The one definition of the phase stems a helper flag may name, and of the
# phase groups (`plan`, `implementation-exec`, `testing-exec`) the resolvers
# key their output by. The stems are derived from the v2.1+ per-type template
# sets; the groups and review tokens from CWF::WorkflowFiles' round table.

my $STEM_RE = qr/\A[a-z]+(?:-[a-z]+)*\z/;

# Every v2.1+ phase stem, sorted: an arrayref, or (undef, $reason) when any
# supported type's set is undetermined. Never a shortened list: a caller that
# allowlists against it must refuse rather than accept less.
sub known_phase_stems {
    my %seen;
    for my $type (CWF::WorkflowFiles::supported_types()) {
        my $set = CWF::WorkflowFiles::V21::phase_set($type);
        return (undef, "the phase set of task type '$type' cannot be read")
            unless $set->{determined};
        for my $file (@{ $set->{files} }) {
            my $stem = CWF::WorkflowFiles::phase_stem_of($file);
            return (undef, "a template of task type '$type' has an unusable name")
                unless defined $stem && $stem =~ $STEM_RE;
            $seen{$stem} = 1;
        }
    }
    return [ sort keys %seen ];
}

sub _plan_types { return { map { $_ => 1 } keys %{ CWF::WorkflowFiles::round_table()->{plan} } } }
sub _exec_stems { return CWF::WorkflowFiles::round_table()->{changeset} }

# The review token of a stem: the plan type for a plan-group stem
# (`design-plan` -> `design`), the stem itself for an exec stem, else undef.
# The one statement of the `<type>-plan` rule.
sub review_token_of {
    my ($stem) = @_;
    return undef unless defined $stem;
    return $1 if $stem =~ /\A([a-z]+)-plan\z/ && _plan_types()->{$1};
    return $stem if exists _exec_stems()->{$stem};
    return undef;
}

# The inverse: the stem a review token names, or undef.
sub stem_of_review_token {
    my ($token) = @_;
    return undef unless defined $token;
    return "$token-plan" if _plan_types()->{$token};
    return $token if exists _exec_stems()->{$token};
    return undef;
}

# The subject of a phase's checkpoint commit, and its inverse: the stem a
# subject closes for task $num, or undef. Exact form only; the one statement of it.
sub checkpoint_subject { my ($num, $stem) = @_; return "Task $num: Complete " . ($stem =~ s/-/ /gr) . ' phase' }
sub checkpoint_stem {
    my ($num, $subject) = @_;
    my ($name) = ($subject // '') =~ /\ATask \Q$num\E: Complete ([a-z]+(?: [a-z]+)*) phase\z/ or return undef;
    return $name =~ s/ /-/gr;
}

# Every review token, sorted: what the old --phase of classify and preserve took,
# and (through stem_of_review_token) every stem whose phase keeps rounds.
sub review_tokens { return sort(keys %{ _plan_types() }, keys %{ _exec_stems() }) }

# The review token a renamed flag names: --phase-stem takes a stem, the old
# --phase a token. Undef when the value names none.
sub review_token_of_flag {
    my ($name, $value) = @_;
    return review_token_of($value) if $name eq '--phase-stem';
    return defined stem_of_review_token($value) ? $value : undef;
}

# The phase group of a stem, or undef (task-plan, testing-plan, ... have none).
sub phase_group_of {
    my ($stem) = @_;
    my $token = review_token_of($stem) // return undef;
    return $token eq $stem ? $stem : 'plan';
}

# Every phase group name, sorted.
sub phase_groups { return sort('plan', keys %{ _exec_stems() }) }

# FR6: the phase group a selector names — a group name, a stem, a letter
# (through the task's layout) or a `*`/`?` glob over the stems — as ($group),
# or (undef, $reason). The reason never carries the value: it is caller input.
sub resolve_phase_selector {
    my ($value, $task_dir) = @_;
    return (undef, 'no phase given') unless defined $value && length $value;
    return ($value) if grep { $_ eq $value } phase_groups();

    my ($stems, $why) = known_phase_stems();
    return (undef, "cannot list the phases ($why)") unless $stems;

    my @matched;
    if ($value =~ /\A[a-j]\z/) {
        my $layout = resolve($task_dir);
        return (undef, "the task's phases cannot be determined") unless $layout->{determined};
        my ($file) = grep { (CWF::WorkflowFiles::phase_letter_of($_) // '') eq $value }
                     @{ $layout->{files} };
        return (undef, 'the task has no phase with that letter') unless defined $file;
        @matched = (CWF::WorkflowFiles::phase_stem_of($file));
    } elsif ($value =~ /[*?]/) {
        my $re = join '', map { $_ eq '*' ? '.*' : $_ eq '?' ? '.' : quotemeta }
                          grep { length } split /([*?])/, $value;
        @matched = grep { /\A$re\z/s } @$stems;
    } else {
        @matched = grep { $_ eq $value } @$stems;
    }
    return (undef, 'it matches no phase') unless @matched;
    my %groups;
    for my $stem (@matched) {
        my $g = phase_group_of($stem)
            // return (undef, 'it names a phase that has no phase group');
        $groups{$g} = 1;
    }
    return (undef, 'it matches phases in more than one phase group') if keys %groups > 1;
    return (keys %groups);
}

# The resolvers' phase flags (FR6): --phase-stem (an exact stem), --phase-glob
# (any resolve_phase_selector form) or the old --phase (as --phase-glob), to a
# phase group: ($group) or (undef, $reason). The reason never carries a value.
# Old and new selector names with different values exit 1 inside
# resolve_renamed_flag, the callers' usage exit.
sub phase_group_from_flags {
    my (%a) = @_;
    my ($selector, $selector_name) = CWF::Common::resolve_renamed_flag(
        prog => $a{prog}, new => '--phase-glob', old => '--phase',
        new_value => $a{selector}, old_value => $a{old});
    return (undef, "give one of --phase-stem and $selector_name") if defined $a{stem} && defined $selector;
    if (defined $a{stem}) {
        my ($stems, $why) = known_phase_stems();
        return (undef, "cannot list the phases ($why)") unless $stems;
        return (undef, 'invalid --phase-stem (not a phase stem)')
            unless grep { $_ eq $a{stem} } @$stems;
        my $group = phase_group_of($a{stem})
            // return (undef, 'invalid --phase-stem (the phase has no phase group)');
        return ($group);
    }
    return (undef, 'missing --phase-stem or --phase-glob') unless defined $selector;
    my ($group, $why) = resolve_phase_selector($selector, $a{task_dir});
    return defined $group ? ($group) : (undef, "invalid $selector_name ($why)");
}

# The phase set a task directory is expected to hold.
#
# Args: $task_dir  - path to the task directory
#       $task_type - OPTIONAL. When the caller already holds a type (every
#                    enumerator-driven caller does), it is used as given.
#
# The optional type is not a convenience. Callers that hold one got it from
# CWF::TaskPath's enumerators, whose (\w+) charset is looser than the sniff
# below; re-deriving it here would invent a disagreement — a directory the
# enumerator typed 'Feature' would resolve determined => 0 inside this function
# while its caller carried on with a type — that this module would be creating
# rather than inheriting.
#
# Returns:
#   { determined => 1, files => [ ordered a..j names ], type => $t, version => $v }
#   { determined => 0, files => undef, type => undef, version => undef }
#
# `version` is reported rather than left implicit because two consumers branch
# on it and both had detected it themselves.
#
sub resolve {
    my ($task_dir, $task_type) = @_;

    return _undeterminable() unless defined $task_dir && length $task_dir;

    # The plan file is picked by DIRECTORY ENTRY (lstat), not by -f: the record
    # is membership-bearing, so compare()'s "PRESENCE IS lstat" rule binds. A
    # non-regular a-task-plan.md is still the carrier — its record reads
    # malformed (the reader opens no-follow) — and never falls through to an
    # a-plan.md record beside it.
    my $carrier = plan_file_of($task_dir);
    my $rec = defined $carrier
            ? CWF::WorkflowFiles::recorded_phase_set("$task_dir/$carrier") : undef;

    # THE RECORDED TYPE FIRST (Task 286): a usable header wins over the caller's
    # type and the directory name, so a task keeps the type it was created as.
    # An unusable one sets aside only itself; the phase-set record still stands.
    # No carp: cwf-manage validate reports unusable headers on a line of their
    # own, and an unreadable plan file already carps as a malformed record below.
    my $rt = _recorded_type($task_dir, $rec);
    my $type = $rt->{type_state} eq 'recorded'   ? $rt->{type}
             : defined $task_type && length $task_type ? $task_type
             : CWF::TaskPath::task_type_of($task_dir);

    # No default to 'feature'. A directory name that does not parse has no type,
    # and the whole cluster exists because answering confidently over somebody
    # else's phase set is worse than saying so. The carp is keyed on the
    # directory and its text is literal — see _carp_once.
    unless (defined $type) {
        _carp_once("type:$task_dir",
                   '[CWF] TaskLayout: task directory name does not carry a '
                 . 'task type; phase set undeterminable');
        return _undeterminable();
    }

    # THE RECORD FIRST (Task 285). A task records at creation the phases it was
    # given; when that record is well-formed it IS the phase set, so a later
    # change to the type's templates no longer changes what an existing task is
    # expected to hold. Every consumer comes through here, which is why no
    # consumer reads the record itself.
    if (defined $carrier) {
        if ($rec->{state} eq 'recorded' && _record_well_formed($type, $carrier, $rec)) {
            return {
                determined => 1,
                files      => [ @{ $rec->{names} } ],
                type       => $type,
                version    => $CARRIER_VERSION{$carrier},
            };
        }
        if ($rec->{state} eq 'recorded' || $rec->{state} eq 'malformed') {
            _carp_once("record:$task_dir",
                       '[CWF] TaskLayout: ' . _task_label($task_dir)
                     . "recorded phase set is malformed; using the task type's templates");
        }
    }

    # No usable record: the type's templates.
    #
    # '2.0' only on the format detector's evidence (Task 308, D3), through the
    # one predicate the refusal uses too; any other directory (empty, damaged, a
    # header the names disagree with) is '2.1', the only layout still read, and
    # compare() then reports what is missing. A broken tree or an unknown
    # detector error propagates.
    #
    # Either v2.1-only name settles it first, without the detector's directory
    # listing (compare() lists once, NFR1 of Task 265). `-f` is safe here though
    # compare() below forbids it: this is a discriminator, and a planted symlink
    # can only select the LARGER v2.1 set, whose entry compare() then refuses.
    my $version = (-f "$task_dir/f-implementation-exec.md" || -f "$task_dir/a-task-plan.md"
                   || !CWF::TaskPath::dir_is_v20($task_dir)) ? '2.1' : '2.0';

    my $set = _type_set($version, $type);

    return _undeterminable() unless $set->{determined};

    my @files = @{ $set->{files} };

    # Legacy-directory carve-out (Task 260), for UNRECORDED tasks only — moved
    # here from CWF::SubtaskGate in Task 285 so every consumer gets one answer.
    # Task 260 added b-requirements-plan.md to bugfix/chore/hotfix, and the
    # default set is keyed by type ALONE, so the change was retroactive: a task
    # created before it was never given the phase and must not be measured or
    # blocked on it. A recorded task needs no carve-out: its record says what it
    # was given.
    #
    # Narrow deliberately: only a directory holding NO b- entry at all
    # qualifies. lstat, not -e: -e stats THROUGH a link and cannot see a dangling
    # one, which would fire the carve-out on exactly the entry compare()
    # classifies malformed. A b- on disk in any form means the directory does not
    # predate the change, and compare() goes on classifying it.
    if ($version eq '2.1' && $B_CARVE_OUT_TYPES{$type}) {
        my @st = lstat("$task_dir/b-requirements-plan.md");
        @files = grep { $_ ne 'b-requirements-plan.md' } @files unless @st;
    }

    return {
        determined => 1,
        files      => \@files,
        type       => $type,
        version    => $version,
    };
}

# Whether a task could be given a recorded phase set, and what it would be
# (Task 285). The ONE decision the record-phase-sets migration and
# CWF::Validate::Workflow's count share, so a task the migration skips is never
# counted. An UNEXPLAINED candidate stays counted after a plain --write, by
# design: it is cleared by restoring the lost phase or naming the task.
#
# Args: $task_dir, $task_type (optional, as resolve; defaults to cmp's)
#       base => the enumeration base (default CWF::TaskPath::find_base_dir)
#       cmp  => a compare() result the caller already holds for $task_dir
#
# Returns { state, reason, names, lacks, type_state }:
#   type_state - the recorded-type header as resolve judges it (_recorded_type):
#                recorded | absent | malformed; undef on every skip, which is
#                never written. Independent of state otherwise (Task 286).
#   recorded   - the plan file carries a record resolve accepts
#   malformed  - it carries one resolve rejects; never overwritten
#   skip       - reason: task-dir-symlink | plan-not-regular | no-task-reference
#                | undeterminable | not-well-formed
#   candidate  - names: the resolved set's regular files, in phase order;
#                lacks: the type's full set for that version minus names;
#                explained: 1 when nothing it lacks is in its resolved set
#
# NEVER THROWS. validate calls it on every task directory, and an advisory line
# must not become an outage: any failure is skip/undeterminable.
#
# The symlink walk covers EVERY component from base down to the task directory,
# the base itself included: a real subtask under a symlinked parent would
# otherwise have its plan file written outside the project.
sub record_candidate {
    my ($task_dir, $type, %opt) = @_;
    my $r = eval { _record_candidate($task_dir, $type, %opt) };
    return $r // _skip('undeterminable');
}

sub _record_candidate {
    my ($task_dir, $type, %opt) = @_;

    my $base = $opt{base} // CWF::TaskPath::find_base_dir();
    return _skip('undeterminable') unless defined $base && defined $task_dir;

    my $rel;
    if ($task_dir eq $base) {
        $rel = '';
    }
    elsif (index($task_dir, "$base/") == 0) {
        $rel = substr($task_dir, length($base) + 1);
    }
    else {
        return _skip('undeterminable');
    }

    my $path = $base;
    for my $part ('', grep { length } split m{/}, $rel) {
        $path .= "/$part" if length $part;
        return _skip('task-dir-symlink') if -l $path;
    }

    my $cmp = $opt{cmp} // compare($task_dir, $type);
    return _skip('undeterminable') unless $cmp->{determined};
    # The layout's type, not the caller's: resolve lets a recorded type win.
    $type = $cmp->{layout}{type};
    my $version = $cmp->{layout}{version};

    my $carrier = plan_file_of($task_dir);
    return _skip('plan-not-regular') unless defined $carrier;
    my @st = lstat("$task_dir/$carrier");
    return _skip('plan-not-regular') unless @st && -f _;

    # From here every answer carries type_state (Task 286), which is independent
    # of `state`: a recorded phase set with no header stays `recorded`.
    my $rec = CWF::WorkflowFiles::recorded_phase_set("$task_dir/$carrier");
    my $type_state = _recorded_type($task_dir, $rec)->{type_state};
    my $r = _record_candidate_state($task_dir, $type, $version, $carrier, $rec, $cmp);
    # A skip is never written, so it carries no header state either.
    $r->{type_state} = $type_state unless $r->{state} eq 'skip';
    return $r;
}

sub _record_candidate_state {
    my ($task_dir, $type, $version, $carrier, $rec, $cmp) = @_;

    if ($rec->{state} eq 'recorded') {
        return _record_well_formed($type, $carrier, $rec)
             ? { state => 'recorded', reason => undef, names => $rec->{names}, lacks => [] }
             : { state => 'malformed', reason => undef, names => undef, lacks => undef };
    }
    return { state => 'malformed', reason => undef, names => undef, lacks => undef }
        if $rec->{state} eq 'malformed';
    return _skip('no-task-reference') if $rec->{state} eq 'no-section';

    # absent: the candidate is what the directory holds of its resolved set.
    my %present = map { $_ => 1 } @{ $cmp->{present} };
    my @names = grep { $present{$_} } @{ $cmp->{layout}{files} };

    my $candidate = { names => \@names, template_version => $rec->{template_version} };
    return _skip('not-well-formed') unless _record_well_formed($type, $carrier, $candidate);

    my $full = _type_set($version, $type);
    return _skip('undeterminable') unless $full->{determined};
    my @lacks = grep { !$present{$_} } @{ $full->{files} };

    # EXPLAINED when every name it lacks was never in its resolved set — i.e.
    # resolve's Task-260 carve-out took it out. Anything else it lacks is a
    # MISSING phase, and recording the directory as it is would stop that phase
    # blocking: the migration writes that only when the user names the task.
    # Decided here, from the resolved set, and never by name — a feature task
    # that lost its b- is as unexplained as one that lost its j-.
    my %in_set = map { $_ => 1 } @{ $cmp->{layout}{files} };
    return {
        state     => 'candidate',
        reason    => undef,
        names     => \@names,
        lacks     => \@lacks,
        explained => (grep { $in_set{$_} } @lacks) ? 0 : 1,
    };
}

# The plan file that would carry a task's record: a-task-plan.md if it has any
# directory entry, else a-plan.md if that does, else undef. By lstat, so a
# symlinked a-task-plan.md is still the carrier (and reads malformed) rather
# than letting an a-plan.md beside it answer. Shared by resolve, record_candidate
# and the record-phase-sets migration, so the order is written once.
sub plan_file_of {
    my ($dir) = @_;
    my ($carrier) = grep { my @st = lstat("$dir/$_"); @st }
                    sort { $CARRIER_VERSION{$b} cmp $CARRIER_VERSION{$a} } keys %CARRIER_VERSION;
    return $carrier;
}

# What the directory actually holds, against what resolve says it should.
#
# Args: $task_dir, $task_type (optional, as resolve)
#
# Returns:
#   { determined => 1,
#     present => [ names ],                    # in the set, and a regular file
#     missing => [ { name, reason } ],         # absent | not-a-regular-file
#     off_set => [ names ],                    # phase-shaped, not in THIS set
#     layout  => <the resolve hashref> }
#   { determined => 0, present => undef, missing => undef, off_set => undef,
#     layout => <the resolve hashref> }
#
# EXACTLY ONE directory listing per call (NFR1). The expected names are then
# checked with lstat, which is a stat per name and not a second traversal.
#
# PRESENCE IS lstat, NEVER -f. -f follows symlinks, so a symlinked
# a-task-plan.md pointing anywhere at all would satisfy a blocking-phase check
# in CWF::SubtaskGate — a fail-OPEN in the one consumer written to fail closed.
# A non-regular entry of an expected name (symlink live or dangling, directory,
# fifo) is expected-malformed: counted missing, with its own reason so the
# operator is not told a file they can see in `ls` is absent.
#
sub compare {
    my ($task_dir, $task_type) = @_;

    my $layout = resolve($task_dir, $task_type);
    return { determined => 0, present => undef, missing => undef,
             off_set => undef, layout => $layout }
        unless $layout->{determined};

    my $undetermined = { determined => 0, present => undef, missing => undef,
                         off_set => undef, layout => $layout };
    # Open first and branch on the errno (Task 289.4): a -d gate is false under
    # an unreadable ancestor too, and called that directory missing.
    #
    # $! and the directory name are the dedup key and the caller's own argument;
    # neither is interpolated. The caller knows which directory it asked about,
    # and this text is printed verbatim into operator- and model-visible stderr.
    my $unreadable = sub {
        _carp_once("open:$task_dir:$!",
                   '[CWF] TaskLayout: cannot read task directory; layout '
                 . 'comparison skipped');
        return $undetermined;
    };
    opendir(my $dh, $task_dir) or do {
        return $unreadable->() unless $!{ENOENT} || $!{ENOTDIR};
        _carp_once("dir:$task_dir",
                   '[CWF] TaskLayout: task directory is missing or is not a '
                 . 'directory; layout comparison skipped');
        return $undetermined;
    };
    my @entries = readdir $dh;
    closedir $dh;

    my %expected = map { $_ => 1 } @{ $layout->{files} };

    my (@present, @missing);
    for my $name (@{ $layout->{files} }) {
        my @st = lstat("$task_dir/$name");
        unless (@st) {
            # Listable but not searchable: every name would read as absent.
            return $unreadable->() unless $!{ENOENT};
            push @missing, { name => $name, reason => 'absent' };
            next;
        }
        # -f _ reuses the lstat buffer: the mode already read, not a fresh stat
        # and not a symlink-following one.
        if (-f _) { push @present, $name }
        else      { push @missing, { name => $name, reason => 'not-a-regular-file' } }
    }

    # Off-set: phase-SHAPED and not in this type's set. Everything else in the
    # directory is silent — sidecars, evidence directories, review reports and
    # censuses are simply not phase files, here and in an installing project
    # whose artefacts CwF has never seen. That default is the rule
    # CWF::Validate::Workflow already follows; a list of known-good extras would
    # be a per-repo allowlist that goes stale the first time a project adds one.
    my @off_set = sort
                  grep { !$expected{$_} }
                  grep { defined CWF::WorkflowFiles::phase_stem_of($_) }
                  grep { /\A[a-j]-/ && /\.md\z/ }
                  @entries;

    return {
        determined => 1,
        present    => [ sort @present ],
        missing    => \@missing,
        off_set    => \@off_set,
        layout     => $layout,
    };
}

# Where a phase sits in a resolved set.
#
# KEYED ON THE STEM, not the letter and not the full name. The letters are not
# stable across format versions or across types — v2.0's f- is rollout and
# v2.1's f- is implementation-exec — so a letter key would make the iterator
# agree with its callers only by accident. Every call site that had hand-rolled
# this already matched on the stem.
#
# Args: $layout - a resolve hashref
#       $stem   - a phase stem ('task-plan'), or a name phase_stem_of accepts
# Returns: { index => N } | { unknown => 1 } | { undeterminable => 1 }
#
sub index_of {
    my ($layout, $stem) = @_;

    return { undeterminable => 1 }
        unless ref $layout eq 'HASH' && $layout->{determined};
    return { unknown => 1 } unless defined $stem && length $stem;

    # Accept a full name as well as a bare stem: callers hold both shapes, and
    # normalising here is one call to the same inverse the comparison uses.
    my $key = CWF::WorkflowFiles::phase_stem_of($stem) // $stem;

    my $files = $layout->{files};
    for my $i (0 .. $#$files) {
        my $s = CWF::WorkflowFiles::phase_stem_of($files->[$i]);
        return { index => $i } if defined $s && $s eq $key;
    }

    return { unknown => 1 };
}

# The next phase of the set after $stem.
#
# FOUR answers, not one. `{ last => 1 }` (this is the final phase — by design,
# not an anomaly), `{ unknown => 1 }` (that stem is not in this set — reachable:
# a leftover c- file in a chore directory) and `{ undeterminable => 1 }` (the
# set could not be resolved) are three different conditions that
# cwf-checkpoint-commit already prints three different messages for. Collapsing
# them into a bare undef is the same defect this module exists to remove, one
# layer further in.
#
# Returns: { name, letter, stem } | { last => 1 } | { unknown => 1 }
#        | { undeterminable => 1 }
#
sub next_phase {
    my ($layout, $stem) = @_;

    my $at = index_of($layout, $stem);
    return $at unless exists $at->{index};

    my $files = $layout->{files};
    return { last => 1 } if $at->{index} == $#$files;

    my $name = $files->[ $at->{index} + 1 ];
    return {
        name   => $name,
        letter => substr($name, 0, 1),
        stem   => CWF::WorkflowFiles::phase_stem_of($name),
    };
}

# Every phase of the set BEFORE $stem, in set order.
#
# Not the mirror of next_phase: the one caller
# (security-review-changeset) wants the whole prefix, not the immediate
# predecessor. A prev_phase with no caller was specified and then dropped.
#
# Returns: { names => [...] } | { unknown => 1 } | { undeterminable => 1 }
#
sub phases_before {
    my ($layout, $stem) = @_;

    my $at = index_of($layout, $stem);
    return $at unless exists $at->{index};

    return { names => [ @{ $layout->{files} }[ 0 .. $at->{index} - 1 ] ] };
}

# --- internals -------------------------------------------------------------

# The single undeterminable shape, written once. Four sites return it, and a
# hand-written literal at each is how one of them acquires a fifth key or loses
# `type`.
sub _undeterminable {
    return { determined => 0, files => undef, type => undef, version => undef };
}

sub _skip {
    my ($reason) = @_;
    return { state => 'skip', reason => $reason, names => undef, lacks => undef };
}

# A type's template phase set for a format version: the one version-to-backend
# choice, for resolve and the record rules alike.
sub _type_set {
    my ($version, $type) = @_;
    return $version eq '2.1' ? CWF::WorkflowFiles::V21::phase_set($type)
                             : CWF::WorkflowFiles::V20::phase_set($type);
}

# Every phase name a format version has: the vocabulary a recorded phase set is
# checked against (Task 286). v2.1: the union over types of the names each type
# directory links to the pool (CWF::WorkflowFiles::V21::pool_linked_names — the
# owner's rule). v2.0: the union of the frozen V20 literal.
#
# Undetermined only when NO type is: one unreadable type directory must not stop
# every other type's records from resolving. Sorted by name, which for phase
# names is letter order; a letter two names share across types still ranks both
# (CWF::Validate::Templates reports that clash).
#
# Returns: { determined => 1, files => [ sorted names ] } | { determined => 0, files => undef }
sub version_vocabulary {
    my ($version) = @_;
    my %seen;
    my $any = 0;
    for my $type (CWF::WorkflowFiles::supported_types()) {
        my $set = !defined $version  ? undef
                : $version eq '2.1'  ? CWF::WorkflowFiles::V21::pool_linked_names($type)
                : $version eq '2.0'  ? CWF::WorkflowFiles::V20::phase_set($type)
                :                      undef;
        next unless $set && $set->{determined};
        $any = 1;
        $seen{$_}++ for @{ $set->{files} };
    }
    return $any ? { determined => 1, files => [ sort keys %seen ] }
                : { determined => 0, files => undef };
}

# THE one decision on a task's recorded-type header (Task 286), shared by resolve
# and record_candidate so the status path and validate's count cannot disagree.
#
# Usable ('recorded') only when the reader found exactly one well-formed header,
# its number is `eq` the directory's (a STRING comparison: 275.1 is not 275.10,
# 01 is not 1) and its type is supported. Anything else found is 'malformed', and
# sets aside only the header: resolve then uses the caller's or the directory's
# type, and the phase-set record still stands. Falling back to the current
# templates over a damaged header would reintroduce the dependency this record
# removes.
#
# Args: $task_dir, $rec (a recorded_phase_set answer, or undef when there is no
#       plan file)
# Returns: { type_state => recorded | absent | malformed | unreadable, type => $t | undef }
#   unreadable: the plan file itself could not be read (the reader's state), so
#   nothing is known about its header; the malformed-record carp covers it.
sub _recorded_type {
    my ($task_dir, $rec) = @_;
    my $state = $rec ? $rec->{type_state} // 'malformed' : 'absent';
    return { type_state => $state, type => undef } unless $state eq 'recorded';

    my ($num) = CWF::TaskPath::parse_dirname(File::Basename::basename($task_dir));
    return { type_state => 'malformed', type => undef }
        unless defined $num && defined $rec->{type_num} && $rec->{type_num} eq $num
            && CWF::WorkflowFiles::is_supported_type($rec->{type});
    return { type_state => 'recorded', type => $rec->{type} };
}

# "task N: " for a diagnostic, from the parse_dirname-validated number, or ''.
sub _task_label {
    my ($task_dir) = @_;
    my ($num) = CWF::TaskPath::parse_dirname(File::Basename::basename($task_dir));
    return defined $num ? "task $num: " : '';
}

# Whether a record (the reader's answer, or a candidate of the same shape) may
# stand as a task's phase set. resolve and record_candidate share it, so the
# migration can never write a record resolve would then reject.
#
# SELF-CONTAINED (Task 286): it never reads the type's CURRENT template set, so a
# later change to a type's templates cannot turn an existing task's record
# malformed. Every name must be in the carrier version's VOCABULARY (every phase
# name the version has), in vocabulary order (which also rules out a duplicate),
# naming the carrier itself, for a supported type, and with the carrier's
# **Template Version**'s layout version (layout_version_of) equal to the
# carrier's, so a record is never read under one layout and routed under
# another. Whether the record matches the type's
# templates when the task was created is the history check's question
# (CWF::PhaseSetHistory, run by cwf-manage validate), not this one's.
sub _record_well_formed {
    my ($type, $carrier, $rec) = @_;

    my $version = $CARRIER_VERSION{$carrier};
    return 0 unless defined $version;
    my $layout = CWF::WorkflowFiles::layout_version_of($rec->{template_version});
    return 0 unless defined $layout && $layout eq $version;

    my $names = $rec->{names};
    return 0 unless ref $names eq 'ARRAY' && @$names;
    return 0 unless grep { $_ eq $carrier } @$names;
    return 0 unless CWF::WorkflowFiles::is_supported_type($type);

    my $set = version_vocabulary($version);
    return 0 unless $set->{determined};

    my %rank;
    @rank{ @{ $set->{files} } } = 0 .. $#{ $set->{files} };
    my $prev = -1;
    for my $name (@$names) {
        return 0 unless defined $rank{$name} && $rank{$name} > $prev;
        $prev = $rank{$name};
    }
    return 1;
}

# carp, not warn: a bare report from inside a library tells nobody which caller
# provoked it. The text may carry a parse_dirname-validated task number
# (digits and dots) and nothing else filesystem-derived; the key carries the
# rest, so no path, errno, entry name or record text reaches stderr from here.
sub _carp_once {
    my ($key, $message) = @_;
    carp $message unless $_warned_dirs{$key}++;
    return;
}

1;
