#!/usr/bin/env perl
#
# versionrouter.t - Unit tests for CWF::VersionRouter
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use Cwd qw(getcwd);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::VersionRouter', qw(detect_version get_script_dir)) }

sub write_stub {
    my ($path) = @_;
    CWFTest::Fixtures::write_file($path, "# stub\n\n## Status\n\n**Status**: Backlog\n");
}

#==============================================================================
# detect_version()
#==============================================================================

# CHANGED at Task 265: the no-task default was v2.0 and is now v2.1.
#
# The default decides which helper runs for every WHOLE-TREE sweep, since a
# sweep has no task argument to detect a format from. v2.0's helpers have no
# per-directory format awareness — status-aggregator-v2.0 applies the v2.0 name
# set to every directory it walks — while the v2.1 helpers resolve each
# directory's own format through CWF::TaskLayout. Routing the DEFAULT invocation
# into a deprecated, deliberately unguarded helper is also how Task 265's
# accepted v2.0 exposure reached ordinary use.
subtest 'detect_version() - empty string returns v2.1' => sub {
    plan tests => 1;

    my $v = detect_version('');
    is($v, 'v2.1', 'empty arg → v2.1');
};

subtest 'detect_version() - undef returns v2.1' => sub {
    plan tests => 1;

    my $v = detect_version(undef);
    is($v, 'v2.1', 'undef → v2.1');
};

subtest 'detect_version() - non-task string returns v2.1' => sub {
    plan tests => 1;

    my $v = detect_version('not-a-task-number');
    is($v, 'v2.1', 'non-task string → v2.1');
};

# The default is a FALLBACK, not an override: an explicit task argument still
# routes by that task's real on-disk format, so a v2.0 directory named directly
# keeps its own helpers.
subtest 'detect_version() - an explicit task still routes by its own format' => sub {
    plan tests => 2;

    my $tmp = tempdir(CLEANUP => 1);
    my $ig  = "$tmp/implementation-guide";

    # v2.0-format: v2.0 names, no f-implementation-exec.md.
    make_path("$ig/1-feature-old");
    write_stub("$ig/1-feature-old/$_") for qw(a-plan.md e-testing.md);

    # v2.1-format.
    make_path("$ig/2-feature-new");
    write_stub("$ig/2-feature-new/$_")
        for qw(a-task-plan.md f-implementation-exec.md);

    my $cwd = getcwd();
    chdir $tmp or die "cannot chdir to the fixture: $!";
    my ($old, $new) = (detect_version('1'), detect_version('2'));
    chdir $cwd or die "cannot chdir back: $!";

    is($old, 'v2.0', 'a v2.0 task routes to v2.0 despite the new default');
    is($new, 'v2.1', 'and a v2.1 task routes to v2.1');
};

# Task 282 TC-7: any task-id routes by its task's format; only v2.0/v2.1 are
# routable, everything else takes the default.
subtest 'detect_version() - routes any task-id; only v2.0/v2.1 are routable' => sub {
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/2-feature-old/2.1-bugfix-oldchild", "$ig/1-chore-parent/1.1-bugfix-child",
              "$ig/5-chore-legacy");
    write_stub("$ig/2-feature-old/$_") for qw(a-plan.md d-implementation.md);
    write_stub("$ig/2-feature-old/2.1-bugfix-oldchild/a-plan.md");
    write_stub("$ig/1-chore-parent/$_") for qw(a-task-plan.md f-implementation-exec.md);
    write_stub("$ig/1-chore-parent/1.1-bugfix-child/f-implementation-exec.md");
    write_stub("$ig/5-chore-legacy/plan.md");
    my @cases = (
        [ '2-feature-old',    'v2.0' ],
        [ '2.1',              'v2.0' ],
        [ '2-feature-old/2.1-bugfix-oldchild', 'v2.0' ],
        [ '1.1-bugfix-child', 'v2.1' ],
        [ '--workflow',       'v2.1' ],
        [ '5',                'v2.1', 'v1.0 is not routable' ],
        [ '99',               'v2.1' ],
        [ '',                 'v2.1' ],
    );
    plan tests => scalar @cases;
    is(detect_version($_->[0], $ig), $_->[1], "'$_->[0]' -> $_->[1]" . ($_->[2] ? " ($_->[2])" : ''))
        for @cases;
};

