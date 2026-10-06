#!/usr/bin/env perl
#
# backlog-manager.t — End-to-end subcommand tests for the backlog-manager
# script. Each subtest maps to an acceptance criterion (AC1..AC17) from
# b-requirements-plan.md. Tests invoke the script as a subprocess against
# fixture inputs in temp directories.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Copy qw(copy);
use Cwd qw(getcwd);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(scratch_leaf $FREE_TEXT_PROBE);

my $REPO_ROOT = File::Spec->rel2abs(File::Spec->catdir($FindBin::Bin, '..'));
my $SCRIPT    = File::Spec->catfile($REPO_ROOT, '.cwf', 'scripts', 'command-helpers', 'backlog-manager');
my $LIVE_BL   = File::Spec->catfile($REPO_ROOT, 'BACKLOG.md');
my $LIVE_CL   = File::Spec->catfile($REPO_ROOT, 'CHANGELOG.md');

#==============================================================================
# Helpers — set up an isolated git repo with BACKLOG.md and CHANGELOG.md
#==============================================================================

# Creates a temp dir, initialises a git repo (so find_git_root works), and
# writes BACKLOG.md / CHANGELOG.md content. Returns the dir path.
sub make_isolated {
    my (%files) = @_;
    my $dir = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $dir) == 0 or die "git init: $?";
    for my $name (keys %files) {
        my $path = File::Spec->catfile($dir, $name);
        open(my $fh, '>:raw', $path) or die "$path: $!";
        require Encode;
        print {$fh} Encode::encode('UTF-8', $files{$name});
        close $fh;
    }
    return $dir;
}

# Run the backlog-manager script in $dir as cwd; returns ($rc, $stdout, $stderr).
sub run_bm {
    my ($dir, @args) = @_;
    my $cmd = sprintf('cd %s && %s %s 2>%s/.stderr',
        quotemeta($dir), quotemeta($SCRIPT),
        join(' ', map { _shell_quote($_) } @args), $dir);
    my $stdout = `$cmd`;
    my $rc = $? >> 8;
    my $stderr_path = File::Spec->catfile($dir, '.stderr');
    my $stderr = '';
    if (open(my $fh, '<', $stderr_path)) { local $/; $stderr = <$fh>; close $fh; }
    return ($rc, $stdout, $stderr);
}

sub _shell_quote {
    my $s = shift;
    return q{''} if $s eq '';
    return "'" . ($s =~ s/'/'\\''/gr) . "'" if $s =~ /[^A-Za-z0-9_\-=\.]/;
    return $s;
}

sub _spit {
    my ($path, $text) = @_;
    require Encode;
    open(my $fh, '>:raw', $path) or die "$path: $!";
    print {$fh} Encode::encode('UTF-8', $text);
    close $fh or die "$path: $!";
    return $path;
}

sub _slurp {
    open(my $fh, '<:encoding(UTF-8)', $_[0]) or die "$_[0]: $!";
    local $/;
    my $b = <$fh>;
    close $fh;
    return $b;
}

#==============================================================================
# Sample valid CHANGELOG (used as base for several tests)
#==============================================================================

my $VALID_CHANGELOG = <<'END';
# Changelog

All notable changes to the CWF project are documented here.

## Task 131: Add backlog-manager

### Status: Complete (2026-05-07)
### Impact: feature

### Changes
- Added backlog-manager helper

### Notable
- First feature task to use it.
END

my $VALID_BACKLOG_MIN = <<'END';
# CWF System Backlog

Future tasks for the CWF system.

## Task: Sample Active Entry

### Task-Type: chore
### Priority: Medium

This is a sample entry body.
END

#==============================================================================
# AC1 — validate live BACKLOG / CHANGELOG (smoke test)
#==============================================================================

subtest 'AC1: validate against live BACKLOG/CHANGELOG' => sub {
    plan tests => 1;
    TODO: {
        local $TODO = 'live BACKLOG/CHANGELOG migrated to heading-tree format in Task 132 Step 6';
        my $cmd = sprintf('cd %s && %s validate', quotemeta($REPO_ROOT), quotemeta($SCRIPT));
        my $out = `$cmd 2>&1`;
        my $rc = $? >> 8;
        is($rc, 0, "validate exits 0 on live files (output: $out)");
    }
};

#==============================================================================
# AC2 — validate flags malformed inputs
#==============================================================================

subtest 'AC2a: BACKLOG-002 banned priority' => sub {
    plan tests => 2;
    my $bad = $VALID_BACKLOG_MIN;
    $bad =~ s/### Priority: Medium/### Priority: Needs-Triage/;
    my $dir = make_isolated('BACKLOG.md' => $bad, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/BACKLOG-002/, 'BACKLOG-002 fired');
};

subtest 'AC2b: BACKLOG-001 missing required field' => sub {
    plan tests => 2;
    my $bad = "## Task: No Type\n\n**Priority**: Low\n";
    my $dir = make_isolated('BACKLOG.md' => $bad, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/BACKLOG-001/, 'BACKLOG-001 fired');
};

subtest 'AC2c: GLOBAL-001 BOM rejected' => sub {
    plan tests => 2;
    my $with_bom = "\xef\xbb\xbf" . $VALID_BACKLOG_MIN;
    # Note: make_isolated would re-encode; write raw bytes ourselves.
    my $dir = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $dir) == 0 or die;
    open(my $fh, '>:raw', "$dir/BACKLOG.md"); print {$fh} $with_bom; close $fh;
    open(my $cf, '>:raw', "$dir/CHANGELOG.md"); print {$cf} $VALID_CHANGELOG; close $cf;
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/GLOBAL-001/, 'GLOBAL-001 fired for BOM');
};

subtest 'AC2d: BACKLOG-004 HTML comment rejected' => sub {
    plan tests => 2;
    my $bad = $VALID_BACKLOG_MIN . qq{\n<!-- stray comment -->\n};
    my $dir = make_isolated('BACKLOG.md' => $bad, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/BACKLOG-004/, 'BACKLOG-004 fired');
};

subtest 'AC2e: BACKLOG-005 struck-through title rejected' => sub {
    plan tests => 2;
    my $bad = <<'END';
# CWF System Backlog

Intro.

## Task: ~~Old~~ ✓ COMPLETED

### Task-Type: chore
### Priority: Low

Body.
END
    my $dir = make_isolated('BACKLOG.md' => $bad, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/BACKLOG-005/, 'BACKLOG-005 fired');
};

subtest 'AC2f: #### in body now allowed (BACKLOG-006 retired in Task 132)' => sub {
    plan tests => 1;
    my $body_with_h4 = <<'END';
# CWF System Backlog

Intro.

## Task: Has Subhead

### Task-Type: chore
### Priority: Low

Body before.

#### Sub heading

Body after.
END
    my $dir = make_isolated('BACKLOG.md' => $body_with_h4, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 0, "validate exit 0; #### in body allowed (err: $err)");
};

subtest 'AC2g: CHANGELOG-003 out-of-order subsections rejected' => sub {
    plan tests => 2;
    my $bad = <<'END';
# Changelog

Intro.

## Task 1: Out of order

### Status: Complete (2026-01-01)
### Impact: chore

### Notable
- bar

### Changes
- foo
END
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $bad);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/CHANGELOG-003/, 'CHANGELOG-003 fired');
};

#==============================================================================
# AC3 — CHANGELOG accepts HTML comments (BACKLOG does not)
#==============================================================================

subtest 'AC3: CHANGELOG accepts HTML comments' => sub {
    plan tests => 1;
    my $cl = <<'END';
# Changelog

Intro.

## Task 131: Foo

### Status: Complete (2026-05-07)
### Impact: feature

### Changes
- Did stuff.

<!-- Note: implementation diverged because of X -->
END
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $cl);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 0, "exit 0 — HTML comments OK in CHANGELOG (err: $err)");
};

#==============================================================================
# CHANGELOG-005 (Task 184) — stale brand in intro warns by default, escalates
# to an error (non-zero exit) under --strict via the generic promotion.
#==============================================================================

subtest 'CHANGELOG-005: stale intro warns; --strict escalates' => sub {
    plan tests => 5;
    my $stale_cl = <<'END';
# Changelog

All notable changes to the Code Implementation Guide (CIG) project are documented in this file, organized by task.

## Task 131: Foo

### Status: Complete (2026-05-07)
### Impact: feature
END
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $stale_cl);

    # Default: warning printed, exit 0 (not fatal for a consumer).
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 0, "exit 0 — CHANGELOG-005 is a warning by default (err: $err)");
    like($err, qr/CHANGELOG-005/, 'warning names CHANGELOG-005');
    like($err, qr/WARN/, 'printed as a WARN line');

    # --strict: promoted to error, non-zero exit. --all: the fixture's missing
    # UID (BACKLOG-010) is escalated too, and would otherwise be the one shown.
    my ($rc_s, $out_s, $err_s) = run_bm($dir, 'validate', '--strict', '--all');
    is($rc_s, 1, "exit 1 — --strict escalates CHANGELOG-005 to error (err: $err_s)");
    like($err_s, qr/CHANGELOG-005/, 'strict error names CHANGELOG-005');
};

#==============================================================================
# AC4 — CHANGELOG accepts entries with omitted Duration / Changes / Notable
#==============================================================================

subtest 'AC4: CHANGELOG optional fields' => sub {
    plan tests => 1;
    my $cl = <<'END';
# Changelog

Intro.

## Task 1: Has all

### Status: Complete (2026-01-01)
### Duration: 1 day
### Impact: chore

### Changes
- foo

### Notable
- bar

## Task 2: No duration

### Status: Complete (2026-01-02)
### Impact: chore

### Changes
- foo

## Task 3: No changes section

### Status: Complete (2026-01-03)
### Impact: chore

### Notable
- bar

## Task 4: No notable section

### Status: Complete (2026-01-04)
### Impact: chore

### Changes
- foo

## Task 5: Bare metadata

### Status: Complete (2026-01-05)
### Impact: chore

## Task 6: With Retired

### Status: Complete (2026-01-06)
### Impact: feature

### Changes
- foo

### Retired Backlog Items
#### Some Retired Item

Body of the retired item.
END
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $cl);
    my ($rc, $out, $err) = run_bm($dir, 'validate');
    is($rc, 0, "exit 0 (err: $err)");
};

#==============================================================================
# AC5 — list grouped output
#==============================================================================

subtest 'AC5: list groups by priority' => sub {
    plan tests => 4;
    my $bl = <<'END';
# CWF System Backlog

Intro.

## Task: Very High Item

### Task-Type: chore
### Priority: Very High

Body.

## Task: High Item

### Task-Type: chore
### Priority: High

Body.

## Task: Medium Item

### Task-Type: chore
### Priority: Medium

Body.

## Task: Low Item

### Task-Type: chore
### Priority: Low

Body.
END
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'list');
    is($rc, 0, 'exit 0');
    like($out, qr/^## Very High \(1\)/m, 'Very High band');
    like($out, qr/^## High \(1\)/m, 'High band');
    like($out, qr/^## Medium \(1\)/m, 'Medium band');
};

#==============================================================================
# AC6 — soft cap, --all-items, stable order
#==============================================================================

subtest 'AC6a: soft cap — top band overflow shown in full' => sub {
    plan tests => 2;
    my $bl = "# CWF System Backlog\n\nIntro.\n\n";
    for my $i (1 .. 25) {
        $bl .= "## Task: High Item $i\n\n### Task-Type: chore\n### Priority: High\n\nBody.\n\n";
    }
    for my $i (1 .. 5) {
        $bl .= "## Task: Med Item $i\n\n### Task-Type: chore\n### Priority: Medium\n\nBody.\n";
        $bl .= "\n" if $i < 5;
    }
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'list');
    is($rc, 0, 'exit 0');
    my @high = ($out =~ /High Item \d+/g);
    is(scalar @high, 25, 'all 25 High items shown (soft cap, do not split)');
};

subtest 'AC6b: --all-items shows everything' => sub {
    plan tests => 2;
    my $bl = "# CWF System Backlog\n\nIntro.\n\n";
    for my $i (1 .. 25) {
        $bl .= "## Task: High Item $i\n\n### Task-Type: chore\n### Priority: High\n\nBody.\n\n";
    }
    for my $i (1 .. 5) {
        $bl .= "## Task: Med Item $i\n\n### Task-Type: chore\n### Priority: Medium\n\nBody.\n";
        $bl .= "\n" if $i < 5;
    }
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'list', '--all-items');
    is($rc, 0, 'exit 0');
    my @all = ($out =~ /Item \d+/g);
    is(scalar @all, 30, 'all 30 items shown');
};

