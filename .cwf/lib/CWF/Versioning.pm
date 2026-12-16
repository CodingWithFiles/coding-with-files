package CWF::Versioning;

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::Common qw(capture_git find_git_root git_failed printable);
use Carp ();
use CWF::IO qw(is_content_fault is_not_object read_json write_json);

our @EXPORT_OK = qw(
    read_config
    project_config
    project_config_at
    config_problem_phrase
    config_shown
    major_minor_line
    major_minor_problem
    phase_setting
    phase_config
    phase_config_keys
    next_version
    current_version
    bump_to
    tag_at
    config_path
    is_subtask_num
    base_path_checked
    base_path_status
    main_branch
    trunk_ref
    differs_beyond_version
);

our $VERSION = '1.0.0';

# --- Internals --------------------------------------------------------------

# Locate the cwf-project.json for the current git repository.
# Returns the absolute path even if the file does not exist.
# Dies if no git repository is found.
# Optional: pass $git_root to override (useful in tests).
sub config_path {
    my ($git_root) = @_;
    $git_root //= find_git_root();
    die "CWF::Versioning: not inside a git repository\n" unless $git_root;
    return "$git_root/implementation-guide/cwf-project.json";
}

# --- Public API -------------------------------------------------------------

my $CONFIG_SHOWN = 'implementation-guide/cwf-project.json';

# The config file as messages name it: repo-relative, so no absolute path leaks.
sub config_shown { return $CONFIG_SHOWN }

# project_config_at($path) -> ($cfg, $why): the one ladder over read_json.
#   ({}, 'absent')   nothing at the path;
#   ($cfg, undef)    a JSON object;
#   (undef, $token)  unusable: symlink, not-regular, unreadable, invalid-utf8,
#                    invalid-json, or not-object (an array or a bare scalar).
# Never dies and prints nothing. List context only: in scalar context a healthy
# config would read as undef, the silent fallback this reader exists to end.
sub project_config_at {
    my ($path) = @_;
    Carp::croak('project_config_at: list context required') unless wantarray;
    my ($data, $why) = read_json($path);
    return ($data, undef) if ref $data eq 'HASH';
    return ({}, 'absent') if !defined $data && $why eq 'absent';
    return (undef, 'not-object') if is_not_object($data, $why);
    return (undef, $why);
}

# The phrase for an unusable-config token. Fixed text, never config bytes.
# 'no-repo' is deliberately absent: it is not a fault of the file.
my %CONFIG_PHRASE = (
    'invalid-json' => 'is not valid JSON',
    'invalid-utf8' => 'is not valid UTF-8',
    'not-object'   => 'is not a JSON object',
    'unreadable'   => 'cannot be read',
    'symlink'      => 'is a symlink',
    'not-regular'  => 'is not a regular file',
);

# differs_beyond_version($octets_a, $octets_b) -> boolean (Task 325, c- D4):
# whether two config blobs (undef: absent, read as {} as project_config_at
# does) differ in anything but versioning.last_released. Unusable at either
# end differs. Compared decoded: every reader of the config uses JSON::PP,
# which keeps the last of duplicate keys, so this is what every reader sees.
sub differs_beyond_version {
    my @in = @_;
    require JSON::PP;
    return 0 if defined $in[0] && defined $in[1] && $in[0] eq $in[1];
    my @d;
    for my $o (@in) {
        my $d = defined $o ? eval { JSON::PP->new->decode(CWF::IO::decode_text($o, 'config')) } : {};
        return 1 unless ref $d eq 'HASH';
        if (ref $d->{versioning} eq 'HASH') {
            delete $d->{versioning}{last_released};
            delete $d->{versioning} unless %{ $d->{versioning} };
        }
        push @d, $d;
    }
    return _json_same(@d) ? 0 : 1;
}

