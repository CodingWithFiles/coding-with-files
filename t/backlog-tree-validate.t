#!/usr/bin/env perl
#
# backlog-tree-validate.t — Per-rule positive and negative tests for
# validate_backlog_tree / validate_changelog_tree (Task 132).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();

use CWF::Backlog qw(
    parse_backlog_tree parse_changelog_tree
    validate_backlog_tree validate_changelog_tree
);
CWFTest::Fixtures::tap_utf8();

my @TMP;
sub write_tmp {
    my ($text) = @_;
    my $path = CWFTest::Fixtures::write_file(tempdir(CLEANUP => 1) . '/btval.md', $text);
    push @TMP, $path;
    return $path;
}

sub parse_and_validate_backlog {
    my ($bytes) = @_;
    my $path = write_tmp($bytes);
    my ($tree, $g) = parse_backlog_tree($path);
    my $errs = validate_backlog_tree($tree, $path);
    return ($tree, [@$g, @$errs]);
}

sub parse_and_validate_changelog {
    my ($bytes) = @_;
    my $path = write_tmp($bytes);
    my ($tree, $g) = parse_changelog_tree($path);
    my $errs = validate_changelog_tree($tree, $path);
    return ($tree, [@$g, @$errs]);
}

sub has_rule {
    my ($errs, $rule) = @_;
    return scalar grep { ($_->{rule} // '') eq $rule } @$errs;
}

sub get_rule {
    my ($errs, $rule) = @_;
    return grep { ($_->{rule} // '') eq $rule } @$errs;
}

my $valid_backlog_entry =
    "## Task: Foo\n\n### Task-Type: chore\n### Priority: Low\n\nbody\n";

#==============================================================================
# GLOBAL-001a (BOM)
#==============================================================================
subtest 'TC-VAL-GLOBAL-001a' => sub {
    plan tests => 2;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'GLOBAL-001'), 0, 'pos: no BOM → silent');

    my (undef, $bom) = parse_and_validate_backlog("\x{feff}" . $valid_backlog_entry);
    cmp_ok(has_rule($bom, 'GLOBAL-001'), '>=', 1, 'neg: BOM fires GLOBAL-001');
};

#==============================================================================
# GLOBAL-001b (CRLF)
#==============================================================================
subtest 'TC-VAL-GLOBAL-001b' => sub {
    plan tests => 2;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'GLOBAL-001'), 0, 'pos: LF only → silent');

    (my $crlf = $valid_backlog_entry) =~ s/\n/\r\n/g;
    my (undef, $errs) = parse_and_validate_backlog($crlf);
    cmp_ok(has_rule($errs, 'GLOBAL-001'), '>=', 1, 'neg: CRLF fires');
};

#==============================================================================
# GLOBAL-002 (heading control characters)
#==============================================================================
subtest 'TC-VAL-GLOBAL-002' => sub {
    plan tests => 3;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'GLOBAL-002'), 0, 'pos: clean heading → silent');

    my (undef, $errs) = parse_and_validate_backlog(
        "## Task: Foo\x01Bar\n\n### Task-Type: chore\n### Priority: Low\n");
    cmp_ok(has_rule($errs, 'GLOBAL-002'), '>=', 1, 'neg: \\x01 in title fires');
    my ($e) = get_rule($errs, 'GLOBAL-002');
    is($e->{line}, 1, 'reports H2 line number');
};

#==============================================================================
# BACKLOG-001 (Task-Type and Priority required)
#==============================================================================
subtest 'TC-VAL-BACKLOG-001' => sub {
    plan tests => 4;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'BACKLOG-001'), 0, 'pos: both fields → silent');

    my (undef, $no_tt) = parse_and_validate_backlog(
        "## Task: Foo\n\n### Priority: Low\n\nbody\n");
    cmp_ok(has_rule($no_tt, 'BACKLOG-001'), '>=', 1, 'neg-tt: missing Task-Type fires');

    my (undef, $no_pri) = parse_and_validate_backlog(
        "## Task: Foo\n\n### Task-Type: chore\n\nbody\n");
    cmp_ok(has_rule($no_pri, 'BACKLOG-001'), '>=', 1, 'neg-pri: missing Priority fires');

    my (undef, $none) = parse_and_validate_backlog("## Task: Foo\n\nbody\n");
    is((scalar grep { $_->{rule} eq 'BACKLOG-001' } @$none), 2, 'neg-both: 2 BACKLOG-001 errors');
};