#==============================================================================
# AC7 / AC8 — add
#==============================================================================

subtest 'AC7: add valid entry' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low',
        '--task-type=chore',
        '--title=Test Add',
        '--body=Hello world',
    );
    is($rc, 0, "add exit 0 (err: $err)");
    my ($rc2, undef, $err2) = run_bm($dir, 'validate');
    is($rc2, 0, "validate after add (err: $err2)");
};

subtest 'AC8a: add rejects banned priority' => sub {
    plan tests => 1;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Needs-Triage', '--task-type=chore', '--title=X', '--body=Y',
    );
    is($rc, 1, 'rejected with exit 1');
};

subtest 'AC8b: add allows body containing --- (heading-tree format has no separator semantics)' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=Body With Hr', "--body=line1\n---\nline2",
    );
    is($rc, 0, "add exit 0 (err: $err)");
    my ($rc2, undef, $err2) = run_bm($dir, 'validate');
    is($rc2, 0, "validate after add (err: $err2)");
};

subtest 'AC8c: add allows body containing #### (BACKLOG-006 retired in Task 132)' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=Body With H4', "--body=before\n#### Subhead\nafter",
    );
    is($rc, 0, "add exit 0 (err: $err)");
    my ($rc2, undef, $err2) = run_bm($dir, 'validate');
    is($rc2, 0, "validate after add (err: $err2)");
};

# Task 140 let --body-file read any readable file; Task 299 reverses that (OD2):
# what is read lands in a committed artefact, so only the CwF scratch directory
# is a source.
subtest 'TC-B6 (Task 140 reversed): --body-file outside scratch is refused' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    scratch_leaf($dir);
    my $body_path = File::Spec->catfile(tempdir(CLEANUP => 1), 'body.md');
    _spit($body_path, "Smoke 140 body\n");
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=Smoke140', "--body-file=$body_path");
    is($rc, 2, 'exit 2 (path)');
    like($err, qr/--body-file: .*not under the CwF scratch directory/, 'says why');
    unlike(_slurp("$dir/BACKLOG.md"), qr/Smoke 140 body/, 'nothing written');
};

subtest 'TC-B6: --body-file under scratch is accepted and removed' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $body_path = _spit(scratch_leaf($dir) . '/body.txt', "Smoke 140 body\n");
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=Smoke140', "--body-file=$body_path");
    is($rc, 0, "add exit 0 (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/Smoke 140 body/, 'body content reached BACKLOG.md');
    ok(!-e $body_path, 'the file was removed');
};

subtest 'Task140-neg: add rejects a missing or empty --body-file' => sub {
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $leaf = scratch_leaf($dir);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=NoFile', "--body-file=$leaf/nope.txt");
    isnt($rc, 0, 'missing: non-zero exit');
    like($err, qr/no such file/, 'missing: says so');
    ($rc, $out, $err) = run_bm($dir, 'add',
        '--priority=Low', '--task-type=chore', '--title=Empty', '--body-file=');
    isnt($rc, 0, 'empty value: non-zero exit');
    like($err, qr/no path given/, 'empty value: says so');
};

#==============================================================================
# AC9 — modify byte-preservation of unspecified fields
#==============================================================================

subtest 'AC9: modify priority preserves Status field byte-for-byte' => sub {
    plan tests => 3;
    my $bl = <<'END';
# CWF System Backlog

Intro.

## Task: Test Mod

### Task-Type: chore
### Priority: Medium
### Status: Backlog

Body content here.
END
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'modify', '--id=test-mod', '--priority=Low');
    is($rc, 0, "modify exit 0 (err: $err)");
    my $content = _slurp("$dir/BACKLOG.md");
    like($content, qr/^### Priority: Low$/m, 'priority changed to Low');
    like($content, qr/^### Status: Backlog$/m, 'Status preserved');
};

#==============================================================================
# AC10 — slug collision
#==============================================================================

subtest 'AC10: ambiguous slug rejected' => sub {
    plan tests => 2;
    my $bl = <<'END';
# CWF System Backlog

Intro.

## Task: Same Slug

### Task-Type: chore
### Priority: Low

Body.

## Task: Same  Slug

### Task-Type: chore
### Priority: Low

Body.
END
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'modify', '--id=same-slug', '--priority=Medium');
    is($rc, 1, 'exit 1');
    like($err, qr/ambiguous/, 'error mentions ambiguity');
};

#==============================================================================
# AC11 — delete safety
#==============================================================================

subtest 'AC11a: delete without --confirm refused' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'delete', '--id=sample-active-entry');
    is($rc, 1, 'exit 1');
    like($err, qr/--confirm/, 'mentions --confirm');
};

subtest 'AC11b: delete with --confirm succeeds' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'delete', '--id=sample-active-entry', '--confirm');
    is($rc, 0, "delete exit 0 (err: $err)");
    my $content = _slurp("$dir/BACKLOG.md");
    unlike($content, qr/Sample Active Entry/, 'entry removed');
};

#==============================================================================
# AC12 — retire moves entry into Retired Backlog Items subsection
#==============================================================================

subtest 'AC12: retire moves entry to CHANGELOG Retired Backlog Items' => sub {
    plan tests => 6;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'retire',
        '--id=sample-active-entry',
        '--task=131',
    );
    is($rc, 0, "retire exit 0 (err: $err)");
    my $bl_after = _slurp("$dir/BACKLOG.md");
    my $cl_after = _slurp("$dir/CHANGELOG.md");

    # BACKLOG: entry deleted, no marker tombstone, no <!-- comment
    unlike($bl_after, qr/^## Task: Sample Active Entry/m, 'BACKLOG entry deleted');
    unlike($bl_after, qr/<!--/, 'no marker comment in BACKLOG');

    # CHANGELOG: subsection added under Task 131 with the entry block
    like($cl_after, qr/^### Retired Backlog Items$/m, 'Retired subsection created');
    like($cl_after, qr/^#### Sample Active Entry$/m, 'block heading present');

    # Subsequent validate passes
    my ($rcv, undef, $errv) = run_bm($dir, 'validate');
    is($rcv, 0, "validate after retire (err: $errv)");
};

#==============================================================================
# AC13 — retire --note handling
#==============================================================================

subtest 'AC13a: retire --note rendered as HTML comment' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'retire',
        '--id=sample-active-entry', '--task=131',
        '--note=implementation diverged because X',
    );
    is($rc, 0, "retire exit 0 (err: $err)");
    my $cl_after = _slurp("$dir/CHANGELOG.md");
    like($cl_after, qr/<!-- Note: implementation diverged because X -->/,
        'note rendered as HTML comment');
};

subtest 'AC13b: retire --note rejects forbidden content' => sub {
    plan tests => 4;
    for my $bad (
        ['empty',     ''],
        ['embeds-->', 'has --> arrow'],
        ['newline',   "line1\nline2"],
        ['BOM-like',  "\xEF\xBB\xBFnope"],
    ) {
        my ($label, $note) = @$bad;
        my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
        my ($rc, $out, $err) = run_bm($dir, 'retire',
            '--id=sample-active-entry', '--task=131', "--note=$note",
        );
        is($rc, 1, "$label rejected with exit 1");
    }
};

#==============================================================================
# AC14 — retire missing CHANGELOG entry
#==============================================================================

subtest 'AC14: retire bootstrap path refuses + no-write when no task dir matches' => sub {
    # Task 147 replaces the old "no CHANGELOG entry → die" contract with a
    # bootstrap path that derives the entry from
    # `implementation-guide/N-<type>-<slug>/`. When that directory does not
    # exist, retire MUST refuse and write nothing — same no-write invariant as
    # the original AC14 contract.
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    # Provide a minimal cwf-project.json; leave implementation-guide/ empty so
    # the lookup finds no match.
    mkdir "$dir/implementation-guide" or die "mkdir: $!";
    open(my $fh, '>', "$dir/implementation-guide/cwf-project.json") or die "open: $!";
    print $fh '{"supported-task-types":["feature","bugfix","hotfix","chore","discovery"]}';
    close $fh;

    my $bl_before = _slurp("$dir/BACKLOG.md");
    my $cl_before = _slurp("$dir/CHANGELOG.md");

    my ($rc, $out, $err) = run_bm($dir, 'retire',
        '--id=sample-active-entry', '--task=999',  # no Task 999 in CHANGELOG
    );
    is($rc, 1, 'exit 1');
    like($err, qr/cannot bootstrap CHANGELOG entry for Task 999.*no directory matching/,
        'error names the bootstrap failure');

    # Both files unchanged
    is(_slurp("$dir/BACKLOG.md"), $bl_before, 'BACKLOG unchanged');
    is(_slurp("$dir/CHANGELOG.md"), $cl_before, 'CHANGELOG unchanged');
};

#==============================================================================
# AC15 — retire idempotency + crash-state recovery
#==============================================================================

subtest 'AC15a: retire is idempotent (re-run on already-retired entry)' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc1, undef, $err1) = run_bm($dir, 'retire',
        '--id=sample-active-entry', '--task=131',
    );
    is($rc1, 0, "first retire exit 0 (err: $err1)");

    # Second run: no active entry by that slug — INFO message, exit 0
    my ($rc2, undef, $err2) = run_bm($dir, 'retire',
        '--id=sample-active-entry', '--task=131',
    );
    is($rc2, 0, "second retire (no-op) exit 0 (err: $err2)");
};

subtest 'AC15b: crash recovery — block deduped, BACKLOG completed' => sub {
    plan tests => 4;
    # Pre-stage: BACKLOG still has the entry; CHANGELOG already has a
    # `### Retired Backlog Items` subsection with `#### Sample Active Entry`.
    my $cl_pre = <<'END';
# Changelog

Intro.

## Task 131: Foo

### Status: Complete (2026-05-07)
### Impact: feature

### Changes
- A.

### Retired Backlog Items
#### Sample Active Entry

This is a sample entry body.
END
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $cl_pre);

    my $cl_mtime_before = (stat("$dir/CHANGELOG.md"))[9];
    sleep(1);

    my ($rc, $out, $err) = run_bm($dir, 'retire',
        '--id=sample-active-entry', '--task=131',
    );
    is($rc, 0, "retire exit 0 (err: $err)");

    my $bl_after = _slurp("$dir/BACKLOG.md");
    unlike($bl_after, qr/^## Task: Sample Active Entry/m, 'BACKLOG entry now removed');

    # CHANGELOG mtime unchanged (dedup detected the existing block)
    my $cl_mtime_after = (stat("$dir/CHANGELOG.md"))[9];
    is($cl_mtime_after, $cl_mtime_before, 'CHANGELOG mtime unchanged (deduped)');

    # No duplicate block (only one #### Sample Active Entry under Retired)
    my $cl_after = _slurp("$dir/CHANGELOG.md");
    my @hits = ($cl_after =~ /^#### Sample Active Entry$/mg);
    is(scalar @hits, 1, 'no duplicate block in CHANGELOG');
};

#==============================================================================
# AC16 — help and missing-arg behaviour
#==============================================================================

subtest 'AC16a: no args → exit 1' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir);
    is($rc, 1, 'exit 1');
    like($err, qr/missing subcommand/, 'mentions missing subcommand');
};

subtest 'AC16b: --help' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, '--help');
    is($rc, 0, 'exit 0');
    like($out, qr/Subcommands:/, 'top-level usage');
};

