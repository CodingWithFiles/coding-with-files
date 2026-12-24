#!/usr/bin/env perl
#
# validate-config.t - Unit tests for CWF::Validate::Config
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use JSON::PP;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::Validate::Config', qw(validate validate_config_hash obsolete_keys)) }

# Base valid config — used as a starting point for the new schema-extension tests
sub base_cfg {
    return {
        'supported-task-types' => ['feature', 'bugfix', 'hotfix', 'chore', 'discovery'],
        versioning => { major_minor => 'v0.1' },
    };
}

#==============================================================================
# validate_config_hash()
#==============================================================================

subtest 'validate_config_hash() - valid config returns no violations' => sub {
    plan tests => 2;

    my @v = validate_config_hash(base_cfg(), '/fake/cwf-project.json');
    is(scalar @v, 0, 'valid config → no violations');
    is(scalar(obsolete_keys()), 0, 'nothing reported obsolete');
};

subtest 'validate_config_hash() - missing supported-task-types' => sub {
    plan tests => 2;

    my $config = {};
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    ok(@v > 0, 'returns violation');
    ok((grep { $_->{field} eq 'supported-task-types' } @v), 'violation on supported-task-types');
};

subtest 'validate_config_hash() - retired source-management is reported, not a violation (Task 282)' => sub {
    plan tests => 6;

    my $sentinel = 'SENTINEL-value-{task-id}';
    my $config = { %{ base_cfg() },
                   'source-management' => { 'branch-naming-convention' => $sentinel } };
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    is(scalar @v, 0, 'a present block is not a violation');
    my @o = obsolete_keys();
    is(scalar @o, 1, 'one obsolete key reported');
    is($o[0]{key},  'source-management',       'names the key path');
    is($o[0]{file}, '/fake/cwf-project.json',  'names the file');
    unlike(join(' ', map { values %$_ } @o), qr/SENTINEL/, 'the configured value is never kept');

    validate_config_hash(base_cfg(), '/fake/cwf-project.json');
    is(scalar(obsolete_keys()), 0, 'the report resets on each call');
};

subtest 'validate_config_hash() - retired trunk is reported with its replacement (Task 296)' => sub {
    plan tests => 13;
    for my $value ('SENTINEL-trunk', undef, ['SENTINEL']) {
        my @v = validate_config_hash({ %{ base_cfg() }, trunk => $value }, '/fake/cwf-project.json');
        is(scalar @v, 0, 'TC-25 not a violation');
        my @o = obsolete_keys();
        is(scalar @o, 1, 'TC-25 one entry');
        is_deeply([@{ $o[0] }{qw(key fix)}], ['trunk', "set 'versioning.main_branch' instead"],
                  'TC-25 key and replacement');
        unlike(join(' ', map { ref $_ ? @$_ : $_ // '' } values %{ $o[0] }), qr/SENTINEL/,
               'TC-25 the value is never kept');
    }
    validate_config_hash(base_cfg(), '/fake/cwf-project.json');
    is(scalar(grep { $_->{key} eq 'trunk' } obsolete_keys()), 0, 'TC-26 absent: no entry');
};

subtest 'validate_config_hash() - source-management fix text (Task 296)' => sub {
    plan tests => 1;
    validate_config_hash({ %{ base_cfg() }, 'source-management' => {} }, '/fake/cwf-project.json');
    is((obsolete_keys())[0]{fix}, 'remove the block', 'TC-27 no replacement: remove the block');
};

subtest 'validate_config_hash() - retired workflow.closure is reported by key path (Task 328)' => sub {
    plan tests => 15;
    for my $value ({ 'preserve-cutover-task' => 30 }, 1, undef) {
        my @v = validate_config_hash({ %{ base_cfg() }, workflow => { closure => $value } },
                                     '/fake/cwf-project.json');
        is(scalar @v, 0, 'not a violation');
        my @o = grep { $_->{key} eq 'workflow.closure' } obsolete_keys();
        is(scalar @o, 1, 'one entry');
        is($o[0]{fix}, 'remove the block', 'no replacement: remove the block');
    }
    for my $workflow ({ other => 1 }, 'scalar', ['array']) {
        my @v = validate_config_hash({ %{ base_cfg() }, workflow => $workflow },
                                     '/fake/cwf-project.json');
        is(scalar @v, 0, 'no closure: no violation');
        is(scalar(grep { $_->{key} eq 'workflow.closure' } obsolete_keys()), 0,
           'no closure: not reported');
    }
};

subtest 'validate_config_hash() - violation has required keys' => sub {
    plan tests => 1;

    my $config = {};
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    my $viol = $v[0];
    ok(
        exists $viol->{file} && exists $viol->{field} &&
        exists $viol->{actual} && exists $viol->{expected} && exists $viol->{fix},
        'violation hashref has all required keys',
    );
};

subtest 'validate_config_hash() - non-array supported-task-types' => sub {
    plan tests => 1;

    my $config = {
        'supported-task-types' => 'feature',
    };
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'supported-task-types' } @v), 'scalar value triggers violation');
};

