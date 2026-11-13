package CWF::WorkflowFiles;
#
# CWF::WorkflowFiles - Workflow file operations for task management
#
# Consolidates workflow file listing, version detection, and status mapping
# that was previously duplicated in status-aggregator.sh and context-inheritance
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(carp croak);
use Errno ();
use File::Basename;
use Cwd ();
use CWF::Common qw(find_git_root);
use CWF::IO qw(read_json read_text);
use CWF::MarkdownParser qw(find_field_line find_field_line_lines fence_map
                           headings section_bounds);
# A load cycle (TaskPath loads this module too), accepted: neither touches the
# other until run time, by which point both are loaded. list() croaks through it.
use CWF::TaskPath ();

# THE `## Task Reference` section heading, for every reader of its fields
# (Task 275.3). Case-insensitive, and anchored at both ends: three readers
# carried three variants (one case-sensitive, one unanchored) and could disagree
# about the same heading. Referenced fully qualified, as the module's house style.
our $TASK_REFERENCE_RE = qr/^## Task Reference\s*$/aai;

# The **Template Version** field, named once for template_version and
# recorded_phase_set, which must agree on which version a plan file declares.
our $TEMPLATE_VERSION_RE = qr/^- \*\*Template Version\*\*:\s*([0-9.]+)/a;

# The task's recorded phase set (Task 285): the names creation copied, in phase
# order. Strict and loose forms, as the other Task Reference keys have: a loose
# hit the strict form rejects is MALFORMED, never absent, so a damaged line can
# neither be read as "no record" nor be written a second time beside itself.
# Both are shared with CWF::TaskState::phase_set_record_set, the one writer after
# creation, so "absent to the reader" means "nothing for the writer to replace".
our $PHASE_SET_KEY_RE   = qr/^- \*\*Phase Set\*\*:\s*([a-j]-[a-z-]+\.md(?:,\s*[a-j]-[a-z-]+\.md)*)\s*\z/aa;
our $PHASE_SET_LOOSE_RE = qr/^- \*\*Phase Set\*\*:/aai;

# The task's RECORDED TYPE (Task 286): the `**Task**: <num> (<type>)` header the
# template copier writes on line 2 of every phase file. The plan file's copy is
# the second half of the record, so a task keeps the type it was created as even
# if its directory is renamed. Same discipline as the Phase Set pair: \z and /aa,
# so no Unicode digit or space matches, and a loose hit the strict form rejects is
# MALFORMED, never absent. Shared with CWF::TaskState::task_type_header_set.
our $TASK_HEADER_RE       = qr/\A\*\*Task\*\*: ([0-9]+(?:\.[0-9]+)*) \(([a-z]+)\)\s*\z/aa;
our $TASK_HEADER_LOOSE_RE = qr/^\*\*Task\*\*:/aai;

# A plan file is a few KiB; the bound is what keeps a planted multi-GiB file from
# being slurped by every status call that resolves its directory.
my $PHASE_SET_READ_MAX = 1_048_576;

# phase_set_from_dir is deliberately NOT exported. Every caller is fully
# qualified, and the house pattern for this module is `use CWF::WorkflowFiles ()`
# — "imports nothing, deliberately". An export with no importer is surface for
# nobody.
our @EXPORT_OK = qw(list get_template_version template_version load_config workflow_file_mappings
                    template_phase_entries phase_entry_name phase_stem_of phase_letter_of
                    duplicate_phase_letters config_file_present is_supported_type
                    task_reference_locate recorded_phase_set layout_version_of pool_version
                    plan_type_of_letter round_table);

# Workflow file mappings for v1.0 and v2.0 formats
our @WORKFLOW_MAPPINGS = (
    { old => 'plan.md',           new => 'a-plan.md' },
    { old => 'requirements.md',   new => 'b-requirements.md' },
    { old => 'design.md',         new => 'c-design.md' },
    { old => 'implementation.md', new => 'd-implementation.md' },
    { old => 'testing.md',        new => 'e-testing.md' },
    { old => 'rollout.md',        new => 'f-rollout.md' },
    { old => 'maintenance.md',    new => 'g-maintenance.md' },
    { old => '',                  new => 'h-retrospective.md' },  # v2.0 only
);

# Cached config
my $_config_cache;

# ---------------------------------------------------------------------------
# Template-derived phase sets
#
# The set of workflow phases a task type gets is defined by the symlinks in
# .cwf/templates/<type>/ and nowhere else. Everything below reads that
# directory; nothing restates its contents. A second, hand-maintained copy is
# what this section exists to make impossible — the two encodings had already
# diverged once.
# ---------------------------------------------------------------------------

# The canonical task types. Deliberately a closed literal and NOT a listing of
# .cwf/templates/: `pool` and `install` are siblings of the type directories,
# and `pool` holds a complete a-j set, so a derived list would admit them as
# task types and hand back a plausible answer for a type that does not exist.
my @SUPPORTED_TYPES = qw(bugfix chore discovery feature hotfix);