# Two decoded JSON values equal: same type, same keys, same scalars; a string
# and a number that print alike differ, as the config's validators tell them apart.
sub _json_same {
    my ($x, $y) = @_;
    return 0 if ref $x ne ref $y;
    if (ref $x eq 'HASH') {
        return 0 unless keys %$x == keys %$y;
        for (keys %$x) { return 0 unless exists $y->{$_} && _json_same($x->{$_}, $y->{$_}) }
        return 1;
    }
    if (ref $x eq 'ARRAY') {
        return 0 unless @$x == @$y;
        for (0 .. $#$x) { return 0 unless _json_same($x->[$_], $y->[$_]) }
        return 1;
    }
    return !defined $x && !defined $y if !defined $x || !defined $y;
    return 0 if !CWF::IO::is_str($x) != !CWF::IO::is_str($y);
    return "$x" eq "$y";
}

sub config_problem_phrase {
    my ($token) = @_;
    return $CONFIG_PHRASE{$token // ''} // 'cannot be used';
}

# The emit-once latch: process scope, set only by a call made with `prog`.
my $config_warned;
sub _reset_config_warning { $config_warned = 0 }

# project_config(root => $r, prog => $p) -> project_config_at's pair, plus
# ({}, 'no-repo') outside a git repository. No cache: each call reads the file.
# With `prog`, the first unusable read in the process warns once; every FR2
# setting falls back together, so one line covers whichever reader saw it first.
sub project_config {
    my (%o) = @_;
    Carp::croak('project_config: list context required') unless wantarray;
    my $path = eval { config_path($o{root}) };
    return ({}, 'no-repo') unless defined $path;
    my ($cfg, $why) = project_config_at($path);
    if (!$cfg && defined $o{prog} && !$config_warned) {
        $config_warned = 1;
        warn "$o{prog}: warning: $CONFIG_SHOWN " . config_problem_phrase($why)
           . "; review exclusions, the review line cap and directory-structure.base-path"
           . " use their defaults\n";
    }
    return ($cfg, $why);
}

# major_minor_problem($cfg) -> undef when versioning.major_minor is valid, else
# versioning-absent | versioning-not-object | major-minor-absent |
# major-minor-malformed. The one rule: validate and read_config both use it.
# \A..\z and [0-9], not ^..$ and \d: no trailing newline, no non-ASCII digits.
sub major_minor_problem {
    my ($cfg) = @_;
    my $v = ref $cfg eq 'HASH' ? $cfg->{versioning} : undef;
    return 'versioning-absent' unless defined $v;
    return 'versioning-not-object' unless ref $v eq 'HASH';
    my $mm = $v->{major_minor};
    return 'major-minor-absent' unless defined $mm;
    return 'major-minor-malformed' if ref $mm || $mm !~ /\Av[0-9]+\.[0-9]+\z/;
    return;
}

# One fixed line per token, naming the case and its fix; ends in "\n" so die
# appends no "at ... line N". Shared by read_config and cwf-version-seed.
sub major_minor_line {
    my ($token, $cfg) = @_;
    my $fix = 'set it to a value like "v1.0"';
    my %line = (
        'versioning-absent'     => "versioning.major_minor missing (no versioning block); $fix",
        'versioning-not-object' => 'versioning is not an object; set versioning.major_minor to a value like "v1.0"',
        'major-minor-absent'    => "versioning.major_minor missing; $fix",
    );
    my $text = $line{$token} // do {
        my $mm = $cfg->{versioning}{major_minor};
        my $shown = ref $mm ? '(not a string)' : printable($mm);
        "versioning.major_minor malformed: '$shown' is not vMAJOR.MINOR; $fix";
    };
    return "$CONFIG_SHOWN: $text\n";
}

# The versioning helpers' reader: project_config plus the major_minor demand.
# Dies with one fixed line per case, never a config byte or a Perl error.
sub read_config {
    my ($cfg, $why) = project_config();
    $why //= '';
    die "not inside a git repository\n"     if $why eq 'no-repo';
    die "$CONFIG_SHOWN not found\n"         if $why eq 'absent';
    die "$CONFIG_SHOWN " . config_problem_phrase($why) . "\n" unless $cfg;
    if (my $p = major_minor_problem($cfg)) { die major_minor_line($p, $cfg) }
    return $cfg;
}

# The trunk's branch name: versioning.main_branch, default 'main'. One home for
# the default so tag_at and task-workflow delete cannot drift apart (Task 284).
# Takes an already-read config (a hashref, possibly empty). Dies on a malformed
# shape rather than guessing, since a guessed trunk can be the wrong branch.
# The name is UNTRUSTED config text: a caller must never pass it to git bare (a
# value of "--output=…" would be an option). Validate it with
# `git check-ref-format --branch` and use it only as refs/heads/<name>, or compare
# it as a string, as tag_at does.
sub main_branch {
    my ($cfg) = @_;
    my $v = $cfg->{versioning};
    return 'main' unless defined $v;
    die "versioning is not an object\n" unless ref $v eq 'HASH';
    my $name = $v->{main_branch};
    return 'main' unless defined $name;
    die "versioning.main_branch is not a string\n" if ref $name;
    return $name;
}

# trunk_ref($config_path, %git_opts) -> ($ref, $shown): the trunk as
# refs/heads/<name>, checked to exist as a branch, and its name escaped for
# messages. Dies with one escaped line; the caller strips its newline and
# appends its own consequence. Callers that hand the trunk to git use this, never
# main_branch directly: the name is untrusted, and this is the one place it is
# validated.
#
# The config is {} only when the file does not exist (ENOENT; a dangling link or
# an unreadable file is present, and refuses). Not read_config, which also
# demands versioning.major_minor, so a config without it would silently default
# the trunk. A guessed trunk can name a branch the project does not merge to.
#
# Validated with check-ref-format, then looked up literally: `@{-1}` passes
# check-ref-format (it expands), and a bare name would resolve a tag first.
#
# %git_opts: chdir - directory to run show-ref in; git - leading git arguments
# (e.g. --git-dir/--work-tree).
sub trunk_ref {
    my ($path, %o) = @_;
    my $cfg = {};
    my ($data, $why, undef, $detail) = read_json($path);
    if (ref $data eq 'HASH') {
        $cfg = $data;
    } elsif (is_not_object($data, $why)) {
        die printable($path) . " is not a JSON object\n";
    } elsif ($why ne 'absent') {
        die "cannot " . (is_content_fault($why) ? 'parse' : 'open') . ' '
          . printable($path) . ': ' . printable($detail) . "\n";
    }
    my $name = eval { main_branch($cfg) };
    die "cannot read the trunk name from the project config ("
        . printable($@ =~ s/\s+\z//r) . ")\n" unless defined $name;
    my $shown = printable($name);
    my (undef, $fc, $fd) = capture_git({ stderr => 'discard' }, 'check-ref-format', '--branch', $name);
    die "cannot check the trunk name (" . git_failed('check-ref-format', $fc, $fd) . ")\n" if $fc < 0;
    die "versioning.main_branch '$shown' is not a valid branch name\n" if $fc != 0;
    my $ref = "refs/heads/$name";
    my (undef, $sc, $sd) = capture_git({ (defined $o{chdir} ? (chdir => $o{chdir}) : ()) },
                                       @{ $o{git} || [] }, 'show-ref', '--verify', '--quiet', $ref);
    die "there is no branch '$shown'; the trunk is versioning.main_branch in "
      . "cwf-project.json (default main)\n" if $sc == 1;
    die "cannot check the trunk branch '$shown' (" . git_failed('show-ref', $sc, $sd) . ")\n"
        if $sc != 0;
    return ($ref, $shown);
}

# The per-phase settings (Task 306, D4): `phase_config`, and its old name
# `wf_step_config` (read until the next minor; only validate warns about it).
# Returns ($merged, \%source_of_leaf, \@shape_problems):
#   $merged         { phase => { leaf => value } }, merged per leaf with
#                   `phase_config` winning;
#   %source_of_leaf "phase.leaf" => the key the merged value came from;
#   @shape_problems [key path, value] for each key or block that is not an
#                   object: it contributes nothing.
# The one reader of the two keys; every consumer goes through it.
my @PHASE_CONFIG_KEYS = ('wf_step_config', 'phase_config');   # later wins

sub phase_config_keys { return @PHASE_CONFIG_KEYS }

sub phase_config {
    my ($cfg) = @_;
    my (%merged, %source, @problems);
    return (\%merged, \%source, \@problems) unless ref $cfg eq 'HASH';
    for my $key (@PHASE_CONFIG_KEYS) {
        next unless exists $cfg->{$key};
        my $blocks = $cfg->{$key};
        if (ref $blocks ne 'HASH') { push @problems, [$key, $blocks]; next }
        for my $phase (sort keys %$blocks) {
            my $block = $blocks->{$phase};
            if (ref $block ne 'HASH') { push @problems, ["$key.$phase", $block]; next }
            for my $leaf (sort keys %$block) {
                $merged{$phase}{$leaf} = $block->{$leaf};
                $source{"$phase.$leaf"} = $key;
            }
        }
    }
    return (\%merged, \%source, \@problems);
}

# Look up the per-phase setting <phase>.<key>, returning $default if absent.
# Dies when a block on the path read is not an object: a malformed setting must
# not read as its default (bump_version defaults on).
sub phase_setting {
    my ($phase, $key, $default, $cfg) = @_;
    $cfg //= read_config();
    my ($merged, undef, $problems) = phase_config($cfg);
    # Exact paths only: a malformed block for another phase is not on this path,
    # and the message then names only our own key and the caller's phase, never
    # a key read from the file.
    my %on_path = map { ($_ => 1, "$_.$phase" => 1) } @PHASE_CONFIG_KEYS;
    for my $p (@$problems) {
        my ($at) = @$p;
        die "phase_setting: $at in cwf-project.json is not an object; cannot read $phase.$key\n"
            if $on_path{$at};
    }
    my $val = $merged->{$phase}{$key};
    return defined $val ? $val : $default;
}

# The validated `directory-structure.base-path`, or nothing.
#
# ONE home for the ladder. It used to be a private sub inside
# security-review-changeset — not `use`-able, so a second caller could only
# copy it, which is the parallel-implementation defect this repo keeps paying
# for. Hosted here because this module already owns read_config, already
# exposes a config accessor of the same shape, and is already registered in
# script-hashes.json. (Stated against the choice: config_path hardcodes
# "$git_root/implementation-guide/cwf-project.json", so this puts base-path
# validation in a module whose own path resolution ignores base-path. The
# config file's location is not the task-doc tree's, but it is a fact.)
#
# Two other readings of this key exist:
#   template-copier-v2.1 refuses any non-default value without reading it
#     further: the task tree is fixed at implementation-guide/ (Task 292);
#   CWF::TaskPath::find_base_dir consults no config and probes for the tree,
#     which answers a different question from "is this configured value safe to
#     write into a git control file".
#
# `\A..\z` NOT `^..$` — `$` matches before a trailing newline, so `^..$` would
# admit "docs-tree\n", a porous-anchor hole in a guard.
#
# THE MESSAGE IS SPLIT, and this is the one non-mechanical part of the move.
# This sub owns the generic half — which key, the rejected value, the reason —
# and the CALLER supplies its own consequence clause, because the consequences
# are opposites: for security-review-changeset a rejected base-path means
# task-doc markdown counts as production; for cwf-apply-artefacts it means the
# .gitattributes entry is not written at all. One shared message would tell an
# apply-artefacts user about production counting. The two halves are joined and
# emitted HERE so "exactly one line, terminated" is structural rather than a
# convention each caller has to remember.
#
# Returns the validated value, or an EMPTY LIST. A caller must check that and
# not interpolate: with the ladder rejecting, "<base-path>/** text=auto eol=lf"
# yields "/** text=auto eol=lf", and in .gitattributes a leading / anchors at the
# repo root, so /** matches every file in the host repository.
#
# Args: $prefix      - program name for the diagnostic ($PROG in a script).
#       $consequence - the caller's own consequence clause, appended to the
#                      generic diagnostic. Required when a caller wants the
#                      malformed case reported at all.
#       $cfg         - optional pre-read config.
sub base_path_checked {
    my ($prefix, $consequence, $cfg) = @_;
    $prefix //= 'CWF';

    ($cfg) = project_config(prog => $prefix) unless $cfg;
    my $st = base_path_status($cfg);
    return $st->{value} if $st->{state} eq 'valid';
    if ($st->{state} eq 'rejected') {
        my $msg = "$prefix: warning: directory-structure.base-path '$st->{shown}' $st->{why}";
        $msg .= "; $consequence" if defined $consequence && length $consequence;
        warn "$msg\n";
    }
    return;
}

# base_path_status($cfg) -> hashref, the ladder behind base_path_checked:
#   { state => 'silent',   why => undef }   no usable config, or base-path absent,
#                                           null or empty;
#   { state => 'silent',   why => $token }  the wrong shape; $token is a fixed
#                                           phrase, never config text;
#   { state => 'rejected', why => $reason, shown => $sanitised_value };
#   { state => 'valid',    value => $bp }.
# A hashref, not a list: a list read in scalar context would yield the rejected
# value as if it were valid.
sub base_path_status {
    my ($cfg) = @_;
    my %silent = (state => 'silent', why => undef);
    return {%silent} unless ref $cfg eq 'HASH';

    my $ds = $cfg->{'directory-structure'};
    return {%silent} unless defined $ds;
    return { state => 'silent', why => 'directory-structure is not an object' }
        unless ref $ds eq 'HASH';

    my $bp = $ds->{'base-path'};
    return {%silent} unless defined $bp;                       # missing/JSON-null
    return { state => 'silent', why => 'base-path is not a string' } if ref $bp;
    return {%silent} if $bp eq '';                             # empty => silent fail-safe

    # Present but rejected => name the reason. Absent and empty stay SILENT:
    # that three-way split (silent / warned / accepted) is the behaviour, not
    # an accident of where the returns landed.
    my $bad;
    if    ($bp !~ m{\A[A-Za-z0-9._/-]+\z})       { $bad = 'contains disallowed characters' }
    elsif ($bp eq '.' || $bp eq './')            { $bad = 'resolves to the repo root' }
    elsif ($bp =~ m{\A\./})                      { $bad = 'has a leading ./' }
    elsif ($bp =~ m{/\z})                        { $bad = 'has a trailing /' }
    elsif ($bp =~ m{//})                         { $bad = 'contains //' }
    elsif ($bp =~ m{(?:\A|/)\.\.(?:/|\z)})       { $bad = 'contains ..' }
    elsif ($bp =~ m{\A/})                        { $bad = 'is absolute' }
    # `.cwf` is CwF's own tree. `.claude` and `.git` the Bash sandbox may not
    # write, and the unsandboxed review-capture hook creates directories under
    # the task tree, so a task tree there would carry its writes in (Task 281).
    # CASE-INSENSITIVE, whole component: on a case-insensitive filesystem (the
    # macOS default) `.Claude` IS `.claude`. /aa keeps the fold ASCII-only.
    elsif ($bp =~ m{\A\.(cwf|claude|git)(?:/|\z)}iaa) { $bad = "names or is under .\L$1" }

    if (defined $bad) {
        # SANITISE BEFORE ECHOING, and note WHICH branch this is: the value
        # reaches here having just failed the character allowlist, so it may
        # carry newlines, ANSI escapes, or text shaped like another line of
        # this program's output. Both callers write to a STDERR blob that an
        # agent parses for a confirmation line, so an embedded newline plus a
        # forged line is a live injection path, not a theoretical one.
        #
        # The repo already holds this rule and applies it in both directions:
        # alignment-resolve sanitises every filename-derived emitted value, and
        # `.cwf/docs/skills/security-review.md`'s roster diagnostic names the
        # field and the class and never echoes the line, "because this sink is
        # read by an agent". The value is kept rather than dropped because it is
        # what makes the diagnostic actionable — capped and stripped, not raw.
        # Cap first, then escape, so no \x{...} escape is cut in half and the
        # line is ASCII only (C1 controls and bidi overrides included).
        my $shown = length($bp) > 60 ? printable(substr($bp, 0, 60)) . '...' : printable($bp);

        return { state => 'rejected', why => $bad, shown => $shown };
    }

    return { state => 'valid', value => $bp };
}

# True iff $n is a hierarchical subtask number (one or more dotted segments,
# e.g. "3.2", "3.2.1"). Top-level numbers ("163") are false. The version
# helpers use this to skip version actions for subtasks, which merge to a
# parent branch and release nothing. See versioning-standard.md.
# Input contract: a task-num (already numeric/dotted), not arbitrary user
# text — the anchored pattern classifies shape, it does not sanitise input.
sub is_subtask_num {
    my ($n) = @_;
    return (defined $n && $n =~ /^\d+(?:\.\d+)+$/) ? 1 : 0;
}

# Compose the next version from major_minor + task_num.
# Required: task_num => N (positive integer).
sub next_version {
    my %args = @_;
    my $task_num = $args{task_num};
    die "next_version: task_num required\n"
        unless defined $task_num && $task_num =~ /^\d+$/ && $task_num > 0;

    my $cfg = $args{cfg} // read_config();
    my $mm  = $cfg->{versioning}{major_minor};
    return "$mm.$task_num";
}

# Return versioning.last_released or undef if absent.
sub current_version {
    my %args = @_;
    my $cfg = $args{cfg} // read_config();
    return $cfg->{versioning}{last_released};
}

# Bump versioning.last_released to $version in cwf-project.json.
# Honours phase_config.retrospective.bump_version (default: true).
# Idempotent: if last_released already equals $version, returns 'idempotent'.
# Atomic write: temp file in same directory as target, then rename.
# Returns: { status => 'bumped'|'skipped'|'idempotent', message => ... }.
# Dies on read/write/rename failure.
sub bump_to {
    my ($version, %opts) = @_;
    die "bump_to: version required\n" unless defined $version && length $version;

    my $cfg  = $opts{cfg} // read_config();
    my $on   = phase_setting('retrospective', 'bump_version', 1, $cfg);
    return { status => 'skipped', message => "skipped: bump_version=false" }
        unless $on;

    my $current = $cfg->{versioning}{last_released};
    if (defined $current && $current eq $version) {
        return { status => 'idempotent', message => "already at $version" };
    }

    $cfg->{versioning}{last_released} = $version;

    write_json(config_path(), $cfg, mode => 'preserve');

    return { status => 'bumped', message => "bumped: $version" };
}

# Create an annotated git tag at $version on the current commit.
# Honours phase_config.retrospective.tag_version (default: false).
# Refuses unless on the project's main branch (default 'main', overridable
# via versioning.main_branch in cwf-project.json).
# Refuses if tag already exists.
# Returns: { status => 'tagged'|'skipped'|'error', message => ... }.
# Dies on git failure.
sub tag_at {
    my ($version, %opts) = @_;
    die "tag_at: version required\n" unless defined $version && length $version;
    my $message = $opts{message} // $version;

    my $cfg = $opts{cfg} // read_config();
    my $on  = phase_setting('retrospective', 'tag_version', 0, $cfg);
    return { status => 'skipped', message => "skipped: tag_version=false" }
        unless $on;

    my $main = main_branch($cfg);
    my ($head) = capture_git({ stderr => 'discard' }, 'rev-parse', '--abbrev-ref', 'HEAD');
    chomp $head;
    return {
        status  => 'error',
        message => "not on main branch (HEAD is $head, expected $main)",
    } unless $head eq $main;

    # The guard below decides whether `git tag -a` runs, so a git failure must
    # not reach it as "no such tag". The interpolated form could not tell those
    # apart: it read "" on failure and tagged anyway (Task 272).
    my ($existing, $code, $detail) =
        capture_git({ stderr => 'discard' }, 'tag', '-l', $version);
    return {
        status  => 'error',
        message => "cannot read existing tags (git exited $code"
                 . (defined $detail ? ": $detail" : '') . "); refusing to tag",
    } if $code != 0;

    chomp $existing;
    return {
        status  => 'error',
        message => "tag $version already exists",
    } if length $existing;

    # Use list form to git tag -a -m to avoid shell quoting; -F via stdin
    # would need tempfile, args are safer here since version is regex-validated
    # earlier in the pipeline.
    my $rc = system('git', 'tag', '-a', $version, '-m', $message);
    die "git tag failed (rc=$rc)\n" if $rc != 0;

    return { status => 'tagged', message => "tagged: $version" };
}

1;

__END__

=encoding utf8

=head1 NAME

CWF::Versioning - Versioning logic for CWF retrospective phase

=head1 SYNOPSIS

    use CWF::Versioning qw(next_version current_version
                           bump_to tag_at
                           read_config phase_setting);

    my $cfg     = read_config();                       # hashref
    my $bump_on = phase_setting('retrospective', 'bump_version', 1);
    my $next    = next_version(task_num => 114);       # "v1.0.114"
    my $cur     = current_version();                   # "v1.0.113" or undef

=head1 DESCRIPTION

Reads version configuration from C<implementation-guide/cwf-project.json>,
computes next version strings, and (in the bump_to / tag_at functions added
in Step 3) performs file mutations and git tag creation under the control
of C<phase_config.retrospective.{bump_version,tag_version}> flags.

The pure semver utilities C<parse_semver> and C<version_cmp> live in
C<CWF::Common> — this module focuses on version-with-config logic.

=cut