#==============================================================================
# validate()
#==============================================================================

subtest 'validate() - missing config file returns no violations' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    my @v = validate($tmp);
    is(scalar @v, 0, 'missing file is not an error (pre-init state)');
};

subtest 'validate() - valid config file returns no violations' => sub {
    plan tests => 1;

    my $tmp = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file("$tmp/implementation-guide/cwf-project.json",
        '{"supported-task-types":["feature","bugfix","hotfix","chore","discovery"],"versioning":{"major_minor":"v0.1"}}');

    my @v = validate($tmp);
    is(scalar @v, 0, 'valid config → no violations');
};

subtest 'validate_config_hash() - unknown task type is a violation' => sub {
    plan tests => 2;

    my $config = {
        'supported-task-types' => ['feature', 'bugfix', 'hotfix', 'chore', 'discovery', 'docs'],
    };
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    ok(@v > 0, 'returns violation');
    ok((grep { $_->{actual} =~ /unknown.*docs/ } @v), 'violation mentions docs as unknown');
};

subtest 'validate_config_hash() - missing canonical type is a violation' => sub {
    plan tests => 2;

    my $config = {
        'supported-task-types' => ['feature', 'bugfix', 'hotfix', 'chore'],
    };
    my @v = validate_config_hash($config, '/fake/cwf-project.json');
    ok(@v > 0, 'returns violation');
    ok((grep { $_->{actual} =~ /missing.*discovery/ } @v), 'violation mentions missing discovery');
};

#==============================================================================
# Schema extension: versioning and phase_config (TC-X1..X8)
#==============================================================================

subtest 'TC-X1 phase_config absent → no violations; versioning absent → one (Task 311)' => sub {
    plan tests => 3;
    my @v = validate_config_hash(base_cfg(), '/fake/cwf-project.json');
    is(scalar @v, 0, 'absent phase_config still valid');
    my $cfg = base_cfg();
    delete $cfg->{versioning};
    @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is_deeply([map { $_->{field} } @v], ['versioning.major_minor'], 'absent versioning: one violation');
    is($v[0]{actual}, '(missing)', 'shown as (missing), the validate word for an absent field');
};

subtest 'TC-1 (AC1) every major_minor problem is one violation, shown escaped' => sub {
    my @cases = ([{}, 'versioning.major_minor'], ['str', 'versioning'],
                 [{ major_minor => '1.0' }, 'versioning.major_minor'],
                 [{ major_minor => "v1.0\n" }, 'versioning.major_minor'],
                 [{ major_minor => "v1.\x{1b}0" }, 'versioning.major_minor'],
                 [{ major_minor => "v\x{661}.\x{660}" }, 'versioning.major_minor']);
    for my $c (@cases) {
        my $cfg = { %{ base_cfg() }, versioning => $c->[0] };
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        is_deeply([map { $_->{field} } @v], [$c->[1]], "one violation on $c->[1]");
        unlike(join(' ', map { $_->{actual} } @v), qr/[^\x20-\x7e]/, 'shown value is ASCII only');
    }
    my $cfg = { %{ base_cfg() }, versioning => { major_minor => "v1.\x{1b}0" } };
    like((validate_config_hash($cfg, 'f'))[0]{actual}, qr/\Q\x{1b}\E/, 'escape byte shown escaped');
};