# Directories already warned about, keyed "$dir\0$type" for the read/empty
# conditions and "$dir\0$type\0dup" for a duplicated phase letter — distinct so
# neither can silence the other. A warned-set, not a
# result cache — it holds nothing that is returned. Without it one broken
# shared directory warns several times per task across a whole-tree sweep,
# which is how a real signal gets learned as noise.
my %_warned_dirs;

# Return the canonical task types, sorted.
#
# The sort is structural, not a promise about how @SUPPORTED_TYPES happens to
# be written: adding a type by appending must not silently reorder the list
# CWF::Validate::Config renders into its violation messages.
#
# Returns: list of type-name strings
#
sub supported_types {
    return sort @SUPPORTED_TYPES;
}

# Whether $type is a supported task type. THE one membership test (Task 286):
# it decides whether a recorded type is trusted and whether a type may become a
# path component, so it is written once, beside the list it tests.
my %SUPPORTED = map { $_ => 1 } @SUPPORTED_TYPES;

sub is_supported_type {
    my ($type) = @_;
    return defined $type && $SUPPORTED{$type} ? 1 : 0;
}

# The plan letters and their plan types, the one statement of that pairing, and
# the letter of each round-keeping phase by review family. A table rather than a
# derivation because the plan family's directory is named by the plan type
# (`implementation`), not by the phase stem (`implementation-plan`). Private:
# readers get copies, so no importer can change them (Task 306, D2).
my %PLAN_SHAPED = (b => 'requirements', c => 'design', d => 'implementation');
my %ROUND_LETTER = (
    changeset => { 'implementation-exec' => 'f', 'testing-exec' => 'g' },
    plan      => { reverse %PLAN_SHAPED },
);

# The plan type of a plan letter (`b` -> `requirements`), or undef.
sub plan_type_of_letter {
    my ($letter) = @_;
    return defined $letter ? $PLAN_SHAPED{$letter} : undef;
}

# A deep copy of the round table: { family => { phase => letter } }.
sub round_table { return { map { $_ => { %{ $ROUND_LETTER{$_} } } } keys %ROUND_LETTER } }

# The definition of what a workflow phase entry is named.
#
# Both the producer (template_phase_entries, which filters with it) and the
# gate (CWF::Validate::Templates, which flags what it rejects) call this, so
# neither restates the pattern. Two copies of it — one in the enumerator, one
# in the check that guards the enumerator's silent drop — would be this
# module's own version of the defect it was written to remove.
#
# Scope, so this comment survives a grep: it is the single definition for
# every consumer of the derived phase set. Since Task 262 the v2.1 copier calls
# it too, via CWF::Validate::Templates::classify_entry, and REFUSES an entry
# that fails it rather than skipping in silence; since Task 263 that copier
# holds no second pattern of its own, so every name it considers is one this
# sub admitted. One looser reader remains — template_phase_entries below,
# which derives names without testing that the entry is a symlink at all.
# pool_linked_names_from_dir (Task 286) is the strict reader: it maps only the
# entries classify_entry accepts and whose pool target exists.
#
# Returns empty rather than undef: the primary caller feeds it through map,
# where an explicit `return undef` would inject a spurious element that the
# caller then has to filter back out.
#
# Args: $entry - a directory entry name
# Returns: the corresponding .md workflow filename, or empty if $entry is not
#          a phase template
#
sub phase_entry_name {
    my ($entry) = @_;
    return unless defined $entry;
    return "$1.md" if $entry =~ /\A([a-j]-[a-z-]+)\.md\.template\z/;
    return;
}

# The INVERSE of phase_entry_name: given a workflow name, the phase stem.
#
#   'a-task-plan.md' -> 'task-plan'      'f-implementation-exec' -> 'implementation-exec'
#
# ONE pattern for the phase-file naming convention, read by both halves of it
# (phase_stem_of and phase_letter_of). Declared here, above the first sub that
# closes over it: a file-scope `my` is invisible to any sub compiled earlier.
#
# Five call sites re-derived this with their own substr or s///, which is one
# forward definition (phase_entry_name, above) against five hand-written
# inverses. They sit in the same file so a change to the naming convention
# cannot move one without the other.
#
# The trailing '.md' is OPTIONAL because the callers are split on it and neither
# form is wrong: the file-shaped callers hold 'a-task-plan.md', while
# CWF::PlanningGuard matches names without it ('f-implementation-exec').
# Requiring it would leave that caller the hand-rolled strip this sub removes.
#
# Returns undef — not empty — for a name that is not phase-shaped. Unlike
# phase_entry_name this is not called through map, and undef is the answer
# ("there is no stem"), which every caller tests for. CWF::PlanningGuard adds
# `// $step` on top to keep its own contract total.
#
# Args: $name - a workflow file name, or a phase token
# Returns: the stem, or undef
#
my $PHASE_NAME_RE = qr/\A[a-j]-([a-z-]+)(?:\.md)?\z/;

