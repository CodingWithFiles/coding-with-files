package CWF::TaskPath;
#
# CWF::TaskPath - Identify tasks: parse, format and resolve task-nums, task-paths
# and task-ids (terms as defined in .cwf/docs/glossary.md).
#
# The module name is narrower than its subject: it also handles task-nums and the
# other task-id forms, not only task-paths.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(croak);
use Errno ();
use File::Basename;
use Cwd 'abs_path';
use Scalar::Util ();
use CWF::Common qw(capture_git find_git_root);
use CWF::IO qw(read_bytes run_quiet);
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(
    normalize validate cwf_ref ref_in_task find_base_dir resolve_task_root get_parent get_depth
    list_task_dirs list_md_files list_md_links list_files unreadable is_unreadable trap_unreadable
    is_format_version_refusal trap_format_version format_of_phase_files
    resolve_num resolve_branch resolve_path resolve
    resolve_any resolve_arg resolve_num_first reason_class parse_id_args enumerate_tasks
    skipped_subtree_text
    format_dirname parse_dirname task_type_of format_branch parse_branch
    task_exists branch_exists parent_branch_ancestry
    find_parent find_children find_siblings find_ancestors find_descendants
    find_first_free next_task_num version_compare walk_task_tree
    diag_path error_line is_task_shaped read_task_level
    check_task_level broken_tree rethrow_if_broken is_broken_tree reroot
    unsupported_layout is_unsupported_layout dir_is_v20 is_v20_record refuse_if_unsupported
);

# Set by a caller that must keep its own posture on a broken task tree (a hook,
# validate, delete's re-check): see broken_tree. DESPITE THE NAME it also traps
# the v2.0 refusal (unsupported_layout), so a hook never exits 66: a trapping
# caller must expect a CWF::TaskPath::UnsupportedLayout as well as a
# CWF::TaskPath::BrokenTree (is_unsupported_layout). NO INITIALISER: the
# post-checkout part sets it before a runtime require loads this module, and
# `= 0` here would reset it when the module loads.
our $TRAP_BROKEN_TREE;

# The last release that reads the v2.0 phase-file names (Task 308).
our $LAST_V20_RELEASE = 'v1.1.307';
# The one wording of the v2.0 refusal: what such a task uses, and what to do.
our $V20_NAMES  = 'the old v2.0 phase-file names';
our $V20_UNREAD = 'which this version of CwF no longer reads';
our $V20_REMEDY = "keep it as history, read it with CwF $LAST_V20_RELEASE, or remove its"
                . ' directory with `git rm -r`';

# Find the implementation-guide base directory
# Searches from current directory or script location
#
# The root is resolved (D5 of Task 289): a symlinked implementation-guide is
# configuration, not tree content, so it is followed here, once, and everything
# below it is walked without following links. A dangling or unresolvable root
# croaks as unreadable rather than reading as "not a CwF repo".
#
# Returns: path to implementation-guide directory or undef
#
sub find_base_dir {
    my @search_paths = (
        'implementation-guide',
        '../implementation-guide',
        '../../implementation-guide',
    );

    # Try to find from git root (worktree-safe: main tree, not a linked worktree)
    my $git_root = find_git_root();
    if ($git_root) {
        my $root = resolve_task_root("$git_root/implementation-guide");
        return $root if defined $root;
    }

    # Fallback to relative paths
    for my $path (@search_paths) {
        my $root = resolve_task_root($path);
        return $root if defined $root;
    }

    return undef;
}