subtest 'TC-4a (AC4a) validate and cwf-version-next agree' => sub {
    my $next = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-version-next";
    for my $mm ('v1.0', "v1.0\n", "v\x{661}.\x{660}", "v1.\x{1b}0", '', 1.0) {
        my $dir = tempdir(CLEANUP => 1);
        CWFTest::Fixtures::run_cmd({ chdir => $dir }, 'git', 'init', '-q');
        my $cfg = { %{ base_cfg() }, versioning => { major_minor => $mm } };
        CWFTest::Fixtures::write_file("$dir/implementation-guide/cwf-project.json",
            JSON::PP->new->utf8(0)->encode($cfg));
        my $valid = !(grep { $_->{field} =~ /^versioning/ } validate($dir));
        my ($rc) = CWFTest::Fixtures::run_cmd({ chdir => $dir }, $next, '--task-num=5');
        is(!!$valid, $rc == 0, 'agree on ' . CWF::Common::printable("$mm"));
    }
};

subtest 'TC-X2 versioning.major_minor valid → no violations' => sub {
    plan tests => 2;
    for my $val (qw(v1.0 v2.5)) {
        my $cfg = base_cfg();
        $cfg->{versioning} = { major_minor => $val };
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        is(scalar @v, 0, "$val accepted");
    }
};

subtest 'TC-X3 versioning.major_minor malformed → violation' => sub {
    plan tests => 4;
    for my $val ('1.0', 'v1', 'v1.0.0', '') {
        my $cfg = base_cfg();
        $cfg->{versioning} = { major_minor => $val };
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        ok((grep { $_->{field} eq 'versioning.major_minor' } @v),
           qq{"$val" produces violation});
    }
};

subtest 'TC-X4 versioning.last_released valid vs malformed' => sub {
    plan tests => 6;
    my $cfg = base_cfg();
    $cfg->{versioning} = { major_minor => 'v1.0', last_released => 'v1.0.113' };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is(scalar @v, 0, 'v1.0.113 accepted');
    $cfg->{versioning}{last_released} = 'v1.0.0';
    is(scalar(@v = validate_config_hash($cfg, '/fake/cwf-project.json')), 0, 'v1.0.0 accepted');
    for my $bad (["v1.0.113\n", 'a trailing newline'], ["v1.0.\x{0663}", 'a non-ASCII digit']) {
        $cfg->{versioning}{last_released} = $bad->[0];
        @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        ok((grep { $_->{field} eq 'versioning.last_released' } @v), "$bad->[1] → violation");
    }

    $cfg->{versioning}{last_released} = '1.0.113';
    @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'versioning.last_released' } @v), '1.0.113 (no v) → violation');

    $cfg->{versioning}{last_released} = 'v1.0';
    @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'versioning.last_released' } @v), 'v1.0 (no patch) → violation');
};

subtest 'TC-X5 phase_config not an object → violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{phase_config} = 'not-an-object';
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'phase_config' } @v), 'violation on phase_config');
};

subtest 'TC-X6 phase_config.<step> not an object → violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{phase_config} = { retrospective => 'not-an-object' };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'phase_config.retrospective' } @v),
       'violation on phase_config.retrospective');
};

subtest 'TC-X7 phase_config.<step>.<key> non-boolean → violation' => sub {
    plan tests => 2;
    my $cfg = base_cfg();
    $cfg->{phase_config} = { retrospective => { bump_version => 'true' } };  # string
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'phase_config.retrospective.bump_version' } @v),
       'string "true" → violation (must be JSON boolean)');

    $cfg->{phase_config} = { retrospective => { bump_version => 2 } };
    @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'phase_config.retrospective.bump_version' } @v),
       'integer 2 → violation (only 0/1 accepted)');
};

