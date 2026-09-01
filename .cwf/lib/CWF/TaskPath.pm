package CWF::TaskPath;
#
# CWF::TaskPath - Task path operations for hierarchical task management
#
# Consolidates path normalization, validation, and resolution logic
# that was previously duplicated in hierarchy-resolver.sh and context-inheritance
#

use strict;
use warnings;
use utf8;
use feature 'state';
use Exporter 'import';
use File::Basename;
use Cwd 'abs_path';
use CWF::Common qw(find_git_root run_quiet);

our @EXPORT_OK = qw(
    normalize validate build_glob find_base_dir get_parent get_depth
    resolve_num resolve_branch resolve_path resolve
    resolve_any resolve_arg enumerate_tasks
    format_dirname parse_dirname task_type_of format_branch parse_branch
    task_exists branch_exists parent_branch_ancestry
    find_parent find_children find_siblings find_ancestors find_descendants
    find_first_free next_task_num version_compare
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

# Normalize task path: extract final component from slash-separated path
# e.g., "1/1.1/1.1.1" -> "1.1.1"
# e.g., "1.1.1" -> "1.1.1" (already normalized)
#
# Args: $path - task path with slashes or dots
# Returns: normalized path (final component)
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

# Validate task path format
# Must be numbers separated by dots: 1, 1.1, 1.1.1, etc.
#
# This is the strict format check for CREATION inputs and for any surface that
# accepts a raw, externally-supplied number. Anchored \A…\z (not ^…$) so a
# trailing newline cannot slip through, and /aa so only ASCII digits match
# (a Unicode digit must not validate). To resolve an EXISTING task from any of
# the flexible identifier forms, use resolve_any/resolve_arg instead.
#
# Args: $path - task path to validate
# Returns: 1 if valid, 0 if invalid
#
sub validate {
    my ($path) = @_;
    return defined $path && $path =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa ? 1 : 0;
}

# Build glob pattern for finding task directory
# Uses flat directory structure - all tasks at same level
# e.g., "1.1" -> "implementation-guide/1.1-*-*"
#
# Args: $path - normalized task path
#       $base_dir - base directory (optional, defaults to find_base_dir)
# Returns: glob pattern string
#
sub build_glob {
    my ($path, $base_dir) = @_;
    $base_dir //= find_base_dir() // 'implementation-guide';

    # Flat structure: all tasks at same level in base_dir
    return "$base_dir/$path-*-*";
}

# Resolve task by number to actual directory and metadata (FR1.1)
# Core resolution function - all other resolve_* functions delegate to this
#
# Uses iterative ancestor walk for nested directory hierarchy:
#   resolve_num("48.1.3") splits into ["48", "48.1", "48.1.3"]
#   and resolves each level inside the previous directory.
#   Top-level tasks (no dots) resolve with a single glob — unchanged.
#
# Args: $num - task number (e.g., "1.1", "33")
#       $base_dir - base directory (optional, defaults to find_base_dir())
# Returns: hashref with keys: full_path, num, type, slug, format, parent_path, depth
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
        my $pattern = build_glob($ancestor_num, $current_dir);
        my @matches = glob($pattern);
        return undef unless @matches;
        $current_dir = $matches[0];
    }

    my $full_path = $current_dir;
    my $dir_name = basename($full_path);

    # Parse directory name: <num>-<type>-<slug>
    # ^…$ (not \A…\z) is safe by invariant: $dir_name is an on-disk basename
    # produced by glob, never raw external input — resolve_any screens/enumerates
    # before anything reaches here, so no trailing-newline injection is possible.
    unless ($dir_name =~ /^([0-9.]+)-([a-z]+)-(.+)$/) {
        return undef;
    }

    my ($task_num, $type, $slug) = ($1, $2, $3);

    # Detect format (v1.0, v2.0, or v2.1)
    my $format = detect_format($full_path);

    # Calculate depth and parent
    my $depth = get_depth($task_num);
    my $parent_path = get_parent($task_num);

    return {
        full_path   => $full_path,
        num         => $task_num,
        type        => $type,
        slug        => $slug,
        format      => $format,
        parent_path => $parent_path,
        depth       => $depth,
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
# Returns: list of hashrefs (top-level in glob order, each followed by its
#          descendants depth-first)
#
sub enumerate_tasks {
    my ($base_dir) = @_;
    $base_dir //= find_base_dir();
    return () unless defined $base_dir && -d $base_dir;

    my @tasks;
    for my $dir (glob("$base_dir/*-*-*")) {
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
        push @tasks, find_descendants($num, $base_dir);
    }

    return @tasks;
}

# Resolve ANY of the four flexible identifier forms to an existing task by
# EQUALITY against enumerated tasks — the input is never parsed into
# num/type/slug and never reaches a shell, a path, or git. Forms accepted:
#   task-num          e.g. "1", "1.1"
#   slug              e.g. "alpha"
#   branch-segment    e.g. "1-alpha"          (the `num-slug` git-branch tail)
#   dir-basename      e.g. "1-feature-alpha"  (the on-disk directory name)
# plus a full branch (`feature/1-alpha`) or a filesystem path to the task dir,
# both reduced to their trailing component first.
#
# Matching is exact (`eq`) — no prefix, regex, or case-fold — so a wrong slug
# ("1-feature-WRONG") or a near-miss ("11" for task 1) simply fails to match.
#
# Args: $input     - the raw identifier (any form above)
#       $base_dir  - base directory (optional; for tests/hermetic fixtures)
# Returns (LIST CONTEXT ONLY):
#   (\%task, undef)  on a unique exact match — the enumerated hashref itself
#   (undef, $reason) otherwise, where $reason is a safe, INPUT-FREE string:
#     "invalid identifier" | "cannot enumerate tasks (not in a CWF repo?)" |
#     "no task matches identifier (expected a task-num, slug, branch, or dir name)" |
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
    return (undef, 'invalid identifier')
        unless $atom =~ /\A[\w.\/-]{1,128}\z/aa;   # ASCII \w + . / - only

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

    my @distinct = values %hit;
    if (@distinct == 1) {
        # Return the FULL resolve_num record, not the enumerate_tasks one. Top-level
        # entries are pushed with only num/type/slug/full_path, while descendants come
        # back from find_descendants → resolve already carrying format/depth/parent_path.
        # Callers cannot see which kind they were handed, so consumers interpolating
        # those keys emitted undef for top-level tasks only — "Format: v" and an
        # unquoted "depth": in context-manager.d/hierarchy's JSON, which is invalid JSON.
        # Enriching the single match costs one detect_format, where enriching every
        # enumerated entry would cost one per task on every enumeration.
        my $full = resolve_num($distinct[0]{num}, $base_dir);
        return ($full || $distinct[0], undef);
    }
    if (@distinct == 0) {
        return (undef,
            'no task matches identifier (expected a task-num, slug, branch, or dir name)');
    }

    # Ambiguous: name the candidate nums (safe — enumerated, never raw input).
    my %seen;
    my @nums = sort { version_compare($a, $b) }
               grep { !$seen{$_}++ }
               map  { $_->{num} } @distinct;
    return (undef, 'ambiguous identifier; candidates: ' . join(', ', @nums));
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
# REASON-TOKEN CONTRACT: several callers choose their exit code by matching the
# leading word of $reason — "missing" (missing identifier) and "conflicting"
# (sources disagree) are arg errors; "invalid" (malformed) is a format error;
# anything else (no-match / ambiguous / cannot-enumerate) is a resolution miss.
# Keep those leading words stable, or update the callers that key off them
# (workflow-manager.d/{gate,control}, context-manager.d/hierarchy).
#
sub resolve_arg {
    my ($num_cand, $path_cand, $positional, $base_dir) = @_;

    my @supplied = grep { defined $_ && length $_ } ($num_cand, $path_cand, $positional);
    return (undef, 'missing task identifier') unless @supplied;

    my $resolved;
    for my $src (@supplied) {
        my ($t, $err) = resolve_any($src, $base_dir);
        return (undef, $err) unless $t;
        if (!defined $resolved) {
            $resolved = $t;
        } elsif ($t->{num} ne $resolved->{num}) {
            return (undef,
                "conflicting task identifiers (resolved to $resolved->{num} and $t->{num})");
        }
    }

    return ($resolved, undef);
}

# Get parent task path
# e.g., "1.1.1" -> "1.1", "1.1" -> "1", "1" -> undef
#
# Args: $path - task path
# Returns: parent path or undef if top-level
#
sub get_parent {
    my ($path) = @_;
    $path = normalize($path);

    if ($path =~ /^(.+)\.[0-9]+$/) {
        return $1;
    }

    return undef;  # Top-level task
}

# Get task depth (nesting level)
# e.g., "1" -> 1, "1.1" -> 2, "1.1.1" -> 3
#
# Args: $path - task path
# Returns: depth as integer
#
sub get_depth {
    my ($path) = @_;
    $path = normalize($path);

    my @parts = split(/\./, $path);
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
    for my $file (glob("$full_path/*.md")) {
        open(my $fh, '<', $file) or next;
        while (my $line = <$fh>) {
            if ($line =~ /^\- \*\*Template Version\*\*:\s*([0-9.]+)/) {
                $header_version = $1;
                close($fh);
                last;
            }
            last if $line =~ /^## / && $line !~ /^## Task Reference/;
        }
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

# Parse directory name into components
# e.g., "32-feature-task-tracking" -> (32, "feature", "task-tracking")
#
# Args: $dirname - directory name string
# Returns: list ($num, $type, $slug) or empty list if invalid
#
sub parse_dirname {
    my ($dirname) = @_;
    return () unless defined $dirname;

    # ^…$ (not \A…\z) is safe by invariant: callers pass an on-disk basename,
    # never raw external input (resolve_any screens + enumerates first).
    if ($dirname =~ /^(\d+(?:\.\d+)*)-(\w+)-(.+)$/) {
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
    my @child_dirs = glob("$search_dir/$num.*-*-*");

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
        my @all_dirs = glob("$base_dir/*-*-*");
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
# Returns: 1 if branch exists in current worktree, 0 if not found
# Usage: if (not branch_exists($branch)) { # available for creation }
#
sub branch_exists {
    my ($branch) = @_;

    my $output = `git branch --list '$branch' 2>/dev/null`;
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
# NOT branch_exists (backtick/shell `git branch --list` glob, which would
# false-positive on a prefix collision such as feature/1-foo vs feature/1-foobar).
#
# Args: $task_path - task path (e.g. "1.1")
# Returns: 1, 0, or undef
sub parent_branch_ancestry {
    my ($task_path) = @_;

    my $parent = get_parent($task_path);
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

    # opendir, NOT glob. Perl's glob() applies csh word-splitting, so a checkout
    # path containing a space ("/home/u/my repo/implementation-guide") is split
    # into fragments; GLOB_NOMAGIC returns the magic-free first fragment
    # verbatim, it parses as no task, and $max stays 0. Every other glob() site
    # in this module fails toward "task not found", which is loud and stops the
    # caller — but this one would return a plausible small integer that is then
    # consumed as an allocation, defeating the non-reuse invariant above and
    # handing out a number some tag or branch already carries. readdir has no
    # metacharacter semantics at all.
    opendir(my $dh, $scan_dir) or return undef;
    my @entries = grep { $_ ne '.' && $_ ne '..' } readdir($dh);
    closedir($dh);

    my ($max, $saw_subdir) = (0, 0);
    for my $entry (@entries) {
        next unless -d "$scan_dir/$entry";
        $saw_subdir = 1;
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
        my @all_dirs = glob("$base_dir/*-*-*");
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
