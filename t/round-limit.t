#!/usr/bin/env perl
#
# round-limit.t — Task 302.6, D6 / TC-6: the configurable round limit.
#
#   round_limit         unset, global, per-phase override, and every invalid
#                       setting, each invalid one also a validate violation
#                       through the same predicate
#   third_round_refusal v2.2 stops at the limit (round-limit-reached), an
#                       invalid setting at any count (round-limit-invalid), a
#                       v2.1 task still at two (third-round-needs-owner), and one
#                       owner Re-review opens exactly one round
#
# Config is read once per process from the git root of the cwd, so each case
# runs in its own child process inside its own repository.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use JSON::PP ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file run_cmd);
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();

my $LIB = "$FindBin::Bin/../.cwf/lib";

# A repository holding $config (raw JSON text, or undef for no file) and one
# task of format $version whose $letter phase has $n terminal rounds.
sub repo {
    my (%o) = @_;
    my $root = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $root) == 0 or die 'git init';
    write_file("$root/implementation-guide/cwf-project.json", $o{config}) if defined $o{config};
    my $dir = "$root/implementation-guide/1-feature-limit";
    my $v = $o{version} // '2.2';
    write_file("$dir/$_", "# T\n\n## Task Reference\n- **Template Version**: $v\n\n"
                        . "## Status\n**Status**: In Progress\n")
        for qw(a-task-plan.md g-testing-exec.md);
    for my $i (1 .. ($o{rounds} // 0)) {
        my ($octets, $why) = CWF::TaskState::compose_round(
            family => 'changeset', task => '1', letter => 'g', version => $v,
            lenses => [['security', 'no findings']], start => 'a' x 40, end => 'b' x 40);
        die "compose: $why" unless defined $octets;
        write_file("$dir/changeset-reviews/testing-exec/" . sprintf('%012x', $i) . "-$i/round", $octets);
    }
    return ($root, $dir);
}

# Run $code in a child in $root; it sees $dir as $ARGV[0] and prints JSON.
sub child {
    my ($root, $dir, $code) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $^X, "-I$LIB", '-MCWF::TaskState',
        '-MJSON::PP', '-e', $code, $dir);
    die "child exited $rc: $err" if $rc;
    return JSON::PP->new->allow_nonref->decode($out);
}

my $LIMIT = 'print JSON::PP->new->canonical->encode(CWF::TaskState::round_limit($ARGV[1] // "g"))';
sub limit_of {
    my ($config, $letter) = @_;
    my ($root, $dir) = repo(config => $config);
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $^X, "-I$LIB", '-MCWF::TaskState',
        '-MJSON::PP', '-e', $LIMIT, $dir, $letter // 'g');
    die "child exited $rc: $err" if $rc;
    return JSON::PP->new->decode($out);
}

my $COUNT = 'my @r = CWF::TaskState::third_round_refusal($ARGV[0], "changeset", "g",'
          . ' "$ARGV[0]/g-testing-exec.md"); print JSON::PP->new->canonical->encode(\@r)';

subtest 'round_limit: unset, global and per-phase' => sub {
    is_deeply(limit_of(undef), {limit => 3, source => 'default'}, 'no cwf-project.json: 3');
    is_deeply(limit_of('{"supported-task-types":["feature"]}'), {limit => 3, source => 'default'},
              'a config with no versioning or phase_config block: 3');
    my $both = '{"phase_config":{"review":{"max_review_rounds":2},'
             . '"testing-exec":{"max_review_rounds":4}}}';
    is_deeply(limit_of('{"phase_config":{"review":{"max_review_rounds":2}}}'),
              {limit => 2, source => 'phase_config.review.max_review_rounds'}, 'global 2');
    is_deeply(limit_of($both, 'g'),
              {limit => 4, source => 'phase_config.testing-exec.max_review_rounds'},
              'the per-phase override applies to its phase');
    is_deeply(limit_of($both, 'd'),
              {limit => 2, source => 'phase_config.review.max_review_rounds'},
              'and only to its phase');
    done_testing;
};

