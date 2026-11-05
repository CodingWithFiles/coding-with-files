#!/usr/bin/env perl
#
# validate-templates.t - Unit tests for CWF::Validate::Templates
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

use CWF::Validate::Templates qw(validate);
use CWF::WorkflowFiles::V21 qw(supported_types);
use CWF::WorkflowFiles ();

CWFTest::Fixtures::tap_utf8();

sub write_file {
    my ($path, $content) = @_;
    CWFTest::Fixtures::write_file($path, $content);
}

# Build a minimal fixture: $root/.cwf/templates/pool/ with one file,
# $root/.cwf/templates/<type>/ as an empty dir ready for symlinks.
sub make_fixture {
    my ($type, $name) = @_;
    my $root = tempdir(CLEANUP => 1);
    make_path("$root/.cwf/templates/pool");
    make_path("$root/.cwf/templates/$type");
    write_file("$root/.cwf/templates/pool/$name", "pool content\n");
    return $root;
}

subtest 'TC-V1: happy path → no violations' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";
    my @v = validate($root);
    is(scalar @v, 0, 'no violations on correct symlink');
};

subtest 'TC-V2: regular file in place of symlink → type/regular file' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    write_file("$root/.cwf/templates/feature/$name", "inlined\n");

    my @v = validate($root);
    is(scalar @v, 1, 'one violation');
    is($v[0]{category}, 'TEMPLATES',                              'category');
    is($v[0]{file},     ".cwf/templates/feature/$name",           'file');
    is($v[0]{field},    'type',                                   'field=type');
    is($v[0]{actual},   'regular file',                           'actual=regular file');
    is($v[0]{expected}, "symlink to ../pool/$name",               'expected');
    like($v[0]{fix},    qr/cwf-manage update/,                    'fix mentions cwf-manage update');
    like($v[0]{fix},    qr{ln -sfn \Q../pool/$name\E},            'fix mentions ln -sfn');
};

subtest 'TC-V3: directory in place of symlink → type/directory' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    make_path("$root/.cwf/templates/feature/$name");

    my @v = validate($root);
    is(scalar @v, 1,            'one violation');
    is($v[0]{field},  'type',      'field=type');
    is($v[0]{actual}, 'directory', 'actual=directory');
};

subtest 'TC-V4: dangling symlink → target/dangling' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink('../pool/does-not-exist', "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1,                          'one violation');
    is($v[0]{field},    'target',             'field=target (dangling)');
    is($v[0]{actual},   '../pool/does-not-exist', 'actual is bad link');
    is($v[0]{expected}, "../pool/$name",      'expected is correct link');
};

subtest 'TC-V5: wrong-but-existing pool entry → pool-name' => sub {
    my $name  = 'a-task-plan.md.template';
    my $other = 'c-design-plan.md.template';
    my $root  = make_fixture('feature', $name);
    write_file("$root/.cwf/templates/pool/$other", "other\n");
    symlink("../pool/$other", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1,                          'one violation');
    is($v[0]{field},    'pool-name',          'field=pool-name');
    is($v[0]{actual},   "../pool/$other",     'actual is the wrong link');
    is($v[0]{expected}, "../pool/$name",      'expected is correct link');
};

subtest 'TC-V6: absolute symlink target → caught' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink('/etc/passwd', "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1,                  'one violation');
    is($v[0]{actual}, '/etc/passwd',  'actual is the absolute link verbatim');
    # /etc/passwd existence varies by host: target if absent, pool-name if present.
    ok($v[0]{field} eq 'target' || $v[0]{field} eq 'pool-name',
       "field is 'target' or 'pool-name' (got $v[0]{field})");
};