sub phase_stem_of {
    my ($name) = @_;
    return undef unless defined $name;
    return $1 if $name =~ $PHASE_NAME_RE;
    return undef;
}

# The letter half of the same name, for the caller that has a filename and needs
# the phase it belongs to.
#
# Derived from $PHASE_NAME_RE, the SAME pattern phase_stem_of uses, rather than
# from a second regex: two patterns for one naming convention is exactly the
# drift duplicate_phase_letters exists to catch, and planting it here would put
# it in the module that owns the convention.
#
# `undef`, not empty, for a name that is not phase-shaped — including one with a
# path separator, which the anchored pattern rejects because '/' is outside
# [a-z-]. Callers pass a basename; a caller that passes a path gets undef rather
# than a letter lifted out of a directory name.
#
# Args: $name - a workflow file name, or a phase token
# Returns: 'a'..'j', or undef
#
sub phase_letter_of {
    my ($name) = @_;
    return undef unless defined $name;
    return undef unless $name =~ $PHASE_NAME_RE;
    return substr($name, 0, 1);
}

# The set-level twin of phase_entry_name: which phase letters are claimed by
# more than one entry.
#
# Input is RAW DIRECTORY ENTRY NAMES — the shape all three callers already hold
# — so no caller restates the filter. Names failing phase_entry_name are
# ignored here because each caller deals with them on its own terms: refused
# (copier), flagged (CWF::Validate::Templates), dropped (template_phase_entries
# below).
#
# The letter comes from phase_entry_name's return value rather than a fresh
# match. A second pattern here would be the very divergence this sub exists to
# catch, planted in the code that catches it.
#
# Returns a SORTED LIST OF PAIRS, not a hash. A hash loses the ordering at the
# call site — keys comes back in hash order, which Perl randomises per process
# — and all three consumers emit one line per letter, so their output and their
# tests would be non-deterministic. The pair list also makes scalar context
# honest: the number of colliding letters, where a flat pair list would give
# twice that.
#
# Args: @entries - directory entry names
# Returns: list of [ $letter, \@colliding_entries ] arrayrefs, sorted by
#          letter, each inner list sorted; the empty list when every letter is
#          claimed at most once
#
sub duplicate_phase_letters {
    my @entries = @_;

    # ONE misuse is worth knowing about and is NOT enforced here: passing the
    # DERIVED .md names, which this module's own template_phase_entries
    # computes right beside the raw entries it correctly passes. Every one
    # would be filtered out, returning "no collisions" — a vacuous clean answer
    # to a caller whose job is to abort on one.
    #
    # It is not enforced because there is nothing to enforce it against. All
    # three callers pass raw readdir output, so any guard on the ARGUMENT is a
    # guard on filesystem content: a regular file named 'a-task-plan.md' in a
    # template directory — the exact shape CwF itself generates, so a stray
    # copy is plausible — would take down whatever called in. In cwf-manage
    # that is the whole violation report, sha256 and permission results
    # included, which turns a stray file into a way to silence the integrity
    # gate. A guard that hostile content can trip is worse than the mistake it
    # guards against.
    my %by_letter;
    for my $entry (@entries) {
        my $phase = phase_entry_name($entry);
        next unless defined $phase;
        push @{ $by_letter{ substr($phase, 0, 1) } }, $entry;
    }

    return map  { [ $_, [ sort @{ $by_letter{$_} } ] ] }
           grep { @{ $by_letter{$_} } > 1 }
           sort keys %by_letter;
}