# Reduce a slash-separated identifier to its last component.
# e.g., "1/1.1/1.1.1" -> "1.1.1"
# e.g., "1.1.1" -> "1.1.1" (already reduced)
#
# Args: $path - an identifier, possibly slash-separated
# Returns: its last component
#
sub normalize {
    my ($path) = @_;
    # If path contains slashes, extract the final component
    if ($path =~ /\//) {
        my @parts = split(/\//, $path);
        return $parts[-1];
    }
    return $path;
}

# THE task-number rule (Task 289.2, D1): components of ASCII digits, no leading
# zero, joined by dots. Every number test in this module is built on it, so a
# task-num, a directory name and a branch name cannot disagree about what a
# number is. /aa says ASCII-only itself, so it holds whatever the class is
# rewritten as and wherever the pattern is interpolated.
our $TASK_NUM_RE = qr/[1-9][0-9]*(?:\.[1-9][0-9]*)*/aa;

# THE task-name rule (Task 289.2, FR2): a $TASK_NUM_RE number, a lower-case
# type, a slug, captured in that order. parse_dirname matches with it, and the
# walkers that admit only task directories pass it as walk_task_tree's include,
# so no test of a task name can differ from it. \A…\z and /aa, so it is safe on
# raw input too: no trailing newline slips past `$`, and only ASCII matches.
our $TASK_DIRNAME_RE = qr/\A($TASK_NUM_RE)-([a-z]+)-(.+)\z/aa;

# Validate a task-num: numbers separated by dots, e.g. 1, 1.1, 1.1.1, with no
# leading zero in any component.
#
# This is the strict format check for CREATION inputs and for any surface that
# accepts a raw, externally-supplied number. Anchored \A…\z (not ^…$) so a
# trailing newline cannot slip through, and /aa so only ASCII digits match
# (a Unicode digit must not validate). To resolve an EXISTING task from any of
# the flexible identifier forms, use resolve_any/resolve_arg instead.
#
# Args: $path - candidate task-num
# Returns: 1 if valid, 0 if invalid
#
sub validate {
    my ($path) = @_;
    return defined $path && $path =~ /\A$TASK_NUM_RE\z/aa ? 1 : 0;
}

# The keepalive ref for a review round's end tree: refs/cwf/<task>/<run-key>.
# Here because this module owns the task-number rule; the run-key rule is
# CWF::Common's. Both components are checked before a ref is formed, so a caller
# cannot name a ref outside refs/cwf/ (`../x`) or one git would re-parse.
#
# Returns: ($ref, undef) / (undef, $reason), $reason ∈ {bad_task, bad_key}.
sub cwf_ref {
    my ($task, $key) = @_;
    return wantarray ? (undef, 'bad_task') : undef if ref $task || !validate($task);
    return wantarray ? (undef, 'bad_key') : undef
        unless defined $key && !ref $key && $key =~ $CWF::Common::RUN_KEY_RE;
    my $ref = "refs/cwf/$task/$key";
    return wantarray ? ($ref, undef) : $ref;
}

# Is $ref a keepalive ref of $task or of a descendant: refs/cwf/<task>, then
# zero or more .<n> number parts, then '/'. The one statement of that scope:
# the status walk counts with it and the sweep deletes with it, so they cannot
# disagree. Anchored and quoted, so 3020 and a hand-made 302.backup are outside
# 302. Croaks on an invalid task, as a malformed number would widen a delete.
sub ref_in_task {
    my ($ref, $task) = @_;
    croak "ref_in_task: invalid task number" if ref $task || !validate($task);
    return defined $ref && $ref =~ m{\Arefs/cwf/\Q$task\E(?:\.[1-9][0-9]*)*/}aa ? 1 : 0;
}

# ============================================================================
# Directory enumeration (Task 271)
#
# opendir/readdir, NOT glob. Perl's glob() is csh_glob, which applies csh word
# splitting to the pattern: under a checkout path containing whitespace
# ("/home/u/my repo/implementation-guide/*-*-*") the pattern is split into
# fragments, none of which matches anything, and EVERY enumeration in this
# module silently returned the empty list — which callers read as "not a CWF
# repo". readdir has no metacharacter semantics at all, so the class of path
# stops mattering. The one listing is read_task_level.
# ============================================================================

# Force a path onto one line and strip control bytes before it reaches a croak.
#
# Deliberately NOT CWF::TaskLayout::clamp_name: that refuses to echo a name it
# cannot vouch for, which is right for operator-visible violation text but wrong
# here, because NFR2 requires the refusal to NAME the path it could not read.
# For the same reason there is no length cap and no "(unnamed)" fallback — a
# truncated or substituted path defeats the diagnostic.
#
# Public: every message that names a task-tree path renders it through this one
# function (Task 289.2, FR6).
#
# Args: $path - a filesystem path (possibly readdir-derived)
# Returns: the path with control bytes replaced by '?'
#
sub diag_path {
    my ($path) = @_;
    return '(undef)' unless defined $path;
    $path =~ s/[\x00-\x1f\x7f]/?/g;
    return $path;
}

# An error's first line, through diag_path, for a one-line internal-error row
# (Task 295). Undef or empty, a false object included, reads as 'unknown'.
# Here, not in CWF::PhaseSetHistory, because cwf-manage also reports that
# module failing to load.
sub error_line {
    my ($err) = @_;
    my ($first) = ($err // '') =~ /\A([^\n]*)/;
    return length $first ? diag_path($first) : 'unknown';
}

# A task root, resolved (find_base_dir): undef when absent or not a directory,
# the real path otherwise, and an unreadable error when it is there but cannot
# be resolved (a dangling link, an unreadable ancestor).
#
# Public (Task 289.4) for a caller that is handed the root's path rather than
# working from the current repository, as find_base_dir does: the validators and
# the phase-set history check take $git_root as an argument.
sub resolve_task_root {
    my ($path) = @_;
    lstat $path or do {
        return undef if $!{ENOENT};
        unreadable("cannot read $path: $!");
    };
    my $real = abs_path($path);
    unreadable("cannot resolve the task root $path") unless defined $real && stat $real;
    return -d _ ? $real : undef;
}

# The base every function below works in: the caller's, resolved as
# find_base_dir resolves its own, or find_base_dir's.
sub _base {
    my ($base_dir) = @_;
    return defined $base_dir ? resolve_task_root($base_dir) : find_base_dir();
}

# Enumerate the task directories directly inside $dir: the real (never
# symlinked) directories whose names pass parse_dirname. $dir is a task level
# (the task root, or a task directory), so the level is checked first
# (check_task_level): a broken level stops here rather than answering.
#
# Args: $dir - directory to scan
# Returns: LIST context  - full paths sorted by basename; empty when $dir is absent.
#          SCALAR context- the count, or undef when $dir is absent. That
#                          distinction is deliberate and callers may rely on it:
#                          `defined` separates "no such directory" from "no
#                          tasks in it", which is the whole point of this task.
#          Dies with a CWF::TaskPath::Unreadable when $dir cannot be listed or
#          searched.
#
sub list_task_dirs {
    my ($dir) = @_;
    my $level = read_task_level($dir);
    return wantarray ? () : undef unless $level;
    check_task_level(_level_num($dir), $level);
    my @tasks = map { "$dir/$_" } grep { my @p = parse_dirname($_); @p } @{ $level->{dirs} };
    return wantarray ? @tasks : scalar @tasks;
}

# Enumerate the *.md files directly inside $dir: regular files, never symlinks.
#
# Args: $dir - directory to scan
# Returns: same list/scalar contract as list_task_dirs above.
#
sub list_md_files {
    my ($dir) = @_;
    my $level = read_task_level($dir);
    return wantarray ? () : undef unless $level;
    my @md = map { "$dir/$_" } grep { /\.md\z/ } @{ $level->{files} };
    return wantarray ? @md : scalar @md;
}

# Enumerate the *.md symlinks directly inside $dir, never followed: what
# list_md_files leaves out, for a reader that must say the file it looked for
# is a link rather than absent.
#
# Args: $dir - directory to scan
# Returns: same list/scalar contract as list_task_dirs above.
#
sub list_md_links {
    my ($dir) = @_;
    my $level = read_task_level($dir);
    return wantarray ? () : undef unless $level;
    my @md = map { "$dir/$_" } grep { /\.md\z/ } @{ $level->{links} };
    return wantarray ? @md : scalar @md;
}

# Enumerate the regular files directly inside $dir, never symlinks (Task 289.4):
# list_md_files without the .md filter, for a reader that dates or counts every
# file.
#
# Args: $dir - directory to scan
# Returns: same list/scalar contract as list_task_dirs above.
#
sub list_files {
    my ($dir) = @_;
    my $level = read_task_level($dir);
    return wantarray ? () : undef unless $level;
    my @f = map { "$dir/$_" } @{ $level->{files} };
    return wantarray ? @f : scalar @f;
}

# The task number a directory's level belongs to, from its basename alone (D2),
# so a non-default base or a temp fixture needs no comparison with
# find_base_dir: a task directory's own number, or '' for a directory that is
# not task-shaped (the task root, under any name). A task-shaped name that
# fails the strict rule is itself a breach.
sub _level_num {
    my ($dir) = @_;
    my $name = basename($dir);
    my ($num) = parse_dirname($name);
    return $num if defined $num;
    return '' unless is_task_shaped($name);
    broken_tree([ { rule => 'bad-name', entry => $name, level => dirname($dir) } ]);
}

# Walk the task tree below $start (Task 288). The traversal, containment and
# error policy are shared; the name rule stays the caller's (`include`).
#
# READ-ONLY ENUMERATION. Symlinks are excluded when each entry is lstat-ed, but a
# later opendir or open follows links, so that exclusion is not a guarantee at
# the time of use. A caller that deletes, chmods or writes must re-verify each
# path itself (lstat plus a dev/ino match just before acting), not trust the list.
#
# Args: $start - directory to walk; itself never yielded
#       include       => OPTIONAL Regexp, matched against a real directory's
#                        basename: a match is walked and yielded (default: every
#                        name). Dot-named entries are never listed. An exclude
#                        pattern could be added here as well if there is an
#                        honest use case for it.
#       on_unreadable => REQUIRED coderef, called with the path relative to
#                        $start of an admitted directory that could not be listed
#                        or searched. Its subtree is skipped; siblings continue.
# The callback runs OUTSIDE the unreadable trap, so a bug in one propagates
# rather than being relabelled "cannot read". There is no follow-symlinks option.
#
# Returns: depth-first pre-order list, sorted at each level, of
#          { full_path, rel, num, files, links } — num undef for an unparseable
#          name, files the regular (non-symlink) files directly inside, links the
#          names of the symlinks directly inside (never followed). A snapshot: no
#          re-check is made for entries that vanish mid-walk.
#          Empty list when $start is absent. Dies with a CWF::TaskPath::Unreadable
#          when $start is a symlink, unreadable or unsearchable.
#
sub walk_task_tree {
    my ($start, %opt) = @_;
    croak "walk_task_tree: 'on_unreadable' is required" unless ref $opt{on_unreadable} eq 'CODE';
    $opt{include} //= qr/(?:)/;
    croak "walk_task_tree: 'include' must be a Regexp" unless ref $opt{include} eq 'Regexp';
    # An unknown key (follow_symlinks, a typo) must not look as if it took effect.
    my @unknown = grep { $_ ne 'include' && $_ ne 'on_unreadable' } sort keys %opt;
    croak "walk_task_tree: unknown option(s): @unknown" if @unknown;
    lstat $start or do {
        return if $!{ENOENT};
        unreadable("cannot read $start: $!");
    };
    unreadable("refusing symlinked start $start") if -l _;
    my $level = read_task_level($start) or return;
    check_task_level(_level_num($start), $level);
    return _descend($start, '', $level->{dirs}, \%opt);
}

# One directory level, classified by lstat: every name that is not dot-named,
# each lstat-ed once. The module's only listing (Task 291): every enumerator is
# built on it, and the validator rules in CWF::Validate::PerlConventions keep it
# that way. ONE failure channel: anything that means "cannot read" is an
# unreadable error.
#
# Args: $dir - directory to read
# Returns: { dir, files, dirs, links } — basenames, sorted; a symlink is in links
#          whatever it points at, and is never followed. undef when $dir is
#          absent. Dies with a CWF::TaskPath::Unreadable when $dir cannot be
#          listed or searched.
#
sub read_task_level {
    my ($dir) = @_;
    # opendir FIRST and branch on the errno: -d is false both for ENOENT and for
    # EACCES on an ANCESTOR component, so gating on it hands back a silent empty
    # list (Task 271).
    opendir(my $dh, $dir) or do {
        return undef if $!{ENOENT};           # absent is legitimately empty
        unreadable("cannot read $dir: $!");
    };
    my @names = grep { substr($_, 0, 1) ne '.' } readdir $dh;
    closedir $dh;
    my (@files, @dirs, @links);
    # Sorted: callers depend on ASCII order (a status aggregator's output,
    # cwf-apply-artefacts' apply order), and readdir's is the filesystem's.
    for my $name (sort @names) {
        lstat "$dir/$name" or do {
            next if $!{ENOENT};               # vanished since the listing
            # Listable but not searchable: readdir worked, lstat did not.
            unreadable("cannot search $dir: $!");
        };
        if    (-l _) { push @links, $name }
        elsif (-f _) { push @files, $name }
        elsif (-d _) { push @dirs,  $name }
    }
    return { dir => $dir, files => \@files, dirs => \@dirs, links => \@links };
}

sub _descend {
    my ($dir, $rel, $children, $opt) = @_;
    my @nodes;
    for my $name (@$children) {
        next unless $name =~ $opt->{include};
        my $full = "$dir/$name";
        my $child_rel = length $rel ? "$rel/$name" : $name;

        my $level;
        eval { $level = read_task_level($full); 1 } or do {
            trap_unreadable($@);
            $opt->{on_unreadable}->($child_rel);
            next;
        };
        next unless $level;                   # vanished since the listing

        my ($num) = parse_dirname($name);     # list context: empty list on no parse
        # Every task level is checked before anything below it is yielded.
        check_task_level($num, $level) if defined $num;
        push @nodes, { full_path => $full, rel => $child_rel, num => $num,
                       files => $level->{files}, links => $level->{links} };
        push @nodes, _descend($full, $child_rel, $level->{dirs}, $opt);
    }
    return @nodes;
}

# The loose task shape (`<digits>[.<digits>…]-<word>-<anything>`): a name that
# LOOKS like a task, whether or not it passes the strict rule (parse_dirname).
# It exists so the tree check can recognise a would-be task that the
# strict rule refuses. /s, so a newline in the name does not hide it.
#
# Args: $name - a basename
# Returns: 1 or 0
#
sub is_task_shaped {
    my ($name) = @_;
    return defined $name && $name =~ /\A\d+(?:\.\d+)*-\w+-.+\z/aas ? 1 : 0;
}

# ============================================================================
# The task-tree invariant (Task 289.2, FR3)
#
# At every task level — the task root, or a task directory — each task-shaped
# entry is a real directory whose name passes parse_dirname, whose number is a
# child of the level's own number, and whose number no sibling shares. A breach
# is not something a reader can work around: two directories with one number,
# or a task reached through a link, make every answer about "task N" a guess.
# So a breach stops the command (broken_tree), with the fix in the message.
# ============================================================================

# Check one task level.
#
# Args: $parent_num - the level's own task number, '' for the task root
#       $level      - read_task_level's result for the level's directory
# Returns: () when the level is sound; otherwise does not return (broken_tree)
#
sub check_task_level {
    my ($parent_num, $level) = @_;
    my $dir = $level->{dir};
    my (@breaches, %by_num);
    my $breach = sub { push @breaches, { rule => $_[0], entry => $_[1], level => $dir } };

    $breach->('task-shaped-link', $_) for grep { is_task_shaped($_) } @{ $level->{links} };
    for my $name (@{ $level->{dirs} }) {
        next unless is_task_shaped($name);
        my ($num) = parse_dirname($name);
        if (!defined $num) { $breach->('bad-name', $name); next }
        if ((get_parent($num) // '') ne $parent_num) { $breach->('misnumbered', $name); next }
        push @{ $by_num{$num} }, $name;
    }
    for my $num (sort { version_compare($a, $b) } keys %by_num) {
        my $names = $by_num{$num};
        $breach->('duplicate', $_) for @$names > 1 ? @$names : ();
    }
    return unless @breaches;
    broken_tree(\@breaches);
}

# Stop on a broken task tree (D3). By default: the banner on STDERR, then exit 65
# (EX_DATAERR) — immediate, one fixed code, no partial result, END blocks still
# run. A caller that must keep its own posture sets
# `local $CWF::TaskPath::TRAP_BROKEN_TREE = 1`, and gets a
# CWF::TaskPath::BrokenTree object thrown instead.
#
# Args: \@breaches - { rule, entry, level }
#
sub broken_tree {
    my ($breaches) = @_;
    my $err = CWF::TaskPath::BrokenTree->new($breaches);
    die $err if $TRAP_BROKEN_TREE;
    print STDERR "$err";
    exit 65;
}

# For every catch-all eval on a trapped path: pass a broken tree on, untouched.
# By type, never by text — the banner carries filesystem names, so a text test
# can be satisfied (or dodged) by naming a directory accordingly.
#
# Args: $err - a caught $@
# Returns: only when $err is not a BrokenTree
#
sub rethrow_if_broken {
    my ($err) = @_;
    die $err if is_broken_tree($err);
    return;
}

# The one test of "is this a broken task tree?", for a caller that must act on
# it rather than pass it on (validate, the write guard).
sub is_broken_tree {
    my ($err) = @_;
    return Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::BrokenTree') ? 1 : 0;
}

# Refuse a task that uses the v2.0 phase-file names (Task 308, D4). The shape of
# broken_tree with its own class and code: under $TRAP_BROKEN_TREE it dies with a
# CWF::TaskPath::UnsupportedLayout; otherwise the message on STDERR, exit 66.
#
# Raise sites: only the task a caller was NAMED — the _coalesce result of
# resolve_arg / resolve_num_first, and the direct resolve_num callers that act on
# their argument, through refuse_if_unsupported. resolve_num, resolve_any and the
# find_* walks never raise: they return the record with {format} '2.0', and a
# caller looking at some OTHER task (a sibling, candidate, parent, stack line or
# sweep walk) treats that record as "unsupported, skip".
#
# Args: $task_path - the task directory (full or relative)
#
sub unsupported_layout {
    my ($task_path) = @_;
    my $err = CWF::TaskPath::UnsupportedLayout->new($task_path);
    die $err if $TRAP_BROKEN_TREE;
    print STDERR "$err";
    exit 66;
}

sub is_unsupported_layout {
    my ($err) = @_;
    return Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::UnsupportedLayout') ? 1 : 0;
}

# THE "is this directory a v2.0 task?" predicate: true only when detect_format
# says '2.0'. A format-version refusal or an unreadable directory is no v2.0
# evidence (false); a broken tree, or any other error, is rethrown.
sub dir_is_v20 {
    my ($dir) = @_;
    my $format;
    eval { $format = detect_format($dir); 1 } or do {
        my $err = $@;
        rethrow_if_broken($err);
        return 0 if is_format_version_refusal($err) || is_unreadable($err);
        die $err;
    };
    return defined $format && $format eq '2.0' ? 1 : 0;
}

# The same test on a full task record (resolve_num, resolve_any, find_*).
sub is_v20_record {
    my ($rec) = @_;
    return ref $rec eq 'HASH' && ($rec->{format} // '') eq '2.0' ? 1 : 0;
}

# Raise unsupported_layout for a v2.0 task. Takes a full task record (tests its
# {format}) or a task directory (dir_is_v20). Fails closed: a hash with no
# `format` key (an enumerate_tasks brief record, a TaskLayout::resolve hash) is a
# programming error, never a pass.
sub refuse_if_unsupported {
    my ($rec_or_dir) = @_;
    croak 'refuse_if_unsupported: no task given' unless defined $rec_or_dir;
    if (ref $rec_or_dir eq 'HASH') {
        croak 'refuse_if_unsupported: a record with no format key (pass a full task record or a directory)'
            unless exists $rec_or_dir->{format};
        unsupported_layout($rec_or_dir->{full_path}) if is_v20_record($rec_or_dir);
        return;
    }
    croak 'refuse_if_unsupported: expected a task record or a directory' if ref $rec_or_dir;
    unsupported_layout($rec_or_dir) if dir_is_v20($rec_or_dir);
    return;
}

# A directory that could not be read (Task 290): dies with a
# CWF::TaskPath::Unreadable, so a trap tells it from any other error by type —
# never by text, which a filesystem name can carry. Uncaught, it prints as the
# croak it replaced.
#
# Args: $detail - what could not be read
#       $where  - the location suffix, '' for none. The default is croak's only
#                 for a raise inside this module: a raise site elsewhere passes
#                 its own Carp::shortmess(''), or ''. Never filesystem-derived.
sub unreadable {
    my ($detail, $where) = @_;
    $where = Carp::shortmess('') unless defined $where;
    die CWF::TaskPath::Unreadable->new($detail, $where);
}

# The one test of "is this an unreadable directory?", for a caller that must act
# on it other than by trapping (the status view, the phase-set history check).
sub is_unreadable {
    my ($err) = @_;
    return Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::Unreadable') ? 1 : 0;
}

# The common trap: rethrow anything else unchanged, so an unrelated fault is
# never relabelled a permissions problem.
#
# Returns: the detail, e.g. "cannot read /x/ig: Permission denied"
sub trap_unreadable {
    my ($err) = @_;
    die $err unless is_unreadable($err);
    return $err->detail;
}

# A task directory found under a resolved root (find_base_dir follows a symlinked
# root), re-expressed under $base as configured. A writer that refuses symlinks
# on its path by walking it textually (CWF::DirWalk), or any reader that relates
# a task path to $base by prefix, needs the path as configured, or the link it
# must see has been resolved away.
#
# Args: $full - a path from this module's enumerators; $base - the base as given
# Returns: "$base/<rel>", or undef when $full is not under $base's real path
#
sub reroot {
    my ($full, $base) = @_;
    my $real = abs_path($base);
    return undef unless defined $real && defined $full;
    return $base if $full eq $real;
    return undef unless index($full, "$real/") == 0;
    return "$base/" . substr($full, length($real) + 1);
}

{
    package CWF::TaskPath::BrokenTree;

    use strict;
    use warnings;
    # Stringifies to the banner, so an uncaught instance is still legible.
    use overload '""' => sub { $_[0]->banner }, fallback => 1;

    sub new      { my ($class, $b) = @_; return bless { breaches => [@$b] }, $class }
    sub breaches { return @{ $_[0]->{breaches} } }

    my %RULE = (
        'bad-name'         => 'not a valid task name (<num>-<type>-<slug>, no leading zero, lower-case type)',
        'misnumbered'      => 'number does not belong at this level',
        'duplicate'        => 'number shared with a sibling',
        'task-shaped-link' => 'a symlink named like a task',
    );

    sub banner {
        my ($self) = @_;
        my $rule = '=' x 72;
        # The header first: a caller that reports one line reports this one.
        my @lines = ('[CWF] BROKEN TASK TREE', $rule);
        for my $b ($self->breaches) {
            push @lines, "  $b->{rule}: " . CWF::TaskPath::diag_path("$b->{level}/$b->{entry}"),
                         "      ($RULE{ $b->{rule} })";
        }
        push @lines, '',
            'Every task directory must have a valid name, a number one level below its',
            'parent\'s, and a number no sibling shares; no task may be a symlink. Fix:',
            '  - `git mv` each entry above to a valid name and number (a link: replace',
            '    it with the directory, or remove it);',
            '  - if a number changed, update the **Task**: field in each moved file and',
            '    run `cwf-manage update-phase-baseline`.',
            'Worked example: Task 289 moved three task-1 directories under',
            '`1-chore-rollup/` (implementation-guide/1-chore-rollup).',
            $rule;
        return join("\n", @lines) . "\n";
    }
}

{
    package CWF::TaskPath::UnsupportedLayout;

    use strict;
    use warnings;
    use File::Basename ();
    use overload '""' => sub { $_[0]->message }, fallback => 1;

    # The label is made here, through the clamp, so no caller can skip it.
    sub new {
        my ($class, $task_path) = @_;
        return bless { label => _label($task_path) }, $class;
    }
    sub label { return $_[0]->{label} }

    # The task-path under the task root when the directory is under it, else
    # its basename; '(withheld)' when the clamp refuses it.
    sub _label {
        my ($path) = @_;
        return '(withheld)' unless defined $path && length $path;
        $path =~ s{/+\z}{};
        my $rel;
        my $base = eval { CWF::TaskPath::find_base_dir() };
        my $real = defined $path && -d $path ? Cwd::abs_path($path) : undef;
        if (defined $base && defined $real && index($real, "$base/") == 0) {
            $rel = substr($real, length($base) + 1);
        }
        $rel //= File::Basename::basename($path);
        require CWF::TaskLayout;
        return CWF::TaskLayout::clamp_task_path($rel) // '(withheld)';
    }

    sub message {
        my ($self) = @_;
        return "[CWF] Task `$self->{label}` uses $CWF::TaskPath::V20_NAMES, $CWF::TaskPath::V20_UNREAD. "
             . ucfirst($CWF::TaskPath::V20_REMEDY) . ".\n";
    }
}

{
    package CWF::TaskPath::Unreadable;

    use strict;
    use warnings;
    # The prefix text's one home.
    use overload '""' => sub {
        "[CWF] TaskPath: unreadable directory: $_[0]{detail}" . ($_[0]{where} || "\n")
    }, fallback => 1;

    # The detail is rendered here, so no way of building one can skip it.
    sub new {
        my ($class, $detail, $where) = @_;
        return bless { detail => CWF::TaskPath::diag_path($detail), where => $where }, $class;
    }
    sub detail { return $_[0]->{detail} }
}

# Resolve task by number to actual directory and metadata (FR1.1)
# Core resolution function - all other resolve_* functions delegate to this
#
# Uses iterative ancestor walk for nested directory hierarchy:
#   resolve_num("48.1.3") splits into ["48", "48.1", "48.1.3"]
#   and resolves each level inside the previous directory.
#   Top-level tasks (no dots) resolve with a single directory scan.
#
# Args: $num - task number (e.g., "1.1", "33")
#       $base_dir - base directory (optional, defaults to find_base_dir())
# Returns: hashref with keys: full_path, num, type, slug, format, parent_num, depth
#          or undef if not found
#
sub resolve_num {
    my ($num, $base_dir) = @_;

    # Normalize and validate
    $num = normalize($num);
    unless (validate($num)) {
        return undef;
    }

    $base_dir = _base($base_dir);
    return undef unless $base_dir;

    # Iterative ancestor walk: resolve each level inside the previous
    my @parts = split(/\./, $num);
    my $current_dir = $base_dir;

    for my $i (0 .. $#parts) {
        my $ancestor_num = join(".", @parts[0 .. $i]);
        my @matches;
        eval {
            @matches = grep {
                my ($n) = parse_dirname(basename($_));
                defined $n && $n eq $ancestor_num;
            } list_task_dirs($current_dir);
            1;
        } or do {
            # The eval covers parse_dirname and basename as well as the
            # enumeration: anything but an unreadable error is rethrown.
            trap_unreadable($@);

            # Re-raise naming the LEVEL, not the directory. Past the first
            # iteration $current_dir is a readdir-derived basename joined onto
            # $base_dir, so echoing it (or the trapped detail) would put
            # filesystem-supplied bytes into the message; $ancestor_num is
            # normalize()d and validate()d digits-and-dots and identifies the
            # failing level exactly.
            unreadable("cannot resolve task $ancestor_num under $base_dir: directory unreadable");
        };
        return undef unless @matches;
        $current_dir = $matches[0];
    }

    return _task_record($current_dir);
}

# THE task record (Task 289.2, S9): the one builder of the shape every
# resolve_* and find_* function returns, from a task directory's path alone.
# No number is re-resolved, so a record always describes the directory it was
# built from.
#
# A directory that cannot be read still gets its record, with format undef: it
# is a task whose name is known, and a reader such as the subtask gate must see
# it to block on it. A format version detect_format refuses gives format undef
# and format_error its class, so a listing carries on past it.
#
# Args: $full - a task directory path
#       brief => 1 - num, type, slug and full_path only: enumeration's shape,
#                    which reads nothing inside the directory
# Returns: { full_path, num, type, slug, format, parent_num, depth }, or undef
#          when the basename is not a task name
#
sub _task_record {
    my ($full, %opt) = @_;
    my ($num, $type, $slug) = parse_dirname(basename($full)) or return;
    my %rec = (full_path => $full, num => $num, type => $type, slug => $slug);
    return \%rec if $opt{brief};
    my ($format, $format_error);
    eval { $format = detect_format($full); 1 } or do {
        my $err = $@;
        if (is_format_version_refusal($err)) { $format_error = $err->class }
        else                                 { trap_unreadable($err) }
    };
    return { %rec, format => $format, format_error => $format_error,
             parent_num => get_parent($num), depth => get_depth($num) };
}

# Resolve task from git branch name (FR1.2)
# Delegates to resolve_num via parse_branch
#
# Args: $branch - git branch name (e.g., "feature/33-slug")
#       $base_dir - base directory (optional)
# Returns: Same hashref structure as resolve_num or undef
#
sub resolve_branch {
    my ($branch, $base_dir) = @_;

    my ($num, $type, $slug) = parse_branch($branch);
    return undef unless $num;

    return resolve_num($num, $base_dir);
}

# Resolve task from filesystem path/dirname (FR1.3)
# Delegates to resolve_num via parse_dirname
#
# Args: $path - filesystem dirname or full path (e.g., "33-feature-slug")
#       $base_dir - base directory (optional)
# Returns: Same hashref structure as resolve_num or undef
#
sub resolve_path {
    my ($path, $base_dir) = @_;

    my $dirname = basename($path);
    my ($num, $type, $slug) = parse_dirname($dirname);
    return undef unless $num;

    return resolve_num($num, $base_dir);
}

# Backward compatibility alias (FR1.4)
# Existing code using resolve() continues to work unchanged
#
sub resolve {
    my ($num, $base_dir) = @_;
    return resolve_num($num, $base_dir);
}

# ============================================================================
# Flexible identifier resolution (Task 235)
# ============================================================================

# Enumerate every existing task (top-level + all descendants) as a list of
# {num, type, slug, full_path} hashrefs: one walk of the task tree (D7 of Task
# 289), so only an unreadable subtree is lost, and never silently.
#
# A DESCENDANT that cannot be read is reported and the walk continues; only the
# BASE directory is fatal. The asymmetry is the point: resolve_any calls this
# for every identifier every helper resolves, so making one chmod 000 subtask
# fatal would break every CWF command in the repo, while an unreadable base
# means NO answer is correct.
#
# Args: $base_dir - base directory (optional, defaults to find_base_dir())
#       on_unreadable => CODE, optional: called with the path, relative to the
#                        base, of each subtree that could not be read. Without
#                        it, a warning goes to STDERR. Either way the returned
#                        list never carries the gap: a partial result a caller
#                        cannot tell from a complete one is the defect itself.
# Returns: list of hashrefs: the top level in name order (the order enumeration
#          has always given, Task 289 FR8), each followed by its descendants
#          depth-first, every level below the top in number order
#
sub enumerate_tasks {
    my ($base_dir, %opt) = @_;
    $base_dir = _base($base_dir);
    return () unless defined $base_dir;

    my $on_unreadable = $opt{on_unreadable} // sub { _warn_skipped($_[0], $base_dir) };
    return map { _task_record($_, brief => 1) } _task_walk($base_dir, $on_unreadable, 1);
}

# The one wording of a skipped subtree (Task 289.3), for enumeration's stderr
# line and the status view's report alike. $shown is the caller's rendering of
# the path: diag_path for a diagnostic, the clamp for report text.
sub skipped_subtree_text {
    my ($shown) = @_;
    return "skipping $shown and its subtasks — it could not be read";
}

# enumerate_tasks' report of a skipped subtree, when its caller does not take it.
sub _warn_skipped {
    my ($rel, $base_dir) = @_;
    warn "[CWF] TaskPath: " . skipped_subtree_text(diag_path($rel))
       . (defined $base_dir ? " under " . diag_path($base_dir) : '') . "\n";
}

# The task directories below $start, by one walk: depth-first pre-order, each
# level in number order (version_compare, find_children's order) — except, with
# $top_by_name, the first level, which stays in name order as the walker lists
# it: the order enumeration has always given its top level (FR8).
#
# Args: $start, $on_unreadable (as walk_task_tree's), $top_by_name
# Returns: list of full paths
#
sub _task_walk {
    my ($start, $on_unreadable, $top_by_name) = @_;
    my %kids;
    for my $n (walk_task_tree($start,
                   include       => $TASK_DIRNAME_RE,
                   on_unreadable => $on_unreadable)) {
        my ($parent) = $n->{rel} =~ m{\A(.*)/[^/]*\z}s;
        push @{ $kids{ $parent // '' } }, $n;
    }
    return _version_preorder(\%kids, '', $top_by_name);
}

sub _version_preorder {
    my ($kids, $rel, $by_name) = @_;
    my @level = @{ $kids->{$rel} // [] };
    @level = sort { version_compare($a->{num}, $b->{num}) } @level unless $by_name;
    return map { ($_->{full_path}, _version_preorder($kids, $_->{rel})) } @level;
}

# resolve_any's reason when a skipped subtree could hold the answer. Input-free,
# and its leading word puts it in reason_class's 'unresolved', with the other
# "cannot enumerate" reason.
our $PART_UNREADABLE = 'cannot enumerate tasks: part of the task tree is unreadable';

# Resolve a task-id — ANY of the four identifier forms — to an existing task by
# EQUALITY against enumerated tasks — the input is never parsed into
# num/type/slug and never reaches a shell, a path, or git. Forms accepted:
#   task-num          e.g. "1", "1.1"
#   slug              e.g. "alpha"
#   branch-segment    e.g. "1-alpha"          (the `num-slug` git-branch tail)
#   dir-basename      e.g. "1-feature-alpha"  (a leaf task-path: one element)
# plus a full branch (`feature/1-alpha`) or a filesystem path / full task-path
# (`1-feature-alpha/1.1-chore-gamma`), both reduced to their trailing component
# first.
#
# Matching is exact (`eq`) — no prefix, regex, or case-fold — so a wrong slug
# ("1-feature-WRONG") or a near-miss ("11" for task 1) simply fails to match.
#
# A full task-path's ANCESTOR elements are checked too (_ancestry_ok): naming a
# chain the tree does not have is a no-match, not a silent resolve on the leaf.
#
# Args: $input     - the raw identifier (any form above)
#       $base_dir  - base directory (optional; for tests/hermetic fixtures)
# Returns (LIST CONTEXT ONLY):
#   (\%task, undef)  on a unique exact match — the enumerated hashref itself
#   (undef, $reason) otherwise, where $reason is a safe, INPUT-FREE string:
#     "invalid identifier" | "cannot enumerate tasks (not in a CWF repo?)" |
#     $PART_UNREADABLE |
#     "no task matches identifier (expected a task-num, slug, branch, or task-path)" |
#     "ambiguous identifier; candidates: <nums>"
#
sub resolve_any {
    my ($input, $base_dir) = @_;

    # Reject-malformed screen (defence-in-depth — the eq-match below is the real
    # guarantee). Reject path traversal in the RAW input before reducing to the
    # trailing component, then charset/length-check the reduced atom.
    return (undef, 'invalid identifier') unless defined $input && length $input;
    return (undef, 'invalid identifier') if $input =~ /\.\./;   # no traversal, raw

    # Reduce a full branch (type/num-slug) or a filesystem path (.../num-type-slug)
    # to its trailing component — a pure string op (basename), no stat/open.
    my $atom = basename($input);
    unless ($atom =~ /\A[\w.\/-]{1,128}\z/aa) {   # ASCII \w + . / - only
        # The screen is NOT widened — a whitespace-bearing identifier is still
        # refused. But refusing it with the bare 'invalid identifier' is what a
        # user under "/home/u/my repo" saw for every command, and that message
        # blames their argument for a defect in this module's enumeration.
        # Naming the CAUSE is the fix; naming the ATOM is not available, because
        # every reason this function returns is INPUT-FREE by contract (see the
        # Returns block above, and t/taskpath.t's TC-8) — echoing a rejected
        # identifier is how "1; rm -rf" reaches an operator's terminal. The
        # leading word stays 'invalid': the REASON-TOKEN CONTRACT below keys
        # callers' exit codes off it.
        return (undef, 'invalid identifier: contains whitespace') if $atom =~ /\s/;
        return (undef, 'invalid identifier');
    }

    my $skipped = 0;
    my @tasks = enumerate_tasks($base_dir,
        on_unreadable => sub { $skipped = 1; _warn_skipped($_[0]) });
    return (undef, $skipped ? $PART_UNREADABLE : 'cannot enumerate tasks (not in a CWF repo?)')
        unless @tasks;

    # Exact-match the atom against each task's canonical atoms, noting whether
    # the match carries the number (task-num, branch-segment, dir-basename) or
    # is by slug alone. Numbers are unique in a sound tree (check_task_level),
    # so a task matches once and only a shared slug is ambiguous.
    my @hits;
    for my $t (@tasks) {
        my $num  = $t->{num};
        my $slug = $t->{slug};
        # format_dirname is the module's single source of truth for the on-disk
        # dirname form.
        my $by_num = $atom eq $num || $atom eq "$num-$slug"
                  || $atom eq format_dirname($num, $t->{type}, $slug);
        push @hits, [ $t, $by_num ] if $by_num || $atom eq $slug;
    }

    # A skipped subtree can hide a task. Nothing matching might be the hidden
    # one, and a slug-only match might share its slug with it; a match carrying
    # the number cannot collide with a hidden task (numbers are unique).
    return (undef, $PART_UNREADABLE) if $skipped && !grep { $_->[1] } @hits;

    my $no_match = 'no task matches identifier (expected a task-num, slug, branch, or task-path)';
    if (@hits == 1) {
        # The FULL record (format, depth, parent_num), built from the matched
        # directory: one detect_format for the match, not one per enumerated task.
        my $rec = _task_record($hits[0][0]{full_path});
        return (undef, $no_match) unless _ancestry_ok($input, $rec);
        return ($rec, undef);
    }
    return (undef, $no_match) unless @hits;

    # Ambiguous: name the candidate nums (safe — enumerated, never raw input).
    my @nums = sort { version_compare($a, $b) } map { $_->[0]{num} } @hits;
    return (undef, 'ambiguous identifier; candidates: ' . join(', ', @nums));
}

# Check the ancestor elements a full task-path names against the resolved task.
#
# The run of components immediately before the leaf that parse as task-path
# elements must each `eq` the on-disk dirname of the matching ancestor, counting
# back from the leaf. A component that is not an element (`implementation-guide`,
# an absolute prefix, the legacy numeric `1/1.1`) ends the run, so only what the
# input actually names as a chain is checked. Empty and `.` components are dropped
# so `a//b` and `a/./b` check the same as `a/b`; `..` never gets here.
#
# Ancestors come from walking dirname() of the matched full_path, not from
# find_ancestors: that would be another enumeration, and it resolves by task-num,
# so it could hand back a same-num sibling rather than this task's real parent.
#
# Args: $input - the raw identifier; $rec - the resolved record
# Returns: 1 when every named ancestor matches, 0 otherwise
#
sub _ancestry_ok {
    my ($input, $rec) = @_;
    my @comps = grep { length $_ && $_ ne '.' } split m{/}, $input;
    pop @comps;                                   # the leaf, already matched
    my $dir       = $rec->{full_path};
    my $ancestors = get_depth($rec->{num}) - 1;
    while (@comps) {
        my $comp = pop @comps;
        # List assignment: in scalar context parse_dirname yields only the slug,
        # and a slug of "0" is false.
        last unless my @el = parse_dirname($comp);
        return 0 if $ancestors-- <= 0;            # more elements than ancestors
        $dir = dirname($dir);
        return 0 unless basename($dir) eq $comp;
    }
    return 1;
}

# Classify a resolve_any/resolve_arg reason by its leading word — the
# REASON-TOKEN CONTRACT below, in one place rather than a regex per caller.
#
# Args: $reason - a reason string from resolve_any or resolve_arg
# Returns: 'missing' | 'invalid' | 'conflicting' | 'unresolved'
#
sub reason_class {
    my ($reason) = @_;
    return $1 if defined $reason && $reason =~ /\A(missing|invalid|conflicting)\b/;
    return 'unresolved';
}

# resolve_arg, with each source resolved number-first: a bare task-num goes by
# number (resolve_num: one directory walk down the number's levels), every other
# form through resolve_any. Same sources, same "supplied" rule and same
# must-agree check as resolve_arg — only the per-source resolver differs.
#
# The reason to prefer it: a bare task-num avoids resolve_any's whole-tree
# enumeration — measured ~0.6 s on a 280-task tree — which context-inheritance
# pays in every phase. Each level it reads is checked (check_task_level), so the
# number names one directory. A slug, branch or task-path must still name
# exactly one task.
#
# Args, Returns: as resolve_arg
#
sub resolve_num_first {
    my ($num_cand, $path_cand, $positional, $base_dir) = @_;
    return _coalesce(sub {
        my ($src) = @_;
        if (validate($src)) {
            my $t = resolve_num($src, $base_dir);
            return ($t, undef) if $t;
        }
        return resolve_any($src, $base_dir);
    }, $num_cand, $path_cand, $positional);
}

# Coalesce the CLI identifier sources a helper may supply — a --task-num value,
# a --task-path value, and/or a bare positional — into ONE resolved task, with
# the must-agree rule (FR5). Every supplied (defined, non-empty) source is
# resolved via resolve_any; if more than one is supplied they must all resolve
# to the same task, else it is an error. Takes plain scalars (not a CWF::Options
# hash) so both Options-based and hand-parsing helpers can share it.
#
# Args: $num_cand   - the --task-num value (or undef)
#       $path_cand  - the --task-path value (or undef)
#       $positional - a bare positional identifier (or undef)
#       $base_dir   - base directory (optional; for tests)
# Returns (LIST CONTEXT ONLY): (\%task, undef) | (undef, $reason)
#
# REASON-TOKEN CONTRACT: callers choose their exit code from the leading word of
# $reason, read through reason_class() — "missing" (missing identifier) and
# "conflicting" (sources disagree) are arg errors; "invalid" (malformed) is a
# format error; anything else (no-match / ambiguous / cannot-enumerate) is
# 'unresolved', a resolution miss. Keep those leading words stable: reason_class
# is the one reader.
#
sub resolve_arg {
    my ($num_cand, $path_cand, $positional, $base_dir) = @_;
    return _coalesce(sub { resolve_any($_[0], $base_dir) }, $num_cand, $path_cand, $positional);
}

# The argv parse shared by the task-id helpers that take one identifier and an
# output format (context-manager hierarchy, the context-inheritance backends):
# --task-num= and --task-path= each carry a task-id, the first word not starting
# with '-' is the positional one, and --format= selects markdown or json. Other
# options are ignored, as these helpers always have, but a --format value that
# is neither is refused: silently printing markdown for a mistyped json would
# hand a JSON consumer the wrong document with exit 0.
#
# Args: @argv
# Returns (LIST CONTEXT ONLY): (\%args, undef) | (undef, $reason), where %args
#   has format, num_cand, path_cand, positional; $reason starts "invalid"
#
sub parse_id_args {
    my %args = (format => 'markdown');
    for my $arg (@_) {
        if    ($arg =~ /\A--format=(.*)\z/s)    { $args{format}    = $1 }
        elsif ($arg =~ /\A--task-num=(.*)\z/s)  { $args{num_cand}  = $1 }
        elsif ($arg =~ /\A--task-path=(.*)\z/s) { $args{path_cand} = $1 }
        elsif ($arg =~ /\A-/)                   { }
        elsif (!defined $args{positional})      { $args{positional} = $arg }
    }
    return (undef, 'invalid --format value (expected markdown or json)')
        unless $args{format} eq 'markdown' || $args{format} eq 'json';
    return (\%args, undef);
}

# The shared body of resolve_arg and resolve_num_first: the "supplied" rule and
# the must-agree check, with the per-source resolver passed in.
sub _coalesce {
    my ($resolve, @cands) = @_;

    my @supplied = grep { defined $_ && length $_ } @cands;
    return (undef, 'missing task identifier') unless @supplied;

    my $resolved;
    for my $src (@supplied) {
        my ($t, $err) = $resolve->($src);
        return (undef, $err) unless $t;
        # Compared by directory, not task-num: where two directories share a
        # number, a task-path naming one and a bare num resolving to the other
        # do not agree.
        if (!defined $resolved) {
            $resolved = $t;
        } elsif ($t->{full_path} ne $resolved->{full_path}) {
            return (undef, $t->{num} eq $resolved->{num}
                ? "conflicting task identifiers (two directories share task-num $t->{num})"
                : "conflicting task identifiers (resolved to $resolved->{num} and $t->{num})");
        }
    }

    # The named task: the one raise site in this module (see unsupported_layout).
    refuse_if_unsupported($resolved);
    return ($resolved, undef);
}

# Get the parent's task-num
# e.g., "1.1.1" -> "1.1", "1.1" -> "1", "1" -> undef
#
# Args: $num - task-num
# Returns: parent task-num or undef if top-level
#
sub get_parent {
    my ($num) = @_;
    $num = normalize($num);

    if ($num =~ /^(.+)\.[0-9]+$/) {
        return $1;
    }

    return undef;  # Top-level task
}

# Get task depth (nesting level)
# e.g., "1" -> 1, "1.1" -> 2, "1.1.1" -> 3
#
# Args: $num - task-num
# Returns: depth as integer
#
sub get_depth {
    my ($num) = @_;
    $num = normalize($num);

    my @parts = split(/\./, $num);
    return scalar(@parts);
}

# The file names a layout version uses, as a set: positive evidence of a
# layout. Its version vocabulary (CWF::TaskLayout::version_vocabulary, the one
# owner of that list), loaded on first use (TaskLayout loads this module) and
# kept for the process: the templates it is read from do not change under it.
# An empty set (the template links could not be read) is not kept, so one
# failed read does not decide every later one.
my %LAYOUT_NAMES;
sub _layout_names {
    my ($version) = @_;
    return $LAYOUT_NAMES{$version} if $LAYOUT_NAMES{$version};
    require CWF::TaskLayout;
    my $voc = CWF::TaskLayout::version_vocabulary($version);
    my %names = map { $_ => 1 } @{ $voc->{files} // [] };
    $LAYOUT_NAMES{$version} = \%names if %names;
    return \%names;
}

# THE reader of a task's format version (Task 302.6, D9): the Template Version
# header its phase files carry, or, with no header in any of them, the version
# its file names show. Only phase files (`[a-j]-*.md`) are read: a task's other
# notes are not part of its format.
#
# Args: $path - a task directory, or a wf file in one
# Returns: the format version, e.g. "2.1" or "2.2"
# Dies:  CWF::TaskPath::FormatVersion (test with is_format_version_refusal):
#          format-version-mixed     phase files carry differing headers
#          format-version-unknown   no phase file and no plan.md: nothing to read
#          format-version-mismatch  the header's layout differs from the one the
#                                   file names show
#        CWF::TaskPath::Unreadable when the directory cannot be listed.
#
sub detect_format {
    my ($path) = @_;
    # A wf file is read from its directory, whether or not it exists yet.
    my $dir = defined $path && !-d $path && $path =~ /\.md\z/ ? dirname($path) : $path;
    format_version_refusal('format-version-unknown', 'no task directory given')
        unless defined $dir;

    my @phase = sort grep { basename($_) =~ /\A[a-j]-[a-z-]+\.md\z/ } list_md_files($dir);
    return format_of_phase_files($dir, -f "$dir/plan.md",
        map { basename($_) => CWF::WorkflowFiles::template_version($_) } @phase);
}

# detect_format's rule over what was read, from disk or from a commit: $dir
# names the task in a refusal; $has_plan is whether a v1.0 plan.md is there;
# %header maps each phase file name to its header (undef for none). Returns
# the format version or dies as detect_format does.
sub format_of_phase_files {
    my ($dir, $has_plan, %header) = @_;
    my %by_version;
    for my $name (sort keys %header) {
        push @{ $by_version{ $header{$name} } }, $name if defined $header{$name};
    }

    my $layout = (grep { _layout_names('2.1')->{$_} } keys %header) ? '2.1'
               : (grep { _layout_names('2.0')->{$_} } keys %header) ? '2.0'
               : $has_plan                                          ? '1.0'
               :                                                      undef;

    # Header-less phase files take the version the others state: removing a
    # header from some files cannot change what the task reads as, so only
    # headers that disagree are refused.
    my @headers = sort keys %by_version;
    if (@headers > 1) {
        my @found = map { "$_ in " . join(', ', @{ $by_version{$_} }) } @headers;
        format_version_refusal('format-version-mixed',
            "$dir: phase files disagree on the format version (" . join('; ', @found)
            . "); give every phase file the same '- **Template Version**:' line under"
            . " '## Task Reference'");
    }

    unless (@headers) {
        format_version_refusal('format-version-unknown',
            "$dir: no phase file with a recognised name, and no Template Version header")
            unless defined $layout;
        return $layout;
    }

    my $header = $headers[0];
    my $header_layout = CWF::WorkflowFiles::layout_version_of($header);
    format_version_refusal('format-version-mismatch',
        "$dir: the Template Version header says $header, but the file names are those of v${layout}")
        if defined $layout && defined $header_layout && $header_layout ne $layout;
    return $header;
}

# A format version that cannot be read (Task 302.6): dies with a
# CWF::TaskPath::FormatVersion carrying its class, so a caller tests the class by
# type, never by message text.
sub format_version_refusal {
    my ($class, $detail) = @_;
    die CWF::TaskPath::FormatVersion->new($class, $detail);
}

sub is_format_version_refusal {
    my ($err) = @_;
    return Scalar::Util::blessed($err) && $err->isa('CWF::TaskPath::FormatVersion') ? 1 : 0;
}

# The common trap, as trap_unreadable is for its class: anything else is
# rethrown unchanged. Returns ($class, $detail) in list context; in scalar
# context "<class>: <detail>", the one line every helper reports a refused
# version with.
sub trap_format_version {
    my ($err) = @_;
    die $err unless is_format_version_refusal($err);
    return wantarray ? ($err->class, $err->detail) : $err->class . ': ' . $err->detail;
}

{
    package CWF::TaskPath::FormatVersion;

    use strict;
    use warnings;
    use overload '""' => sub { "[CWF] $_[0]{class}: $_[0]{detail}\n" }, fallback => 1;

    sub new {
        my ($class, $refusal, $detail) = @_;
        return bless { class => $refusal, detail => CWF::TaskPath::diag_path($detail) }, $class;
    }
    sub class  { return $_[0]->{class} }
    sub detail { return $_[0]->{detail} }
}

# ============================================================================
# Format Converter Functions (FR3)
# ============================================================================

# Format directory name from components
# e.g., (32, "feature", "task-tracking") -> "32-feature-task-tracking"
#
# Args: $num, $type, $slug
# Returns: formatted directory name string
#
sub format_dirname {
    my ($num, $type, $slug) = @_;
    return undef unless defined $num && defined $type && defined $slug;
    return "$num-$type-$slug";
}

# Parse a task-path element (a directory name) into components
# e.g., "32-feature-task-tracking" -> (32, "feature", "task-tracking")
#
# The rule is $TASK_DIRNAME_RE; is_task_shaped is the looser shape the tree
# check uses to find names that fail it.
#
# The returned slug is NOT validated — it is whatever follows the second hyphen.
# A caller that uses the slug as a value (not just to classify the element) must
# check it itself.
#
# Args: $dirname - directory name string
# Returns: list ($num, $type, $slug) or empty list if invalid
#
sub parse_dirname {
    my ($dirname) = @_;
    return () unless defined $dirname;
    # Safe on raw input: resolve_any's ancestry check feeds it caller-supplied
    # components.
    return $dirname =~ $TASK_DIRNAME_RE ? ($1, $2, $3) : ();
}

# The task-type sniff: the type token of a task directory, from its path or its
# basename, by parse_dirname's rule.
#
#   'implementation-guide/265-feature-own-the-thing' -> 'feature'
#
# It lives here so that no other file carries a dirname reader (D6 of Task 265
# removed two copies). There is deliberately no 'feature' default: every
# earlier copy ended `||= 'feature'`, which is how an unparseable directory name
# became a confident answer over somebody else's phase set. undef is the answer,
# and CWF::TaskLayout::resolve turns it into `determined => 0`.
#
# Args: $path - a task directory path or basename
# Returns: the type token, or undef when the name does not parse
#
sub task_type_of {
    my ($path) = @_;
    return undef unless defined $path && length $path;
    my (undef, $type) = parse_dirname(basename($path));
    return $type;
}

# Format git branch name from components
# e.g., (32, "feature", "task-tracking") -> "feature/32-task-tracking"
#
# Args: $num, $type, $slug
# Returns: formatted branch name string
#
sub format_branch {
    my ($num, $type, $slug) = @_;
    return undef unless defined $num && defined $type && defined $slug;
    return "$type/$num-$slug";
}

# Parse git branch name into components
# e.g., "feature/32-task-tracking" -> (32, "feature", "task-tracking")
#
# Args: $branch - git branch name string
# Returns: list ($num, $type, $slug) or empty list if invalid
#
sub parse_branch {
    my ($branch) = @_;
    return () unless defined $branch;

    # The number by $TASK_NUM_RE; the type stays \w+ (Task 289.2 changed only
    # the number rule here).
    if ($branch =~ /\A(\w+)\/($TASK_NUM_RE)-(.+)\z/aa) {
        return ($2, $1, $3);  # Note: num is $2, type is $1
    }

    return ();
}

# ============================================================================
# Tree Traversal Functions (FR4) - Return hashrefs for rich metadata
# ============================================================================

# Find parent task (returns hashref with full metadata)
# e.g., "3.1.2" -> { num => "3.1", type => "feature", ... }
#
# Args: $num - task number, $base_dir - optional base directory
# Returns: hashref or undef if top-level
#
sub find_parent {
    my ($num, $base_dir) = @_;

    # Only find parent if task itself exists
    return undef unless task_exists($num, $base_dir);

    my $parent_num = get_parent($num);
    return undef unless defined $parent_num;

    return resolve($parent_num, $base_dir);
}

# Find direct children (returns list of hashrefs)
# e.g., "3.1" -> ({ num => "3.1.1", ... }, { num => "3.1.2", ... })
#
# Records are built from the listing of the task's own directory, which the
# tree check has made sound: every entry is a child of $num, so no number is
# re-resolved. An unreadable child is listed (its record's format undef), so a
# reader such as the subtask gate blocks on it rather than missing it.
#
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs (sorted by num); empty when $num names no task
#
sub find_children {
    my ($num, $base_dir) = @_;
    my $task = resolve_num($num, $base_dir) or return ();
    # Through an array: `return sort …` is undefined in scalar context, where
    # this has always answered the count.
    my @children = sort { version_compare($a->{num}, $b->{num}) }
                   map  { _task_record($_) } list_task_dirs($task->{full_path});
    return @children;
}

# Find siblings (returns list of hashrefs, excluding self)
# e.g., "3.1.2" -> ({ num => "3.1.1", ... }, { num => "3.1.3", ... })
#
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs
#
sub find_siblings {
    my ($num, $base_dir) = @_;

    $base_dir = _base($base_dir);
    return () unless $base_dir;

    my $parent = find_parent($num, $base_dir);

    my @siblings;
    if ($parent) {
        # Has parent: get parent's children
        @siblings = find_children($parent->{num}, $base_dir);
    } else {
        # Top-level: every task the root lists (the tree check makes them all
        # top-level).
        @siblings = sort { version_compare($a->{num}, $b->{num}) }
                    map  { _task_record($_) } list_task_dirs($base_dir);
    }

    # Filter out self
    return grep { $_->{num} ne $num } @siblings;
}

# Find all ancestors from parent to root (returns list of hashrefs)
# e.g., "3.1.2" -> ({ num => "3.1", ... }, { num => "3", ... })
#
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs (parent to root order)
#
sub find_ancestors {
    my ($num, $base_dir) = @_;

    my @ancestors;
    my $current = find_parent($num, $base_dir);

    while ($current) {
        push @ancestors, $current;
        $current = find_parent($current->{num}, $base_dir);
    }

    return @ancestors;
}

# Find all descendants recursively (returns list of hashrefs in depth-first order)
# e.g., "3" -> ({ num => "3.1", ... }, { num => "3.1.1", ... }, { num => "3.2", ... })
#
# One walk from the task's directory (D7 of Task 289), not a re-resolution per
# level. A subtree that cannot be read dies with a CWF::TaskPath::Unreadable, as
# the per-level listing it replaced did: a caller that can carry on traps it.
#
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs (depth-first pre-order, each level by number)
#
sub find_descendants {
    my ($num, $base_dir) = @_;
    my $task = resolve_num($num, $base_dir) or return ();
    my $start = $task->{full_path};
    return map { _task_record($_) } _task_walk($start, sub {
        unreadable("cannot read $start/$_[0]");
    });
}

# ============================================================================
# Allocation Functions (FR2, FR3.5)
# ============================================================================

# Check if task exists (FR2.1)
# Existence predicate - use negatively for availability check
#
# Args: $num - task number, $base_dir - optional base directory (defaults to find_base_dir())
# Returns: 1 if task directory exists, 0 if not found
# Usage: if (not task_exists($num)) { # available for creation }
#
sub task_exists {
    my ($num, $base_dir) = @_;

    my $task = resolve_num($num, $base_dir);
    return $task ? 1 : 0;
}

# Check if git branch exists (FR2.2)
# Existence predicate - use negatively for availability check
#
# Args: $branch - branch name
# Returns: 1 if the branch exists in the current worktree, 0 if it does not,
#          and undef when GIT COULD NOT BE ASKED.
# Usage: if (not branch_exists($branch)) { # available for creation }
#
# THE THIRD STATE IS LOAD-BEARING, and it is why the `not` in that usage line is
# no longer enough on its own. This predicate used to read a failed
# `git branch --list` as the empty string and answer 0 — "the name is free" —
# which is fail-open at every caller that then creates or deletes on the answer.
# undef is deliberately NOT falsey-equivalent here: a caller must decide what to
# do when the answer is unknown, and all four (task-workflow.d/delete) now do.
#
# The name reaches execvp as one argument, so a branch containing a quote or a
# space is asked about rather than executed (Task 272).
sub branch_exists {
    my ($branch) = @_;

    my ($output, $code) = capture_git({ stderr => 'discard' }, 'branch', '--list', $branch);
    return undef if $code != 0;

    chomp $output;
    return $output eq '' ? 0 : 1;
}

# Report whether a task's parent branch is an ancestor of the current HEAD.
#
# This is the strict-linear-history signal: when the parent branch is an ancestor
# of HEAD, the current branch can ff-only merge back to its parent (the
# archaeological-main linearity invariant).
#
# Tri-state return, so callers can distinguish "diverged" from "undecidable":
#   1     - parent branch IS an ancestor of HEAD (linear; incl. same-tip)
#   0     - parent branch exists but is NOT an ancestor (history diverged)
#   undef - undecidable: no parent task, parent unresolvable, parent branch
#           absent, or git cannot answer (e.g. unborn HEAD)
#
# All git calls are list-form via run_quiet (no shell): the derived branch name
# originates from an on-disk dirname and must be treated as data. The existence
# guard is `rev-parse --verify refs/heads/<branch>` (exact match), deliberately
# NOT branch_exists, whose `git branch --list <name>` takes a GLOB and so
# false-positives on a prefix collision such as feature/1-foo vs feature/1-foobar.
#
# That reason used to read "backtick/shell … glob" and named two defects. Task 272
# closed the first — branch_exists is now a list-form capture with a decoded
# status — and left the second, which is the one that mattered here and is
# unchanged. Corrected rather than deleted: a stale security description either
# steers a reader away for a reason that no longer holds, or reads as licence for
# the spelling that was just banned.
#
# Args: $task_num - task-num (e.g. "1.1")
# Returns: 1, 0, or undef
sub parent_branch_ancestry {
    my ($task_num) = @_;

    my $parent = get_parent($task_num);
    return undef unless defined $parent;

    my $p = resolve($parent);
    return undef unless $p;

    my $branch = format_branch($p->{num}, $p->{type}, $p->{slug});
    return undef unless defined $branch;

    return undef
        if run_quiet('git', 'rev-parse', '--verify', '--quiet', "refs/heads/$branch") != 0;

    my $rc = run_quiet('git', 'merge-base', '--is-ancestor', $branch, 'HEAD');
    return 1 if $rc == 0;
    return 0 if $rc == 1;
    return undef;
}

# Find first available task number at relative depth
# Depth is relative to current task: 0 = sibling, 1 = child, -1 = uncle, etc.
# For top-level: caller computes find_first_free(-1 * $current->{depth})
#
# Args: $depth - relative depth (integer), $num - anchor task (optional, defaults to current from stack)
# Returns: string task number or undef on error
#
# Next task number to allocate, at top level or under a parent.
#
# Deliberately NOT find_first_free's gap-filling rule. A task number is not just an
# index: it becomes the patch component of a `v{major}.{minor}.{task_num}` tag and part
# of a branch name, so a number that has reached history must never be handed out again
# — reuse would collide with history that already carries it. This returns max+1, which
# never fills a gap. /cwf-delete-task removes only the most recent, unmerged task, so
# the number it frees never reached history and max+1 may reissue it.
#
# Unlike find_first_free this needs no anchor and no current-task stack: allocating the
# next top-level number is a property of the tree, not of where the caller happens to be.
#
# Args: $parent - parent task number for a subtask, or undef/empty for top-level
#       $base_dir - base directory (optional)
# Returns: string task number, or undef if the base dir is unusable or $parent is unknown
#
sub next_task_num {
    my ($parent, $base_dir) = @_;

    $base_dir = _base($base_dir);
    return undef unless defined $base_dir && -d $base_dir;

    my ($scan_dir, $prefix);
    if (defined $parent && length $parent) {
        # Validate BEFORE normalize: normalize() reduces to the trailing path
        # component, so a path-shaped argument would otherwise reach validate()
        # already stripped and pass on its basename alone.
        return undef if $parent =~ m{/};
        $parent = normalize($parent);
        return undef unless validate($parent);
        my $task = resolve_num($parent, $base_dir);
        return undef unless $task;
        ($scan_dir, $prefix) = ($task->{full_path}, "$parent.");
    } else {
        ($scan_dir, $prefix) = ($base_dir, "");
    }

    # This site allocates, so it must fail CLOSED where the others fail toward
    # "task not found". list_task_dirs treats an absent directory as legitimately
    # empty (ENOENT -> empty list), which here would give $max == 0 and a
    # returned "1" — the plausible small integer this comment block exists to
    # prevent. So assert the scan directory exists BEFORE the call. The -d gate
    # is the wrong instrument in general (it is false for EACCES on an ancestor
    # too), but here every direction it fails in is the safe one.
    return undef unless -d $scan_dir;

    # One read, checked: a broken level stops before a number is handed out, and
    # after the check every task directory here is a child of $parent, so no
    # per-entry level filter is needed.
    my $level = read_task_level($scan_dir) or return undef;
    check_task_level(length $prefix ? $parent : '', $level);

    my $max = 0;
    for my $entry (@{ $level->{dirs} }) {
        my ($num) = parse_dirname($entry);
        next unless defined $num;
        my ($last) = $num =~ /(\d+)\z/;
        $max = $last if $last > $max;
    }

    # Fail closed rather than allocate 1 from a scan that saw nothing it
    # recognised. An empty tree legitimately allocates 1; a tree with
    # subdirectories none of which parse as tasks means the scan is not seeing
    # what it should, and the caller's exit-2 path is the safe outcome. Top
    # level only: a task directory may legitimately hold a non-task
    # subdirectory, where the base directory should not.
    return undef if !length $prefix && @{ $level->{dirs} } && $max == 0;

    return $prefix . ($max + 1);
}

sub find_first_free {
    my ($depth, $num, $base_dir) = @_;

    $depth //= 0;  # Default to sibling
    $base_dir = _base($base_dir);
    return undef unless $base_dir;

    # Resolve anchor task
    my $anchor;
    if (defined $num) {
        $anchor = resolve($num, $base_dir);
    } else {
        # Read from stack (.git/cwf-current-task)
        my ($stack_file) = capture_git({ stderr => 'discard' }, 'rev-parse', '--git-dir');
        chomp $stack_file;
        $stack_file .= "/cwf-current-task" if $stack_file;

        if ($stack_file && -f $stack_file) {
            my ($bytes) = read_bytes($stack_file);
            return undef unless defined $bytes;
            my ($current_num) = $bytes =~ /\A([^\n]*)/;
            $anchor = resolve($current_num, $base_dir) if $current_num;
        }
    }

    return undef unless $anchor;

    # Calculate target level based on relative depth
    my $target_num;
    my $current_depth = $anchor->{depth};
    my $target_depth = $current_depth + $depth;

    # Validate target depth
    return undef if $target_depth < 1;  # Can't go above top-level
    return undef if $depth < 0 && abs($depth) > $current_depth - 1;  # Too many levels up

    # Build target number prefix
    if ($depth == 0) {
        # Sibling: same parent
        my $parent_num = get_parent($anchor->{num});
        $target_num = $parent_num ? "$parent_num." : "";
    } elsif ($depth > 0) {
        # Child/descendant
        $target_num = $anchor->{num} . ".";
    } else {
        # Uncle/ancestor's sibling: go up abs($depth) levels, then find sibling
        my $target_ancestor = $anchor->{num};
        for (1..abs($depth)) {
            $target_ancestor = get_parent($target_ancestor);
            return undef unless defined $target_ancestor;
        }
        my $parent_of_target = get_parent($target_ancestor);
        $target_num = $parent_of_target ? "$parent_of_target." : "";
    }

    # Find first free number at target level
    my @existing;
    if ($target_num eq "") {
        # Top-level: every task the root lists (the tree check makes them all
        # top-level).
        @existing = map { (parse_dirname(basename($_)))[0] } list_task_dirs($base_dir);
    } else {
        # Has parent prefix: get children
        my $parent_num = $target_num;
        $parent_num =~ s/\.$//;  # Remove trailing dot
        @existing = map { $_->{num} } find_children($parent_num, $base_dir);
    }

    # Extract final component numbers and find first gap
    my @nums = sort { $a <=> $b }
               map { /(\d+)$/; $1 }
               @existing;

    my $next = 1;
    for my $n (@nums) {
        last if $n > $next;
        $next = $n + 1 if $n == $next;
    }

    return $target_num . $next;
}

# Helper: Compare version-like numbers (for sorting hierarchical task numbers)
# e.g., "3.1.10" comes after "3.1.2"
#
sub version_compare {
    my ($a, $b) = @_;

    my @a_parts = split(/\./, $a);
    my @b_parts = split(/\./, $b);

    my $max = (@a_parts > @b_parts) ? @a_parts : @b_parts;

    for my $i (0..$max-1) {
        my $a_part = $a_parts[$i] // 0;
        my $b_part = $b_parts[$i] // 0;

        return $a_part <=> $b_part if $a_part != $b_part;
    }

    return 0;
}

1;
