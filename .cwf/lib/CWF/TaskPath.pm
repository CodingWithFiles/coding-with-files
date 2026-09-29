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
use feature 'state';
use Exporter 'import';
use Carp qw(croak);
use Errno ();
use File::Basename;
use Cwd 'abs_path';
use CWF::Common qw(capture_git find_git_root run_quiet);
use CWF::WorkflowFiles ();

our @EXPORT_OK = qw(
    normalize validate find_base_dir get_parent get_depth
    list_task_dirs list_md_files
    resolve_num resolve_branch resolve_path resolve
    resolve_any resolve_arg resolve_num_first reason_class parse_id_args enumerate_tasks
    format_dirname parse_dirname task_type_of format_branch parse_branch
    task_exists branch_exists parent_branch_ancestry
    find_parent find_children find_siblings find_ancestors find_descendants
    find_first_free next_task_num version_compare walk_task_tree
);

# Find the implementation-guide base directory
# Searches from current directory or script location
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
    if ($git_root && -d "$git_root/implementation-guide") {
        return "$git_root/implementation-guide";
    }

    # Fallback to relative paths
    for my $path (@search_paths) {
        return abs_path($path) if -d $path;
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

# Validate a task-num: numbers separated by dots, e.g. 1, 1.1, 1.1.1.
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
    return defined $path && $path =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa ? 1 : 0;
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
# stops mattering. These two functions and walk_task_tree (Task 288) are the
# module's only enumerators, all built on _list_dir; the validator rule in
# CWF::Validate::PerlConventions keeps it that way.
# ============================================================================

# Force a path onto one line and strip control bytes before it reaches a croak.
#
# Deliberately NOT CWF::TaskLayout::clamp_name: that refuses to echo a name it
# cannot vouch for, which is right for operator-visible violation text but wrong
# here, because NFR2 requires the refusal to NAME the path it could not read.
# For the same reason there is no length cap and no "(unnamed)" fallback — a
# truncated or substituted path defeats the diagnostic.
#
# Args: $path - a filesystem path (possibly readdir-derived)
# Returns: the path with control bytes replaced by '?'
#
sub _diag_path {
    my ($path) = @_;
    return '(undef)' unless defined $path;
    $path =~ s/[\x00-\x1f\x7f]/?/g;
    return $path;
}

# THE UNREADABLE-DIRECTORY CROAK PREFIX. Callers that trap enumeration failures
# discriminate on it — they downgrade a match to a report and RETHROW anything
# else, so that an unrelated fault is never relabelled a permissions problem.
# Every croak in this module that means "a directory could not be read" must
# carry it, and all do: _list_dir's, resolve_num's re-raise, and
# walk_task_tree's start and entry-lstat croaks.
#
# It is a constant rather than a literal repeated at each site because the two
# croaks drifted apart the first time they were written: resolve_num's said
# "cannot resolve task N under X: directory unreadable", which does not contain
# _list_dir's "cannot read" and so was RETHROWN by enumerate_tasks' trap — the
# exact fatal enumeration that trap exists to prevent, reachable whenever a mode
# changes between the listing and find_children' re-walk.
#
# Exported for the two callers outside this module.
our $UNREADABLE_PREFIX = '[CWF] TaskPath: unreadable directory';

# The shared body of every enumerator. Extracted rather than duplicated because
# the duplicated part IS the absent-vs-unreadable contract, and this task's own
# argument for converting five other sites is that every independent copy of that
# distinction is a place to get it wrong.
#
# Args: $dir      - directory to scan
#       $select   - coderef, called as $select->($entry, "$dir/$entry"); true to
#                   keep the entry
#       $seen_ref - OPTIONAL scalar ref; see list_task_dirs
# Returns: see list_task_dirs
#
sub _list_dir {
    my ($dir, $select) = @_;

    # opendir FIRST and branch on the errno: -d is false both for ENOENT and for
    # EACCES on an ANCESTOR component, so gating on it hands back the silent empty
    # list this task exists to remove. Errno/%! is the idiom used elsewhere here.
    opendir(my $dh, $dir) or do {
        return if $!{ENOENT};                 # absent is legitimately empty
        croak "$UNREADABLE_PREFIX: cannot read " . _diag_path($dir) . ": $!";
    };
    my @entries = readdir($dh);
    closedir($dh);

    my @names;
    for my $entry (@entries) {
        next if substr($entry, 0, 1) eq '.';  # '.', '..' and dotfiles, as before
        push @names, $entry if $select->($entry, "$dir/$entry");
    }

    # Sort the NAMES, then join. Sorting full paths through basename() would call
    # it twice per comparison — O(n log n) calls to build a key already in hand,
    # and on measurement that was the entire cost of this conversion. The order
    # itself is load-bearing: the old enumeration returned ASCII-sorted basenames
    # and callers depend on it (a status aggregator's output sequence,
    # cwf-apply-artefacts' apply order), where readdir's order is the
    # filesystem's, which is not an order.
    return map { "$dir/$_" } sort @names;
}

# Enumerate the task directories directly inside $dir.
#
# THE -d TEST FOLLOWS SYMLINKS, so a symlink to a directory elsewhere IS
# returned. This function answers "what does this directory list", not "what is
# contained by this tree"; a caller that needs containment applies its own
# `grep { !-l $_ }` (CWF::Validate::Consistency::_collect_nodes does, at the
# call rather than inside its loop, so there is no position for the filter to be
# in). Audit any future caller that opens, reads or writes under these paths.
#
# Args: $dir          - directory to scan
#       $saw_dirs_ref - OPTIONAL scalar ref, set to 1 when at least one
#                       subdirectory was seen, whether or not its name parses
#                       as a task. next_task_num is the only supplier: its
#                       fail-closed guard needs "the scan saw directories but
#                       recognised no task", a predicate the returned list
#                       cannot express. It reports the same selected set the
#                       $saw_subdir it replaced did — any entry passing -d,
#                       before the parse test — because narrowing it to
#                       "unparsed only" would clear the flag for a tree of
#                       directories that parse but are skipped as
#                       out-of-level, turning a fail-closed undef into an
#                       allocation of 1.
# Returns: LIST context  - full paths sorted by basename; empty when $dir is absent.
#          SCALAR context- the count, or undef when $dir is absent. That
#                          distinction is deliberate and callers may rely on it:
#                          `defined` separates "no such directory" from "no
#                          tasks in it", which is the whole point of this task.
#          Croaks on any opendir failure other than ENOENT.
#
sub list_task_dirs {
    my ($dir, $saw_dirs_ref) = @_;
    return _list_dir($dir, sub {
        my ($entry, $full) = @_;
        return 0 unless -d $full;
        $$saw_dirs_ref = 1 if ref $saw_dirs_ref;
        my ($num) = parse_dirname($entry);
        return defined $num ? 1 : 0;
    });
}

# Enumerate the *.md files directly inside $dir.
#
# Args: $dir - directory to scan
# Returns: same list/scalar contract as list_task_dirs above.
#
sub list_md_files {
    my ($dir) = @_;
    return _list_dir($dir, sub {
        my ($entry, $full) = @_;
        return 0 unless $entry =~ /\.md\z/;   # cheap name test BEFORE the stat
        return -f $full ? 1 : 0;
    });
}

# Walk the task tree below $start (Task 288). The traversal, containment and
# error policy are shared; the name rule stays the caller's (`select`).
#
# READ-ONLY ENUMERATION. Symlinks are excluded when each entry is lstat-ed, but a
# later opendir or open follows links, so that exclusion is not a guarantee at
# the time of use. A caller that deletes, chmods or writes must re-verify each
# path itself (lstat plus a dev/ino match just before acting), not trust the list.
#
# Args: $start - directory to walk; itself never yielded
#       select        => REQUIRED coderef, $select->($name, $full): true admits a
#                        real directory (walked and yielded). Never offered a
#                        symlink or a file.
#       on_unreadable => REQUIRED coderef, called with the path relative to
#                        $start of an admitted directory that could not be listed
#                        or searched. Its subtree is skipped; siblings continue.
# Both callbacks run OUTSIDE the unreadable trap, so a bug in one propagates
# rather than being relabelled "cannot read". There is no follow-symlinks option.
#
# Returns: depth-first pre-order list, sorted at each level, of
#          { full_path, rel, num, files } — num undef for an unparseable name,
#          files the regular (non-symlink) files directly inside. A snapshot: no
#          re-check is made for entries that vanish mid-walk.
#          Empty list when $start is absent. Croaks with $UNREADABLE_PREFIX when
#          $start is a symlink, unreadable or unsearchable.
#
sub walk_task_tree {
    my ($start, %opt) = @_;
    for my $k (qw(select on_unreadable)) {
        croak "walk_task_tree: '$k' is required" unless ref $opt{$k} eq 'CODE';
    }
    # An unknown key (follow_symlinks, a typo) must not look as if it took effect.
    my @unknown = grep { $_ ne 'select' && $_ ne 'on_unreadable' } sort keys %opt;
    croak "walk_task_tree: unknown option(s): @unknown" if @unknown;
    lstat $start or do {
        return if $!{ENOENT};
        croak "$UNREADABLE_PREFIX: cannot read " . _diag_path($start) . ": $!";
    };
    croak "$UNREADABLE_PREFIX: refusing symlinked start " . _diag_path($start) if -l _;
    my (undef, $children) = _read_level($start);
    return _descend($start, '', $children, \%opt);
}

# One level: list with an admit-all selector (the caller's `select` must not
# filter files out before they are classified), then lstat each entry once.
# ONE failure channel: anything that means "cannot read" is a prefixed croak.
sub _read_level {
    my ($dir) = @_;
    my (@files, @children);
    for my $full (_list_dir($dir, sub { 1 })) {
        lstat $full or do {
            next if $!{ENOENT};               # vanished since the listing
            # Listable but not searchable: readdir worked, lstat did not.
            croak "$UNREADABLE_PREFIX: cannot search " . _diag_path($dir) . ": $!";
        };
        next if -l _;
        my $name = substr($full, length($dir) + 1);
        if    (-f _) { push @files, $name }
        elsif (-d _) { push @children, $name }
    }
    return (\@files, \@children);
}

sub _descend {
    my ($dir, $rel, $children, $opt) = @_;
    my @nodes;
    for my $name (@$children) {
        my $full = "$dir/$name";
        next unless $opt->{select}->($name, $full);
        my $child_rel = length $rel ? "$rel/$name" : $name;

        my ($files, $grand);
        my $ok = eval { ($files, $grand) = _read_level($full); 1 };
        unless ($ok) {
            my $err = $@;
            die $err unless index($err, $UNREADABLE_PREFIX) >= 0;
            $opt->{on_unreadable}->($child_rel);
            next;
        }

        my ($num) = parse_dirname($name);     # list context: empty list on no parse
        push @nodes, { full_path => $full, rel => $child_rel, num => $num, files => $files };
        push @nodes, _descend($full, $child_rel, $grand, $opt);
    }
    return @nodes;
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

    $base_dir //= find_base_dir();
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
            my $err = $@;
            # RETHROW ANYTHING THIS TRAP DOES NOT RECOGNISE. The eval covers
            # parse_dirname and basename as well as the enumeration, so
            # relabelling every exception "directory unreadable" would report an
            # unrelated fault as a permissions problem and send the operator to
            # chmod a directory that is fine.
            die $err unless index($err, $UNREADABLE_PREFIX) >= 0;

            # Re-raise naming the LEVEL, not the directory. Past the first
            # iteration $current_dir is a readdir-derived basename joined onto
            # $base_dir, so echoing it would put filesystem-supplied bytes into
            # the message; $ancestor_num is normalize()d and validate()d
            # digits-and-dots and identifies the failing level exactly.
            croak "$UNREADABLE_PREFIX: cannot resolve task $ancestor_num under "
                . _diag_path($base_dir) . ": directory unreadable";
        };
        return undef unless @matches;
        $current_dir = $matches[0];
    }

    my $full_path = $current_dir;
    my $dir_name = basename($full_path);

    # Parse directory name: <num>-<type>-<slug>
    #
    # ^…$ (not \A…\z) — and the invariant that makes it tolerable is NARROWER
    # than it looks. A POSIX filename may contain a newline (only `/` and NUL are
    # excluded; this repo says so at alignment-resolve's normalise()), so a
    # directory named "1-feature-x\n" DOES parse here, `$` matching before the
    # final newline. What actually bounds the hazard is that $dir_name is an
    # on-disk basename, never raw external input — resolve_any screens and
    # enumerates first — and that the three captures are `.`-bounded, so `$num`,
    # `$type` and `$slug` are newline-free even when the name is not. The full
    # path can carry one, which is why every diagnostic below goes through
    # _diag_path. parse_dirname is now \A…\z (Task 282); narrowing this one too
    # is on the backlog — it is a behaviour change for existing trees, so it is
    # not made in passing.
    unless ($dir_name =~ /^([0-9.]+)-([a-z]+)-(.+)$/) {
        return undef;
    }

    my ($task_num, $type, $slug) = ($1, $2, $3);

    # Detect format (v1.0, v2.0, or v2.1)
    my $format = detect_format($full_path);

    # Calculate depth and parent
    my $depth = get_depth($task_num);
    my $parent_num = get_parent($task_num);

    return {
        full_path  => $full_path,
        num        => $task_num,
        type       => $type,
        slug       => $slug,
        format     => $format,
        parent_num => $parent_num,
        depth      => $depth,
    };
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
# {num, type, slug, full_path} hashrefs. Promoted from
# CWF::TaskContextInference::_enumerate_all_tasks so the equality set has a
# single home; unlike that private copy it enriches TOP-LEVEL entries with
# type/slug (descendants already carry them via find_descendants → resolve).
#
# Args: $base_dir - base directory (optional, defaults to find_base_dir())
# Returns: list of hashrefs (top-level in basename order, each followed by its
#          descendants depth-first)
#
sub enumerate_tasks {
    my ($base_dir) = @_;
    $base_dir //= find_base_dir();
    # No -d pre-gate: it is false for ENOENT *and* for EACCES on an ancestor
    # component, so it converts the unreadable-base case into the same silent
    # empty list that made every caller report "not in a CWF repo". list_task_dirs
    # branches on the errno instead — absent is empty, unreadable croaks.
    return () unless defined $base_dir;

    my @tasks;
    for my $dir (list_task_dirs($base_dir)) {
        my $dirname = basename($dir);
        my ($num, $type, $slug) = parse_dirname($dirname);
        next unless defined $num;
        next if $num =~ /\./;                 # top-level only at this layer
        push @tasks, {
            num       => $num,
            type      => $type,
            slug      => $slug,
            full_path => $dir,
        };
        # A DESCENDANT failure is reported and the scan continues; only the BASE
        # directory is fatal (its croak, above, is deliberately outside this
        # trap). The asymmetry is the point: enumerate_tasks answers "what tasks
        # exist", and resolve_any calls it for every identifier every helper
        # resolves — so making one chmod 000 subtask directory fatal would break
        # every CWF command in the repo, which is a worse outage than the silent
        # empty list this task removed. An unreadable base, by contrast, means
        # NO answer is correct.
        #
        # The report is a warn to STDERR and is never folded into the returned
        # list: a partial result a caller cannot distinguish from a complete one
        # is the same defect in a new shape.
        my @desc;
        unless (eval { @desc = find_descendants($num, $base_dir); 1 }) {
            my $err = $@;
            die $err unless index($err, $UNREADABLE_PREFIX) >= 0;
            warn "[CWF] TaskPath: skipping subtasks of task $num — "
               . "its tree could not be read under " . _diag_path($base_dir) . "\n";
            next;
        }
        push @tasks, @desc;
    }

    return @tasks;
}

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

    my @tasks = enumerate_tasks($base_dir);
    return (undef, 'cannot enumerate tasks (not in a CWF repo?)') unless @tasks;

    # Exact-match the atom against each task's canonical atoms. Dedupe hits by
    # full_path (NOT num) so two directories sharing a number surface as
    # ambiguity rather than silently collapsing to an arbitrary first match.
    my %hit;
    for my $t (@tasks) {
        my $num  = $t->{num};
        my $slug = $t->{slug};
        my $type = $t->{type};
        my $branch_seg = defined $slug ? "$num-$slug" : undef;
        # format_dirname is the module's single source of truth for the on-disk
        # dirname form; it returns undef unless num+type+slug are all defined.
        my $dir_atom   = format_dirname($num, $type, $slug);

        if ($atom eq $num
            || (defined $slug       && $atom eq $slug)
            || (defined $branch_seg && $atom eq $branch_seg)
            || (defined $dir_atom   && $atom eq $dir_atom)) {
            $hit{$t->{full_path}} = $t;
        }
    }

    my $no_match = 'no task matches identifier (expected a task-num, slug, branch, or task-path)';
    my @distinct = values %hit;
    if (@distinct == 1) {
        my $m = $distinct[0];
        # Return the FULL resolve_num record, not the enumerate_tasks one. Top-level
        # entries are pushed with only num/type/slug/full_path, while descendants come
        # back from find_descendants → resolve already carrying format/depth/parent_num.
        # Callers cannot see which kind they were handed, so consumers interpolating
        # those keys emitted undef for top-level tasks only — "Format: v" and an
        # unquoted "depth": in context-manager.d/hierarchy's JSON, which is invalid JSON.
        # Enriching the single match costs one detect_format, where enriching every
        # enumerated entry would cost one per task on every enumeration.
        #
        # The directory-specific keys come from the MATCHED record, not from
        # resolve_num's: when two directories share a task-num (a slug or
        # dir-basename can still single one out), resolve_num picks the first by
        # name, which may be the other one.
        my $full = resolve_num($m->{num}, $base_dir);
        # resolve_num can also refuse a directory parse_dirname accepted (its
        # type charset is narrower), so the record is completed either way:
        # consumers read format/depth/parent_num unconditionally.
        my %rec = $full ? %$full : %$m;
        @rec{qw(full_path type slug)} = @{$m}{qw(full_path type slug)};
        $rec{format} = detect_format($m->{full_path})
            if !$full || $full->{full_path} ne $m->{full_path};
        $rec{depth}      //= get_depth($m->{num});
        $rec{parent_num} //= get_parent($m->{num}) unless $full;
        return (undef, $no_match) unless _ancestry_ok($input, \%rec);
        return (\%rec, undef);
    }
    if (@distinct == 0) {
        return (undef, $no_match);
    }

    # Ambiguous: name the candidate nums (safe — enumerated, never raw input).
    my %seen;
    my @nums = sort { version_compare($a, $b) }
               grep { !$seen{$_}++ }
               map  { $_->{num} } @distinct;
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
# number (resolve_num: the first directory with that number, one directory walk),
# every other form through resolve_any. Same sources, same "supplied" rule and
# same must-agree check as resolve_arg — only the per-source resolver differs.
#
# Two reasons to prefer it. A number two directories share is not an error to a
# task LISTING, whose task-num filter shows every directory with it, so the
# status backends and the version router call this to agree on where a shared
# number goes. And a bare task-num avoids resolve_any's whole-tree enumeration —
# measured ~0.6 s on a 280-task tree — which context-inheritance pays in every
# phase. A slug, branch or task-path must still name exactly one task.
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