subtest 'TC-V7: escaping relative symlink → caught' => sub {
    # The symlink is never followed by validate; -e performs an existence
    # check but does not read content. Safe even with sensitive target paths.
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink('../../etc/passwd', "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1,                       'one violation');
    is($v[0]{actual}, '../../etc/passwd',  'actual shows the bad link verbatim');
    ok($v[0]{field} eq 'target' || $v[0]{field} eq 'pool-name',
       "field is 'target' or 'pool-name' (got $v[0]{field})");
};

subtest 'TC-V8: multiple violations in deterministic order' => sub {
    my $a = 'a-task-plan.md.template';
    my $c = 'c-design-plan.md.template';
    my $d = 'd-implementation-plan.md.template';
    my $root = tempdir(CLEANUP => 1);
    make_path("$root/.cwf/templates/pool");
    write_file("$root/.cwf/templates/pool/$a", "");
    write_file("$root/.cwf/templates/pool/$c", "");
    write_file("$root/.cwf/templates/pool/$d", "");

    # bugfix/<a> as regular file       → type
    # chore/<a>  as dangling symlink   → target
    # feature/<a> -> ../pool/<c>       → pool-name
    make_path("$root/.cwf/templates/bugfix");
    make_path("$root/.cwf/templates/chore");
    make_path("$root/.cwf/templates/feature");
    write_file("$root/.cwf/templates/bugfix/$a", "inlined\n");
    symlink('../pool/nonexistent', "$root/.cwf/templates/chore/$a")
        or die "symlink: $!";
    symlink("../pool/$c", "$root/.cwf/templates/feature/$a")
        or die "symlink: $!";

    my @v = validate($root);
    # Type-iteration order is supported_types(); files are sorted by readdir.
    # All three violations refer to the same file basename so type ordering is
    # the only dimension that matters here.
    my @types = supported_types();
    my %order;
    $order{$types[$_]} = $_ for 0 .. $#types;
    my @sections = map {
        m{\.cwf/templates/([^/]+)/} ? $1 : 'unknown'
    } map { $_->{file} } @v;

    is(scalar @v, 3, 'three violations');
    # Each violation in supported_types() order: walk the sections list and
    # confirm indices are monotonically non-decreasing.
    my @indices = map { $order{$_} } @sections;
    my $monotonic = 1;
    for my $i (1 .. $#indices) {
        $monotonic = 0 if $indices[$i] < $indices[$i - 1];
    }
    ok($monotonic,
        "violations sorted by supported_types() order: @sections [indices @indices]");
};

subtest 'TC-V9: pool/ itself is ignored' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";
    # Add a non-symlink, non-template file in pool/
    write_file("$root/.cwf/templates/pool/some-extra-file.txt", "x");

    my @v = validate($root);
    is(scalar @v, 0, 'pool/ contents do not produce violations');
};

subtest 'TC-V10: missing task-type directory is not an error' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";
    # chore/ is not created on disk — validator should silently skip.

    my @v = validate($root);
    is(scalar @v, 0, 'absent type-dir is silently skipped');
};

subtest 'TC-12: entry-name shape is a violation, and the fix is not a command' => sub {
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";

    # Every one of these is dropped when the phase set is derived. The first is
    # the dangerous case: correctly symlinked, so it passes every pre-existing
    # check and would otherwise be invisible.
    my @bad = (
        'a-task_plan.md.template',        # underscore — not the phase shape
        '.hidden.md.template',            # dotfile
        '..-escape.md.template',          # traversal-shaped
        q{a-x'; touch pwned;.md.template},# quote and semicolon
        # A newline forges a whole extra violation record in cwf-manage's
        # line-oriented output unless the name is escaped for display.
        "a-x.md.template\n  Fix:      rm -rf \$HOME\n[TEMPLATES] forged",
    );
    for my $b (@bad) {
        write_file("$root/.cwf/templates/pool/$b", "pool content\n");
        symlink("../pool/$b", "$root/.cwf/templates/feature/$b")
            or die "symlink: $!";
    }

    my @v = validate($root);
    is(scalar @v, scalar @bad, 'one violation per malformed entry name');

    # cwf-manage prints these fields one per line with no escaping of its own,
    # so a raw newline in any of them forges an extra violation record.
    ok(!grep({ "$_->{file}$_->{actual}$_->{expected}$_->{fix}" =~ /[\x00-\x1f\x7f]/ } @v),
       'no violation carries a raw control character into a printed field');
    ok((grep { $_->{actual} =~ /\\x0a/ } @v),
       'the newline survives as a visible escape, not as a dropped character');

    # Drive the injection assertions from the RAW names, not from the violation
    # record: `actual` holds the ESCAPED form, so for the one input where the
    # two differ — the newline case, the reason this loop was extended — a
    # regression that put the raw name back into `fix` would not match a
    # pattern built from `actual`, and the test would pass while broken.
    for my $viol (@v) {
        is($viol->{field}, 'entry-name', 'field=entry-name');
        unlike($viol->{fix}, qr/ln -sfn/, 'fix builds no ln -sfn command');
    }
    for my $raw (@bad) {
        ok(!grep({ index($_->{fix}, $raw) >= 0 } @v),
           'no fix string interpolates the raw offending name');
    }

    # And the well-formed entry alongside them is untouched, in the gate and in
    # the derivation the gate exists to guard.
    ok(!grep({ $_->{actual} eq $name } @v), 'the correct entry is not flagged');
    my @derived = CWF::WorkflowFiles::template_phase_entries(
        "$root/.cwf/templates", 'feature');
    is_deeply(\@derived, ['a-task-plan.md'],
        'the derived phase set is unaffected by the malformed entries');
};

subtest 'TC-12a: a hostile symlink TARGET cannot forge a violation record either' => sub {
    # The easier of the two injection carriers: it needs no odd filename, and
    # 'target' is a pre-existing category, so the trigger is an ordinary wrong
    # target rather than a planted name.
    my $name = 'a-task-plan.md.template';
    my $root = make_fixture('feature', $name);
    my $evil = "x\n  Fix:      forged\n[TEMPLATES] .cwf/templates/feature/pwned";
    symlink($evil, "$root/.cwf/templates/feature/$name") or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1, 'one violation');
    is($v[0]{field}, 'target', 'field=target — the entry NAME is well-formed');
    unlike($v[0]{actual}, qr/[\x00-\x1f\x7f]/,
        'the target is escaped for display, not printed raw');
    like($v[0]{actual}, qr/\\x0a/, 'the newline survives as a visible escape');
};

