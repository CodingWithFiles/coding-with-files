#!/usr/bin/env perl
#
# limit-decision-units.t — Task 305: the pure parts of the stopping rule.
#
#   verdict_detail       the count, the designations, the numbered list (TC-6)
#   the round grammar    lens detail, limit, ignored; old records parse (TC-19, TC-20)
#   resolutions          dropped and the security line (TC-4)
#   is_security_finding  the three sources (TC-5)
#   lstat_class          every class, from the mode alone (TC-8)
#   ignored_digest       check-ignore exit 1 is a digest (TC-8)
#   integrity_set        the union, symlink targets, fail-closed manifests (TC-8)
#   author_response_line the author's region only (TC-3)
#   the docs             one home for the rule and the raise criterion (TC-16)
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use Fcntl qw(S_IFREG S_IFCHR S_IFIFO S_IFDIR S_IFLNK S_IFSOCK);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file must_read_text run_cmd commit_all);
use CWF::IO ();
use CWF::SecurityReview ();
use CWF::TaskState ();
use CWF::ReportPreserve ();
use CWF::Validate::Security ();

CWFTest::Fixtures::tap_utf8();

sub report {
    my (%o) = @_;
    my $list = $o{list} // "1. **a**\n\n2. **b**\n";
    return "# R\n\n" . ($o{before} // '') . ($o{heading} // "## Findings\n\n") . $list
         . ($o{after} // '') . "\n```cwf-review\nstate: " . ($o{state} // 'findings') . "\n"
         . ($o{keys} // "findings: 2\n") . "summary: s\n```\n";
}
my $vd = sub { CWF::SecurityReview::verdict_detail(report(@_)) };

subtest 'TC-6: verdict_detail' => sub {
    my $d = $vd->();
    is($d->{count}, 2, 'a matching count reads');
    is($d->{state}, 'findings', 'state as classified');
    $d = $vd->(keys => "findings: 2\nsecurity: 2\n");
    is_deeply($d->{security}, [2], 'designations');
    for my $c (['no findings: key', keys => ''],
               ['count 0', keys => "findings: 0\n"],
               ['a count above the list', keys => "findings: 3\n"],
               ['numbering 1,3', list => "1. **a**\n3. **b**\n"],
               ['a duplicated label', list => "1. **a**\n1. **b**\n"],
               ['no ## Findings heading', heading => "**Findings**\n\n"],
               ['security 0', keys => "findings: 2\nsecurity: 0\n"],
               ['security duplicated', keys => "findings: 2\nsecurity: 1,1\n"],
               ['security above the count', keys => "findings: 2\nsecurity: 3\n"],
               ['no findings with a count', state => 'no findings', keys => "findings: 2\n"],
               ['no findings with security', state => 'no findings', keys => "security: 1\n"]) {
        my ($label, @o) = @$c;
        my $x = $vd->(@o);
        ok($x && !defined $x->{count} && $x->{cause}, "$label: unreadable") or diag explain $x;
        is($x->{state}, ({@o}->{state} // 'findings'), "$label: the state stands");
    }
    is($vd->(before => "1. **elsewhere**\n\n")->{count}, 2,
       'a numbered line outside ## Findings does not count');
    is($vd->(after => "\n```\n3. **fenced**\n```\n")->{count}, 2, 'a fenced numbered line is skipped');
    is($vd->(after => "\n~~~\n3. **fenced**\n~~~\n")->{count}, 2, '...a tilde fence too');
    is($vd->(after => "\n## Other\n\n3. **later**\n")->{count}, 2, 'the section ends at the next ##');
    my $nf = $vd->(state => 'no findings', keys => '', list => '');
    ok($nf && !defined $nf->{cause}, 'a no-findings report with no count is fine');
    is(CWF::SecurityReview::classify_text(report(keys => '')), 'findings',
       'a block without the keys still classifies (an older agent definition)');
    done_testing;
};

my $START = 'a' x 40;
sub compose { CWF::TaskState::compose_round(family => 'changeset', task => '1', letter => 'f',
                                            version => '2.2', start => $START, end => 'b' x 40, @_) }
sub parse { CWF::TaskState::_round_parse($_[0], family => 'changeset', num => '1', letter => 'f',
                                         key => ('c' x 12) . '-1', version => '2.2') }

subtest 'TC-19, TC-20: the round grammar' => sub {
    my ($o, $why) = compose(lenses => [['security', 'findings',
        { count => 2, security => [1, 2], body => [10, 'd' x 12] }], ['robustness', 'no findings']],
        limit => 3, ignored => 'e' x 12);
    ok(defined $o, 'a record with every field composes') or diag $why;
    like($o, qr/^lens security findings 2 security 1,2 body 10 d{12}$/m, 'the lens line');
    my ($rec) = parse($o);
    is($rec->{lenses}{security}, 'findings', 'reads back as findings');
    is_deeply($rec->{lens_detail}{security}, { count => 2, security => [1, 2], body => [10, 'd' x 12] },
              'with its detail');
    is($rec->{limit}, 3, 'the limit');
    is($rec->{ignored}, 'e' x 12, 'the ignored digest');
    ($o) = compose(lenses => [['security', 'findings']]);
    ($rec) = parse($o);
    ok($rec && !exists $rec->{limit} && !$rec->{lens_detail}{security},
       'a record written before this task still parses, with no limit and no detail');
    ($o) = compose(lenses => [['security', 'findings', { security => [] }]], ignored => 'unreadable');
    ($rec) = parse($o);
    is($rec->{ignored}, 'unreadable', 'ignored unreadable reads back');
    ok(!defined((compose(lenses => [['security', 'findings']], limit => 0))[0]), 'limit 0 refused');
    ok(!defined((CWF::TaskState::compose_round(family => 'changeset', task => '1', letter => 'f',
        version => '2.1', start => $START, end => 'b' x 40, lenses => [['security', 'findings']],
        limit => 3))[0]), 'limit is a v2.2 field');
    done_testing;
};

subtest 'TC-4: resolutions carry dropped and designations' => sub {
    my $k = CWF::TaskState::finding_key('security-1');
    my ($o, $why) = CWF::TaskState::compose_resolutions(task => '1', letter => 'f',
        key => ('c' x 12) . '-1', flags => [['security', $k, 'dropped']],
        security => [['robustness', CWF::TaskState::finding_key('robustness-1')]]);
    ok(defined $o, 'composes') or diag $why;
    like($o, qr/^finding security $k dropped$/m, 'the legacy dropped line');
    like($o, qr/^security robustness [0-9a-f]{12}$/m, 'the security line');
    my ($o2, $why2) = CWF::TaskState::compose_resolutions(task => '1', letter => 'f',
        key => ('c' x 12) . '-1', flags => [['security', $k, 'declined']]);
    like($o2 // $why2, qr/^finding security $k declined$/m, 'the declined line (312.3)');
    ok(!defined((CWF::TaskState::compose_resolutions(task => '1', letter => 'f',
        key => ('c' x 12) . '-1', flags => [],
        security => [['robustness', $k], ['robustness', $k]]))[0]), 'a duplicate designation refused');
    done_testing;
};

subtest 'TC-5: is_security_finding' => sub {
    my $rec = { lens_detail => { 'best-practice' => { security => [2] } } };
    ok(CWF::TaskState::is_security_finding('security', 1, {}, undef), 'the security lens');
    ok(CWF::TaskState::is_security_finding('best-practice', 2, $rec, undef), 'a reviewer designation');
    ok(!CWF::TaskState::is_security_finding('best-practice', 1, $rec, undef), 'not another finding');
    my $res = { security => { 'robustness ' . CWF::TaskState::finding_key('robustness-3') => 1 } };
    ok(CWF::TaskState::is_security_finding('robustness', 3, {}, $res), 'an author designation');
    done_testing;
};

subtest 'TC-8: lstat classes, from the mode alone' => sub {
    is(CWF::Validate::Security::lstat_class(S_IFREG | 0644), 'regular', 'a regular file');
    is(CWF::Validate::Security::lstat_class(S_IFCHR | 0666), 'absent', 'a character device (the sandbox mount)');
    is(CWF::Validate::Security::lstat_class($_), undef, sprintf('type %o is unreadable', $_))
        for S_IFIFO, S_IFDIR, S_IFLNK, S_IFSOCK;
    done_testing;
};

# A repository with a manifest naming tools/x.sh, committed; returns ($root, $tree).
sub manifest_repo {
    my $root = tempdir(CLEANUP => 1);
    write_file("$root/tools/x.sh", "x\n");
    write_file("$root/tools/y.sh", "y\n");
    write_file("$root/.cwf/security/script-hashes.json",
               '{"s":{"x":{"path":"tools/x.sh","sha256":"' . ('0' x 64) . '"},'
             . '"y":{"path":"tools/y.sh","sha256":"' . ('0' x 64) . '"}}}');
    write_file("$root/.gitignore", ".claude/settings.local.json\n");
    system('git', 'init', '-q', $root) == 0 or die;
    system('git', '-C', $root, 'config', 'user.email', 't@example.com') == 0 or die;
    system('git', '-C', $root, 'config', 'user.name', 'T') == 0 or die;
    commit_all($root, 'base');
    my (undef, $tree) = run_cmd({ chdir => $root }, 'git', 'rev-parse', 'HEAD^{tree}');
    chomp $tree;
    return ($root, $tree);
}

subtest 'TC-8: ignored_digest' => sub {
    my ($root) = manifest_repo();
    my $none = CWF::Validate::Security::ignored_digest($root, ['tools/x.sh']);
    like($none, qr/\A[0-9a-f]{12}\z/, 'nothing ignored (check-ignore exit 1) is a digest');
    my $absent = CWF::Validate::Security::ignored_digest($root, ['.claude/settings.local.json']);
    like($absent, qr/\A[0-9a-f]{12}\z/, 'an ignored, missing file is a digest');
    write_file("$root/.claude/settings.local.json", "{}\n");
    my $present = CWF::Validate::Security::ignored_digest($root, ['.claude/settings.local.json']);
    isnt($present, $absent, 'its content changes the digest');
    unlink "$root/.claude/settings.local.json";
    mkdir "$root/.claude/settings.local.json";
    is(CWF::Validate::Security::ignored_digest($root, ['.claude/settings.local.json']), 'unreadable',
       'a directory there is unreadable');
    is(CWF::Validate::Security::ignored_digest(tempdir(CLEANUP => 1), ['x']), 'unreadable',
       'check-ignore failing (not a repository) is unreadable');
    done_testing;
};

subtest 'TC-8: integrity_set is a union and fails closed' => sub {
    my ($root, $tree) = manifest_repo();
    my $set = CWF::Validate::Security::integrity_set($root, $tree);
    ok((grep { $_ eq 'tools/x.sh' } @$set), 'a recorded path');
    ok((grep { $_ eq '.cwf/security/script-hashes.json' } @$set), 'the manifest itself');
    ok((grep { $_ eq '.claude/settings.local.json' } @$set), 'the settings files');
    write_file("$root/.cwf/security/script-hashes.json", '{"s":{}}');
    $set = CWF::Validate::Security::integrity_set($root, $tree);
    ok((grep { $_ eq 'tools/y.sh' } @$set), 'an entry removed since the round is still in the set');
    write_file("$root/.cwf/security/script-hashes.json",
               '{"s":{"z":{"path":"tools/z","sha256":"' . ('0' x 64) . '"}}}');
    symlink 'y.sh', "$root/tools/z" or die "symlink: $!";
    $set = CWF::Validate::Security::integrity_set($root, $tree);
    ok((grep { $_ eq 'tools/y.sh' } @$set), 'a recorded symlink adds its target');
    write_file("$root/.cwf/security/script-hashes.json", 'not json');
    my $e = eval { CWF::Validate::Security::integrity_set($root, $tree); 1 } ? '' : $@;
    ok(CWF::Validate::Security::is_manifest_failure($e), 'a corrupt manifest dies, as a manifest failure');
    write_file("$root/.cwf/security/script-hashes.json", '[]');
    $e = eval { CWF::Validate::Security::integrity_set($root, $tree); 1 } ? '' : $@;
    like($e, qr/not a JSON object/, 'a non-object manifest dies');
    unlink "$root/.cwf/security/script-hashes.json";
    $e = eval { CWF::Validate::Security::integrity_set($root, $tree); 1 } ? '' : $@;
    ok(CWF::Validate::Security::is_manifest_failure($e), 'a missing manifest dies');
    write_file("$root/.cwf/security/script-hashes.json", '{}');
    my (undef, $empty) = run_cmd({ chdir => $root }, 'git', 'hash-object', '-t', 'tree', '-w', '/dev/null');
    chomp $empty;
    $e = eval { CWF::Validate::Security::integrity_set($root, $empty); 1 } ? '' : $@;
    like($e, qr/absent or not a regular file/, 'no manifest in the end tree dies');
    done_testing;
};

subtest 'TC-3: author_response_line reads the author\'s region only' => sub {
    my $run = { family => 'changeset', phase => 'implementation-exec', task_num => '1',
                rev => 'a' x 40, key => 'k', over_cap => 'no', version => '2.2' };
    my $header = CWF::ReportPreserve::compose_header($run, 'robustness', 'findings');
    my $body = CWF::IO::encode_text(
        "1. **x**\n- robustness-1: declined \x{2014} the reviewer wrote this\n", 'body');
    my $kept = $header . "\n" . $body;
    my $bound = CWF::ReportPreserve::body_bound($kept);
    is($bound->[0], length("\n$body"), 'the bound is the octets after the stub');
    my ($l, $why) = CWF::ReportPreserve::author_response_line($kept, 'robustness-1', $bound);
    ok(!$l, 'a line in the reviewer body supplies nothing') and like($why, qr/no Author Response line/);
    my $line = CWF::IO::encode_text("- robustness-1: declined \x{2014} not worth it\n", 'line');
    (my $filled = $kept) =~ s/(# Author Response\n)/$1$line/;
    ($l) = CWF::ReportPreserve::author_response_line($filled, 'robustness-1', $bound);
    is_deeply($l, { verb => 'declined', reason => 'not worth it' }, 'the author\'s line reads');
    ($l, $why) = CWF::ReportPreserve::author_response_line($filled . 'x', 'robustness-1', $bound);
    ok(!$l, 'a body that no longer matches its digest is refused');
    ($l, $why) = CWF::ReportPreserve::author_response_line($filled, 'robustness-1', undef);
    ok(!$l, 'no recorded bound: refused');
    done_testing;
};

# Task 338: the first word of the reason, and nothing looser.
subtest 'judged_weight reads the author\'s weight' => sub {
    for my $r (['important; it loses data', 'important'], ['Important (reviewer: minor)', 'important'],
               ['minor; one guard', 'minor'], ['minority view', undef], ['fixed, important', undef],
               ['', undef]) {
        is(CWF::ReportPreserve::judged_weight($r->[0]), $r->[1], "'$r->[0]'");
    }
    done_testing;
};

subtest 'control\'s line for a round below the limit (Task 338)' => sub {
    my $q = sub { (CWF::TaskState::owner_question(['finding-unresolved', { route => $_[0] }], undef, sub { () },
                                                  ['not-at-limit', $_[1] // ()]))->[1] };
    is($q->('fix', { why => 'robustness-2 is important' }),
       'apply the fixes, then re-run Step 8 (fix round): robustness-2 is important', 'the reason is given');
    is($q->('fix'), 'apply the fixes, then re-run Step 8 (fix round)', 'no reason, no tail');
    my $flag = 'record a flag for each finding (cwf-record-finding-resolution)';
    is($q->('fix', { labels => ['robustness-2'] }), "$flag; still to flag: robustness-2",
       'a missing flag comes before the fix round, and is named');
    is($q->('flag', { labels => ['robustness-1', 'robustness-2'] }), "$flag; still to flag: robustness-1, robustness-2",
       '...also when a reviewer has none');
    is($q->('flag'), $flag, 'no names, no tail');
    like($q->('owner', { labels => ['robustness-1'] }), qr/\Aowner-choice/, 'a raised finding still goes to the owner');
    done_testing;
};

subtest 'TC-16: one home for the rule and the raise criterion' => sub {
    my $root = "$FindBin::Bin/..";
    my $g = must_read_text("$root/.cwf/docs/glossary.md");
    like($g, qr/^## round limit$/m, 'the glossary states the rule');
    like($g, qr/^## agent close$/m, '...and when the agent closes a phase (Task 338)');
    my ($raised) = $g =~ /^(- `raised` — .*?)^This entry is the one statement of when to raise\.$/ms;
    ok(defined $raised, 'the flag entry has one raised item, closed by the one-statement line');
    like($raised // '', qr/\A- `raised` — \*\*an important finding that is truly ambivalent\*\*/,
         'and the raise criterion');
    like($raised // '', qr/removing\s+or\s+weakening\s+a\s+security\s+control/,
         'which names the security exception (312.2)');
    my $only = qr/only\s+(?:for\s+)?an\s+important/;
    for my $p ('.cwf/docs/glossary.md', '.cwf/docs/skills/plan-review.md',
               '.cwf/scripts/command-helpers/cwf-record-finding-resolution') {
        unlike(must_read_text("$root/$p"), $only, "$p keeps no \"only an important\" criterion (312.2)");
    }
    for my $s (qw(requirements-plan design-plan implementation-plan implementation-exec testing-exec)) {
        my $t = must_read_text("$root/.claude/skills/cwf-$s/SKILL.md");
        like($t, qr{glossary\.md#flag}, "cwf-$s links the flag entry");
        my $rule = $s eq 'testing-exec' ? 'round-limit' : 'agent-close';
        like($t, qr{glossary\.md#$rule}, "cwf-$s links $rule");
        unlike($t, qr/then\s+fix\s+it/, "cwf-$s gives one order (Task 338)");
        unlike($t, qr/a raised flag sends the phase/, "cwf-$s does not restate the criterion");
        unlike($t, $only, "cwf-$s keeps no \"only an important\" criterion (312.2)");
        like($t, qr{plan-review\.md#weighing-a-finding}, "cwf-$s links the weighing home (312.3)");
        unlike($t, qr/Never drop an important|resolution=<[a-z|]*dropped/,
               "cwf-$s restates no weighing rule and offers no dropped value");
    }
    my $pr = must_read_text("$root/.cwf/docs/skills/plan-review.md");
    is(scalar(() = $pr =~ /^#### Weighing a finding$/mg), 1, 'plan-review.md holds the one home');
    like($g, qr{plan-review\.md#weighing-a-finding}, 'the glossary flag entry links it');
    like(must_read_text("$root/.cwf/scripts/command-helpers/cwf-record-finding-resolution"),
         qr{glossary\.md#flag}, 'the helper POD links the flag entry');
    done_testing;
};

done_testing;