# Detect task format version from headers and files
# Headers are authoritative (Template Version field), with file-based fallback
# Warns if header and file-based detection disagree
#
# Args: $full_path - full path to task directory
# Returns: "1.0", "2.0", or "2.1"
#
sub detect_format {
    my ($full_path) = @_;

    # Warn-once memo, scoped to this sub rather than the file: it is read and written
    # nowhere else, and a file-scoped lexical would be visible to every sub in the module.
    state %warned_mismatch;

    # Step 1: Read header version (authoritative)
    my $header_version = undef;
    for my $file (list_md_files($full_path)) {
        $header_version = CWF::WorkflowFiles::template_version($file);
        last if $header_version;
    }

    # Step 2: File-based detection (fallback/validation)
    my $file_version;
    if (-f "$full_path/e-testing-plan.md" || -f "$full_path/f-implementation-exec.md") {
        $file_version = "2.1";
    } elsif (-f "$full_path/a-plan.md" || -f "$full_path/d-implementation.md") {
        $file_version = "2.0";
    } elsif (-f "$full_path/plan.md") {
        $file_version = "1.0";
    } else {
        $file_version = "1.0";
    }

    # Step 3: Warn if mismatch — once per distinct path per process. detect_format
    # is called once per enumerated task, and callers such as task-context-inference
    # enumerate more than once per invocation, so an unguarded warn repeats the same
    # block verbatim. The condition is a property of the directory, not of the call,
    # so re-reporting it adds no information. Diagnostic reachability is unchanged:
    # the first occurrence always emits.
    if ($header_version && $header_version ne $file_version
        && !$warned_mismatch{$full_path}++) {
        warn "WARNING: Version mismatch in $full_path\n";
        warn "  Header says: v$header_version\n";
        warn "  Files indicate: v$file_version\n";
        warn "  Using header version (v$header_version)\n";
        warn "  Consider running migration to sync files\n\n";
    }

    # Step 4: Return header if present, else file-based
    return $header_version || $file_version;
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

    # \A…\z and /aa, so this is safe on raw input too (resolve_any's ancestry
    # check feeds it caller-supplied components): no trailing newline slips
    # past `$`, and only ASCII digits and word characters match.
    if ($dirname =~ /\A(\d+(?:\.\d+)*)-(\w+)-(.+)\z/aa) {
        return ($1, $2, $3);
    }

    return ();
}