#==============================================================================
# BACKLOG-002 (Priority value validity)
#==============================================================================
subtest 'TC-VAL-BACKLOG-002' => sub {
    plan tests => 6;
    for my $val ('Very High', 'High', 'Medium', 'Low', 'Very Low') {
        my $b = "## Task: Foo\n\n### Task-Type: chore\n### Priority: $val\n\nbody\n";
        my (undef, $errs) = parse_and_validate_backlog($b);
        is(has_rule($errs, 'BACKLOG-002'), 0, "pos: '$val' silent");
    }
    my (undef, $bad) = parse_and_validate_backlog(
        "## Task: Foo\n\n### Task-Type: chore\n### Priority: Critical\n\nbody\n");
    cmp_ok(has_rule($bad, 'BACKLOG-002'), '>=', 1, 'neg: Critical fires');
};

#==============================================================================
# BACKLOG-004 (no HTML comments)
#==============================================================================
subtest 'TC-VAL-BACKLOG-004' => sub {
    plan tests => 3;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'BACKLOG-004'), 0, 'pos: no comment → silent');

    my (undef, $errs) = parse_and_validate_backlog(
        "## Task: Foo\n\n### Task-Type: chore\n### Priority: Low\n\nbody <!-- bad --> here\n");
    cmp_ok(has_rule($errs, 'BACKLOG-004'), '>=', 1, 'neg: HTML comment fires');

    # Fence-aware: comment inside fenced code block is ignored.
    my $fenced = join('',
        "## Task: Foo\n\n",
        "### Task-Type: chore\n### Priority: Low\n\n",
        "Example:\n",
        "```\n",
        "<!-- example comment -->\n",
        "```\n",
    );
    my (undef, $f_errs) = parse_and_validate_backlog($fenced);
    is(has_rule($f_errs, 'BACKLOG-004'), 0, 'pos-fence: comment in fence → silent');
};

#==============================================================================
# BACKLOG-005 (struck-through titles)
#==============================================================================
subtest 'TC-VAL-BACKLOG-005' => sub {
    plan tests => 3;
    my (undef, $clean) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($clean, 'BACKLOG-005'), 0, 'pos: clean title silent');

    my (undef, $tilde) = parse_and_validate_backlog(
        "## Task: ~~Foo~~\n\n### Task-Type: chore\n### Priority: Low\n");
    cmp_ok(has_rule($tilde, 'BACKLOG-005'), '>=', 1, 'neg-tilde: ~~ fires');

    my (undef, $tick) = parse_and_validate_backlog(
        "## Task: Foo \x{2713}\n\n### Task-Type: chore\n### Priority: Low\n");
    cmp_ok(has_rule($tick, 'BACKLOG-005'), '>=', 1, 'neg-tick: ✓ fires');
};

#==============================================================================
# BACKLOG-007 (warning: a metadata-shaped subsection). Since Task 275.3 a
# `### Key: value` after body is not metadata — the leading block has closed —
# so it parses as a subsection, and this rule warns on the shape.
#==============================================================================
subtest 'TC-VAL-BACKLOG-007' => sub {
    plan tests => 3;
    my (undef, $canon) = parse_and_validate_backlog($valid_backlog_entry);
    is(has_rule($canon, 'BACKLOG-007'), 0, 'pos: canonical → silent');

    my (undef, $errs) = parse_and_validate_backlog(
        "## Task: Foo\n\nprose first\n\n### Task-Type: chore\n### Priority: Low\n");
    cmp_ok(has_rule($errs, 'BACKLOG-007'), '>=', 1, 'neg: metadata-shaped headings after body warn');
    my ($w) = get_rule($errs, 'BACKLOG-007');
    is($w->{severity}, 'warning', 'severity is warning');
};

