package CWF::Validate::Config;
#
# CWF::Validate::Config - Validate cwf-project.json schema
#
# Checks required keys and types in the project config file.
# Returns a list of violation hashrefs, each with keys:
#   file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::Config qw(validate validate_config_hash);
#   my @violations = validate($git_root);
#   my @violations = validate_config_hash($hashref, $file_path);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::Common qw(parse_semver);
use CWF::IO qw(is_content_fault read_json);
use CWF::WorkflowFiles::V21 qw(supported_types);
use CWF::PlanningGuard qw(PLANNING_GUARD_VALUES);
use CWF::TaskState qw(max_review_rounds_invalid);
use CWF::Versioning ();

our @EXPORT_OK = qw(validate validate_config_hash obsolete_keys deprecated_keys config_rel);

my $CONFIG_PATH = 'implementation-guide/cwf-project.json';

# config_rel() -> the one file this validator reads, REPO-RELATIVE (Task 307:
# the phase baseline keys its CONFIG items on it, and has no git root to hand).
# Not CWF::Versioning::config_path, which returns the absolute path.
sub config_rel { return $CONFIG_PATH }

# Key paths (dot-separated) CwF no longer reads, each with the key that replaces
# it (undef for none). source-management held only branch-naming-convention,
# which filled the Branch text field; the branch now has one fixed-shape producer
# (CWF::TaskPath::format_branch), Task 282. trunk was a second name for the
# trunk branch, read only by the changeset-review fallback, Task 296.
# workflow.closure held the cutover and waiver keys that sealed review replaced,
# Tasks 324 and 327. A non-object on the way down means the path is absent.
my @RETIRED_KEYS = (['source-management', undef], ['trunk', 'versioning.main_branch'],
                    ['workflow.closure', undef]);

# Retired keys seen by the last validate_config_hash() call. REPORTED, NEVER
# BLOCKING, on the CWF::Validate::Workflow::off_set_files model: an adopter's
# config that still carries a block is not damaged, it is just ignored, and a
# violation would turn every existing install red on upgrade.
#
# Each entry is { file => <path>, key => <key path>, fix => <what to do> } — the
# value is never kept.
my @OBSOLETE;
sub obsolete_keys { return @OBSOLETE }

# Renamed keys still read (Task 306): reported by validate only, never by a
# helper, and never a violation. { file, key, by, both }.
my @DEPRECATED;
sub deprecated_keys { return @DEPRECATED }

# validate($git_root) - discover and validate cwf-project.json
# Returns: list of violation hashrefs
sub validate {
    my ($git_root) = @_;

    my $file = "$git_root/$CONFIG_PATH";

    # Reset here too, so an early return below never reports a previous call's
    # obsolete keys.
    @OBSOLETE = ();
    @DEPRECATED = ();

    # Pre-init state: no config file yet — not an error
    return () unless -f $file;

    my ($config, $why, undef, $detail) = read_json($file);
    unless (defined $config) {
        return _violation($file, 'json', '(parse error)', 'valid JSON', "Fix JSON syntax in $file: $detail")
            if is_content_fault($why);
        return _violation($file, 'file', "(unreadable: $why)", 'readable JSON file',
                          "Check that $file is a regular, readable, UTF-8 file");
    }

    return validate_config_hash($config, $file);
}

sub _has_path {
    my ($node, $path) = @_;
    for my $k (split /\./, $path) {
        return 0 unless ref $node eq 'HASH' && exists $node->{$k};
        $node = $node->{$k};
    }
    return 1;
}