subtest 'TC-X8 full valid config (CwF actual settings) → no violations' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{versioning} = {
        major_minor   => 'v1.0',
        last_released => 'v1.0.113',
    };
    $cfg->{phase_config} = {
        retrospective => {
            bump_version => JSON::PP::true,
            tag_version  => JSON::PP::false,
        },
    };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is(scalar @v, 0, 'CwF-style config validates clean');
};

#==============================================================================
# Schema extension: sandbox block (Task 179, TC-3 / FR1-AC1e)
#==============================================================================

subtest 'TC-S1 sandbox block absent → no violations (back-compat)' => sub {
    plan tests => 1;
    my @v = validate_config_hash(base_cfg(), '/fake/cwf-project.json');
    is(scalar @v, 0, 'absent sandbox block still valid');
};

subtest 'TC-S2 sandbox switches non-boolean → violation' => sub {
    plan tests => 3;
    for my $k (qw(enabled fail-if-unavailable violation-logging)) {
        my $cfg = base_cfg();
        $cfg->{sandbox} = { $k => 'true' };   # string, not JSON bool
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        ok((grep { $_->{field} eq "sandbox.$k" } @v),
           "non-bool sandbox.$k → violation");
    }
};

subtest 'TC-S3 credential-deny-list not an array → violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = { 'credential-deny-list' => '~/.ssh' };  # scalar
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'sandbox.credential-deny-list' } @v),
       'scalar credential-deny-list → violation');
};

subtest 'TC-S4 credential-deny-list non-string entry → violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = { 'credential-deny-list' => ['~/.ssh', { x => 1 }] };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'sandbox.credential-deny-list[1]' } @v),
       'non-string entry → indexed violation');
};

subtest 'TC-S5 enabled:true + absent credential-deny-list → no violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = { enabled => JSON::PP::true };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is(scalar @v, 0, 'enabled with no list is valid (empty deny set)');
};

subtest 'TC-S6 sandbox not an object → violation' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = 'on';
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    ok((grep { $_->{field} eq 'sandbox' } @v), 'scalar sandbox → violation');
};

subtest 'TC-S7 full valid sandbox block → no violations' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = {
        enabled                => JSON::PP::false,
        'fail-if-unavailable'  => JSON::PP::true,
        'credential-deny-list' => ['~/.ssh', '~/.aws'],
        'violation-logging'    => JSON::PP::false,
    };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is(scalar @v, 0, 'well-formed sandbox block validates clean');
};

#==============================================================================
# Schema extension: sandbox.planning-write-guard enum (Task 180, FR1/FR5/AC1e)
#==============================================================================

subtest 'TC-S8 planning-write-guard valid enum values → no violation' => sub {
    plan tests => 3;
    for my $val (qw(off observe enforce)) {
        my $cfg = base_cfg();
        $cfg->{sandbox} = { 'planning-write-guard' => $val };
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        is(scalar @v, 0, "planning-write-guard:$val accepted");
    }
};

subtest 'TC-S9 planning-write-guard invalid value → violation' => sub {
    plan tests => 3;
    for my $bad ('on', '', { x => 1 }) {
        my $cfg = base_cfg();
        $cfg->{sandbox} = { 'planning-write-guard' => $bad };
        my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
        ok((grep { $_->{field} eq 'sandbox.planning-write-guard' } @v),
           'invalid planning-write-guard → violation');
    }
};

subtest 'TC-S10 planning-write-guard absent → no violation (default off)' => sub {
    plan tests => 1;
    my $cfg = base_cfg();
    $cfg->{sandbox} = { enabled => JSON::PP::true };
    my @v = validate_config_hash($cfg, '/fake/cwf-project.json');
    is(scalar @v, 0, 'absent planning-write-guard is valid (defaults off)');
};

done_testing();
