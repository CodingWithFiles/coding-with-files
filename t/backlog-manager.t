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

    # --strict: promoted to error, non-zero exit.
    my ($rc_s, $out_s, $err_s) = run_bm($dir, 'validate', '--strict');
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
    my ($e) = CWF::Backlog::find_changelog_entry_by_task_num($tree, '131');
    is_deeply([ map { $_->{name} } @{$e->{subsections}} ],
              ['Changes', 'Notable', 'Retired Backlog Items'],
              'the CHANGELOG entry gains no subsection');
    my ($retired) = grep { $_->{name} eq 'Retired Backlog Items' } @{$e->{subsections}};
    my $text = join '', @{$retired->{body_raw}};
    like($text, qr/^##### Background\n.*^#### Detail four\n.*^##### Options\n.*^##### Detail five\n/ms,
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
    like($err, qr/unknown option '--titel-file'/, 'naming it');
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
        ['CRLF inline body', ["--body=a\r\nb"], qr/--body: \[GLOBAL-001\]/],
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
    $dir = make_isolated('BACKLOG.md' => $VALID_BACKLOG_MIN . $SECOND, 'CHANGELOG.md' => $VALID_CHANGELOG);
    ($rc, $err) = bm_ok($dir, 'validate');
    is($rc, 0, 'a canonical file passes');
    is($err, '', 'silently');
};

subtest 'TC-B10 (FR7): normalise repairs it and touches no other entry' => sub {
    plan tests => 3;
    my $dir = make_isolated('BACKLOG.md' => $NONCANON, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'normalise');
    is($rc, 0, "exit 0 (err: $err)");
    ($rc, $err) = bm_ok($dir, 'validate');
    is($rc, 0, "validate now silent (err: $err)");
    like(_slurp("$dir/BACKLOG.md"), qr/\Q$SECOND\E\z/, 'the other entry is byte-identical');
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
    my $bl = $VALID_BACKLOG_MIN . "\n**Repro**: x\n\n---\n\nafter\n";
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
    (my $bl = $VALID_BACKLOG_MIN . $SECOND) =~ s/\n## Task: Second/\n\n## Task: Second/;
    my $dir = make_isolated('BACKLOG.md' => $bl, 'CHANGELOG.md' => $VALID_CHANGELOG);
    my ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/would normalise 1 of 2 entries \(/, 'a doubled separator is one entry');
    ($bl = $VALID_BACKLOG_MIN) =~ s/\n\n## Task/\n\n\n## Task/;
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
    ($rc, $err) = bm_ok($dir, 'normalise', '--dry-run');
    like($err, qr/'Sample Active Entry' line 13: expected '\\x\{1b\}\[31mwhy'/, 'dry run lists the entry, escaped');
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
    like($err2, qr/top-level tasks only/, 'and the refusal says why');
    is(_slurp("$boot/CHANGELOG.md"), $before, 'CHANGELOG byte-unchanged');

    my ($rc3) = run_bm($boot, 'retire', '--id=sample-active-entry', '--task=0131');
    is($rc3, 1, 'a leading-zero number is refused');
};

done_testing();