# List the workflow phase files a task type gets, derived from its template
# directory.
#
# Failure contract, and the split is deliberate:
#   - croak  - the CALLER passed something it should not have (an undefined or
#              malformed type). $type becomes a path component, so it is
#              validated before any path is formed.
#   - warn   - the ENVIRONMENT is not as expected (directory missing,
#              unreadable, or holding no phase template). Returns an empty
#              list. Callers that cannot proceed without a phase set check for
#              it; the warning is what makes the empty answer visible rather
#              than silently correct-looking.
#
# Args: $templates_dir - path to the templates directory (the parent of the
#                        per-type directories)
#       $type          - task type
# Returns: list of .md workflow filenames, sorted ascending; empty on failure
#
sub template_phase_entries {
    my ($templates_dir, $type) = @_;

    # BOTH croak texts must stay literal — no $templates_dir, no $type, no $!,
    # no entry name. phase_set_from_dir catches them and carps $@ VERBATIM into
    # operator- and model-visible stderr, so the safety of that pass-through is
    # a property of this text rather than of the code around it. Interpolating
    # anything filesystem-derived here reopens the unclamped-text category with
    # nothing downstream to stop it. t/workflowfiles-v21.t asserts it.
    croak '[CWF] WorkflowFiles: templates directory is required'
        unless defined $templates_dir && length $templates_dir;
    croak '[CWF] WorkflowFiles: task type must match /\A[a-z]+\z/'
        unless defined $type && $type =~ /\A[a-z]+\z/;

    # C4. An unrecognised type is UNDETERMINABLE, not the feature set.
    #
    # Until Task 265 this was `$type = 'feature' unless grep ...` — the one
    # condition in the whole space that answered confidently and wrongly, and
    # silently. A project with a task type outside this list got somebody else's
    # phase set and no indication of it: its tasks were measured against phases
    # they never had, and CWF::SubtaskGate blocked on files that were never going
    # to exist. A stated unknown is worse for nobody.
    #
    # THE KEY IS THE ORIGINAL TYPE, and it has to be — the old $key below was
    # computed AFTER the rewrite, so `chore-x` and `spike` both keyed on
    # "$templates_dir/feature" and the second type's diagnostic was swallowed by
    # the first's warned-set entry.
    #
    # THE REMEDY NAMES SOMETHING THAT WORKS. The obvious message — "add the type
    # to cwf-project.json supported-task-types" — is INERT: @SUPPORTED_TYPES
    # above is a hardcoded literal, and cwf-project.json's list is what
    # CWF::Validate::Config checks against it. An operator following that advice
    # still gets determined => 0, having spent a cycle to find out. The real
    # remedy is a CwF change, and the message says so rather than sending them
    # somewhere that cannot help.
    #
    # This check lives HERE and not in a caller so that a direct caller cannot
    # pass `pool` — an [a-z]+ sibling directory holding a full a-j set — and get
    # a plausible answer.
    #
    # $type IS interpolated here, unlike the two croak texts above, and the
    # difference is not an inconsistency: those are reached with an
    # UNVALIDATED type, while control only arrives here after $type has passed
    # /\A[a-z]+\z/ — lowercase letters, no separators, no control bytes, nothing
    # that can restructure a diagnostic. Naming the offending type is also what
    # makes the message actionable rather than a context-free line.
    unless (grep { $_ eq $type } @SUPPORTED_TYPES) {
        carp "[CWF] WorkflowFiles: '$type' is not a supported task type; "
           . "phase set undeterminable. Supported types are a property of CwF "
           . "itself, not of a project's configuration: a new type needs both a "
           . ".cwf/templates/<type>/ symlink set and an entry in "
           . "\@SUPPORTED_TYPES"
            unless $_warned_dirs{"\0unsupported\0$type"}++;
        return ();
    }

    my $dir = "$templates_dir/$type";
    my $key = "$dir\0$type";

    # carp, not warn: a bare report from inside a library is of little use to
    # whoever called it. The warned-set fires once per process, so the location
    # is the FIRST caller's — the message therefore names the directory rather
    # than relying on the location to identify what went wrong.
    opendir(my $dh, $dir) or do {
        carp "[CWF] WorkflowFiles: cannot read template directory $dir: $!"
            unless $_warned_dirs{$key}++;
        return ();
    };
    my @entries = readdir($dh);
    closedir $dh;
    my @names = sort map { phase_entry_name($_) } @entries;

    # Report a letter claimed twice, then hand back the full set anyway. NOT an
    # empty return: an empty phase set reaches CWF::SubtaskGate::_blocking_phases,
    # where empty means "the child is terminal" — so refusing to answer here
    # would open the subtask gate rather than close it. The three existing
    # empty-list triggers above and below are the only ones.
    #
    # Distinct warned-set key: sharing the directory's key would let whichever
    # condition fired first silence the other on a later call for the same
    # directory.
    #
    # The message is built ONLY from duplicate_phase_letters' return value,
    # never from @entries: every name in it has matched phase_entry_name, so
    # none can carry a newline, quote or control byte into a diagnostic.
    my @dups = duplicate_phase_letters(@entries);
    if (@dups && !$_warned_dirs{"$key\0dup"}++) {
        # Guarded once around the whole loop, not once per letter: a per-letter
        # guard would report the first colliding letter and silence the rest.
        for my $dup (@dups) {
            my ($letter, $colliding) = @$dup;
            carp "[CWF] WorkflowFiles: phase letter '$letter' claimed by more "
               . "than one template in $dir: " . join(', ', @$colliding);
        }
    }

    unless (@names) {
        carp "[CWF] WorkflowFiles: no workflow phase templates in $dir"
            unless $_warned_dirs{$key}++;
        return ();
    }

    return @names;
}