subtest 'AC16c: subcommand --help' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add', '--help');
    is($rc, 0, 'exit 0');
    like($out, qr/--task-type/, 'subcommand usage shown');
};

subtest 'AC16d: missing required flag → no help printed' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add', '--priority=Low');
    is($rc, 1, 'exit 1');
    unlike($err, qr/Subcommands:/, 'top-level help not printed on missing arg');
};

#==============================================================================
# AC17 — round-trip integration (add → modify → validate → retire)
#==============================================================================

subtest 'AC17: chain add → modify → validate → retire' => sub {
    plan tests => 6;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);

    my ($rc, undef, $err) = run_bm($dir, 'add',
        '--priority=Medium', '--task-type=chore',
        '--title=Chain Test', '--body=hello',
    );
    is($rc, 0, "step 1 add (err: $err)");

    ($rc, undef, $err) = run_bm($dir, 'validate');
    is($rc, 0, "validate after add (err: $err)");

    ($rc, undef, $err) = run_bm($dir, 'modify', '--id=chain-test', '--priority=Low');
    is($rc, 0, "step 2 modify (err: $err)");

    ($rc, undef, $err) = run_bm($dir, 'validate');
    is($rc, 0, "validate after modify (err: $err)");

    ($rc, undef, $err) = run_bm($dir, 'retire',
        '--id=chain-test', '--task=131',
    );
    is($rc, 0, "step 3 retire (err: $err)");

    ($rc, undef, $err) = run_bm($dir, 'validate');
    is($rc, 0, "validate after retire (err: $err)");
};

#==============================================================================
# AC18 — `normalise` subcommand: convert legacy Task-131 format to heading-tree
#==============================================================================

# Legacy-format BACKLOG (mirrors the Task-131 shape pre-migration).
my $LEGACY_BACKLOG = <<'END';
# CWF System Backlog

Future tasks for the CWF system.

---

## Task: Sample Legacy Entry

**Task-Type**: chore
**Priority**: Medium

This is a legacy-format entry body.

**Identified in**: Task 131 retrospective

---

## Task: Second Legacy Entry

**Task-Type**: feature
**Priority**: High

Second body content.
END

# Legacy-format CHANGELOG fixture (Task-131 shape: bold-paragraph metadata
# at entry top, subsection bodies preserved).
my $LEGACY_CHANGELOG = <<'END';
# Changelog

History.

## Task 131: Add backlog-manager

**Status**: Complete (2026-05-07)
**Impact**: feature

### Changes
- Added backlog-manager helper

### Notable
- First feature task to use it.
END

subtest 'AC18a: normalise --dry-run on legacy fixture reports change, writes nothing' => sub {
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $LEGACY_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my $bl_before = _slurp("$dir/BACKLOG.md");
    my $cl_before = _slurp("$dir/CHANGELOG.md");
    my ($rc, $out, $err) = run_bm($dir, 'normalise', '--dry-run');
    is($rc, 0, "dry-run exit 0 (err: $err)");
    like($err, qr/would normalise/, 'reports planned change');
    is(_slurp("$dir/BACKLOG.md"), $bl_before, 'BACKLOG unchanged on dry-run');
    is(_slurp("$dir/CHANGELOG.md"), $cl_before, 'CHANGELOG unchanged on dry-run');
};

subtest 'AC18b: normalise migrates legacy fixture; subsequent validate clean' => sub {
    plan tests => 5;
    my $dir = make_isolated('BACKLOG.md' => $LEGACY_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "normalise exit 0 (err: $err)");
    my $bl_after = _slurp("$dir/BACKLOG.md");
    my $cl_after = _slurp("$dir/CHANGELOG.md");
    unlike($bl_after, qr/^---$/m, 'no `---` separators in BACKLOG');
    unlike($bl_after, qr/^\*\*Task-Type\*\*:/m, 'no `**Task-Type**:` paragraph metadata in BACKLOG');
    like($bl_after, qr/^### Task-Type: chore$/m, '### Task-Type: chore present');
    my ($rc2, undef, $err2) = run_bm($dir, 'validate');
    is($rc2, 0, "validate exit 0 (err: $err2)");
};

subtest 'AC18c: normalise on canonical fixture is no-op (byte-identical)' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $LEGACY_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    # First pass: migrate.
    my ($rc, $out, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "first normalise (err: $err)");
    my $bl_canon = _slurp("$dir/BACKLOG.md");
    my $cl_canon = _slurp("$dir/CHANGELOG.md");
    # Second pass: idempotent.
    my ($rc2, $out2, $err2) = run_bm($dir, 'normalise');
    is($rc2, 0, "second normalise (err: $err2)");
    is(_slurp("$dir/BACKLOG.md") . "|" . _slurp("$dir/CHANGELOG.md"),
       $bl_canon . "|" . $cl_canon,
       'second normalise byte-identical');
};

# Legacy-format BACKLOG with HARD-WRAPPED field values (Task 208 regression).
# Each entry exercises one fold terminator (KD2): next field, blank+prose, `---`,
# end-of-file; plus the seed-empty edge (value begins on the next line).
my $WRAPPED_BACKLOG = <<'END';
# CWF System Backlog

Future tasks for the CWF system.

---

## Task: Wrapped Scope Entry

**Task-Type**: chore
**Priority**: High
**Scope**: This scope value spans
multiple physical lines because it
was hard-wrapped by the author.
**Notes**:
  value starts on the next line
  and continues here

Body prose for this entry.

---

## Task: Rationale Entry

**Task-Type**: feature
**Priority**: Medium
**Rationale**: We need this because
the rationale wraps across lines.

Genuine body prose that must survive intact.

---

## Task: Separator Entry

**Task-Type**: chore
**Priority**: Low
**Detail**: This detail wraps
right up to the separator.
---

## Task: EOF Entry

**Task-Type**: chore
**Priority**: Low
**Final**: This final value wraps
across two lines at the very end.
END

subtest 'AC18d (TC-1..TC-5): normalise folds hard-wrapped legacy field continuations' => sub {
    plan tests => 14;
    my $dir = make_isolated('BACKLOG.md' => $WRAPPED_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "normalise exit 0 (err: $err)");
    my $bl = _slurp("$dir/BACKLOG.md");
    my ($rcv, undef, $errv) = run_bm($dir, 'validate');
    is($rcv, 0, "validate exit 0 (err: $errv)");

    # TC-1: wrap terminated by next field.
    like($bl, qr/^### Scope: This scope value spans multiple physical lines because it was hard-wrapped by the author\.$/m,
        'TC-1: Scope value folded into one heading');
    like($bl, qr/^### Priority: High$/m, 'TC-1: following field intact');
    unlike($bl, qr/^multiple physical lines/m, 'TC-1: no stranded Scope continuation in body');

    # TC-5: seed-empty field (value begins on next line) — single space, no double.
    like($bl, qr/^### Notes: value starts on the next line and continues here$/m,
        'TC-5: seed-empty value folded with single space');
    unlike($bl, qr/### Notes:  /, 'TC-5: no double space after colon');

    # TC-2: wrap terminated by blank line then genuine body prose.
    like($bl, qr/^### Rationale: We need this because the rationale wraps across lines\.$/m,
        'TC-2: Rationale folded into one heading');
    like($bl, qr/^Genuine body prose that must survive intact\.$/m, 'TC-2: body prose survives');
    unlike($bl, qr/^the rationale wraps across lines/m, 'TC-2: no stranded Rationale continuation');

    # TC-3: wrap terminated by `---` separator.
    like($bl, qr/^### Detail: This detail wraps right up to the separator\.$/m,
        'TC-3: Detail folded up to separator');
    unlike($bl, qr/^---$/m, 'TC-3: separators dropped');

    # TC-4: wrap terminated by end-of-file.
    like($bl, qr/^### Final: This final value wraps across two lines at the very end\.$/m,
        'TC-4: final-entry value folded to EOF');

    # Global: no continuation fragment stranded as body anywhere.
    unlike($bl, qr/^was hard-wrapped by the author/m, 'no stranded continuation prose');
};

subtest 'AC18e (TC-6): wrapped-field normalise is idempotent (byte-identical)' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $WRAPPED_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my ($rc, undef, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "first normalise (err: $err)");
    my $canon = _slurp("$dir/BACKLOG.md") . "|" . _slurp("$dir/CHANGELOG.md");
    my ($rc2, undef, $err2) = run_bm($dir, 'normalise');
    is($rc2, 0, "second normalise (err: $err2)");
    is(_slurp("$dir/BACKLOG.md") . "|" . _slurp("$dir/CHANGELOG.md"), $canon,
        'second normalise byte-identical (fold is a fixed point)');
};

subtest 'AC18f (TC-7): single-line legacy fields unaffected by the fold' => sub {
    plan tests => 6;
    my $dir = make_isolated('BACKLOG.md' => $LEGACY_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my ($rc, undef, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "normalise exit 0 (err: $err)");
    my $bl = _slurp("$dir/BACKLOG.md");
    like($bl, qr/^### Task-Type: chore$/m, 'single-line Task-Type promoted unchanged');
    like($bl, qr/^### Priority: Medium$/m, 'single-line Priority promoted unchanged');
    like($bl, qr/^This is a legacy-format entry body\.$/m, 'body prose preserved');
    like($bl, qr/^### Identified in: Task 131 retrospective$/m, 'mid-body field hoisted (pre-existing behaviour)');
    unlike($bl, qr/^\*\*[A-Z]/m, 'no `**Field**:` paragraph metadata remains');
};

#==============================================================================
# Task 190 — BACKLOG-000 mutation gate: refuse to mutate a structurally foreign
# BACKLOG.md (heading/list-structured, zero recognised entries), byte-unchanged.
#==============================================================================

# Foreign-format backlog: sprint headings + flat lists, no `## Task:`/`## Bug:`.
my $FOREIGN_BACKLOG = <<'END';
# Project Backlog

## Sprint 1
- Build login
- Build logout

## Sprint 2
- Polish UI
END

subtest 'TC-11: add refuses on foreign BACKLOG, byte-unchanged' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $FOREIGN_BACKLOG, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $before = _slurp("$dir/BACKLOG.md");
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--title=New thing', '--task-type=chore', '--priority=Low', '--body=x');
    is($rc, 1, "add exits 1 on foreign (err: $err)");
    like($err, qr/preamble contains an unmanaged/, 'refusal names the structural problem');
    is(_slurp("$dir/BACKLOG.md"), $before, 'BACKLOG byte-unchanged');
};

subtest 'TC-12: modify and delete refuse on foreign BACKLOG, byte-unchanged' => sub {
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $FOREIGN_BACKLOG, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $before = _slurp("$dir/BACKLOG.md");
    my ($rc, undef, $err) = run_bm($dir, 'modify', '--id=anything', '--priority=Low');
    is($rc, 1, "modify exits 1 on foreign (err: $err)");
    is(_slurp("$dir/BACKLOG.md"), $before, 'BACKLOG byte-unchanged after modify');
    my ($rc2, undef, $err2) = run_bm($dir, 'delete', '--id=anything', '--confirm');
    is($rc2, 1, "delete exits 1 on foreign (err: $err2)");
    is(_slurp("$dir/BACKLOG.md"), $before, 'BACKLOG byte-unchanged after delete');
};

subtest 'TC-13: retire aborts on foreign BACKLOG, BOTH files byte-unchanged' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $FOREIGN_BACKLOG, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $bl_before = _slurp("$dir/BACKLOG.md");
    my $cl_before = _slurp("$dir/CHANGELOG.md");
    my ($rc, undef, $err) = run_bm($dir, 'retire', '--id=anything', '--task=131');
    is($rc, 1, "retire exits 1 on foreign (err: $err)");
    is(_slurp("$dir/BACKLOG.md"), $bl_before, 'BACKLOG byte-unchanged');
    is(_slurp("$dir/CHANGELOG.md"), $cl_before, 'CHANGELOG byte-unchanged (gate precedes bootstrap)');
};

subtest 'TC-14: add succeeds on conformant BACKLOG (gate does not over-refuse)' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'add',
        '--title=Brand new entry', '--task-type=chore', '--priority=Low', '--body=x');
    is($rc, 0, "add exits 0 on conformant (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/^## Task: Brand new entry$/m, 'entry appended');
};

subtest 'TC-15: normalise on heading-bearing legacy stays BACKLOG-000-clean (5th touchpoint)' => sub {
    plan tests => 2;
    # _normalise_one re-runs validate_backlog_tree (now incl. BACKLOG-000) as its
    # post-canonicalisation gate. A heading-bearing legacy file parses to real
    # entries, so BACKLOG-000 is silent and normalise still succeeds. KD4.
    my $dir = make_isolated('BACKLOG.md' => $LEGACY_BACKLOG, 'CHANGELOG.md' => $LEGACY_CHANGELOG);
    my ($rc, $out, $err) = run_bm($dir, 'normalise');
    is($rc, 0, "normalise exit 0 on legacy (err: $err)");
    my ($rc2, undef, $err2) = run_bm($dir, 'validate');
    is($rc2, 0, "post-normalise validate clean — no BACKLOG-000 (err: $err2)");
};

#==============================================================================
# Task 275.3 — the writers on the one heading rule (c- D12, D13, D15)
#==============================================================================

my $STRAY_BACKLOG = $VALID_BACKLOG_MIN . "\n## A stray section\n\nprose no entry owns\n";
my $STRAY_CHANGELOG = $VALID_CHANGELOG . "\n## A stray section\n\nprose no entry owns\n";

subtest '275.3: every writer refuses a file with a stray heading, and writes nothing' => sub {
    my @cases = (
        [ 'add',    [ 'add', '--title=New', '--task-type=chore', '--priority=Low', '--body=x' ] ],
        [ 'modify', [ 'modify', '--id=sample-active-entry', '--priority=Low' ] ],
        [ 'delete', [ 'delete', '--id=sample-active-entry', '--confirm' ] ],
        [ 'retire', [ 'retire', '--id=sample-active-entry', '--task=131' ] ],
    );
    plan tests => 3 * @cases + 3;
    for my $c (@cases) {
        my ($name, $args) = @$c;
        my $dir = make_isolated('BACKLOG.md' => $STRAY_BACKLOG, 'CHANGELOG.md' => $VALID_CHANGELOG);
        my ($bl, $cl) = (_slurp("$dir/BACKLOG.md"), _slurp("$dir/CHANGELOG.md"));
        my ($rc, undef, $err) = run_bm($dir, @$args);
        is($rc, 1, "$name exits 1");
        like($err, qr/BACKLOG-008/, "$name names the rule");
        ok(_slurp("$dir/BACKLOG.md") eq $bl && _slurp("$dir/CHANGELOG.md") eq $cl,
           "$name leaves both files byte-unchanged");
    }

    # retire asserts the CHANGELOG too, before its first write.
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $STRAY_CHANGELOG);
    my ($bl, $cl) = (_slurp("$dir/BACKLOG.md"), _slurp("$dir/CHANGELOG.md"));
    my ($rc, undef, $err) = run_bm($dir, 'retire', '--id=sample-active-entry', '--task=131');
    is($rc, 1, 'retire exits 1 on a stray in CHANGELOG');
    like($err, qr/CHANGELOG-006/, 'naming the rule');
    ok(_slurp("$dir/BACKLOG.md") eq $bl && _slurp("$dir/CHANGELOG.md") eq $cl,
       'and both files are byte-unchanged');
};

subtest '275.3: add refuses a body that would parse as a stray heading' => sub {
    plan tests => 2;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $before = _slurp("$dir/BACKLOG.md");
    my ($rc) = run_bm($dir, 'add', '--title=New', '--task-type=chore', '--priority=Low',
                      "--body=first line\n\n## Not an entry\n\nmore");
    is($rc, 1, 'exit 1');
    is(_slurp("$dir/BACKLOG.md"), $before, 'BACKLOG byte-unchanged');
};

subtest '275.3 D15: retiring an entry with subsections keeps Retired Backlog Items whole' => sub {
    plan tests => 5;
    my $bl = $VALID_BACKLOG_MIN
           . "\n### Background\nwhy\n\n#### Detail four\n\ntext\n"
           . "\n### Options\n##### Detail five\n\nmore\n";
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, undef, $err) = run_bm($dir, 'retire', '--id=sample-active-entry', '--task=131');
    is($rc, 0, "retire exit 0 (err: $err)");

    require CWF::Backlog;
    my ($tree, $errs) = CWF::Backlog::parse_changelog_tree("$dir/CHANGELOG.md");
    my ($e) = map { $_->[0] } CWF::Backlog::find_changelog_entry_by_task_num($tree, '131');
    is_deeply([ map { $_->{name} } @{$e->{subsections}} ],
              ['Changes', 'Notable', 'Retired Backlog Items'],
              'the CHANGELOG entry gains no subsection');
    my ($retired) = grep { $_->{name} eq 'Retired Backlog Items' } @{$e->{subsections}};
    my $text = join '', @{$retired->{body_raw}};
    # Task 301 D3: a body `####` is demoted, or it would read as a block of its own.
    like($text, qr/^##### Background\n.*^##### Detail four\n.*^##### Options\n.*^##### Detail five\n/ms,
         'the retired block holds every subsection and its body headings')
        or diag($text);
    is_deeply([ map { $_->{rule} } @$errs ], [], 'with no parse error');
    my ($rcv, undef, $errv) = run_bm($dir, 'validate');
    is($rcv, 0, "and validate passes (err: $errv)");
};