# The canonical STRICT task-type sniff: the type token of a task directory,
# from its path or its basename.
#
#   'implementation-guide/265-feature-own-the-thing' -> 'feature'
#
# It lives here, beside the two dirname readers this module already owns
# (resolve_path's match above and parse_dirname), because a third reader in a
# third file is exactly what D6 of Task 265 removed: status-aggregator-v2.1 and
# context-inheritance-v2.1 each carried their own copy, and CWF::TaskState
# sniffed inline in _get_all_statuses.
#
# Two deliberate differences from parse_dirname, and both are the point:
#
#   - The charset is [a-z]+, not (\w+). The type becomes a path component of
#     .cwf/templates/<type>/ and is validated against that charset one layer
#     down (CWF::WorkflowFiles::template_phase_entries croaks otherwise), so
#     admitting 'Feature' or 'feature_2' here only defers the same refusal to a
#     place with less context. parse_dirname keeps (\w+) because its callers
#     want the number and tolerate a loose type; the disagreement between the
#     two is recorded on the backlog and is NOT resolved here.
#   - There is no 'feature' default. Every previous copy of this sniff ended
#     `||= 'feature'`, which is how an unparseable directory name became a
#     confident answer over somebody else's phase set. undef is the answer, and
#     CWF::TaskLayout::resolve turns it into `determined => 0`.
#
# Args: $path - a task directory path or basename
# Returns: the type token, or undef when the name does not parse
#
sub task_type_of {
    my ($path) = @_;
    return undef unless defined $path && length $path;
    my $dirname = basename($path);
    return $1 if $dirname =~ /\A[0-9.]+-([a-z]+)-/;
    return undef;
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

    if ($branch =~ /^(\w+)\/(\d+(?:\.\d+)*)-(.+)$/) {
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
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs (sorted by num)
#
sub find_children {
    my ($num, $base_dir) = @_;

    $base_dir //= find_base_dir();
    return () unless $base_dir;

    # Resolve the task to find its actual directory, then scan inside it
    my $task = resolve_num($num, $base_dir);
    my $search_dir = $task ? $task->{full_path} : $base_dir;
    # No "$num.*-*-*" prefix any more — the get_parent check below is the real
    # immediate-child filter and always was; the glob prefix only narrowed the
    # candidate set it re-checked.
    my @child_dirs = list_task_dirs($search_dir);

    # Resolve each child directory to hashref and filter to immediate children only
    my @children;
    for my $dir (@child_dirs) {
        my $dirname = basename($dir);
        my ($child_num) = parse_dirname($dirname);
        next unless $child_num;

        # Verify this is an immediate child (parent must be $num)
        my $parent_num = get_parent($child_num);
        next unless defined $parent_num && $parent_num eq $num;

        my $child_info = resolve($child_num, $base_dir);
        push @children, $child_info if $child_info;
    }

    # Sort by num
    @children = sort { version_compare($a->{num}, $b->{num}) } @children;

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

    $base_dir //= find_base_dir();
    return () unless $base_dir;

    my $parent = find_parent($num, $base_dir);

    my @siblings;
    if ($parent) {
        # Has parent: get parent's children
        @siblings = find_children($parent->{num}, $base_dir);
    } else {
        # Top-level: find all top-level tasks
        my @all_dirs = list_task_dirs($base_dir);
        for my $dir (@all_dirs) {
            my $dirname = basename($dir);
            my ($task_num) = parse_dirname($dirname);
            next unless $task_num;
            next if $task_num =~ /\./;  # Skip non-top-level
            my $task_info = resolve($task_num, $base_dir);
            push @siblings, $task_info if $task_info;
        }
        @siblings = sort { version_compare($a->{num}, $b->{num}) } @siblings;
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
# Args: $num - task number, $base_dir - optional base directory
# Returns: list of hashrefs (depth-first pre-order)
#
sub find_descendants {
    my ($num, $base_dir) = @_;

    my @children = find_children($num, $base_dir);
    my @result;

    # Depth-first pre-order: process each child then its descendants
    for my $child (@children) {
        push @result, $child;
        push @result, find_descendants($child->{num}, $base_dir);
    }

    return @result;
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
# of a branch name, so a number freed by deleting a task must never be handed out again
# — reuse would collide with history that already carries it. This returns max+1, which
# is monotonic by construction.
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

    $base_dir //= find_base_dir();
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

    my $saw_subdir = 0;
    my @task_dirs = list_task_dirs($scan_dir, \$saw_subdir);

    my $max = 0;
    for my $dir (@task_dirs) {
        my $entry = basename($dir);
        my ($num) = parse_dirname($entry);
        next unless defined $num;
        my $entry_parent = get_parent($num);
        if (length $prefix) {
            next unless defined $entry_parent && $entry_parent eq $parent;
        } else {
            next if defined $entry_parent;      # top-level only
        }
        my ($last) = $num =~ /(\d+)\z/;
        $max = $last if defined $last && $last > $max;
    }

    # Fail closed rather than allocate 1 from a scan that saw nothing it
    # recognised. An empty tree ($saw_subdir false) legitimately allocates 1;
    # a tree with subdirectories none of which parse as tasks means the scan is
    # not seeing what it should, and the caller's exit-2 path is the safe
    # outcome. Top level only: a task directory may legitimately hold a
    # non-task subdirectory, where the base directory should not.
    return undef if !length $prefix && $saw_subdir && $max == 0;

    return $prefix . ($max + 1);
}

sub find_first_free {
    my ($depth, $num, $base_dir) = @_;

    $depth //= 0;  # Default to sibling
    $base_dir //= find_base_dir();
    return undef unless $base_dir;

    # Resolve anchor task
    my $anchor;
    if (defined $num) {
        $anchor = resolve($num, $base_dir);
    } else {
        # Read from stack (.git/cwf-current-task)
        my $stack_file = `git rev-parse --git-dir 2>/dev/null`;
        chomp $stack_file;
        $stack_file .= "/cwf-current-task" if $stack_file;

        if ($stack_file && -f $stack_file) {
            open(my $fh, '<', $stack_file) or return undef;
            my $current_num = <$fh>;
            chomp $current_num if $current_num;
            close($fh);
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
        # Top-level: find all tasks with depth 1
        my @all_dirs = list_task_dirs($base_dir);
        for my $dir (@all_dirs) {
            my $dirname = basename($dir);
            my ($task_num) = parse_dirname($dirname);
            next unless $task_num;
            next if $task_num =~ /\./;  # Skip non-top-level
            push @existing, $task_num;
        }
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