# THE PHASE-SET CONTRACT. Stated here once; the three phase_set wrappers
# (CWF::WorkflowFiles::V21, ::V20, CWF::TaskState) point at this block rather
# than restating it, because a contract written four times is a contract that
# will drift.
#
#   phase_set_from_dir($templates_dir, $type) -> \%result   # ALWAYS a hashref
#
#     determined => 1   files => [ ordered a..j names, NEVER empty ]
#     determined => 0   files => undef
#
# It NEVER dies. The condition space is closed, and every member is one of the
# two shapes above:
#
#   C1  template directory missing        -> determined 0  (producer carps)
#   C2  directory unreadable              -> determined 0  (producer carps)
#   C3  no entry matching phase_entry_name-> determined 0  (producer carps)
#   C4  well-formed but unsupported type  -> determined 0  (producer carps)
#   C5  type failing /\A[a-z]+\z/         -> determined 0  (croak caught here)
#
# C4 answered `determined 1` over the FEATURE set until Task 265, and silently.
# It was the only member of this space that answered confidently and wrongly:
# every other undeterminable condition already said so. Folding it in needed a
# carp of its own, because the "the producer already carps" that covers C1-C3
# was simply false of C4 — it rewrote the type and then succeeded.
#
# One hashref rather than a list, so the answer is context-identical: the
# defect this contract exists to remove is a list-context return that collapses
# to nothing, and reproducing that shape one layer up would be self-defeating.
#
# `files => undef` rather than `[]` so a consumer that ignores `determined` and
# dereferences anyway CRASHES rather than quietly reading "no phases" — the
# undeterminable answer must never again be indistinguishable from an empty
# one. Which is also why `determined => 1` can never carry an empty list: an
# empty set reads as "this child is terminal" to CWF::SubtaskGate, opening the
# gate it exists to close.
#
# There is deliberately no reason/error field. The contract reports THAT the
# set could not be determined, not WHY: the why is already carped at the point
# it is known, and a machine-readable reason would become a second thing to
# keep in step with the diagnostics.
#
# Args: $templates_dir - path to the templates directory
#       $type          - task type
# Returns: hashref as above
#
sub phase_set_from_dir {
    my ($templates_dir, $type) = @_;

    # Over the whole sub: a verbose (longmess) croak or carp in here would print
    # the templates directory and type as frame arguments (TC-6b).
    local $Carp::Verbose = 0;

    my @names;
    eval { @names = template_phase_entries($templates_dir, $type); 1 }
        or do {
            my $err = $@;

            # $err is emitted verbatim. Both croaks above are fixed literals
            # interpolating neither the type nor the directory, and each
            # already opens '[CWF] WorkflowFiles: ' — re-prefixing would print
            # it twice.
            #
            # Keyed on the offending type, STORED and never emitted, giving one
            # report per distinct bad type. An unkeyed carp fires once per call
            # and floods stderr from eleven consumers; a single fixed key emits
            # one context-free line for N distinct failures, which the
            # duplicate-letter key below already records as the hazard.
            my $key = defined $type ? "\0croak\0$type" : "\0croak\0(undef)";
            carp $err unless $_warned_dirs{$key}++;

            return { determined => 0, files => undef };
        };

    return @names ? { determined => 1, files => \@names }
                  : { determined => 0, files => undef };
}

# The names a type directory links to the pool (Task 286): the per-type half of
# the version vocabulary a recorded phase set is checked against (the owner's
# rule: "the symlinks in the template phase dir that link to the pool dir").
#
# STRICTER than template_phase_entries, deliberately. An entry counts only if
# CWF::Validate::Templates::classify_entry accepts it (a symlink whose target is
# exactly ../pool/<name>) AND that target exists as a regular file. classify_entry
# alone accepts a dangling link; a dangling link links to nothing.
#
# A readable directory with ZERO pool links is undetermined, not empty: an
# install that copied files instead of links must not read as "no phases". A
# classify_entry die means the directory could not be read, so the whole type is
# undetermined rather than one name silently dropped.
#
# Not exported, as phase_set_from_dir; CWF::WorkflowFiles::V21::pool_linked_names
# binds the real templates directory.
#
# Args: $templates_dir, $type
# Returns: { determined => 1, files => [ sorted names ] } | { determined => 0, files => undef }
#
sub pool_linked_names_from_dir {
    my ($templates_dir, $type) = @_;
    my $undetermined = { determined => 0, files => undef };

    # $type becomes a path component: only a supported type may.
    return $undetermined unless defined $templates_dir && is_supported_type($type);

    my $dir = "$templates_dir/$type";
    opendir(my $dh, $dir) or return $undetermined;
    my @entries = sort grep { $_ ne '.' && $_ ne '..' } readdir $dh;
    closedir $dh;

    # Outside the eval: a load failure is a defect, not an unreadable directory.
    # A require, not a use: CWF::Validate::Templates uses this module.
    require CWF::Validate::Templates;

    my @names;
    for my $entry (@entries) {
        my $name = phase_entry_name($entry);
        next unless defined $name;
        my $v;
        eval { $v = CWF::Validate::Templates::classify_entry($dir, $type, $entry); 1 }
            or return $undetermined;
        next if $v;
        next unless -f "$dir/$entry";            # follows the link: the pool file
        push @names, $name;
    }

    return @names ? { determined => 1, files => [ sort @names ] } : $undetermined;
}