#==============================================================================
# Task 299 — free text by file, and the canonical-form rule (GLOBAL-003)
#==============================================================================

my $PROBE = $FREE_TEXT_PROBE;
my ($PROBE1) = split /\n/, $PROBE;

my $SECOND = "\n## Task: Second\n\n### Task-Type: chore\n### Priority: Low\n\nSecond body.\n";
# A blank line after a subsection heading: line 13 should be `why`.
my $NONCANON = $VALID_BACKLOG_MIN . "\n### Background\n\nwhy\n" . $SECOND;

sub bm_ok { my ($dir, @a) = @_; my ($rc, undef, $err) = run_bm($dir, @a); return ($rc, $err) }

# A BACKLOG fixture as it reads after the Task 301 backfill: each entry gets its
# UID first in its metadata, so a layout test sees only layout.
sub with_uids {
    my ($text) = @_;
    require CWF::Backlog;
    my %taken;
    $text =~ s{^(## (?:Task|Bug): (.+)\n\n)}
              {$1 . '### UID: ' . CWF::Backlog::mint_uid($2, \%taken) . "\n"}gme;
    return $text;
}

subtest 'TC-B1: add --<key>-file forms store the text literally' => sub {
    plan tests => 6;
    my $dir  = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $leaf = scratch_leaf($dir);
    my @f = (_spit("$leaf/title.txt", "$PROBE1\n"), _spit("$leaf/body.txt", $PROBE),
             _spit("$leaf/status.txt", "$PROBE1\n"), _spit("$leaf/ii.txt", "$PROBE1\n"));
    my ($rc, $err) = bm_ok($dir, 'add', '--task-type=chore', '--priority=Low',
        "--title-file=$f[0]", "--body-file=$f[1]", "--status-file=$f[2]", "--identified-in-file=$f[3]");
    is($rc, 0, "exit 0 (err: $err)");
    require CWF::Backlog;
    my ($tree) = CWF::Backlog::parse_backlog_tree("$dir/BACKLOG.md");
    my $e = $tree->{entries}[-1];
    is($e->{title}, $PROBE1, 'title literal');
    is(CWF::Backlog::metadata_get($e, 'Status'), $PROBE1, 'status literal');
    is(CWF::Backlog::metadata_get($e, 'Identified in'), $PROBE1, 'identified-in literal');
    is(join('', @{$e->{body_raw}}), $PROBE, 'body literal');
    ok(!grep({ -e } @f), 'every file removed');
};

subtest 'TC-B2..B5: the --<key>-file option grammar' => sub {
    plan tests => 8;
    my $dir  = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $f    = _spit(scratch_leaf($dir) . '/t.txt', "x\n");
    my ($rc, $err) = bm_ok($dir, 'add', "--titel-file=$f");
    is($rc, 1, 'unknown key refused');
    like($err, qr/add does not take --titel-file/, 'naming it');
    ($rc, $err) = bm_ok($dir, 'add', '--title=x', "--title-file=$f");
    is($rc, 1, 'both forms refused');
    like($err, qr/give --title or --title-file, not both/, 'saying so');
    ($rc, $err) = bm_ok($dir, 'delete', '--id=x', '--confirm', "--body-file=$f");
    is($rc, 1, 'a key the subcommand does not take is refused');
    like($err, qr/delete does not take --body-file/, 'naming it');
    my ($hrc, $out) = run_bm($dir, 'add', '--help', '--note-file=/nonexistent');
    is($hrc, 0, '--help reads no file');
    like($out, qr/--title-file=PATH/, 'and prints usage');
};

subtest 'exit codes: content is 1, location is 2, quoted text never decides' => sub {
    plan tests => 4;
    my $dir  = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $leaf = scratch_leaf($dir);
    my ($rc) = bm_ok($dir, 'add', '--task-type=chore', '--priority=Low', '--body=b',
                     '--title-file=' . _spit("$leaf/t.txt", "a\nb\n"));
    is($rc, 1, 'a two-line title file is an argument error');
    ($rc) = bm_ok($dir, 'add', '--task-type=chore', '--priority=Low', '--body=b',
                  "--title-file=$leaf/absent.txt");
    is($rc, 2, 'a missing file is a path error');
    (my $bl = $NONCANON) =~ s/^why$/see path: here/m;
    $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $err;
    ($rc, $err) = bm_ok($dir, 'modify', '--id=second', '--priority=High');
    like($err, qr/GLOBAL-003.*path: here/, 'the refusal quotes the line');
    is($rc, 1, 'and still exits 1');
};

subtest 'TC-B7 (FR5): a body with a ### subsection is accepted and canonical' => sub {
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'add', '--title=Subs', '--task-type=chore', '--priority=Low',
        "--body=Intro line.\n\n### Sub one\n\nText under sub one.\n");
    is($rc, 0, "exit 0 (err: $err)");
    require CWF::Backlog;
    my ($tree) = CWF::Backlog::parse_backlog_tree("$dir/BACKLOG.md");
    my ($sub) = @{ $tree->{entries}[-1]{subsections} };
    is($sub->{name}, 'Sub one', 'subsection stored');
    is(join('', @{$sub->{body_raw}}), "Text under sub one.\n", 'with its text');
    ok(!CWF::Backlog::canonical_diff($tree), 'the file is canonical (the live round-trip holds)');
};

subtest 'TC-B8 (D7): add refuses what would not read back, naming where' => sub {
    my $dir  = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $leaf = scratch_leaf($dir);
    my $before = _slurp("$dir/BACKLOG.md");
    my @base = ('add', '--title=T', '--task-type=chore', '--priority=Low');
    for my $case (
        ['## heading in body', ["--body=first\n\n## Heading\n\nmore"], qr/body line 3: \[BACKLOG-008\]/],
        ['body opens metadata-shaped', ["--body=### Key: v\n\ntext"], qr/body line 1 would be read as metadata/],
        ['status with outer space', ['--body=b', '--status-file=' . _spit("$leaf/s.txt", "x \n")],
            qr/--status would be stored as 'x'/],
        # Task 301: the inline form is held to the file form's control-character rule.
        ['CRLF inline body', ["--body=a\r\nb"], qr/--body must hold no control characters other than tab and newline/],
    ) {
        my ($label, $args, $re) = @$case;
        my ($rc, $err) = bm_ok($dir, @base, @$args);
        is($rc, 1, "$label: refused");
        like($err, $re, "$label: names where");
        is(_slurp("$dir/BACKLOG.md"), $before, "$label: file unchanged");
    }
    done_testing();
};

subtest 'TC-B9 (FR6): validate reports GLOBAL-003 at the line, with the repair' => sub {
    plan tests => 4;
    my $dir = make_isolated('BACKLOG.md' => $NONCANON, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'validate');
    is($rc, 1, 'exit 1');
    like($err, qr/BACKLOG\.md:13 \[GLOBAL-003\] .*expected 'why', found ''.*backlog-manager normalise/,
         'line, expected and found, and normalise');
    $dir = make_isolated('BACKLOG.md' => with_uids($VALID_BACKLOG_MIN . $SECOND),
                         'CHANGELOG.md' => $VALID_CHANGELOG);
    ($rc, $err) = bm_ok($dir, 'validate');
    is($rc, 0, 'a canonical file passes');
    is($err, '', 'silently');
};

subtest 'TC-B10 (FR7): normalise repairs it and touches no other entry' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => with_uids($NONCANON), 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 0, "exit 0 (err: $err)");
    ($rc, $err) = bm_ok($dir, 'validate');
    is($rc, 0, "validate now silent (err: $err)");
    my $second = with_uids($SECOND);
    like(_slurp("$dir/BACKLOG.md"), qr/\Q$second\E\z/, 'the other entry is byte-identical');
};