# validate_config_hash($hashref, $file_path) - validate an already-loaded config
# Returns: list of violation hashrefs
sub validate_config_hash {
    my ($config, $file) = @_;
    my @violations;
    @OBSOLETE = ();
    @DEPRECATED = ();

    # Check supported-task-types: must exist, be an arrayref, and match canonical list
    if (!exists $config->{'supported-task-types'}) {
        my $canonical = join('","', supported_types());
        push @violations, _violation(
            $file,
            'supported-task-types',
            '(missing)',
            'array of task type strings',
            'Add "supported-task-types": ["' . $canonical . '"] to ' . $file,
        );
    } elsif (ref $config->{'supported-task-types'} ne 'ARRAY') {
        push @violations, _violation(
            $file,
            'supported-task-types',
            ref($config->{'supported-task-types'}) || 'scalar',
            'array (JSON array)',
            'Change supported-task-types to a JSON array',
        );
    } else {
        my @project_types = @{ $config->{'supported-task-types'} };
        my %canonical     = map { $_ => 1 } supported_types();
        my %project       = map { $_ => 1 } @project_types;

        my @unknown = sort grep { !exists $canonical{$_} } @project_types;
        push @violations, _violation(
            $file, 'supported-task-types',
            'unknown types: ' . join(', ', @unknown),
            'only canonical types: ' . join(', ', supported_types()),
            'Remove unknown types from supported-task-types in ' . $file,
        ) if @unknown;

        my @missing = sort grep { !exists $project{$_} } supported_types();
        push @violations, _violation(
            $file, 'supported-task-types',
            'missing types: ' . join(', ', @missing),
            'all canonical types: ' . join(', ', supported_types()),
            'Add missing types to supported-task-types in ' . $file . ': ' . join(', ', @missing),
        ) if @missing;
    }

    # Retired keys are reported, not violations (see obsolete_keys). Only the
    # key path is recorded, never its value.
    for (grep { _has_path($config, $_->[0]) } @RETIRED_KEYS) {
        my ($key, $by) = @$_;
        push @OBSOLETE, { file => $file, key => $key,
                          fix  => defined $by ? "set '$by' instead" : 'remove the block' };
    }

    push @violations, _validate_versioning_block($config, $file);
    push @violations, _validate_phase_config_blocks($config, $file);
    push @violations, _validate_sandbox_block($config, $file);
    push @violations, _validate_alignment_block($config, $file);

    return @violations;
}

sub _is_bool { return CWF::IO::is_json_bool($_[0]) }

sub _scalar_repr {
    my ($v) = @_;
    return '(undef)'      unless defined $v;
    return ref($v)        if     ref($v);
    # Escaped: the value is config text on its way to a terminal and an agent.
    return '"' . CWF::Common::printable($v) . '"';
}

sub _validate_versioning_block {
    my ($config, $file) = @_;
    # The same rule read_config applies (Task 311), so the verdicts cannot drift.
    my $problem = CWF::Versioning::major_minor_problem($config) // '';
    my $v = $config->{versioning};
    if ($problem eq 'versioning-not-object') {
        return _violation(
            $file, 'versioning',
            ref($v) || 'scalar',
            'object (JSON object)',
            'Change versioning to a JSON object',
        );
    }

    my @viol;
    if ($problem) {
        my $mm = ref $v eq 'HASH' ? $v->{major_minor} : undef;
        push @viol, _violation(
            $file, 'versioning.major_minor',
            defined $mm ? _scalar_repr($mm) : '(missing)',
            'string matching /\Av[0-9]+\.[0-9]+\z/ (e.g. "v1.0")',
            'Set versioning.major_minor to a value like "v1.0" in ' . $file,
        );
    }
    return @viol unless ref $v eq 'HASH';
    if (exists $v->{last_released} && (ref $v->{last_released} || !(() = parse_semver($v->{last_released})))) {
        push @viol, _violation(
            $file, 'versioning.last_released',
            _scalar_repr($v->{last_released}),
            'string matching /\Av[0-9]+\.[0-9]+\.[0-9]+\z/ (e.g. "v1.0.113")',
            'Set versioning.last_released to a value like "v1.0.113" in ' . $file,
        );
    }
    return @viol;
}

# `phase_config` and its old name `wf_step_config` (Task 306, D4): the shape
# problems CWF::Versioning::phase_config found, under either key, and every
# leaf of every block of both (a value shadowed by the other key is still
# checked). The old key is reported as deprecated, not as a violation.
sub _validate_phase_config_blocks {
    my ($config, $file) = @_;
    my @present = grep { exists $config->{$_} } CWF::Versioning::phase_config_keys();
    return () unless @present;
    if (grep { $_ eq 'wf_step_config' } @present) {
        push @DEPRECATED, { file => $file, key => 'wf_step_config', by => 'phase_config',
                            both => (@present > 1 ? 1 : 0) };
    }

    my @viol;
    my (undef, undef, $problems) = CWF::Versioning::phase_config($config);
    for my $p (@$problems) {
        my ($path, $value) = @$p;
        push @viol, _violation($file, $path, ref($value) || 'scalar', 'object (JSON object)',
                               "Change $path to a JSON object");
    }
    for my $ckey (@present) {
        my $blocks = $config->{$ckey};
        next unless ref $blocks eq 'HASH';
        for my $stem (sort keys %$blocks) {
            my $phase_block = $blocks->{$stem};
            next unless ref $phase_block eq 'HASH';
            for my $k (sort keys %$phase_block) {
                # The round limit (Task 302.6, D6): the gate's own rule, not a copy.
                if ($k eq 'max_review_rounds') {
                    my $why = max_review_rounds_invalid($stem, $phase_block->{$k});
                    push @viol, _violation(
                        $file, "$ckey.$stem.$k",
                        _scalar_repr($phase_block->{$k}),
                        'a whole number of at least 1, under review or a reviewed phase',
                        "Fix $ckey.$stem.$k in $file: $why",
                    ) if defined $why;
                    next;
                }
                next if _is_bool($phase_block->{$k});
                push @viol, _violation(
                    $file, "$ckey.$stem.$k",
                    _scalar_repr($phase_block->{$k}),
                    'boolean (true or false)',
                    "Change $ckey.$stem.$k to true or false in " . $file,
                );
            }
        }
    }
    return @viol;
}

