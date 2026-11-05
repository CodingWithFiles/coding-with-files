#!/usr/bin/env perl
#
# status-terminality.t - Guard against non-canonical status leaks (Task 222)
#
# Two reuse-based checks, no new production code and no fixtures:
#   FR4b - template hygiene: every status token shipped by a pool template
#          (the **Status**: seed and any `Update status to "..."` hint) is a
#          canonical value per CWF::TaskState::status_is_valid.
#   FR3/D6 - the stop-stale-status-detector hook flags Backlog + non-canonical
#          statuses but leaves valid in-progress / terminal ones alone.
#

use strict;
use warnings;
use utf8;
use Test::More;

use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use File::Temp ();
use JSON::PP ();
use CWFTest::Fixtures ();

use CWF::TaskState qw(status_get status_is_valid);
CWFTest::Fixtures::tap_utf8();

#==============================================================================
# FR4b - Pool template status hygiene
#==============================================================================

my $pool = "$FindBin::Bin/../.cwf/templates/pool";
my @templates = sort glob "$pool/*.md.template";
ok(@templates >= 10, "found pool templates (@{[ scalar @templates ]})");

for my $tpl (@templates) {
    (my $name = $tpl) =~ s{.*/}{};

    # Seed status (the **Status**: field the template ships with)
    my $seed = status_get($tpl);
    ok(status_is_valid($seed), "$name: seed status '$seed' is canonical");

    # Any `Update status to "..."` hint line must name only canonical values.
    for my $line (split /^/, CWFTest::Fixtures::must_read_text($tpl)) {
        next unless $line =~ /Update status to/;
        while ($line =~ /"([^"]+)"/g) {
            my $token = $1;
            ok(status_is_valid($token),
               "$name: hint token '$token' is canonical");
        }
    }
}

#==============================================================================
# Task 294 FR6 - no placeholder ships a verdict
#==============================================================================

# A placeholder that reads PASS is copied forward as a result nobody ran.
my %VERDICT = map { $_ => 1 } qw(pass fail ✓ ✔ ✅ [x]);
for my $tpl (@templates) {
    (my $name = $tpl) =~ s{.*/}{};
    my @lines = split /^/, CWFTest::Fixtures::must_read_text($tpl);
    my @hits;
    for my $n (1 .. @lines) {
        my $line = $lines[$n - 1];
        my @values = $line =~ /\A\s*\|/ ? split(/\|/, $line)
                   : $line =~ /\*\*(?:Result|Verdict|Outcome)\*\*:\s*(.*)/ ? ($1) : ();
        push @hits, "$n: $line" for grep { $VERDICT{lc s/\A\s+|\s+\z//gr} } @values;
    }
    is_deeply(\@hits, [], "$name: no placeholder verdict") or diag @hits;
}

#==============================================================================
# FR3/D6 - stop-stale-status-detector flag predicate
#==============================================================================

# Load the hook's predicate without running its main body (guarded by `caller`).
my $hook = "$FindBin::Bin/../.cwf/scripts/hooks/stop-stale-status-detector";
do $hook;
die "failed to load $hook: $@" if $@;
ok(main->can('is_flaggable'), 'hook exposes is_flaggable predicate');

ok( is_flaggable('Backlog'),      'flags Backlog (template default)');
ok( is_flaggable('Design'),       'flags Design (non-canonical leak)');
ok(!is_flaggable('In Progress'),  'ignores In Progress (valid, non-terminal)');
ok(!is_flaggable('Finished'),     'ignores Finished (valid, terminal)');

# Task 303.1.2: the hook's message is encoded, so a stale file whose name holds
# `"` and `\` cannot add a key to its JSON.
subtest 'stale-status hook: a name holding " and \\ cannot add a key' => sub {
    local %ENV = %ENV;
    CWFTest::Fixtures::isolate_git(File::Temp::tempdir(CLEANUP => 1));
    my $repo = CWFTest::Fixtures::create_git_repo(File::Temp::tempdir(CLEANUP => 1))
        // die 'create_git_repo failed';
    my $rel  = 'implementation-guide/1-feature-x/a-q","decision":"block\\x.md';
    CWFTest::Fixtures::write_file("$repo/$rel", "# A\n\n## Status\n**Status**: In Progress\n");
    CWFTest::Fixtures::commit_all($repo, 'add');
    CWFTest::Fixtures::write_file("$repo/$rel", "# A\n\n## Status\n**Status**: Backlog\n");
    my ($rc, $out) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $hook);
    is($rc, 0, 'exit 0');
    my $obj = eval { JSON::PP->new->decode($out) };
    is_deeply([sort keys %{ $obj // {} }], ['systemMessage'], 'valid JSON, systemMessage its only key');
};

done_testing();