# Get workflow file mappings
#
# Returns: arrayref of hashrefs with 'old' and 'new' keys
#
sub workflow_file_mappings {
    return \@WORKFLOW_MAPPINGS;
}

# List workflow files in a task directory
# Returns files that exist, preferring v2.0 format over v1.0
#
# Classified by lstat (Task 289.3): only a regular file counts, so a symlinked
# phase file is never listed and its target never read. A new name that exists
# but is not a regular file ends its mapping: falling back to the old name there
# would let a stale file stand in for the link. Only ENOENT is absent (Task
# 289.5): any other failure means the file could not be checked, and an
# unsearchable task must never read as one with no workflow files.
#
# Args: $task_dir - path to task directory
# Returns: arrayref of file paths that exist. Dies with a
#          CWF::TaskPath::Unreadable when a name could not be checked.
#
sub list {
    my ($task_dir) = @_;
    my @files;

    MAPPING: for my $mapping (@WORKFLOW_MAPPINGS) {
        my $file_name;
        NAME: for my $name (grep { length } $mapping->{new}, $mapping->{old}) {
            lstat "$task_dir/$name" or do {
                next NAME if $!{ENOENT};
                CWF::TaskPath::unreadable("cannot search $task_dir: $!", Carp::shortmess(''));
            };
            $file_name = $name if -f _;
            last NAME;
        }
        next MAPPING unless defined $file_name;
        my $file_path = "$task_dir/$file_name";

        push @files, {
            path => $file_path,
            name => $file_name,
        };
    }

    return \@files;
}

# Get template version from a workflow file
#
# Args: $file_path - path to workflow file
# Returns: version string ("1.0" or "2.0")
#
sub get_template_version {
    my ($file_path) = @_;
    return template_version($file_path) // "1.0";  # Default for files without version marker
}

# The **Template Version** field of a file's `## Task Reference` section, or undef
# when the file cannot be read, has no such section, or the section has no such
# field. The one reading of this field (Task 275.3): three copies each stopped at
# the first `## ` line, so a `# x` inside the section never ended it and a fenced
# example of the field was read as the field.
sub template_version {
    my ($file_path) = @_;
    my (undef, $v) = find_field_line($file_path, $TASK_REFERENCE_RE,
                                     $TEMPLATE_VERSION_RE);
    return $v;
}

# The same reading over lines already in hand, or over a whole text (a blob
# from git history).
sub template_version_of_lines {
    my ($lines) = @_;
    my (undef, $v) = find_field_line_lines($lines, $TASK_REFERENCE_RE, $TEMPLATE_VERSION_RE);
    return $v;
}