subtest 'TC-B11: when normalise could not run, the message gives the edit' => sub {
    plan tests => 2;
    (my $bl = $NONCANON) =~ s/^### Priority: Medium\n//m;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'validate', '--all');
    like($err, qr/\[GLOBAL-003\] .*edit line 12 to match/, 'edit line N');
    unlike($err, qr/\[GLOBAL-003\] .*normalise/, 'not normalise');
};

subtest 'TC-B12: a parse error gates GLOBAL-003' => sub {
    plan tests => 3;
    (my $crlf = $NONCANON) =~ s/\n/\r\n/g;
    my $dir = make_isolated('BACKLOG.md' => $crlf, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'validate', '--all');
    like($err, qr/GLOBAL-001/, 'GLOBAL-001 reported');
    unlike($err, qr/GLOBAL-003/, 'GLOBAL-003 not');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=second', '--priority=High');
    like($err, qr/GLOBAL-001/, 'a mutator names GLOBAL-001');
};

subtest 'TC-B13 (FR9): mutators refuse a non-canonical file' => sub {
    plan tests => 6;
    my $dir = make_isolated('BACKLOG.md' => $NONCANON, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $before = _slurp("$dir/BACKLOG.md");
    for my $args (['add', '--title=N', '--task-type=chore', '--priority=Low', '--body=b'],
                  ['modify', '--id=second', '--priority=High']) {
        my ($rc, $err) = bm_ok($dir, @$args);
        is($rc, 1, "$args->[0] refused");
        like($err, qr/:13: \[GLOBAL-003\] .*normalise/, "$args->[0] gives the GLOBAL-003 message");
        is(_slurp("$dir/BACKLOG.md"), $before, "$args->[0] wrote nothing");
    }
};

subtest 'TC-B14 (FR8): normalise leaves heading-tree body lines alone' => sub {
    plan tests => 2;
    my $bl = with_uids($VALID_BACKLOG_MIN . "\n**Repro**: x\n\n---\n\nafter\n");
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'normalise');
    like($err, qr/BACKLOG\.md: already canonical/, 'already canonical');
    is(_slurp("$dir/BACKLOG.md"), $bl, 'bytes unchanged');
};

subtest 'TC-B15 (FR8): a legacy file converts; counts and sizes are exact' => sub {
    plan tests => 3;
    (my $bl = $LEGACY_BACKLOG) =~ s/Second body content\./Second body \x{2014} content./;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $pre = -s "$dir/BACKLOG.md";
    my ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 0, "exit 0 (err: $err)");
    my $post = -s "$dir/BACKLOG.md";
    like($err, qr/BACKLOG\.md: normalised 2 of 2 entries, and the intro \($pre -> $post bytes\)/,
         'every entry, the intro, encoded sizes');
    like(_slurp("$dir/BACKLOG.md"), qr/^### Priority: High$/m, 'converted');
};

subtest 'TC-B16..B17: the count is per entry; the intro is reported apart' => sub {
    plan tests => 2;
    (my $bl = with_uids($VALID_BACKLOG_MIN . $SECOND)) =~ s/\n## Task: Second/\n\n## Task: Second/;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/would normalise 1 of 2 entries \(/, 'a doubled separator is one entry');
    ($bl = with_uids($VALID_BACKLOG_MIN)) =~ s/\n\n## Task/\n\n\n## Task/;
    $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/would normalise 0 of 1 entries, and the intro/, 'an intro-only change says so');
};

subtest 'TC-B18: a missing final newline is visible' => sub {
    plan tests => 2;
    (my $bl = $VALID_BACKLOG_MIN) =~ s/\n\z//;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'validate');
    like($err, qr/expected 'This is a sample entry body\.', found 'This is a sample entry body\.' \(no final newline\)/,
         'the found side is marked');
    is($rc, 1, 'exit 1');
};

subtest 'TC-B19: control bytes are escaped in GLOBAL-003 and the dry run' => sub {
    plan tests => 4;
    (my $bl = $NONCANON) =~ s/^why$/\e[31mwhy/m;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'validate');
    like($err, qr/\\x\{1b\}\[31mwhy/, 'validate escapes');
    unlike($err, qr/\e/, 'no raw ESC');
    # Line 14 here: the fixture as backfilled, so the dry run lists layout only.
    $dir = make_isolated('BACKLOG.md' => with_uids($bl), 'CHANGELOG.md' => $VALID_CHANGELOG);
    ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/'Sample Active Entry' line 14: expected '\\x\{1b\}\[31mwhy'/, 'dry run lists the entry, escaped');
    unlike($err, qr/\e/, 'no raw ESC');
};

subtest 'TC-B20: usage lists the --<key>-file forms' => sub {
    plan tests => 6;
    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my %want = (add => [qw(--title-file --body-file --status-file --identified-in-file)],
                modify => ['--exact-title-file'], delete => ['--exact-title-file'],
                retire => [qw(--exact-title-file --note-file)]);
    for my $sub (sort keys %want) {
        my (undef, $out) = run_bm($dir, $sub, '--help');
        ok(!grep({ index($out, "$_=PATH") < 0 } @{ $want{$sub} }), "$sub lists its file forms");
    }
    my (undef, $out) = run_bm($dir, 'add', '--help');
    like($out, qr/canonicalised/, 'add says it canonicalises blank-line placement');
    like($out, qr/scratch directory/, 'and where files must live');
};

subtest '275.3 D13: retire --task takes a canonical subtask number' => sub {
    plan tests => 6;
    my $cl = $VALID_CHANGELOG =~ s/^## Task 131: Add backlog-manager$/## Task 275.3: A subtask/mr;

    my $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $cl);
    my ($rc, undef, $err) = run_bm($dir, 'retire', '--id=sample-active-entry', '--task=275.3');
    is($rc, 0, "an existing subtask entry is found (err: $err)");
    like(_slurp("$dir/CHANGELOG.md"), qr/^## Task 275\.3: A subtask\n.*^#### Sample Active Entry$/ms,
         'and the item lands under it');

    my $boot = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my $before = _slurp("$boot/CHANGELOG.md");
    my ($rc2, undef, $err2) = run_bm($boot, 'retire', '--id=sample-active-entry', '--task=275.3');
    is($rc2, 1, 'with no entry, a subtask number is not bootstrapped');
    like($err2, qr/subtask's title cannot be derived; create it first with `backlog-manager changelog --task=275\.3/,
         'and the refusal says why, and what to run');
    is(_slurp("$boot/CHANGELOG.md"), $before, 'CHANGELOG byte-unchanged');

    my ($rc3) = run_bm($boot, 'retire', '--id=sample-active-entry', '--task=0131');
    is($rc3, 1, 'a leading-zero number is refused');
};

#==============================================================================
# Task 301 — modify, UIDs, retire, changelog, normalise
#==============================================================================

sub uid_of { require CWF::Backlog; return CWF::Backlog::mint_uid($_[0], {}) }