#==============================================================================
# CHANGELOG-001 (single # Changelog header)
#==============================================================================
subtest 'TC-VAL-CHANGELOG-001' => sub {
    plan tests => 3;
    my $valid = "# Changelog\n\n## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n";
    my (undef, $clean) = parse_and_validate_changelog($valid);
    is(has_rule($clean, 'CHANGELOG-001'), 0, 'pos: one header → silent');

    my (undef, $zero) = parse_and_validate_changelog(
        "## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n");
    cmp_ok(has_rule($zero, 'CHANGELOG-001'), '>=', 1, 'neg-zero: missing fires');

    my (undef, $multi) = parse_and_validate_changelog(
        "# Changelog\n# Changelog\n\n## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n");
    cmp_ok(has_rule($multi, 'CHANGELOG-001'), '>=', 1, 'neg-multi: 2 headers fire');
};

#==============================================================================
# CHANGELOG-002 (Status + Impact required)
#==============================================================================
subtest 'TC-VAL-CHANGELOG-002' => sub {
    plan tests => 3;
    my $valid = "# Changelog\n\n## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n";
    my (undef, $clean) = parse_and_validate_changelog($valid);
    is(has_rule($clean, 'CHANGELOG-002'), 0, 'pos: both fields silent');

    my (undef, $no_status) = parse_and_validate_changelog(
        "# Changelog\n\n## Task 131: Foo\n\n### Impact: Feature\n");
    cmp_ok(has_rule($no_status, 'CHANGELOG-002'), '>=', 1, 'neg: missing Status fires');

    my (undef, $no_impact) = parse_and_validate_changelog(
        "# Changelog\n\n## Task 131: Foo\n\n### Status: Complete\n");
    cmp_ok(has_rule($no_impact, 'CHANGELOG-002'), '>=', 1, 'neg: missing Impact fires');
};

#==============================================================================
# CHANGELOG-003 (subsection order)
#==============================================================================
subtest 'TC-VAL-CHANGELOG-003' => sub {
    plan tests => 3;
    my $valid = join('',
        "# Changelog\n\n",
        "## Task 131: Foo\n\n",
        "### Status: x\n### Impact: y\n\n",
        "### Changes\n- a\n", "\n",
        "### Notable\n- b\n", "\n",
        "### Retired Backlog Items\n#### bar\n",
    );
    my (undef, $clean) = parse_and_validate_changelog($valid);
    is(has_rule($clean, 'CHANGELOG-003'), 0, 'pos: canonical order silent');

    my $extras = join('',
        "# Changelog\n\n",
        "## Task 131: Foo\n\n",
        "### Status: x\n### Impact: y\n\n",
        "### Changes\n- a\n", "\n",
        "### Notable\n- b\n", "\n",
        "### Retired Backlog Items\n#### bar\n", "\n",
        "### Future Work\n- c\n",
    );
    my (undef, $clean2) = parse_and_validate_changelog($extras);
    is(has_rule($clean2, 'CHANGELOG-003'), 0, 'pos-extra: trailing extras allowed');

    my $bad = join('',
        "# Changelog\n\n",
        "## Task 131: Foo\n\n",
        "### Status: x\n### Impact: y\n\n",
        "### Notable\n- b\n", "\n",
        "### Changes\n- a\n",
    );
    my (undef, $errs) = parse_and_validate_changelog($bad);
    cmp_ok(has_rule($errs, 'CHANGELOG-003'), '>=', 1, 'neg: Notable before Changes fires');
};

