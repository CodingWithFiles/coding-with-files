#!/usr/bin/env perl
#
# backlog-structure.t — the entry parser on the one heading rule (Task 275.3,
# c- D12, D13).
#
# Before: an entry ended only at the next entry heading, so a non-entry `##`
# heading was absorbed into the entry above it; a task number was an integer, so
# `## Task 275.2:` was intro and 275.1 == 275.10; a metadata-shaped `###` after
# body was hoisted into the metadata block on the next write; and nothing stopped
# a tree like that from being written back.
#
# Library-level cases. The CLI writers are in t/backlog-manager.t.
#
use strict;
use warnings;
use utf8;

use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use CWF::Backlog qw(
    parse_backlog_tree parse_changelog_tree serialize_tree write_tree
    validate_backlog_tree validate_changelog_tree
    find_changelog_entry_by_task_num
);
CWFTest::Fixtures::tap_utf8();

my $FX  = "$FindBin::Bin/fixtures/backlog-structure";
my $TMP = tempdir(CLEANUP => 1);

sub rules_of { my ($errs) = @_; return [ map { $_->{rule} } @$errs ] }

sub slurp {
    my ($p) = @_;
    return CWFTest::Fixtures::must_read_text($p);
}

sub spew {
    my ($p, $bytes) = @_;
    CWFTest::Fixtures::write_file($p, $bytes);
    return $p;
}

subtest 'D12: a non-entry ## heading inside the entry region is an error, not body' => sub {
    plan tests => 6;
    my ($tree, $errs) = parse_backlog_tree("$FX/backlog-stray.md");
    my @stray = grep { $_->{rule} eq 'BACKLOG-008' } @$errs;
    is(scalar @stray, 1, 'one BACKLOG-008');
    is($stray[0]{line}, 12, 'at the stray heading line');
    unlike($stray[0]{message}, qr/How Task Status Works/, 'the message never echoes the heading');
    is(scalar @{$tree->{entries}}, 2, 'both entries still parse');
    my $first = join '', @{$tree->{entries}[0]{body_raw}},
                         map { @{$_->{body_raw}} } @{$tree->{entries}[0]{subsections}};
    unlike($first, qr/Stray prose/, 'the stray region is not absorbed into the entry above');
    ok($tree->{_structure_invalid}, 'the tree is marked structurally invalid');
};

subtest 'D12: write_tree refuses a structurally invalid tree, before any I/O' => sub {
    plan tests => 2;
    my ($tree) = parse_backlog_tree("$FX/backlog-stray.md");
    my $out = "$TMP/never-written.md";
    ok(!eval { write_tree($out, $tree); 1 }, 'write_tree dies');
    ok(!-e $out, 'and nothing is written');
};

subtest 'D12: fences that do not close, or that swallow an entry heading' => sub {
    plan tests => 2;
    my (undef, $e1) = parse_backlog_tree("$FX/backlog-unclosed-fence.md");
    ok((grep { $_ eq 'BACKLOG-009' } @{ rules_of($e1) }), 'an unclosed fence is BACKLOG-009');
    my (undef, $e2) = parse_backlog_tree("$FX/backlog-entry-in-fence.md");
    ok((grep { $_ eq 'BACKLOG-009' } @{ rules_of($e2) }),
       'an entry heading inside a fence is BACKLOG-009, even when the file closes');
};

subtest 'D12: a metadata-shaped ### after body is a subsection, and stays put' => sub {
    plan tests => 5;
    my $path = "$FX/backlog-meta-after-body.md";
    my ($tree, $errs) = parse_backlog_tree($path);
    my $e = $tree->{entries}[0];
    is(scalar @{$e->{metadata}}, 2, 'two metadata fields, from the leading block only');
    is_deeply([ map { $_->{name} } @{$e->{subsections}} ], ['Priority: Low'],
              'the later heading is a subsection named with its whole text');
    is(serialize_tree($tree), slurp($path), 'the round trip is byte-identical: nothing is hoisted');
    my $warn = grep { $_->{rule} eq 'BACKLOG-007' && $_->{severity} eq 'warning' }
               @{ validate_backlog_tree($tree, $path) };
    ok($warn, 'and BACKLOG-007 warns about a metadata-shaped subsection');
    is_deeply(rules_of($errs), [], 'with no parse error');
};

subtest 'D12: write_tree refuses a mutator-built tree that would re-parse differently' => sub {
    plan tests => 2;
    my ($tree) = parse_backlog_tree("$FX/backlog-unclosed-fence.md" =~ s/unclosed-fence/meta-after-body/r);
    my $e = $tree->{entries}[0];
    # A first subsection with a metadata-shaped name and no body before it would
    # be written straight into the still-open leading block and read back as
    # metadata.
    @{$e->{body_raw}} = ();
    my $out = "$TMP/hoist.md";
    ok(!eval { write_tree($out, $tree); 1 }, 'write_tree dies on the round-trip mismatch');
    ok(!-e $out, 'and nothing is written');
};

subtest 'D13: a task number is a canonical string' => sub {
    plan tests => 7;
    my ($tree, $errs) = parse_changelog_tree("$FX/changelog-subtasks.md");
    is_deeply([ map { $_->{task_num} } @{$tree->{entries}} ], ['275.10', '275.1', '275.3.1'],
              'dotted numbers are entries, stored as strings');
    for my $n ('275.1', '275.10', '275.3.1') {
        my @hits = find_changelog_entry_by_task_num($tree, $n);
        is(join(',', map { $_->[0]{task_num} } @hits), $n, "$n looks up only itself");
    }
    my @stray = grep { $_->{rule} eq 'CHANGELOG-006' } @$errs;
    is(scalar @stray, 1, 'a leading-zero number is not an entry: CHANGELOG-006');
    my $canon = CWF::Backlog->can('canonical_task_num');
    ok($canon && $canon->('275.3') && $canon->('1') && $canon->('10.2'),
       'canonical_task_num accepts canonical numbers');
    # A zero component is not a task number (Task 289.2, D1), so 0 and 10.0 go.
    ok($canon && !grep { $canon->($_) } ('0275', '275.03', '275.', '', 'x', '275..3', '0', '10.0'),
       'and refuses leading zeros, zero components and malformed ones');
};

subtest 'D12: CHANGELOG-003 checks order across an unknown subsection' => sub {
    plan tests => 1;
    my ($tree) = parse_changelog_tree("$FX/changelog-order.md");
    ok((grep { $_->{rule} eq 'CHANGELOG-003' } @{ validate_changelog_tree($tree) }),
       'Changes after Notable is out of order even with Background between them');
};

subtest 'D12: GLOBAL-002 checks the raw heading line, before any trim' => sub {
    plan tests => 2;
    my $bl = spew("$TMP/control.md",
        "# CWF System Backlog\n\n## Task: Title ends in a control\x01\n\n"
      . "### Task-Type: chore\n### Priority: Medium\n\nBody.\n\n### Sub ends in one\x02\n\nMore.\n");
    my (undef, $errs) = parse_backlog_tree($bl);
    my @lines = map { $_->{line} } grep { $_->{rule} eq 'GLOBAL-002' } @$errs;
    ok((grep { $_ == 3 } @lines), 'the entry title');
    ok((grep { $_ == 10 } @lines), 'the subsection title');
};

done_testing;