# A BACKLOG entry; `uid => undef` leaves it without one.
sub bl_entry {
    my ($title, %o) = @_;
    my $uid = exists $o{uid} ? $o{uid} : uid_of($title);
    return "## Task: $title\n\n" . (defined $uid ? "### UID: $uid\n" : '')
         . "### Task-Type: chore\n### Priority: " . ($o{priority} // 'Low') . "\n"
         . ($o{status} ? "### Status: $o{status}\n" : '') . "\n" . ($o{body} // "Body of $title.") . "\n";
}
sub backlog_of   { return "# Backlog\n\n" . join("\n", @_) }

# A CHANGELOG with Task $task holding the given retired blocks [title, uid|undef, body].
sub changelog_of {
    my ($task, @blocks) = @_;
    my $cl = "# Changelog\n\nIntro.\n\n## Task $task: Some task\n\n### Status: Complete\n### Impact: x\n";
    return $cl unless @blocks;
    $cl .= "\n### Retired Backlog Items\n" . join("\n", map {
        my ($t, $u, $b) = @$_;
        "#### $t\n" . (defined $u ? "\n<!-- UID: $u -->\n" : '') . "\n" . ($b // "Body of $t.") . "\n"
    } @blocks);
    return $cl;
}

sub files_of { my ($dir) = @_; return (_slurp("$dir/BACKLOG.md"), _slurp("$dir/CHANGELOG.md")) }

sub task_dir {
    my ($dir, $name) = @_;
    make_path("$dir/implementation-guide/$name");
    _spit("$dir/implementation-guide/cwf-project.json",
          '{"supported-task-types":["feature","bugfix","hotfix","chore","discovery"]}');
}

subtest 'T301 TC-9: every declared option is in its help, and every option in the synopsis is declared' => sub {
    no warnings 'once';
    local @ARGV;
    do $SCRIPT;
    die $@ if $@;
    for my $sub (qw(validate list add modify delete retire changelog normalise)) {
        my $decl = main::declared_options($sub);
        my $usage = main->can("usage_$sub")->();
        my @missing = grep { index($usage, "--$_") < 0 } sort keys %$decl;
        is_deeply(\@missing, [], "$sub: every declared option is in its help");
        my ($synopsis) = split /\n\n/, $usage;
        my @undeclared = grep { !$decl->{$_} } $synopsis =~ /--([a-z][a-z-]*)/g;
        is_deeply(\@undeclared, [], "$sub: every option in its synopsis is declared");
    }
    done_testing();
};

subtest 'T301 TC-9: every documented example parses and runs against a fixture' => sub {
    require Text::ParseWords;
    my @docs = map { File::Spec->catfile($REPO_ROOT, @$_) }
               ['.claude', 'skills', 'cwf-backlog-manager', 'SKILL.md'],
               ['.cwf', 'docs', 'skills', 'reference', 'cwf-backlog-manager.md'];
    my @examples;
    for my $doc (@docs) {
        my @blocks = _slurp($doc) =~ /^```bash\n(.*?)^```$/msg;
        for my $block (@blocks) {
            (my $joined = $block) =~ s/\\\n\s*/ /g;
            push @examples, grep { /backlog-manager/ } split /\n/, $joined;
        }
    }
    cmp_ok(scalar @examples, '>=', 8, 'the docs carry the worked examples');

    my $bl = with_uids(backlog_of(bl_entry('Add delete task skill', uid => undef),
                                  bl_entry('Bogus entry', uid => undef), bl_entry('Fix foo', uid => undef),
                                  bl_entry('Expand backlog-manager modify beyond --priority', uid => undef)));
    my $dir  = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => changelog_of(132));
    my $leaf = scratch_leaf($dir, 132);
    (my $scratch = $leaf) =~ s{/task-132\z}{};
    my %text = (status => "Complete\n", impact => "Done.\n", note => "Deviated.\n", title => "A new entry\n");
    for my $ex (@examples) {
        (my $cmd = $ex) =~ s/<N>/132/g;
        $cmd =~ s/<scratch>/$scratch/g;
        ok($cmd !~ /[\$`;|&<>(]/, "no shell metacharacter: $ex") or next;
        my @argv = Text::ParseWords::shellwords($cmd);
        ok(@argv && $argv[0] =~ m{(?:\A|/)backlog-manager\z}, "names the helper: $ex") or next;
        shift @argv;
        for (grep { /-file=/ } @argv) {
            my ($key, $path) = /\A--([\w-]+)-file=(.*)\z/;
            # Only ever into the throwaway repo's scratch: a doc example naming a
            # literal path must not have `prove` write over it.
            ok(index($path, "$scratch/") == 0 && $path !~ m{(?:\A|/)\.\.(?:/|\z)},
               "file under the fixture scratch: $path") or next;
            _spit($path, $text{$key} // "Some text.\n");
        }
        my ($rc, $err) = bm_ok($dir, @argv);
        is($rc, 0, "runs: $ex (err: $err)");
    }
    done_testing();
};

subtest 'T301 TC-9: options are strict; inline one-line values hold one line' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('A')), 'CHANGELOG.md' => changelog_of(1));
    my ($bl0) = files_of($dir);
    for my $case ([['modify', '--id=a', '--priorty=High'], qr/modify does not take --priorty/],
                  [['modify', '--id=a', '--confirm=yes', '--priority=High'], qr/--confirm takes no value/],
                  [['modify', '--id=a', '--priority'], qr/--priority needs a value/],
                  [['modify', '--id=a', "--status=two\nlines"], qr/--status must be one line/],
                  [['modify', '--id=a', "--status=\e[31mred"], qr/--status must be one line/],
                  [['modify', '--id=a', "--status=a\x{2028}b"], qr/--status must be one line/],
                  [['modify', '--id=a', "--append-body=a\e[31mb"], qr/--append-body must hold no control/],
                  [['modify', "--\x{200d}id=a", '--priority=High'], qr/unknown argument '--(?!\x{200d})/],
                  [['add', "--title=a\nb", '--task-type=chore', '--priority=Low', '--body=b'],
                   qr/--title must be one line/]) {
        my ($rc, $err) = bm_ok($dir, @{ $case->[0] });
        is($rc, 1, "refused: @{ $case->[0] }[0..1]");
        like($err, $case->[1], 'saying why');
        unlike($err, qr/\e/, 'with no raw escape');
    }
    is((files_of($dir))[0], $bl0, 'nothing written');
    done_testing();
};

subtest 'T301 TC-3/TC-4: add mints a UID first, refuses a duplicate title, and suffixes when allowed' => sub {
    plan tests => 10;
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Live')),
                            'CHANGELOG.md' => changelog_of(5, ['Gone', uid_of('Gone')]));
    my @add = ('add', '--task-type=chore', '--priority=Low', '--body=b');
    my ($rc, $err) = bm_ok($dir, @add, '--title=New one');
    is($rc, 0, "add exit 0 (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/^## Task: New one\n\n### UID: \Q${\ uid_of('New one')}\E\n### Task-Type: chore\n/m,
         'the UID is minted from the title, first in the metadata');
    for my $t ('Live', 'Gone') {
        my ($bl0) = files_of($dir);
        ($rc, $err) = bm_ok($dir, @add, "--title=$t");
        is($rc, 1, "a title used by a " . ($t eq 'Live' ? 'live entry' : 'retired block') . ' is refused');
        like($err, qr/already used by .*--allow-duplicate-title/, 'naming the override');
        is((files_of($dir))[0], $bl0, 'and nothing is written');
    }
    ($rc, $err) = bm_ok($dir, @add, '--title=Live', '--allow-duplicate-title');
    is($rc, 0, "allowed (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/### UID: \Q${\ uid_of('Live')}\E-2\n/, 'with a suffixed UID');
};

subtest 'T301 TC-4: a supplied line that would read back as a UID is refused' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('A')), 'CHANGELOG.md' => changelog_of(1));
    my @add = ('add', '--title=T', '--task-type=chore', '--priority=Low');
    for my $case (["text\n\n<!-- UID: AAAAAAAAAAAAAAAAAAAAAA -->\n", qr/--body line 3 would be read as a UID/],
                  ["text\n\n### UID: x\n\nmore\n", qr/--body line 3 would be read as a UID/],
                  ["text\n<!--uid:x-->\n", qr/--body line 2 would be read as a UID/],
                  ["text\n<!-- x -->\n", qr/--body line 2: \[BACKLOG-004\]/]) {
        my ($rc, $err) = bm_ok($dir, @add, "--body=$case->[0]");
        is($rc, 1, 'refused');
        like($err, $case->[1], 'naming the line');
    }
    my ($rc, $err) = bm_ok($dir, 'modify', '--id=a', "--append-body=x\n<!-- UID: y -->");
    like($err, qr/--append-body line 2 would be read as a UID/, 'modify too, naming its option');
    done_testing();
};

subtest 'T301 TC-1: modify sets and adds each field in place; a bad value writes nothing' => sub {
    my $bl = backlog_of(bl_entry('First'), bl_entry('Target', status => 'Old'), bl_entry('Last'));
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => changelog_of(1));
    my @sel = ('modify', '--id=target');
    for my $set (['--task-type=feature', qr/^### Task-Type: feature$/m],
                 ['--priority=High', qr/^### Priority: High$/m],
                 ['--status=New status', qr/^### Status: New status$/m],
                 ['--identified-in=Task 301', qr/^### Identified in: Task 301$/m]) {
        my ($rc, $err) = bm_ok($dir, @sel, $set->[0]);
        is($rc, 0, "$set->[0] (err: $err)");
        my ($tree) = CWF::Backlog::parse_backlog_tree("$dir/BACKLOG.md");
        my $text = CWF::Backlog::serialize_tree({ intro => [], entries => [ $tree->{entries}[1] ] });
        like($text, $set->[1], 'set on the entry, which keeps its index');
    }
    like(_slurp("$dir/BACKLOG.md"), qr/### Status: New status\n### Identified in: Task 301\n/,
         'an absent field is appended to the metadata');
    my ($rcv, $errv) = bm_ok($dir, 'validate');
    is($rcv, 0, "validate passes (err: $errv)");
    my ($bl0) = files_of($dir);
    for my $bad (['--priority=Urgent'], ['--task-type=epic'], ['--status=ok', '--priority=Urgent']) {
        my ($rc, $err) = bm_ok($dir, @sel, @$bad);
        is($rc, 1, "refused: @$bad");
        is((files_of($dir))[0], $bl0, 'bytes unchanged');
    }
    my ($rc, $err) = bm_ok($dir, @sel, '--priority=Medium', '--status=New status');
    is($rc, 0, "a value that is already set is accepted alongside a change (err: $err)");
    ($rc, $err) = bm_ok($dir, @sel, '--status=New status');
    is($rc, 1, 'a call that changes nothing is refused');
    like($err, qr/no change/, 'saying so');
    ($rc, $err) = bm_ok($dir, @sel);
    like($err, qr/nothing to change/, 'a call with no change option is refused');
    done_testing();
};

subtest 'T301 TC-2: append, and replace only with --confirm' => sub {
    my $bl = backlog_of(bl_entry('Target', body => "Intro.\n\n### Sub\nSub text."), bl_entry('Last'));
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => changelog_of(1));
    my $f = _spit(scratch_leaf($dir) . '/app.txt', "Appended.\n\n### New sub\n\nNew text.\n");
    my ($rc, $err) = bm_ok($dir, 'modify', '--id=target', "--append-body-file=$f");
    is($rc, 0, "append exit 0 (err: $err)");
    like(_slurp("$dir/BACKLOG.md"),
         qr/### Sub\nSub text\.\n\nAppended\.\n\n### New sub\nNew text\.\n\n## Task: Last/,
         'lands at the end of the entry, as a subsection');
    ok(!-e $f, 'the file is removed');
    my ($bl0) = files_of($dir);
    ($rc, $err) = bm_ok($dir, 'modify', '--id=target', '--body=Replaced.');
    is($rc, 1, 'replace without --confirm is refused');
    like($err, qr/--confirm/, 'naming --confirm');
    is((files_of($dir))[0], $bl0, 'nothing written');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=target', "--body=Replaced.\n\n## Heading", '--confirm');
    is($rc, 1, 'a heading-shaped body line is refused');
    like($err, qr/--body line 3: \[BACKLOG-008\]/, 'naming the line');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=target', '--body=Replaced.', '--confirm');
    is($rc, 0, "replace with --confirm (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/### Priority: Low\n\nReplaced\.\n\n## Task: Last/,
         'the whole body, subsections included, is replaced');
    like(_slurp("$dir/BACKLOG.md"), qr/### UID: \Q${\ uid_of('Target')}\E\n/, 'the UID is kept');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=target', '--body=x', '--append-body=y', '--confirm');
    like($err, qr/not both/, '--body with --append-body is refused');
    done_testing();
};

subtest 'T301 TC-3: rename keeps the UID; the old title can then be added, suffixed' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('X'), bl_entry('Z'), bl_entry('Bare', uid => undef)),
                            'CHANGELOG.md' => changelog_of(5, ['R', uid_of('R')]));
    my ($rc, $err) = bm_ok($dir, 'modify', '--id=x', '--title=Y');
    is($rc, 0, "rename exit 0 (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/^## Task: Y\n\n### UID: \Q${\ uid_of('X')}\E\n/m, 'Y keeps X\'s UID');
    ($rc, $err) = bm_ok($dir, 'add', '--title=X', '--task-type=chore', '--priority=Low', '--body=b');
    is($rc, 0, "add X (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/^## Task: X\n\n### UID: \Q${\ uid_of('X')}\E-2\n/m,
         'the new X takes a suffixed UID, not a duplicate');
    my ($bl0) = files_of($dir);
    for my $to ('R', 'Y') {
        ($rc, $err) = bm_ok($dir, 'modify', '--id=z', "--title=$to");
        is($rc, 1, "rename to the used title '$to' is refused");
        is((files_of($dir))[0], $bl0, 'nothing written');
    }
    ($rc, $err) = bm_ok($dir, 'modify', '--id=z', '--title=R', '--allow-duplicate-title');
    is($rc, 0, "allowed (err: $err)");
    ($rc, $err) = bm_ok($dir, 'modify', '--id=bare', '--title=R', '--allow-duplicate-title');
    is($rc, 1, '--allow-duplicate-title on an entry with no UID is refused');
    like($err, qr/needs an entry with a UID.*normalise/, 'naming normalise');
    my ($rcv, $errv) = bm_ok($dir, 'validate', '--all');
    unlike($errv, qr/GLOBAL-004/, 'no UID is stored twice');
    done_testing();
};

subtest 'T301 TC-5: selection by --uid; retired and ambiguous selections' => sub {
    my $bl = backlog_of(bl_entry('Same name'), bl_entry('Same-name', uid => undef), bl_entry('Live one'));
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => changelog_of(9, ['Gone', uid_of('Gone')]));
    my ($rc, $err) = bm_ok($dir, 'modify', '--uid=' . uid_of('Live one'), '--priority=High');
    is($rc, 0, "--uid selects (err: $err)");
    for my $sub (['modify', '--priority=High'], ['delete', '--confirm']) {
        ($rc, $err) = bm_ok($dir, $sub->[0], '--uid=' . uid_of('Gone'), $sub->[1]);
        is($rc, 1, "$sub->[0] of a retired UID is refused");
        like($err, qr/retired under Task 9/, 'naming the task');
    }
    ($rc, $err) = bm_ok($dir, 'retire', '--uid=' . uid_of('Gone'), '--task=9');
    is($rc, 0, 'retire of a retired UID is done already');
    like($err, qr/already retired under Task 9/, 'naming the task');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=same-name', '--priority=High');
    is($rc, 1, 'an ambiguous slug is refused');
    like($err, qr/--uid=\Q${\ uid_of('Same name')}\E.*no UID — run normalise/, 'listing each candidate\'s UID');
    ($rc, $err) = bm_ok($dir, 'modify', "--uid=\e[31m;rm", '--priority=High');
    like($err, qr/--uid: not a UID/, 'a malformed --uid is refused');
    unlike($err, qr/rm|\e/, 'and not echoed');
    ($rc, $err) = bm_ok($dir, 'modify', "--id=\e[31mnope", '--priority=High');
    like($err, qr/entry not found: slug='\\x\{1b\}\[31mnope'/, 'an --id is echoed escaped');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=a', '--uid=' . uid_of('Live one'), '--priority=High');
    like($err, qr/give one of/, 'two selectors are refused');

    my $twice = backlog_of(bl_entry('One'), bl_entry('Two', uid => uid_of('One')));
    $dir = make_isolated('BACKLOG.md' => $twice, 'CHANGELOG.md' => changelog_of(1));
    ($rc, $err) = bm_ok($dir, 'retire', '--uid=' . uid_of('One'), '--task=1');
    is($rc, 1, 'a UID held by two live entries is refused');
    like($err, qr/ambiguous match.*'One'.*'Two'/, 'listing both');
    done_testing();
};

subtest 'T301 TC-5/D12: modify and delete refuse when the CHANGELOG they read is broken' => sub {
    my $broken = changelog_of(1) . "\n# Stray top heading\n";
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('A')), 'CHANGELOG.md' => $broken);
    my ($bl0) = files_of($dir);
    for my $args (['modify', '--id=a', '--priority=High'], ['delete', '--id=a', '--confirm'],
                  ['add', '--title=N', '--task-type=chore', '--priority=Low', '--body=b']) {
        my ($rc, $err) = bm_ok($dir, @$args);
        is($rc, 1, "$args->[0] refused");
        like($err, qr/CHANGELOG-006/, 'naming the structure rule');
        is((files_of($dir))[0], $bl0, 'BACKLOG unchanged');
    }
    done_testing();
};

subtest 'T301 TC-5: retire carries or mints the UID' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Has one'), bl_entry('Has none', uid => undef)),
                            'CHANGELOG.md' => changelog_of(3));
    for my $t ('Has one', 'Has none') {
        my ($rc, $err) = bm_ok($dir, 'retire', "--exact-title=$t", '--task=3');
        is($rc, 0, "retire '$t' (err: $err)");
        like(_slurp("$dir/CHANGELOG.md"), qr/^#### \Q$t\E\n\n<!-- UID: \Q${\ uid_of($t)}\E -->\n\nBody/m,
             'the block carries the UID first');
    }
    my ($rcv, $errv) = bm_ok($dir, 'validate', '--strict');
    is($rcv, 0, "validate --strict is clean (err: $errv)");
    done_testing();
};

subtest 'T301 TC-5: two same-titled entries under one task; the pre-upgrade guard' => sub {
    my $bl = backlog_of(bl_entry('Twin'), bl_entry('Twin', uid => uid_of('Twin') . '-2', body => 'Second.'));
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => changelog_of(4));
    my ($rc, $err) = bm_ok($dir, 'retire', '--uid=' . uid_of('Twin'), '--task=4');
    is($rc, 0, "first retire (err: $err)");
    my @before = files_of($dir);
    ($rc, $err) = bm_ok($dir, 'retire', '--uid=' . uid_of('Twin') . '-2', '--task=4');
    is($rc, 1, 'the second is refused by the guard');
    like($err, qr/delete --uid=\Q${\ uid_of('Twin')}\E-2 --confirm.*--allow-duplicate-title/,
         'naming both repairs');
    is_deeply([files_of($dir)], \@before, 'and nothing is written');
    ($rc, $err) = bm_ok($dir, 'retire', '--uid=' . uid_of('Twin') . '-2', '--task=4', '--allow-duplicate-title');
    is($rc, 0, "with --allow-duplicate-title (err: $err)");
    my $cl = _slurp("$dir/CHANGELOG.md");
    is(scalar(() = $cl =~ /^#### Twin$/mg), 2, 'each entry has its own block');

    # The realistic pre-upgrade crash: a block written before UIDs existed, then
    # normalise gave the live entry X and the block X-2.
    my $x = uid_of('Crashed');
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Crashed')),
                         'CHANGELOG.md' => changelog_of(6, ['Crashed', "$x-2", 'Body of Crashed.']));
    @before = files_of($dir);
    ($rc, $err) = bm_ok($dir, 'retire', "--uid=$x", '--task=6');
    is($rc, 1, 'the pre-upgrade crash state is refused');
    like($err, qr/delete --uid=$x --confirm.*--allow-duplicate-title/, 'naming both repairs');
    is_deeply([files_of($dir)], \@before, 'and nothing is written');
    ($rc, $err) = bm_ok($dir, 'delete', "--uid=$x", '--confirm');
    is($rc, 0, "delete finishes it (err: $err)");
    my ($rcv, $errv) = bm_ok($dir, 'validate', '--strict');
    is($rcv, 0, "validate clean (err: $errv)");
    is(scalar(() = _slurp("$dir/CHANGELOG.md") =~ /^#### Crashed$/mg), 1, 'exactly one block');
    done_testing();
};

subtest 'T301 TC-5: crash recovery, with and without a UID' => sub {
    for my $case (['with a UID', bl_entry('Crash'), uid_of('Crash')],
                  ['minted by the crashed run', bl_entry('Crash', uid => undef), uid_of('Crash')]) {
        my ($label, $entry, $uid) = @$case;
        my $dir = make_isolated('BACKLOG.md' => backlog_of($entry, bl_entry('Other')),
                                'CHANGELOG.md' => changelog_of(8, ['Crash', $uid, 'Body of Crash.']));
        my $cl0 = _slurp("$dir/CHANGELOG.md");
        my ($rc, $err) = bm_ok($dir, 'retire', '--id=crash', '--task=8');
        is($rc, 0, "$label: re-run exit 0 (err: $err)");
        is(_slurp("$dir/CHANGELOG.md"), $cl0, "$label: CHANGELOG byte-identical, no second block");
        unlike(_slurp("$dir/BACKLOG.md"), qr/^## Task: Crash$/m, "$label: the BACKLOG entry is gone");
        my ($rcv, $errv) = bm_ok($dir, 'validate', '--strict');
        is($rcv, 0, "$label: validate clean (err: $errv)");
    }

    # Crash, then normalise, then the re-run: normalise refuses to mint for it.
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Crash', uid => undef)),
                            'CHANGELOG.md' => changelog_of(8, ['Crash', uid_of('Crash'), 'Body of Crash.']));
    my @before = files_of($dir);
    my ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 1, 'normalise refuses to mint for a crashed retire');
    like($err, qr/already retired under Task 8 with a UID; finish that retire with `backlog-manager retire/,
         'naming retire');
    is_deeply([files_of($dir)], \@before, 'writing nothing');
    ($rc, $err) = bm_ok($dir, 'retire', '--id=crash', '--task=8');
    is($rc, 0, "the re-run completes (err: $err)");
    is(scalar(() = _slurp("$dir/CHANGELOG.md") =~ /^#### Crash$/mg), 1, 'with exactly one block');
    done_testing();
};

subtest 'T301 TC-5: a malformed file UID, a UID-shaped note, a same-title different entry' => sub {
    # A BACKLOG UID is file text: retire refuses a malformed one before echoing it.
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Bad', uid => '$(touch pwned)')),
                            'CHANGELOG.md' => changelog_of(2));
    my @before = files_of($dir);
    my ($rc, $err) = bm_ok($dir, 'retire', '--id=bad', '--task=2');
    is($rc, 1, 'a malformed UID is refused');
    like($err, qr/malformed UID \(BACKLOG-011\)/, 'naming BACKLOG-011');
    unlike($err, qr/touch|pwned/, 'without echoing the value');
    is_deeply([files_of($dir)], \@before, 'nothing written');
    ($rc, $err) = bm_ok($dir, 'modify', '--id=bad', '--priority=High');
    like($err, qr/BACKLOG-011/, 'modify refuses it too');
    # The ambiguous-match candidate list is meant to be pasted: never the raw value.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Bad', uid => '$(touch pwned)'), bl_entry('bad')),
                         'CHANGELOG.md' => changelog_of(2));
    for my $sub (['delete', '--confirm'], ['modify', '--priority=High']) {
        ($rc, $err) = bm_ok($dir, $sub->[0], '--id=bad', $sub->[1]);
        like($err, qr/ambiguous match.*malformed UID \(BACKLOG-011\)/, "$sub->[0]: the candidate is flagged");
        unlike($err, qr/touch|pwned/, "$sub->[0]: its value is not echoed");
    }

    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('A')), 'CHANGELOG.md' => changelog_of(2));
    ($rc, $err) = bm_ok($dir, 'retire', '--id=a', '--task=2', '--note=see <!-- UID: x');
    like($err, qr/--note must not contain a UID comment/, 'a UID comment in --note is refused');

    # A UID-less entry whose title a different, earlier block holds: never a
    # silent delete.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Same', uid => undef, body => 'New text.')),
                         'CHANGELOG.md' => changelog_of(2, ['Same', uid_of('Same'), 'Old text.']));
    @before = files_of($dir);
    ($rc, $err) = bm_ok($dir, 'retire', '--id=same', '--task=2');
    is($rc, 1, 'a same-title block with a different body is refused');
    like($err, qr/different body, so it is a different entry.*--allow-duplicate-title/, 'naming the ways on');
    is_deeply([files_of($dir)], \@before, 'and the entry is not deleted');
    ($rc, $err) = bm_ok($dir, 'retire', '--id=same', '--task=2', '--allow-duplicate-title');
    is($rc, 0, "with --allow-duplicate-title it is retired beside the other (err: $err)");
    like(_slurp("$dir/CHANGELOG.md"), qr/<!-- UID: \Q${\ uid_of('Same')}\E-2 -->\n\nNew text\./,
         'its body recorded under a suffixed UID');
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Same', uid => undef)),
                         'CHANGELOG.md' => changelog_of(2, ['Same', uid_of('Same'), 'Old text.']));
    ($rc, $err) = bm_ok($dir, 'normalise');
    like($err, qr/if it is a different entry, rename it/, 'normalise names the different-entry case');
    done_testing();
};