my @INVALID = (
    ['"3" (a string)', '{"phase_config":{"review":{"max_review_rounds":"3"}}}',
     'phase_config.review.max_review_rounds'],
    ['0', '{"phase_config":{"review":{"max_review_rounds":0}}}',
     'phase_config.review.max_review_rounds'],
    ['an unknown step', '{"phase_config":{"bogus":{"max_review_rounds":3}}}',
     'phase_config.bogus.max_review_rounds'],
    ['an unparseable config', '{"phase_config":', qr{/implementation-guide/cwf-project\.json\z}],
);

subtest 'round_limit: every invalid setting names its key' => sub {
    for my $c (@INVALID) {
        my ($name, $config, $key) = @$c;
        my $got = limit_of($config);
        ref $key ? like($got->{file}, $key, "$name: names the file")
                 : is($got->{key}, $key, "$name: names $key");
        ok(length($got->{error} // ''), "$name: with a cause");
        ok(!exists $got->{limit}, "$name: and no limit");
    }
    done_testing;
};

# Task 303.1.2: a symlinked config is reported with its reason, never read as
# "not configured" and never as "cannot be parsed".
subtest 'round_limit: a symlinked config names the file and why' => sub {
    my ($root, $dir) = repo();
    write_file("$root/real.json", '{"phase_config":{"review":{"max_review_rounds":2}}}');
    symlink("$root/real.json", "$root/implementation-guide/cwf-project.json") or die $!;
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $^X, "-I$LIB", '-MCWF::TaskState',
        '-MJSON::PP', '-e', $LIMIT, $dir, 'g');
    die "child exited $rc: $err" if $rc;
    my $got = JSON::PP->new->decode($out);
    is($got->{error}, 'cannot be read (symlink)', 'the reason, not "cannot be parsed"');
    like($got->{file}, qr{cwf-project\.json\z}, 'names the file');
    ok(!exists $got->{limit}, 'and no limit');
    done_testing;
};

# Task 303.1.2: only ENOENT is "no config". A lookup that fails another way
# (here ENOTDIR: implementation-guide is a file) is a config present but
# unreadable, as first_config_unparseable reports it, never "unconfigured".
subtest 'config_file_present: a non-ENOENT lookup failure is present' => sub {
    my $root = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $root) == 0 or die 'git init: exit status ' . ($? >> 8);
    write_file("$root/implementation-guide", "not a directory\n");
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $^X, "-I$LIB", '-MCWF::WorkflowFiles', '-e',
        'print CWF::WorkflowFiles::config_file_present(), " ",
               (CWF::WorkflowFiles::first_config_unparseable())[1] // "none"');
    die "child exited $rc: $err" if $rc;
    is($out, '1 unreadable', 'present, and reported unreadable');
};

subtest 'validate reports each invalid setting through the same predicate' => sub {
    require CWF::Validate::Config;
    for my $c (@INVALID[0 .. 2]) {
        my ($name, $config, $key) = @$c;
        my $cfg = JSON::PP->new->decode($config);
        $cfg->{'supported-task-types'} = [CWF::WorkflowFiles::V21::supported_types()];
        my @v = CWF::Validate::Config::validate_config_hash($cfg, 'cwf-project.json');
        ok(scalar(grep { "$_" =~ /\Q$key\E/ || (ref $_ eq 'HASH' && grep { /\Q$key\E/ } values %$_) } @v),
           "$name: a violation naming $key");
    }
    my $ok = {'supported-task-types' => [CWF::WorkflowFiles::V21::supported_types()],
              phase_config => {review => {max_review_rounds => 3},
                                 'testing-exec' => {max_review_rounds => 1}}};
    my @none = grep { "$_" =~ /max_review_rounds/ || (ref $_ eq 'HASH' && grep { /max_review_rounds/ } values %$_) }
               CWF::Validate::Config::validate_config_hash($ok, 'cwf-project.json');
    is(scalar @none, 0, 'valid settings are clean');
    done_testing;
};