sub template_version_of_text {
    my ($text) = @_;
    return template_version_of_lines([split /^/, $text // '']);
}

# Format version (a task's header) to layout version (its file names and phase
# set). The one statement that v2.2 keeps the v2.1 layout: every layout reader
# asks this rather than special-casing a format.
my %LAYOUT_VERSION = ('1.0' => '1.0', '2.0' => '2.0', '2.1' => '2.1', '2.2' => '2.1');

sub layout_version_of {
    my ($format) = @_;
    return defined $format ? $LAYOUT_VERSION{$format} : undef;
}

# THE templates locator, resolved from this module's directory and deliberately
# not caller-settable: the directory a security-relevant enumeration is read from
# must not be settable at a distance. Not checked at load time, so a module that
# never reads it does not fail for its absence.
my $TEMPLATES_DIR = do {
    my $path = File::Basename::dirname(__FILE__) . '/../../templates';
    Cwd::abs_path($path) // $path;
};

sub templates_dir { return $TEMPLATES_DIR }

# The pool's format version: the version a new task is created at.
sub pool_version {
    my $template = "$TEMPLATES_DIR/pool/a-task-plan.md.template";
    my $v = template_version($template);
    die "cannot read the current template version from $template\n" unless defined $v;
    return $v;
}

# THE Task Reference locator, for the three writers and the readers in
# CWF::TaskState and for recorded_phase_set below. Moved here from TaskState in
# Task 285 so the reader could use it without CWF::TaskLayout (its caller) using
# TaskState, which already uses TaskLayout. One fence map and one extent
# (section_bounds, so the same-or-higher-level rule) answer every question they
# ask of the section:
#
#   in_idx, out_idx  first unfenced $loose_re hit inside / outside the section
#   insert           index for a first-time insert: past the section's last
#                    `- **` line, else past its heading; undef with no section
#   cut              undef, or '<cut-short Task Reference>' (Task 275.3, b- FR5)
#
# cut is the state in which the keys are still in the file but the section no
# longer reaches them, so "absent" would be a lie that writes a second key:
#   1. a hit lies after the extent's end and before the next `##` (level 2)
#      heading or EOF — a `# x` inserted inside the section ended it early;
#   2. the file ends inside a fence that opened inside the section;
#   2'. no section is found, the file ends inside a fence, and a line at or
#      after the opener matches the section heading — the fence masks it.
# Gated on fence_map's $unclosed and $open_idx, never on a run of 1s to EOF:
# closers count as inside, so a closed fence on the last line forms that run too.
#
# Every other markdown scanner in reach is fence-aware. A scanner that is not
# reads documentation as data — and CwF wf files routinely quote the very
# contracts they implement.
sub task_reference_locate {
    my ($lines, $loose_re) = @_;

    my $CUT = '<cut-short Task Reference>';
    my ($fence, $unclosed, $open_idx) = fence_map($lines);
    my ($start, $end) = section_bounds($lines, $TASK_REFERENCE_RE, $fence);
    my %loc = (in_idx => undef, out_idx => undef, insert => undef, cut => undef);

    unless (defined $start) {
        if ($unclosed) {
            for my $i ($open_idx .. $#$lines) {
                chomp(my $t = $lines->[$i]);
                if ($t =~ $TASK_REFERENCE_RE) { $loc{cut} = $CUT; last }
            }
        }
    }
    else {
        $loc{insert} = $start + 1;
        for my $i ($start + 1 .. $end) {
            next if $fence->[$i];
            $loc{insert} = $i + 1 if $lines->[$i] =~ /^- \*\*/;
        }

        $loc{cut} = $CUT if $unclosed && $open_idx <= $end;

        unless (defined $loc{cut}) {
            my ($next2) = grep { $_->{level} == 2 } @{ headings($lines, $fence, from => $end + 1) };
            my $stop = defined $next2 ? $next2->{idx} - 1 : $#$lines;
            for my $i ($end + 1 .. $stop) {
                next if $fence->[$i];
                chomp(my $t = $lines->[$i]);
                if ($t =~ $loose_re) { $loc{cut} = $CUT; last }
            }
        }
    }

    for my $i (0 .. $#$lines) {
        next if $fence->[$i];
        chomp(my $t = $lines->[$i]);
        next unless $t =~ $loose_re;
        if (defined $start && $i > $start && $i <= $end) { $loc{in_idx}  //= $i }
        else                                             { $loc{out_idx} //= $i }
    }

    return \%loc;
}

# The phase set recorded in a plan file's `## Task Reference` (Task 285).
#
# Args: $plan_path - a-task-plan.md (v2.1) or a-plan.md (v2.0)
# Returns: { state => 'recorded' | 'absent' | 'no-section' | 'malformed',
#            names => [ ... ] | undef, template_version => $v | undef,
#            type_state => 'recorded' | 'absent' | 'malformed' | 'unreadable',
#            type => $t | undef, type_num => $n | undef }
#
# type_state is the RECORDED TYPE header (Task 286), read from the same bytes and
# INDEPENDENT of `state`: a doc with a recorded phase set and no header is
# state => recorded, type_state => absent. Every return path defines it. The
# header region is every unfenced line before the first `##` heading; one line
# matching $TASK_HEADER_RE is recorded, none is absent, anything else malformed.
# Whether the number matches the directory is the caller's question
# (CWF::TaskLayout::_recorded_type): this reader has only the file.
#
# NEVER THROWS, and never answers `recorded` for a file it could not read: the
# caller is CWF::TaskLayout::resolve, which every status, gate and review path
# goes through, and a record decides which phases block. So:
#   - one no-follow, non-blocking open with fstat on the handle (read_bytes):
#     a symlinked plan file's target is never read, and a FIFO cannot hang it;
#   - absent file -> absent; anything else unreadable -> malformed;
#   - a cut-short section, a loose hit the strict form rejects, or two lines ->
#     malformed; no section at all -> no-section (read, but nothing to write
#     into), which resolve treats as absent.
# An out-of-section hit is ignored, as baseline_get and template_version ignore
# theirs: the record is the in-section line.
sub recorded_phase_set {
    my ($plan_path) = @_;

    # 'unreadable' until the bytes are decoded: a file that cannot be read says
    # nothing about its header, and must not be reported as a bad header.
    my %none = (names => undef, template_version => undef,
                type_state => 'unreadable', type => undef, type_num => undef);

    # Any other reason, invalid UTF-8 included, is `malformed`.
    my ($text, $why) = read_text($plan_path, max => $PHASE_SET_READ_MAX);
    return { state => 'absent', %none, type_state => 'absent' }
        if !defined $text && $why eq 'absent';
    return { state => 'malformed', %none } unless defined $text;

    my @lines = split /^/, $text;

    # The header first, so the section's early returns below still carry it.
    my %header = (type_state => 'malformed', type => undef, type_num => undef);
    eval { %header = %{ _task_header(\@lines) }; 1 };
    %none = (%none, %header);

    my $loc = eval { task_reference_locate(\@lines, $PHASE_SET_LOOSE_RE) };
    return { state => 'malformed', %none } unless $loc && !defined $loc->{cut};
    return { state => 'no-section', %none } unless defined $loc->{insert};

    my $version = template_version_of_lines(\@lines);
    my %out = (%header, names => undef, template_version => $version);

    return { state => 'absent', %out } unless defined $loc->{in_idx};

    # A second in-section line: first-wins and last-wins readers would disagree,
    # so neither is the record.
    my ($fence) = fence_map(\@lines);
    my ($start, $end) = section_bounds(\@lines, $TASK_REFERENCE_RE, $fence);
    my $hits = grep { !$fence->[$_] && $lines[$_] =~ $PHASE_SET_LOOSE_RE }
               ($start + 1 .. $end);
    return { state => 'malformed', %out } if $hits > 1;

    chomp(my $line = $lines[ $loc->{in_idx} ]);
    return { state => 'malformed', %out } unless $line =~ $PHASE_SET_KEY_RE;

    return { state => 'recorded', %out, names => [ split /,\s*/a, $1 ] };
}

# The recorded-type header of a plan file's lines (see recorded_phase_set).
# Returns { type_state, type, type_num }.
sub _task_header {
    my ($lines) = @_;
    my ($fence) = fence_map($lines);
    my ($first) = grep { $_->{level} >= 2 } @{ headings($lines, $fence) };
    my $stop = defined $first ? $first->{idx} - 1 : $#$lines;

    my @hits = grep { !$fence->[$_] && $lines->[$_] =~ $TASK_HEADER_LOOSE_RE } 0 .. $stop;
    return { type_state => 'absent', type => undef, type_num => undef } unless @hits;

    chomp(my $line = $lines->[ $hits[0] ]);
    return { type_state => 'malformed', type => undef, type_num => undef }
        unless @hits == 1 && $line =~ $TASK_HEADER_RE;
    return { type_state => 'recorded', type => $2, type_num => $1 };
}

# The paths load_config reads, in order. Extracted so `config_file_present` can
# ask "is there a config file at all?" against the SAME list rather than a second
# copy of it — the two answers only mean anything together (load_config returning
# undef with a file present is an unparseable config; with no file present it is
# an unconfigured project, which is not a fault).
#
# Git root first (worktree-safe: main tree, not a linked worktree), then the
# same three names relative to cwd.
sub _config_search_paths {
    my @paths;
    my $git_root = find_git_root();
    push @paths,
        "$git_root/implementation-guide/cwf-project.json",
        "$git_root/cwf-project.json",
        "$git_root/.cwf/cwf-project.json"
        if $git_root;
    push @paths,
        'implementation-guide/cwf-project.json',
        'cwf-project.json',
        '.cwf/cwf-project.json';
    return @paths;
}

=head2 config_file_present()

True when a C<cwf-project.json> exists on any path C<load_config> searches.

C<load_config> reads through C<CWF::IO::read_json> and returns C<undef> on
a parse failure, so C<undef> alone cannot tell an B<unparseable> config from an
B<unconfigured> project. A caller that must diagnose the former asks this.

=cut

# Present is any name at all, as first_config_unparseable reads it: a FIFO or
# dangling symlink is a config that does not read, never an unconfigured project.
sub config_file_present {
    for my $path (_config_search_paths()) {
        # As read_json's `absent`: only ENOENT is no file. EACCES or ENOTDIR
        # is a config that cannot be read, which first_config_unparseable reports.
        return 1 if lstat($path) || !$!{ENOENT};
    }
    return 0;
}

# The first cwf-project.json on the search path when it exists and does not
# parse, else undef (Task 302.6). load_config moves past such a file to the
# next; a reader that must not take a setting from a file validate never reads
# (the round limit) refuses on this instead.
# Returns ($path, $why) for the first config file present that does not read as
# JSON, $why read_json's reason; () when it reads or none is present. Present
# includes a symlink or FIFO: read_json refuses those, and they are reported,
# never passed over as "not configured".
sub first_config_unparseable {
    for my $path (_config_search_paths()) {
        my ($data, $why) = read_json($path);
        next if !defined $data && $why eq 'absent';
        return defined $data ? () : ($path, $why);
    }
    return;
}

# Load CWF configuration from cwf-project.json
#
# Returns: hashref of config or undef
#
sub load_config {
    return $_config_cache if $_config_cache;

    for my $path (_config_search_paths()) {
        ($_config_cache) = read_json($path);
        return $_config_cache if $_config_cache;
    }

    return undef;
}

1;