subtest 'T301 TC-5: retire refusals' => sub {
    my $u = uid_of('Moved');
    # The same UID under another task.
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Moved')),
                            'CHANGELOG.md' => changelog_of(2, ['Moved', $u]));
    task_dir($dir, '3-chore-third');
    my ($rc, $err) = bm_ok($dir, 'retire', '--id=moved', '--task=3');
    like($err, qr/already retired under Task 2/, 'the same UID under another task is refused');
    # A UID match whose title differs.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Moved')),
                         'CHANGELOG.md' => changelog_of(2, ['Renamed', $u]));
    ($rc, $err) = bm_ok($dir, 'retire', '--id=moved', '--task=2');
    like($err, qr/different title.*by hand/, 'a UID match with a different title is refused');
    # The exact-title fallback: Foo does not match foo's block.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Foo', uid => undef)),
                         'CHANGELOG.md' => changelog_of(2, ['foo', undef]));
    ($rc, $err) = bm_ok($dir, 'retire', '--exact-title=Foo', '--task=2');
    is($rc, 0, "Foo retires (err: $err)");
    is(scalar(() = _slurp("$dir/CHANGELOG.md") =~ /^#### Foo$/mg), 1, 'into its own block, not foo\'s');
    # Two UID-less entries with one title.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Dup', uid => undef), bl_entry('Dup', uid => undef)),
                         'CHANGELOG.md' => changelog_of(2));
    ($rc, $err) = bm_ok($dir, 'retire', '--exact-title=Dup', '--task=2');
    is($rc, 1, 'two UID-less entries with one title are refused');
    like($err, qr/ambiguous match|normalise/, 'naming the way out');
    # Echoed values are escaped.
    ($rc, $err) = bm_ok($dir, 'retire', "--id=\e[31mx", '--task=2');
    like($err, qr/\\x\{1b\}/, 'retire escapes an echoed --id');
    unlike($err, qr/\e/, 'with no raw escape');
    done_testing();
};