# Task 306 (e- TC-9): `phase_config` and its old name `wf_step_config`.
subtest 'TC-9: phase_config, the old key, and both' => sub {
    is_deeply(limit_of('{"phase_config":{"review":{"max_review_rounds":2}}}'),
              {limit => 2, source => 'phase_config.review.max_review_rounds'}, 'new key alone');
    is_deeply(limit_of('{"wf_step_config":{"review":{"max_review_rounds":5}},'
                     . '"phase_config":{"review":{"max_review_rounds":2}}}'),
              {limit => 2, source => 'phase_config.review.max_review_rounds'},
              'both set the same leaf: the new key wins');
    is_deeply(limit_of('{"wf_step_config":{"testing-exec":{"max_review_rounds":4}},'
                     . '"phase_config":{"review":{"max_review_rounds":2}}}', 'g'),
              {limit => 4, source => 'wf_step_config.testing-exec.max_review_rounds'},
              'old per-phase beats new review: the lookup order is unchanged');
    my $shadow = limit_of('{"wf_step_config":{"review":{"max_review_rounds":0}},'
                        . '"phase_config":{"review":{"max_review_rounds":2}}}');
    is($shadow->{key}, 'wf_step_config.review.max_review_rounds',
       'an invalid value shadowed by the new key still stops the round');
    my $bad_new = limit_of('{"phase_config":{"review":{"max_review_rounds":"3"}}}');
    is($bad_new->{key}, 'phase_config.review.max_review_rounds', 'an invalid new value names its key');
    is_deeply(limit_of('{"phase_config":"x","wf_step_config":{"review":"y"}}'),
              {limit => 3, source => 'default'}, 'non-object key and block contribute nothing');

    require CWF::Versioning;
    my ($m, $src, $probs) = CWF::Versioning::phase_config(
        {wf_step_config => {retrospective => {bump_version => JSON::PP::false()}, x => 1},
         phase_config   => {review => {max_review_rounds => 2}}});
    ok(!$m->{retrospective}{bump_version}, 'per-leaf merge keeps an old-only leaf');
    is($m->{review}{max_review_rounds}, 2, 'beside a new-only leaf');
    is($src->{'retrospective.bump_version'}, 'wf_step_config', 'source names the old key');
    is_deeply($probs, [['wf_step_config.x', 1]], 'a non-object block is a shape problem');
    is(CWF::Versioning::phase_setting('retrospective', 'tag_version', 0,
         {wf_step_config => {retrospective => {tag_version => 1}}}), 1, 'phase_setting reads the old key');
    is(CWF::Versioning::phase_setting('retrospective', 'tag_version', 0,
         {phase_config => {retrospective => {tag_version => 1}}}), 1, 'and the new');
    for my $bad ({phase_config => 'x'}, {wf_step_config => {retrospective => 1}}) {
        ok(!eval { CWF::Versioning::phase_setting('retrospective', 'bump_version', 1, $bad); 1 },
           'a malformed block on the path read dies rather than reading as the default');
        like($@, qr/is not an object; cannot read retrospective\.bump_version/, 'and says why');
    }
    for my $off ({review => 1}, {'x.retrospective' => 1}) {
        is(CWF::Versioning::phase_setting('retrospective', 'bump_version', 1, {phase_config => $off}),
           1, 'a malformed block off the path read does not (' . join(',', keys %$off) . ')');
    }

    require CWF::Validate::Config;
    my $types = [CWF::WorkflowFiles::V21::supported_types()];
    my @v = CWF::Validate::Config::validate_config_hash(
        {'supported-task-types' => $types, phase_config => 'x', wf_step_config => {r => 'y'}}, 'c.json');
    is(scalar(grep { ref $_ eq 'HASH' && ($_->{field} // '') =~ /\A(?:phase_config|wf_step_config\.r)\z/ } @v),
       2, 'validate reports a shape problem under each key');
    my @d = CWF::Validate::Config::deprecated_keys();
    is_deeply([map { [$_->{key}, $_->{by}, $_->{both}] } @d], [['wf_step_config', 'phase_config', 1]],
              'validate reports the old key, naming both when both are set');
    CWF::Validate::Config::validate_config_hash({'supported-task-types' => $types,
                                                 phase_config => {}}, 'c.json');
    is(scalar(CWF::Validate::Config::deprecated_keys()), 0, 'and nothing for the new key alone');
    my ($rc, $out, $err) = run_cmd({}, "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-version-bump", '--help');
    unlike($err // '', qr/wf_step_config/, 'helpers print nothing about the old key');
    done_testing;
};

subtest 'third_round_refusal: the v2.2 limit' => sub {
    my ($root, $dir) = repo(rounds => 2);
    is_deeply(child($root, $dir, $COUNT), [], 'unset, two rounds: a third opens');
    ($root, $dir) = repo(rounds => 3);
    my $r = child($root, $dir, $COUNT);
    is($r->[0], 'round-limit-reached', 'unset, three rounds: a fourth needs the owner');
    is_deeply($r->[1], {rounds => 3, limit => 3, source => 'default'}, 'naming N and its source');
    like(CWF::TaskState::closure_refusal_explain(@$r), qr/round limit is 3 \(set by the default\)/,
         'the explanation names the limit and its source');

    ($root, $dir) = repo(rounds => 2, config => '{"phase_config":{"review":{"max_review_rounds":2}}}');
    is(child($root, $dir, $COUNT)->[0], 'round-limit-reached', 'global 2, two rounds: refused');

    ($root, $dir) = repo(rounds => 0, config => '{"phase_config":{"review":{"max_review_rounds":0}}}');
    $r = child($root, $dir, $COUNT);
    is($r->[0], 'round-limit-invalid', 'an invalid setting refuses the first round');
    is($r->[1]{key}, 'phase_config.review.max_review_rounds', 'naming the key');
    like(CWF::TaskState::closure_refusal_explain(@$r), qr/phase_config\.review\.max_review_rounds/,
         'and the explanation names it too');
    done_testing;
};

subtest 'third_round_refusal: v2.1 still stops at two' => sub {
    my ($root, $dir) = repo(rounds => 2, version => '2.1',
                            config => '{"phase_config":{"review":{"max_review_rounds":5}}}');
    my $r = child($root, $dir, $COUNT);
    is($r->[0], 'third-round-needs-owner', 'two rounds: the third needs the owner');
    is_deeply($r->[1], {rounds => 2}, 'and no v2.2 setting applies');
    done_testing;
};

subtest 'one owner Re-review opens exactly one round' => sub {
    my ($root, $dir) = repo(rounds => 3);
    my $last = sprintf('%012x', 3) . '-3';
    my $code = 'my ($rec) = CWF::TaskState::round_record_read($ARGV[0], family => "changeset",'
             . ' letter => "g", key => "' . $last . '");'
             . ' CWF::TaskState::code_review_disposition_set("$ARGV[0]/g-testing-exec.md",'
             . ' kind => "re-review", round => "' . $last . '", round_digest => $rec->{digest});'
             . ' print "[]"';
    child($root, $dir, $code);
    is_deeply(child($root, $dir, $COUNT), [], 'the Re-review lets the fourth open');
    my ($octets) = CWF::TaskState::compose_round(
        family => 'changeset', task => '1', letter => 'g', version => '2.2',
        lenses => [['security', 'no findings']], start => 'a' x 40, end => 'b' x 40);
    write_file("$dir/changeset-reviews/testing-exec/" . sprintf('%012x', 4) . '-4/round', $octets);
    is(child($root, $dir, $COUNT)->[0], 'round-limit-reached', 'and only the fourth');
    done_testing;
};

done_testing;