#==============================================================================
# CHANGELOG-004 (warning: a metadata-shaped subsection) — same shape as BACKLOG-007
#==============================================================================
subtest 'TC-VAL-CHANGELOG-004' => sub {
    plan tests => 2;
    my $valid = "# Changelog\n\n## Task 131: Foo\n\n### Status: x\n### Impact: y\n\nbody\n";
    my (undef, $clean) = parse_and_validate_changelog($valid);
    is(has_rule($clean, 'CHANGELOG-004'), 0, 'pos: canonical silent');

    my $bad = "# Changelog\n\n## Task 131: Foo\n\nbody first\n\n### Status: x\n### Impact: y\n";
    my (undef, $errs) = parse_and_validate_changelog($bad);
    cmp_ok(has_rule($errs, 'CHANGELOG-004'), '>=', 1, 'neg: metadata-shaped headings after body warn');
};

#==============================================================================
# CHANGELOG-005 (warning: stale project name in intro) — Task 184
# Intro-scoped exactly like CHANGELOG-001: the body legitimately carries
# historical "(CIG)" fragments in retired Task-59 entries, which must not fire.
#==============================================================================
subtest 'TC-VAL-CHANGELOG-005' => sub {
    plan tests => 5;

    my $stale_intro = join('',
        "# Changelog\n\n",
        "All notable changes to the Code Implementation Guide (CIG) project are documented in this file, organized by task.\n\n",
        "## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n",
    );
    my (undef, $stale) = parse_and_validate_changelog($stale_intro);
    cmp_ok(has_rule($stale, 'CHANGELOG-005'), '>=', 1, 'neg: stale intro fires CHANGELOG-005');
    my ($w) = get_rule($stale, 'CHANGELOG-005');
    is($w->{severity}, 'warning', 'severity is warning');
    is($w->{line}, 1, 'reports line 1');

    my $canon_intro = join('',
        "# Changelog\n\n",
        "All notable changes to the Coding with Files (CWF) project are documented in this file, organized by task.\n\n",
        "## Task 131: Foo\n\n### Status: Complete\n### Impact: Feature\n",
    );
    my (undef, $canon) = parse_and_validate_changelog($canon_intro);
    is(has_rule($canon, 'CHANGELOG-005'), 0, 'pos: canonical intro → silent');

    # Intro-scoping proof: canonical intro, but a retired-entry body mentions "(CIG)".
    my $body_only = join('',
        "# Changelog\n\n",
        "All notable changes to the Coding with Files (CWF) project are documented in this file, organized by task.\n\n",
        "## Task 59: Rebrand\n\n### Status: Complete\n### Impact: Feature\n\n",
        "### Changes\n- Renamed from Code Implementation Guide (CIG) to Coding with Files.\n",
    );
    my (undef, $body) = parse_and_validate_changelog($body_only);
    is(has_rule($body, 'CHANGELOG-005'), 0, 'pos: body-only "(CIG)" → silent (intro-scoped)');
};

#==============================================================================
# TC-VAL-FENCE-INVARIANT — single fixture with all "violators" in one fence.
# All validator rules silent on the fenced content; the file-wide single-source
# fence map prevents disagreement between rules.
#==============================================================================
subtest 'TC-VAL-FENCE-INVARIANT' => sub {
    plan tests => 4;
    my $bytes = join('',
        "## Task: Foo\n\n",
        "### Task-Type: chore\n### Priority: Low\n\n",
        "Fenced examples:\n",
        "```\n",
        "<!-- foo -->\n",
        "## ~~StruckThrough~~\n",
        "#### body-h4\n",
        "### Changes\n",
        "### Status: x\n",
        "```\n",
    );
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-004'), 0, 'BACKLOG-004 silent on fenced HTML comment');
    is(has_rule($errs, 'BACKLOG-005'), 0, 'BACKLOG-005 silent on fenced struck title');
    is(has_rule($errs, 'BACKLOG-001'), 0, 'BACKLOG-001 silent (real metadata present)');
    is(has_rule($errs, 'BACKLOG-002'), 0, 'BACKLOG-002 silent');
};