my $DUP_CL = "# Changelog\n\n## Task 243: Stub\n\n### Status: In Progress\n### Impact: Task in progress.\n\n"
           . "### Retired Backlog Items\n#### Old\n\nOld body.\n\n"
           . "## Task 100: Other\n\n### Status: Complete\n### Impact: y\n\n"
           . "## Task 243: Full\n\n### Status: Complete\n### Impact: z\n";

subtest 'T301 TC-5/TC-7: a duplicated task number refuses retire and changelog, nothing else' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('A'), bl_entry('B')), 'CHANGELOG.md' => $DUP_CL);
    my $f = _spit(scratch_leaf($dir) . '/s.txt', "Complete\n");
    my @before = files_of($dir);
    for my $args (['retire', '--id=a', '--task=243'], ['changelog', '--task=243', "--status-file=$f"]) {
        my ($rc, $err) = bm_ok($dir, @$args);
        is($rc, 1, "$args->[0] for Task 243 is refused");
        like($err, qr/Task 243 has 2 CHANGELOG entries \(lines 3, 18\).*human-mediated/, 'naming the lines and the merge');
        is_deeply([files_of($dir)], \@before, 'both files byte-identical');
    }
    my ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 1, 'normalise refuses the whole run');
    like($err, qr/CHANGELOG-010/, 'naming CHANGELOG-010');
    is_deeply([files_of($dir)], \@before, 'both files byte-identical');
    for my $args (['add', '--title=C', '--task-type=chore', '--priority=Low', '--body=b'],
                  ['modify', '--id=a', '--priority=High'], ['retire', '--id=b', '--task=100']) {
        ($rc, $err) = bm_ok($dir, @$args);
        is($rc, 0, "$args->[0] not touching Task 243 still works (err: $err)");
    }
    ($rc, $err) = bm_ok($dir, 'validate', '--all');
    like($err, qr/\[CHANGELOG-010\]/, 'validate reports it');
    done_testing();
};

subtest 'T301 TC-6: normalise backfills both files, in order, once' => sub {
    my $legacy = "# Backlog\n\n## Task: Legacy one\n\n**Task-Type**: chore\n**Priority**: Low\n\nBody.\n";
    my $cl = changelog_of(5, ['Dup', undef], ['Dup', undef, "Body.\n```\n#### fenced\n```"])
           . "\n## Task 4: Old style\n\n### Status: Complete\n### Impact: x\n\n"
           . "### BACKLOG Task: legacy item\n\n#### Background\n\ntext\n";
    my $dir = make_isolated('BACKLOG.md' => $legacy, 'CHANGELOG.md' => $cl);
    my ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/BACKLOG\.md: would normalise .*1 UIDs to add/, 'the dry run counts BACKLOG UIDs');
    like($err, qr/CHANGELOG\.md: would normalise .*2 UIDs to add/, 'and CHANGELOG UIDs');
    ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 0, "normalise (err: $err)");
    my ($bl1, $cl1) = files_of($dir);
    like($bl1, qr/^## Task: Legacy one\n\n### UID: \Q${\ uid_of('Legacy one')}\E\n### Task-Type: chore\n### Priority: Low\n/m,
         'legacy metadata is converted, then the UID put first');
    my $d = uid_of('Dup');
    like($cl1, qr/#### Dup\n\n<!-- UID: $d -->\n\nBody of Dup\.\n\n#### Dup\n\n<!-- UID: $d-2 -->\n/,
         'a duplicate retired title takes -2, in document order');
    is(scalar(() = $cl1 =~ /<!-- UID:/g), 2, 'fenced and legacy #### lines get none');
    ($rc, $err) = bm_ok($dir, 'normalise');
    like($err, qr/BACKLOG\.md: already canonical.*CHANGELOG\.md: already canonical/s, 'a second run writes nothing');
    is_deeply([files_of($dir)], [$bl1, $cl1], 'byte-identical');
    ($rc, $err) = bm_ok($dir, 'validate', '--strict');
    is($rc, 0, "validate --strict is clean (err: $err)");

    # Interrupted after BACKLOG: the re-run mints what a clean run did.
    my $bl = backlog_of(bl_entry('Dup', uid => undef));
    my $clean = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $cl);
    bm_ok($clean, 'normalise');
    my ($clean_bl, $clean_cl) = files_of($clean);
    my $part = make_isolated('BACKLOG.md' => $clean_bl, 'CHANGELOG.md' => $cl);
    ($rc, $err) = bm_ok($part, 'normalise');
    is($rc, 0, "the re-run (err: $err)");
    is_deeply([files_of($part)], [$clean_bl, $clean_cl], 'gives the same UIDs as a clean run');
    like($clean_cl, qr/<!-- UID: $d-2 -->.*<!-- UID: $d-3 -->/s, 'BACKLOG minted first, so the blocks follow it');

    # A CHANGELOG that fails the gate leaves BACKLOG byte-identical.
    my $bad = $cl =~ s/#### Dup\n\n/#### Dup\n\nx\n<!-- UID: $d -->\n\n/r;
    $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $bad);
    my @before = files_of($dir);
    ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 1, 'a CHANGELOG gate failure refuses');
    is_deeply([files_of($dir)], \@before, 'and BACKLOG is byte-identical');

    # A pre-upgrade title reused by a live entry is minted normally.
    $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Reused', uid => undef)),
                         'CHANGELOG.md' => changelog_of(5, ['Reused', undef]));
    ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 0, "a UID-less block of the same title does not block the mint (err: $err)");
    like(_slurp("$dir/CHANGELOG.md"), qr/<!-- UID: \Q${\ uid_of('Reused')}\E-2 -->/, 'BACKLOG took the bare UID');
    done_testing();
};

subtest 'T301 TC-4: no subcommand changes an existing UID' => sub {
    my $u = uid_of('Old title');
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Old title'), bl_entry('Keep')),
                            'CHANGELOG.md' => changelog_of(2, ['Retired', uid_of('Retired')]));
    bm_ok($dir, 'modify', '--uid=' . $u, '--title=New title');
    bm_ok($dir, 'modify', '--uid=' . $u, '--body=Fresh.', '--confirm');
    bm_ok($dir, 'normalise');
    bm_ok($dir, 'validate');
    like(_slurp("$dir/BACKLOG.md"), qr/^## Task: New title\n\n### UID: $u\n/m, 'rename, replace, normalise, validate');
    bm_ok($dir, 'retire', "--uid=$u", '--task=2');
    like(_slurp("$dir/CHANGELOG.md"), qr/^#### New title\n\n<!-- UID: $u -->\n\nFresh\./m, 'and retire');
    like(_slurp("$dir/CHANGELOG.md"), qr/<!-- UID: \Q${\ uid_of('Retired')}\E -->/, 'other UIDs untouched');
    done_testing();
};

subtest 'T301 TC-8: changelog creates, updates and is order independent' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Item')), 'CHANGELOG.md' => changelog_of(1));
    task_dir($dir, '9-chore-some-work');
    my $leaf = scratch_leaf($dir);
    my %f = (status => "Complete (2026-10-06)\n", impact => "Something changed.\n",
             changes => "- One.\n- Two.\n", notable => "- Odd.\n");
    my @args = map { my $k = $_; "--$k-file=" . _spit("$leaf/$k.txt", $f{$k}) } sort keys %f;
    my $respit = sub { _spit("$leaf/$_.txt", $f{$_}) for keys %f };

    my ($rc, $err) = bm_ok($dir, 'changelog', '--task=9', @args);
    is($rc, 0, "create a top-level entry, title derived (err: $err)");
    like(_slurp("$dir/CHANGELOG.md"),
         qr/^## Task 9: some work\n\n### Status: Complete \(2026-10-06\)\n### Impact: Something changed\.\n\n### Changes\n- One\.\n- Two\.\n\n### Notable\n- Odd\.\n/m,
         'Status, Impact and the subsections in canonical order');
    my ($rcv, $errv) = bm_ok($dir, 'validate', '--strict');
    is($rcv, 0, "validates (err: $errv)");
    $respit->();
    my $cl0 = _slurp("$dir/CHANGELOG.md");
    ($rc, $err) = bm_ok($dir, 'changelog', '--task=9', @args);
    is($rc, 0, 'a re-run exits 0');
    is(_slurp("$dir/CHANGELOG.md"), $cl0, 'and writes nothing');

    # Order independence: writer then retire, and retire then writer.
    my @out;
    for my $order (['changelog', 'retire'], ['retire', 'changelog']) {
        my $d = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Item')), 'CHANGELOG.md' => changelog_of(1));
        task_dir($d, '9-chore-some-work');
        my $l = scratch_leaf($d);
        for my $step (@$order) {
            my @a = $step eq 'retire' ? ('retire', '--id=item', '--task=9')
                  : ('changelog', '--task=9', map { "--$_-file=" . _spit("$l/$_.txt", $f{$_}) } sort keys %f);
            my ($r, $e) = bm_ok($d, @a);
            is($r, 0, "@$order: $step (err: $e)");
        }
        push @out, _slurp("$d/CHANGELOG.md");
    }
    is($out[0], $out[1], 'writer-then-retire and retire-then-writer are byte-identical');
    like($out[0], qr/### Notable\n- Odd\.\n\n### Retired Backlog Items\n#### Item\n/, 'retired items after Notable');

    # Updating a bootstrapped stub keeps its retired items.
    my $d = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Item')), 'CHANGELOG.md' => changelog_of(1));
    task_dir($d, '9-chore-some-work');
    bm_ok($d, 'retire', '--id=item', '--task=9');
    like(_slurp("$d/CHANGELOG.md"), qr/### Status: In Progress/, 'retire bootstrapped the stub');
    ($rc, $err) = bm_ok($d, 'changelog', '--task=9', '--status=Complete', '--impact=Done.');
    is($rc, 0, "update the stub (err: $err)");
    like(_slurp("$d/CHANGELOG.md"), qr/### Status: Complete\n### Impact: Done\.\n\n### Retired Backlog Items\n#### Item\n/,
         'Status and Impact replaced, retired items kept');
    done_testing();
};

subtest 'T301 TC-8: changelog refusals' => sub {
    my $dir = make_isolated('BACKLOG.md' => backlog_of(bl_entry('Item')), 'CHANGELOG.md' => changelog_of(1));
    task_dir($dir, '9-chore-some-work');
    my $leaf = scratch_leaf($dir);
    my @before = files_of($dir);
    for my $case ([['--task=9', '--status=Done'], qr/give --status and --impact to create it/],
                  [['--task=9.1', '--status=Done', '--impact=x'], qr/subtask's title cannot be derived/],
                  [['--task=09', '--status=Done', '--impact=x'], qr/invalid --task/],
                  [['--task=9'], qr/nothing to write/],
                  [['--task=9', '--status=Done', '--impact=x', "--changes=- a\n### Sneaky\n- b"],
                   qr/--changes line 2 would start a subsection/],
                  [['--task=9', '--status=Done', "--impact=two\nlines"], qr/--impact must be one line/],
                  [['--task=9', '--status=Done', '--impact=x',
                    '--title-file=' . _spit("$leaf/t.txt", "two\nlines\n")], qr/one line|single line/]) {
        my ($rc, $err) = bm_ok($dir, 'changelog', @{ $case->[0] });
        is($rc, 1, "refused: @{ $case->[0] }");
        like($err, $case->[1], 'saying why');
        is_deeply([files_of($dir)], \@before, 'nothing written');
    }
    my ($rc, $err) = bm_ok($dir, 'changelog', '--task=9.1', '--title=A subtask', '--status=Done', '--impact=x');
    is($rc, 0, "a subtask with a title is created (err: $err)");
    like(_slurp("$dir/CHANGELOG.md"), qr/^## Task 9\.1: A subtask\n/m, 'under its number');
    done_testing();
};

done_testing();
