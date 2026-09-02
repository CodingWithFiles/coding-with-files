package CWFTest::Fixtures;
#
# CWFTest::Fixtures - Shared test helpers for the CWF Perl test suite
#
# Provides shared helpers used across multiple test tiers:
#   create_task_dir       - build a v2.1 task directory with workflow files
#   create_git_repo       - initialise a minimal git repo for Tier C tests
#   create_config         - write a minimal cwf-project.json
#   create_templates_tree - build a template pool plus per-type symlink sets
#   create_fence_fixtures - build the markdown fence corpus (byte-exact)
#

use strict;
use warnings;
use Exporter 'import';
use File::Basename ();
use File::Path qw(make_path);
use File::Spec;
use lib File::Spec->catdir(
    File::Basename::dirname(__FILE__), '..', '..', '..', '.cwf', 'lib');
use CWF::WorkflowFiles::V21;

our @EXPORT_OK = qw(create_task_dir create_git_repo create_config
                    create_templates_tree create_fence_fixtures);

# The per-type file list is DELEGATED to CWF::WorkflowFiles::V21, not mirrored
# here. This module used to hold its own %V21_FILES copy, whose own header
# conceded it "mirrors" that hash — a third encoding of the fact Task 260 exists
# to stop duplicating, and one that would have gone stale the moment `b` became
# universal.

# create_task_dir($base_dir, $task_type, @statuses)
#
# Creates a v2.1 task directory under $base_dir containing workflow files.
# Each file has a ## Status section with the given status (defaults to 'Backlog').
# The directory is named "1-$task_type-test-task".
#
# Returns: full path to the task directory
#
sub create_task_dir {
    my ($base, $type, @statuses) = @_;
    $type //= 'feature';

    my $task_dir = "$base/1-$type-test-task";
    make_path($task_dir);

    # get_workflow_files already falls back to feature for an unknown type.
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);

    for my $i (0 .. $#$files) {
        my $file   = "$task_dir/$files->[$i]";
        my $status = $statuses[$i] // 'Backlog';

        open my $fh, '>', $file or die "Cannot create $file: $!";
        print $fh "# Test Workflow File\n";
        print $fh "**Task**: 1 (${type})\n\n";
        print $fh "## Task Reference\n";
        print $fh "- **Task ID**: internal-1\n";
        print $fh "- **Branch**: ${type}/1-test-task\n\n";
        print $fh "## Goal\nTest goal.\n\n";
        print $fh "## Status\n";
        print $fh "**Status**: $status\n";
        close $fh;
    }

    return $task_dir;
}