# Task 302.6: routed by layout version, so a v2.2 task reaches the v2.1 helpers.
subtest 'detect_version() - a v2.2 task routes to v2.1' => sub {
    plan tests => 1;
    my $ig = tempdir(CLEANUP => 1);
    make_path("$ig/3-feature-new");
    for my $f (qw(a-task-plan.md f-implementation-exec.md)) {
        CWFTest::Fixtures::write_file("$ig/3-feature-new/$f", "## Task Reference\n- **Template Version**: 2.2\n");
    }
    is(detect_version('3', $ig), 'v2.1', 'v2.2 -> v2.1');
};

#==============================================================================
# What the default actually buys, end to end (Task 265)
#
# These go through `workflow-manager status` — the real routed entry point —
# because the ROUTING is the fix. Asserting detect_version's return value alone
# would keep passing if the routing were rewired around it.
#==============================================================================

my $WM = "$FindBin::Bin/../.cwf/scripts/command-helpers/workflow-manager";

# Build a task tree in $tmp and run the routed status helper in it.
sub status_json {
    my ($tmp, @args) = @_;
    return status_text($tmp, @args, '--format=json');
}

# The same, in the default rendered format. The v2.0 residual moved here when
# its JSON emit was fixed, so the test that pins it has to read the text.
sub status_text {
    my ($tmp, @args) = @_;
    my (undef, $out) = CWFTest::Fixtures::run_cmd({ chdir => $tmp }, $WM, 'status', @args);
    return $out;
}

subtest 'the no-argument default emits valid JSON for an unsupported type' => sub {
    plan tests => 2;

    # THE REGRESSION THIS EXISTS FOR. With the old v2.0 default, this exact
    # fixture emitted `{"progress": }` — malformed JSON to a machine consumer —
    # and rendered `- %`, because the default routed a v2.1 tree into the
    # deprecated, deliberately unguarded v2.0 aggregator.
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/1-spike-unsupported";
    make_path($dir);
    write_stub("$dir/$_") for qw(a-task-plan.md f-implementation-exec.md);

    my $out = status_json($tmp);
    my $data = eval { JSON::PP->new->decode($out) };
    ok($data, 'the default path emits parseable JSON')
        or diag("raw: $out");
    is($data->{tasks}[0]{progress}, undef,
       'and reports the unassessable task as null, not as a confident number');
};

# The residual, characterised rather than asserted away. status-aggregator-v2.0
# is deliberately unguarded (owner decision; it is slated for removal), so this
# test pins WHERE that exposure still is now the default no longer routes into
# it: an EXPLICITLY named v2.0-format task whose type is unsupported.
#
# NARROWED at Task 265 Pass 3, by exactly the mechanism the old note asked for.
# It read: "this test passes while the defect is present. If it starts FAILING,
# someone has guarded status-aggregator-v2.0 rather than removing it — check
# which, do not simply delete this test." It started failing, and the check is
# recorded here: the JSON half of the exposure was guarded incidentally when the
# hand-built emitter was replaced with a JSON::PP encode to close an injection.
# `progress => undef` now encodes as `null` rather than emitting `"progress": }`.
#
# So the malformed-JSON half is GONE and its assertion is inverted. The
# unguarded arithmetic is untouched and still the residual: three uninitialised
# warnings and a bare `%` in the rendered tree line. The polarity note applies
# to that half now, and to nothing else.
subtest 'residual: an explicitly named v2.0 task with an unsupported type still renders no number' => sub {
    plan tests => 3;

    my $tmp = tempdir(CLEANUP => 1);
    # v2.0 FORMAT: v2.0 names, no f-implementation-exec.md.
    my $dir = "$tmp/implementation-guide/1-spike-old-format";
    make_path($dir);
    write_stub("$dir/$_") for qw(a-plan.md e-testing.md);

    my $named = status_json($tmp, '1');
    ok(eval { JSON::PP->new->decode($named); 1 },
       'the JSON half of the residual is closed — the emit is well-formed now')
        or diag("raw: $named");

    # The residual proper: the tree line, whose arithmetic is still unguarded.
    # Asserted on the RENDERED text because that is where it now shows.
    my $text = status_text($tmp, '1');
    like($text, qr/-\s*%/,
         'while the unguarded arithmetic still renders a bare % with no number');

    # The same directory through the default is fine — which is the whole point
    # of the router change, and what bounds the residual.
    my $default = status_json($tmp);
    ok(eval { JSON::PP->new->decode($default); 1 },
       'and the default path handles the same directory correctly');
};