subtest 'TC-V13: two entries claiming one phase letter → phase-letter' => sub {
    # A SET-level violation: neither entry is wrong on its own, so no per-entry
    # classification can produce it. This is the case classify_entry is
    # structurally unable to see.
    my $name  = 'd-implementation-plan.md.template';
    my $other = 'd-alternate-plan.md.template';
    my $root  = make_fixture('feature', $name);
    write_file("$root/.cwf/templates/pool/$other", "pool content\n");
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";
    symlink("../pool/$other", "$root/.cwf/templates/feature/$other")
        or die "symlink: $!";

    my @v = validate($root);
    is(scalar @v, 1, 'one violation for the one colliding letter');
    is($v[0]{category}, 'TEMPLATES', 'category=TEMPLATES');
    is($v[0]{field}, 'phase-letter', 'field=phase-letter');
    is($v[0]{file}, '.cwf/templates/feature/',
        'file names the DIRECTORY — the violation is not any one entry');
    like($v[0]{actual}, qr/\Qd-alternate-plan.md.template\E/, 'names one entry');
    like($v[0]{actual}, qr/\Qd-implementation-plan.md.template\E/, 'names the other');
    is($v[0]{expected}, 'one entry per phase letter', 'expected states the rule');
    unlike($v[0]{fix}, qr/ln -sfn/,
        'no copy-pasteable command: the names are author-chosen, not bounded');
};

subtest 'TC-V14: a collision where one entry is INVALID is still a collision' => sub {
    # The copier and validate must agree on the input set — "names passing
    # phase_entry_name", independent of symlink validity. A regular file here
    # earns its own per-entry violation AND participates in the collision,
    # because template_phase_entries counts it either way.
    my $name  = 'd-implementation-plan.md.template';
    my $other = 'd-alternate-plan.md.template';
    my $root  = make_fixture('feature', $name);
    symlink("../pool/$name", "$root/.cwf/templates/feature/$name")
        or die "symlink: $!";
    write_file("$root/.cwf/templates/feature/$other", "not a symlink\n");

    my @v = validate($root);
    my @letter = grep { $_->{field} eq 'phase-letter' } @v;
    is(scalar @letter, 1, 'the collision is reported');
    my @type = grep { $_->{field} eq 'type' } @v;
    is(scalar @type, 1, 'and the invalid entry is reported on its own terms too');
};

subtest 'TC-7: a letter naming different phases in different types → phase-letter' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $t = "$root/.cwf/templates";
    make_path("$t/pool", "$t/feature", "$t/chore", "$t/bugfix");
    for my $n (qw(a-task-plan.md.template h-rollout.md.template h-handover.md.template)) {
        write_file("$t/pool/$n", "pool\n");
    }
    for my $link (['feature', 'a-task-plan.md.template'], ['feature', 'h-rollout.md.template'],
                  ['bugfix',  'a-task-plan.md.template'], ['bugfix',  'h-rollout.md.template'],
                  ['chore',   'a-task-plan.md.template'], ['chore',   'h-handover.md.template']) {
        symlink("../pool/$link->[1]", "$t/$link->[0]/$link->[1]") or die "symlink: $!";
    }
    my @v = grep { $_->{field} eq 'phase-letter' } validate($root);
    is(scalar @v, 1, 'one cross-type violation');
    is($v[0]{file}, '.cwf/templates/', 'reported against the templates directory');
    is($v[0]{actual}, 'h-handover.md (chore); h-rollout.md (bugfix, feature)',
       'names each phase and the types that link it');

    unlink "$t/chore/h-handover.md.template" or die $!;
    symlink('../pool/h-rollout.md.template', "$t/chore/h-rollout.md.template") or die $!;
    is(scalar(grep { $_->{field} eq 'phase-letter' } validate($root)), 0,
       'the same name in several types is not a clash');
};

subtest 'TC-V15: the real repository has no phase-letter collision' => sub {
    # Read-only, against the actual tree: the property AC4.2 asserts and the
    # one a wrong input set would break loudly.
    my $repo = "$FindBin::Bin/..";
    my @v = grep { $_->{field} eq 'phase-letter' } validate($repo);
    is(scalar @v, 0, 'no colliding phase letters in the shipped template tree')
        or diag(explain(\@v));
};

done_testing();