# Validate the optional `sandbox` block (Task 179). Mirrors the gated
# pattern of _validate_versioning_block: absent block ⇒ no violation. The
# three switches must be boolean; credential-deny-list, when present, must be
# an array of strings. An absent credential-deny-list with enabled:true is
# valid (no deny entries — logged, not an error).
sub _validate_sandbox_block {
    my ($config, $file) = @_;
    return () unless exists $config->{sandbox};

    my $s = $config->{sandbox};
    if (ref $s ne 'HASH') {
        return _violation(
            $file, 'sandbox',
            ref($s) || 'scalar',
            'object (JSON object)',
            'Change sandbox to a JSON object',
        );
    }

    my @viol;
    for my $k (qw(enabled fail-if-unavailable violation-logging)) {
        next unless exists $s->{$k};
        next if _is_bool($s->{$k});
        push @viol, _violation(
            $file, "sandbox.$k",
            _scalar_repr($s->{$k}),
            'boolean (true or false)',
            "Change sandbox.$k to true or false in " . $file,
        );
    }

    if (exists $s->{'credential-deny-list'}) {
        my $list = $s->{'credential-deny-list'};
        if (ref $list ne 'ARRAY') {
            push @viol, _violation(
                $file, 'sandbox.credential-deny-list',
                ref($list) || 'scalar',
                'array of path strings',
                'Change sandbox.credential-deny-list to a JSON array of strings',
            );
        } else {
            for my $i (0 .. $#$list) {
                my $e = $list->[$i];
                next if defined $e && !ref $e;
                push @viol, _violation(
                    $file, "sandbox.credential-deny-list[$i]",
                    _scalar_repr($e),
                    'path string',
                    'Each sandbox.credential-deny-list entry must be a path string',
                );
            }
        }
    }

    # planning-write-guard (Task 180): enum off|observe|enforce. Absent ⇒ off
    # (default, no violation). The allowed set is the shared
    # CWF::PlanningGuard::PLANNING_GUARD_VALUES literal — never hand-typed here.
    if (exists $s->{'planning-write-guard'}) {
        my $v = $s->{'planning-write-guard'};
        my %allowed = map { $_ => 1 } PLANNING_GUARD_VALUES;
        unless (defined $v && !ref $v && $allowed{$v}) {
            push @viol, _violation(
                $file, 'sandbox.planning-write-guard',
                _scalar_repr($v),
                'one of: ' . join(', ', PLANNING_GUARD_VALUES),
                'Set sandbox.planning-write-guard to off, observe, or enforce in ' . $file,
            );
        }
    }
    return @viol;
}

# alignment.project-docs-path (Task 237): the repo-relative root under which
# THIS project records its own conventions, abstractions, system metaphors and
# glossary. Absent ⇒ the `docs` default (no violation).
#
# This validator reports; it does not gate. `alignment-resolve` independently
# falls back to the default on a bad value rather than aborting, so a config
# mistake surfaces here as a violation AND degrades safely there — a bad path
# must never take the whole alignment set down with it.
sub _validate_alignment_block {
    my ($config, $file) = @_;
    return () unless exists $config->{alignment};

    my $a = $config->{alignment};
    if (ref $a ne 'HASH') {
        return _violation(
            $file, 'alignment',
            ref($a) || 'scalar',
            'object (JSON object)',
            'Change alignment to a JSON object',
        );
    }
    return () unless exists $a->{'project-docs-path'};

    my $v = $a->{'project-docs-path'};
    my $bad;
    if    (!defined $v || ref $v) { $bad = 1 }
    elsif ($v !~ /\S/)            { $bad = 1 }
    elsif ($v =~ m{^/})           { $bad = 1 }   # absolute: not repo-relative
    elsif (grep { $_ eq '..' } split m{/}, $v) { $bad = 1 }   # escapes the repo

    return () unless $bad;
    return _violation(
        $file, 'alignment.project-docs-path',
        _scalar_repr($v),
        'non-empty repo-relative path string containing no ".." component (e.g. "docs")',
        'Set alignment.project-docs-path to a repo-relative directory such as "docs" in ' . $file,
    );
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'CONFIG',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