#==============================================================================
# Retired-rule regression: Task 131's BACKLOG-003 (body lines `^---$`) and
# BACKLOG-006 (body lines `^####`) are RETIRED in Task 132. Assert that
# fixtures which would have failed those rules now pass cleanly.
#==============================================================================
subtest 'retired BACKLOG-003: body line `---` no longer fires' => sub {
    plan tests => 2;
    my $bytes = "## Task: Foo\n\n### Task-Type: chore\n### Priority: Low\n\nbody before\n---\nbody after\n";
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-003'), 0, 'BACKLOG-003 not fired');
    is(scalar(grep { ($_->{severity}//'error') eq 'error' } @$errs), 0, 'no errors');
};

subtest 'retired BACKLOG-006: body line `#### Sub` no longer fires' => sub {
    plan tests => 2;
    my $bytes = "## Task: Foo\n\n### Task-Type: chore\n### Priority: Low\n\nbody\n#### Sub heading\nmore body\n";
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-006'), 0, 'BACKLOG-006 not fired');
    is(scalar(grep { ($_->{severity}//'error') eq 'error' } @$errs), 0, 'no errors');
};

#==============================================================================
# BACKLOG-000 (minimum structural contract) — Task 190
# Scans the intro region (whole file when zero entries); flags foreign
# heading/list structure while leaving empty/intro-only/real backlogs clean.
#==============================================================================
subtest 'TC-1 BACKLOG-000 foreign heading fires' => sub {
    plan tests => 1;
    my (undef, $errs) = parse_and_validate_backlog("## Sprint 1\n\n- item\n");
    cmp_ok(has_rule($errs, 'BACKLOG-000'), '>=', 1, 'foreign ## heading (zero entries) fires');
};

subtest 'TC-2 BACKLOG-000 foreign list, leading H1 exempt' => sub {
    plan tests => 2;
    my (undef, $errs) = parse_and_validate_backlog("# My Backlog\n\n- buy milk\n- fix bug\n");
    my ($e) = get_rule($errs, 'BACKLOG-000');
    ok($e, 'a BACKLOG-000 error is present');
    is($e->{line}, 3, 'first list item (line 3) flagged; leading H1 itself does not fire');
};

subtest 'TC-3 BACKLOG-000 empty/whitespace clean' => sub {
    plan tests => 2;
    my (undef, $empty) = parse_and_validate_backlog("");
    is(has_rule($empty, 'BACKLOG-000'), 0, 'empty file → silent');
    my (undef, $ws) = parse_and_validate_backlog("\n\n");
    is(has_rule($ws, 'BACKLOG-000'), 0, 'whitespace-only → silent');
};

subtest 'TC-4 BACKLOG-000 intro-only conformant clean' => sub {
    plan tests => 1;
    my (undef, $errs) = parse_and_validate_backlog("# Backlog\n\nIntro paragraph.\n");
    is(has_rule($errs, 'BACKLOG-000'), 0, 'H1 + prose intro → silent');
};

subtest 'TC-5 BACKLOG-000 live-file shape (body ## not scanned)' => sub {
    plan tests => 1;
    my $bytes = join('',
        "# CWF System Backlog\n\n",
        "Some intro prose.\n\n",
        "## Task: Real entry\n\n",
        "### Task-Type: chore\n### Priority: Low\n\n",
        "body line\n",
        "## How Task Status Works\n",       # body heading, beyond intro region
        "more body\n",
    );
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-000'), 0, 'real entry; body ## not scanned → silent');
};

subtest 'TC-6 BACKLOG-000 legacy heading-bearing routes to entries, silent' => sub {
    plan tests => 1;
    # Heading-bearing legacy (**Field**: bodies) parses to a real entry, so the
    # intro region collapses to nothing — BACKLOG-000 stays silent (it routes to
    # normalise via the unrelated BACKLOG-001, not blocked here). KD4.
    my $bytes = "## Task: Legacy entry\n\n**Task-Type**: chore\n**Priority**: Low\n\nbody\n";
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-000'), 0, 'heading-bearing legacy → BACKLOG-000 silent');
};

subtest 'TC-7 BACKLOG-000 message content (no verbatim echo)' => sub {
    plan tests => 3;
    my (undef, $errs) = parse_and_validate_backlog("## Sprint Planning\n");
    my ($e) = get_rule($errs, 'BACKLOG-000');
    like($e->{message}, qr/unmanaged heading at line 1/, 'names kind + line');
    like($e->{message}, qr/cwf-backlog-manager\.md/, 'points to the format reference');
    unlike($e->{message}, qr/Sprint Planning/, 'does not echo the offending line text');
};

subtest 'TC-8 BACKLOG-000 fenced heading silent (intro fence skip)' => sub {
    plan tests => 1;
    # Zero-entry file whose only heading lives inside a closed fence: the fence
    # map skips it, so no false positive.
    my $bytes = join('',
        "# Backlog\n\n",
        "```\n",
        "## fenced heading\n",
        "```\n\n",
        "prose\n",
    );
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-000'), 0, 'heading inside fence → silent');
};

subtest 'TC-9 BACKLOG-000 unterminated leading fence (accepted boundary)' => sub {
    plan tests => 1;
    # Documented accepted limitation: an unclosed leading fence marks every
    # subsequent line in-fence to EOF, so foreign content passes silently. This
    # test pins the boundary so a future fence-map change can't shift it unseen.
    my $bytes = "```\n## heading\n- item\n";
    my (undef, $errs) = parse_and_validate_backlog($bytes);
    is(has_rule($errs, 'BACKLOG-000'), 0, 'unterminated leading fence → silent (accepted)');
};

subtest 'TC-10 BACKLOG-000 tab-delimited H1 exempt' => sub {
    plan tests => 1;
    my (undef, $errs) = parse_and_validate_backlog("#\tBacklog\n\nprose\n");
    is(has_rule($errs, 'BACKLOG-000'), 0, 'tab-delimited leading H1 exempt → silent');
};

#==============================================================================
# Task 301 — UID rules (TC-7)
#==============================================================================

my $U = 'A' x 22;
sub uid_entry { my ($title, $uid_line) = @_;
    return "## Task: $title\n\n" . ($uid_line // '') . "### Task-Type: chore\n### Priority: Low\n\nbody\n" }
sub severity_of { my ($errs, $rule) = @_; my ($e) = get_rule($errs, $rule); return $e && $e->{severity} }

subtest 'TC-7 BACKLOG-010: no UID is one warning per file, naming normalise' => sub {
    plan tests => 4;
    my (undef, $errs) = parse_and_validate_backlog(uid_entry('A') . "\n" . uid_entry('B'));
    my @w = get_rule($errs, 'BACKLOG-010');
    is(scalar @w, 1, 'one record for the file');
    is($w[0]{severity}, 'warning', 'a warning: the file stays writable');
    like($w[0]{message}, qr/2 entries have no UID.*backlog-manager normalise/, 'counts them, names the repair');
    my (undef, $ok) = parse_and_validate_backlog(uid_entry('A', "### UID: $U\n"));
    is(has_rule($ok, 'BACKLOG-010'), 0, 'an entry with a UID → silent');
};

subtest 'TC-7 BACKLOG-011: malformed, misspelt or doubled UID' => sub {
    plan tests => 4;
    for my $case (["### UID: short\n", 'malformed'], ["### Uid: $U\n", 'spelled'],
                  ["### UID: $U\n### UID: $U-2\n", 'more than one']) {
        my (undef, $errs) = parse_and_validate_backlog(uid_entry('A', $case->[0]));
        like(join("\n", map { $_->{message} } get_rule($errs, 'BACKLOG-011')), qr/\Q$case->[1]\E/,
             "BACKLOG-011: $case->[1]");
    }
    my (undef, $errs) = parse_and_validate_backlog(uid_entry('A', "### UID: short\n"));
    is(severity_of($errs, 'BACKLOG-011'), 'error', 'an error');
};

my $CL_HEAD = "# Changelog\n\n## Task 7: Seven\n\n### Status: Complete\n### Impact: x\n\n"
            . "### Retired Backlog Items\n\n";

subtest 'TC-7 CHANGELOG-008/009: missing, malformed, misplaced and second UID comments' => sub {
    plan tests => 7;
    my (undef, $none) = parse_and_validate_changelog($CL_HEAD . "#### One\n\nbody\n");
    is(severity_of($none, 'CHANGELOG-008'), 'warning', 'a block with no UID: CHANGELOG-008 warning');
    my (undef, $good) = parse_and_validate_changelog($CL_HEAD . "#### One\n\n<!-- UID: $U -->\n\nbody\n");
    is(has_rule($good, 'CHANGELOG-008') + has_rule($good, 'CHANGELOG-009'), 0, 'canonical → silent');
    for my $case (["#### One\n\n<!--uid:$U-->\n\nbody\n",                    'malformed'],
                  ["#### One\n\n<!-- UID: bad -->\n\nbody\n",                'malformed'],
                  ["#### One\n\nbody\n<!-- UID: $U -->\n",                   'not directly under'],
                  ["#### One\n\n<!-- UID: $U -->\n\nbody\n<!-- UID: $U-2 -->\n", 'second UID comment']) {
        my (undef, $errs) = parse_and_validate_changelog($CL_HEAD . $case->[0]);
        like(join("\n", map { $_->{message} } get_rule($errs, 'CHANGELOG-009')), qr/\Q$case->[1]\E/,
             "CHANGELOG-009: $case->[1]");
    }
    my (undef, $note) = parse_and_validate_changelog(
        $CL_HEAD . "#### One\n\n<!-- UID: $U -->\n\nbody\n\n<!-- Note: retired early -->\n");
    is(has_rule($note, 'CHANGELOG-009'), 0, 'an ordinary <!-- Note --> is not a UID comment');
};

subtest 'TC-7 CHANGELOG-010: a duplicated task number calls for a human merge' => sub {
    plan tests => 4;
    my $cl = "# Changelog\n\n## Task 7: Seven\n\n### Status: In Progress\n### Impact: x\n\n"
           . "## Task 8: Eight\n\n### Status: Complete\n### Impact: y\n\n"
           . "## Task 7: Seven again\n\n### Status: Complete\n### Impact: z\n";
    my (undef, $errs) = parse_and_validate_changelog($cl);
    my @d = get_rule($errs, 'CHANGELOG-010');
    is(scalar @d, 1, 'one record per duplicated number');
    is($d[0]{severity}, 'error', 'an error');
    like($d[0]{message}, qr/Task 7 has 2 CHANGELOG entries \(lines 3, 13\)/, 'names every line');
    like($d[0]{message}, qr/merge them by hand.*human-mediated edit.*No command repairs this.*before running `backlog-manager normalise`/,
         'calls for a human-mediated merge, before normalise');
};

subtest 'TC-7 GLOBAL-004: a UID stored twice; a crashed retire names the repair' => sub {
    plan tests => 4;
    require CWF::Backlog;
    my $bl_path = write_tmp("# B\n\n" . uid_entry('One', "### UID: $U\n"));
    my $cl_path = write_tmp($CL_HEAD . "#### One\n\n<!-- UID: $U -->\n\nbody\n");
    my ($bl) = parse_backlog_tree($bl_path);
    my ($cl) = parse_changelog_tree($cl_path);
    my ($e) = @{ CWF::Backlog::validate_uid_uniqueness($bl, $cl, 'BACKLOG.md', 'CHANGELOG.md') };
    is($e && $e->{rule}, 'GLOBAL-004', 'reported');
    is($e && $e->{severity}, 'error', 'an error');
    like($e && $e->{message}, qr/retire --uid=$U --task=7/, 'a live/retired pair names retire');
    my ($bl2) = parse_backlog_tree(write_tmp("# B\n\n" . uid_entry('One', "### UID: $U\n")
                                           . "\n" . uid_entry('Two', "### UID: $U\n")));
    my ($e2) = @{ CWF::Backlog::validate_uid_uniqueness($bl2, undef, 'BACKLOG.md', 'CHANGELOG.md') };
    like($e2 && $e2->{message}, qr/by hand/, 'two live entries: a hand correction');
};

done_testing;