#==============================================================================
# Task 293 FR3: a named task shows its phases without --workflow
#==============================================================================

# Exit code and stderr of the routed helper, for the unknown-id case.
sub status_rc_err {
    my ($tmp, @args) = @_;
    my ($rc, undef, $err) = CWFTest::Fixtures::run_cmd({ chdir => $tmp }, $WM, 'status', @args);
    return ($rc, $err);
}

subtest 'TC-3.1..3.6: single-task status defaults to the per-phase view' => sub {
    plan tests => 7;

    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/implementation-guide/1-bugfix-thing";
    make_path($dir);
    write_stub("$dir/$_") for qw(a-task-plan.md f-implementation-exec.md);
    make_path("$tmp/implementation-guide/2-chore-other");
    write_stub("$tmp/implementation-guide/2-chore-other/a-task-plan.md");

    my $named = status_text($tmp, '1');
    like($named, qr/^\s*[*-] a-task-plan\.md\s/m,
         'TC-3.1: a named task prints per-phase lines') or diag($named);
    unlike(status_text($tmp, '1', '--no-workflow'), qr/a-task-plan\.md/,
           'TC-3.2: --no-workflow still wins');
    is(status_text($tmp), status_text($tmp, '--no-workflow'),
       'TC-3.3: no-argument output is unchanged');
    unlike(status_text($tmp), qr/a-task-plan\.md/,
           'TC-3.3: and carries no per-phase lines');

    my $data = eval { JSON::PP->new->decode(status_json($tmp, '1')) };
    ok($data && ref $data->{tasks}[0]{workflow_files} eq 'ARRAY',
       'TC-3.4: single-task JSON carries workflow_files');

    my ($rc, $err) = status_rc_err($tmp, '99');
    my ($rc0, $err0) = status_rc_err($tmp, '99', '--no-workflow');
    is($rc, $rc0, 'TC-3.6: an unknown id exits as it did without --workflow');
    is($err, $err0, 'TC-3.6: with the same diagnostic');
};

#==============================================================================
# get_script_dir()
#==============================================================================

subtest 'get_script_dir() - returns a non-empty string' => sub {
    plan tests => 1;

    my $dir = get_script_dir();
    ok(defined $dir && length($dir) > 0, 'get_script_dir returns non-empty string');
};

# Task 303.1 A1: route_to_version with no arguments execs one string, which
# perl hands to the shell when it holds a metacharacter. From a checkout whose
# path holds a space, `;` and `$`, the target must run and no shell may.
subtest 'route_to_version() - no arguments from a metacharacter path runs no shell' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/a b;touch shell-ran;\$x";
    make_path("$dir/sub");
    my $lib = File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");
    CWFTest::Fixtures::write_file("$dir/target-v9", "#!/bin/sh\ntouch \"$tmp/target-ran\"\n", 0700);
    CWFTest::Fixtures::write_file("$dir/sub/caller",
        "#!$^X\nuse lib '$lib';\nuse CWF::VersionRouter;\n"
      . "CWF::VersionRouter::route_to_version('target', 'v9');\n", 0700);
    my ($exit) = CWFTest::Fixtures::run_cmd({ chdir => $tmp }, "$dir/sub/caller");
    ok(!-e "$tmp/shell-ran", 'no shell ran');
    ok(-e "$tmp/target-ran", 'the target ran');
};

done_testing();