# create_templates_tree($base_dir, $type, %opts)
#
# Builds a templates tree at $base_dir/templates containing a pool/ and one
# type directory. Options:
#
#   entries       => \@names   symlinked to ../pool/<name>, with a real file
#                              behind each (default: none, leaving the type
#                              directory present and empty)
#   regular_files => \@names   created as REGULAR FILES in the type directory,
#                              where a symlink is expected
#
# Every name is used verbatim, so a caller can seed an adversarial one. The
# mode is a named option rather than a prefix on the name itself: this fixture
# exists to seed odd names, so a name beginning "file:" must be expressible.
#
# Exists so no derivation test touches the repo's own .cwf/templates/. Returns
# the templates directory (the PARENT of the type directory — the shape
# template_phase_entries takes).
#
sub create_templates_tree {
    my ($base, $type, %opts) = @_;

    my $templates = "$base/templates";
    my $pool      = "$templates/pool";
    my $type_dir  = "$templates/$type";
    make_path($pool, $type_dir);

    my @entries  = @{ $opts{entries}       // [] };
    my @regulars = @{ $opts{regular_files} // [] };

    for my $name (@entries, @regulars) {
        open my $fh, '>', "$pool/$name" or die "Cannot create $pool/$name: $!";
        print $fh "# template\n";
        close $fh;
    }

    for my $name (@entries) {
        symlink("../pool/$name", "$type_dir/$name")
            or die "Cannot symlink $type_dir/$name: $!";
    }
    for my $name (@regulars) {
        open my $fh, '>', "$type_dir/$name"
            or die "Cannot create $type_dir/$name: $!";
        print $fh "# regular file, not a symlink\n";
        close $fh;
    }

    return $templates;
}

# create_git_repo($base_dir)
#
# Initialises a minimal git repository inside $base_dir/repo with one
# commit. Returns the repo root path, or undef if git is unavailable.
#
sub create_git_repo {
    my ($base) = @_;

    # Verify git is available
    return undef if system("git --version >/dev/null 2>&1") != 0;

    my $repo = "$base/repo";
    make_path($repo);

    # Initialise with local config to avoid polluting global git config
    return undef if system("git -C '$repo' init -q")                            != 0;
    return undef if system("git -C '$repo' config user.email 'test\@example.com'") != 0;
    return undef if system("git -C '$repo' config user.name 'CWFTest'")         != 0;

    # Create an initial commit
    open my $fh, '>', "$repo/README.md" or return undef;
    print $fh "# Test repo\n";
    close $fh;

    return undef if system("git -C '$repo' add README.md")                      != 0;
    return undef if system("git -C '$repo' commit -q -m 'Initial commit'")      != 0;

    return $repo;
}

# create_config($base_dir)
#
# Writes a minimal cwf-project.json under $base_dir/implementation-guide/.
# Returns the path to the config file.
#
sub create_config {
    my ($base) = @_;

    my $dir = "$base/implementation-guide";
    make_path($dir);

    my $path = "$dir/cwf-project.json";
    open my $fh, '>', $path or die "Cannot create $path: $!";
    print $fh <<'END_JSON';
{
  "project-name": "Test Project",
  "supported-task-types": ["feature", "bugfix", "hotfix", "chore", "discovery"],
  "source-management": {
    "branch-naming-convention": "{task-type}/{task-id}-{description-slug}"
  },
  "task-tracking": { "system": "internal" },
  "workflow": {
    "status-values": {
      "Finished": 100,
      "Testing": 75,
      "In Progress": 25,
      "Blocked": 15,
      "To-Do": 0,
      "Backlog": 0
    }
  }
}
END_JSON
    close $fh;
    return $path;
}

# create_fence_fixtures($dir)
#
# Writes the markdown fence corpus into $dir, one file per rule-difference
# category, and returns a hashref of { name => path }.
#
# Every fixture carries a `##` heading INSIDE its fence and another OUTSIDE it.
# That is not decoration: the fence rule is observable to the oracle
# (cwf-markdown-reader) only as which headings it omits, so a fixture with no
# heading inside the fence cannot demonstrate anything the oracle can see.
#
# Bytes are written through a ':raw' handle and every terminator is spelled out,
# because four of the categories - CRLF, lone CR, no-final-newline and BOM - are
# *byte* properties that a committed t/fixtures/ tree could not carry: git
# normalisation and editors both rewrite them. (69 of 86 t/*.t already build
# their inputs in a File::Temp dir for the same reason.)
sub create_fence_fixtures {
    my ($dir) = @_;
    make_path($dir);

    # Bodies are written as LF-terminated line lists; the terminator variants
    # below re-join the same list with different bytes, so a CRLF fixture and
    # its LF twin differ in nothing else.
    my @plain = (
        '# Fixture',
        '',
        '```',
        '## Fenced Heading',
        '```',
        '',
        '## Live Heading',
        'body',
    );

    my %body = (
        # The whole corpus baseline, and the case whose absence let an earlier
        # ':crlf' design measure as correct.
        'plain-lf'  => join("\n", @plain) . "\n",
        'crlf'      => join("\r\n", @plain) . "\r\n",
        'lone-cr'   => join("\r", @plain) . "\r",
        # A final line with no terminator at all: normalisation must not add one.
        'no-final-newline' => join("\n", @plain),
        'empty'     => '',

        # A four-backtick block whose interior contains a three-backtick run.
        # The inner run is NOT a closer - a closer must be at least as long as
        # its opener - so the `## Nested Heading` is fenced.
        'nested' => join("\n",
            '# Fixture',
            '',
            '````',
            '```',
            '## Nested Heading',
            '```',
            '````',
            '',
            '## Live Heading',
        ) . "\n",

        # Tilde fences are invisible to a /^```/ toggle, which is the widening
        # Backlog.pm's private map does not have.
        'tilde' => join("\n",
            '# Fixture',
            '',
            '~~~',
            '## Fenced Heading',
            '~~~',
            '',
            '## Live Heading',
        ) . "\n",

        # Up to three leading spaces still opens a fence...
        'indent3' => join("\n",
            '# Fixture',
            '',
            '   ```',
            '   ## Fenced Heading',
            '   ```',
            '',
            '## Live Heading',
        ) . "\n",

        # ...four is an indented code block, not a fence, so the run of
        # backticks opens nothing and the heading beneath it stays live.
        'indent4' => join("\n",
            '# Fixture',
            '',
            '    ```',
            '',
            '## Live Heading',
        ) . "\n",

        # A backtick fence's info string may not itself contain a backtick.
        'info-string' => join("\n",
            '# Fixture',
            '',
            '```perl',
            '## Fenced Heading',
            '```',
            '',
            '## Live Heading',
        ) . "\n",

        # Opened and never closed: everything after it is fenced to EOF, and
        # fence_map reports $unclosed.
        'unclosed' => join("\n",
            '# Fixture',
            '',
            '```',
            '## Fenced Heading',
            '',
            '## Also Fenced',
        ) . "\n",

        # Leading UTF-8 BOM. Three bytes, not a character: the file has no
        # `use utf8`, so this string is already the byte sequence.
        'bom' => "\xEF\xBB\xBF" . join("\n", @plain) . "\n",

        # A fence-like line inside YAML frontmatter. The oracle classifies
        # nothing above the frontmatter boundary, so this fixture is an
        # EXPECTED DIVERGENCE rather than a conformance case.
        'frontmatter' => join("\n",
            '---',
            'title: x',
            '```',
            '---',
            '',
            '```',
            '## Fenced Heading',
            '```',
            '',
            '## Live Heading',
        ) . "\n",

        # The Task 247 decoy: an example ## Status block inside a NESTED fence,
        # followed by the real one. The inner ``` run is not a closer for a
        # ```` opener, so under the correct rule everything down to the ````
        # is fenced. A /^```/ toggle flips ON at ````markdown and OFF at the
        # inner run, leaves the fence one line early, and reads `Decoy`.
        #
        # The count of inner fence-like lines before the decoy status is ODD on
        # purpose: an even count leaves the toggle's parity accidentally
        # correct, and a fixture the broken rule happens to answer right proves
        # nothing.
        'decoy' => join("\n",
            '# Fixture',
            '**Task**: 247 (feature)',
            '',
            '## Example',
            '````markdown',
            '```',
            '## Status',
            '**Status**: Decoy',
            '````',
            '',
            '## Status',
            '**Status**: Finished',
        ) . "\n",
    );

    my %path;
    for my $name (sort keys %body) {
        my $p = "$dir/$name.md";
        open my $fh, '>', $p or die "Cannot create $p: $!";
        binmode $fh, ':raw';
        print $fh $body{$name} or die "Cannot write $p: $!";
        close $fh              or die "Cannot write $p: $!";
        $path{$name} = $p;
    }
    return \%path;
}

1;
