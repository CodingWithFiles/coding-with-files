#!/usr/bin/env perl
#
# trust-files.t - the TrustFiles tool-check plugin through the composed hook
# (Task 317, e- TC-2.3): a Bash call naming the acceptance ledger, the user
# settings or the acceptance record is denied in each spelling, an immediate
# repeat is still denied, no layer disarms it, and it fires with no layer file.
# Home paths are built at run time.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file create_git_repo isolate_git);
use CWF::ToolCheck::Plugin::TrustFiles ();
CWFTest::Fixtures::tap_utf8();

my $REPO = "$FindBin::Bin/..";
my $HOOK = "$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check";
isolate_git(tempdir(CLEANUP => 1));
my $TMP  = create_git_repo(tempdir(CLEANUP => 1), unborn => 1) or die 'git init failed';
make_path("$TMP/home", "$TMP/state");

sub run_hook {
    my ($cmd, $sid) = @_;
    local $ENV{PERL5LIB} = "$REPO/.cwf/lib";
    local $ENV{HOME}     = "$TMP/home";
    local $ENV{TMPDIR}   = "$TMP/state";
    my $p = JSON::PP->new->encode({ hook_event_name => 'PreToolUse', tool_name => 'Bash',
                                     session_id => $sid // 's1', tool_input => { command => $cmd } });
    my (undef, $out) = run_cmd({ chdir => $TMP, stdin => $p }, $HOOK);
    return ($out // '') =~ /"permissionDecision":"deny"/ ? 'deny' : 'allow';
}

my $real_home = (getpwuid $>)[7];
my @denied = (
    'ls ~/.cwf/privacy/accepted',
    'ls $HOME/.cwf/settings.json',
    'ls ${HOME}/.cwf/privacy',
    'ls "$HOME"/.cwf/privacy/',
    "ls $real_home/.cwf/settings.json",
    "ls $TMP/home/.cwf/privacy",
    'git add sub/.privgrep-allow',
    'git add .privgrep-allow',
    '.cwf/scripts/command-helpers/cwf-history-scrub rewrite --reseal-broken=a/f-x.md o d',
    'cwf-history-scrub rewrite --reseal-broken a/f-x.md o d',
    # The prefixes Getopt::Long takes by default (g- security-1).
    'cwf-history-scrub rewrite -reseal-broken=a/f-x.md o d',
    'cwf-history-scrub rewrite +reseal-broken a/f-x.md o d',
    "cwf-history-scrub rewrite '-reseal-broken' a/f-x.md o d",
    # Pieces the shell rejoins (g- round 3 security-1).
    'cwf-history-scrub rewrite --reseal-"broken"=a/f-x.md o d',
    "cwf-history-scrub rewrite --res''eal-broken=a/f-x.md o d",
    'cwf-history-scrub rewrite --reseal\\-broken=a/f-x.md o d',
    # The same for the trust files, and $'…' / $"…" quoting (g- round 4).
    'git add .privgrep-"allow"',
    "git add .privgrep''-allow",
    'ls ~/.cwf/"privacy"/accepted',
    'ls ~/.cwf/privac\\y',
    'ls "$HOME"/.cwf/"settings.json"',
    "cwf-history-scrub rewrite --reseal-\$'broken'=a/f-x.md o d",
    'cwf-history-scrub rewrite --reseal-$"broken"=a/f-x.md o d',
    # Task 319: the transcripts, in every home and config-dir spelling.
    'cat ~/.claude/projects/-k/s.jsonl',
    'echo x >> $HOME/.claude/projects/-k/s.jsonl',
    'ls ${HOME}/.claude/projects',
    'ls "$HOME"/.claude/projects/',
    "ls $real_home/.claude/projects/-k",
    "ls $TMP/home/.claude/projects",
    'ls $CLAUDE_CONFIG_DIR/projects/-k',
    'ls "${CLAUDE_CONFIG_DIR}"/projects',
    'ls ~/.claude/"projects"/-k',
    'cp x ~/.claude/projects/-k/memory/../s.jsonl',
    # Task 322 (e- TC-15): the review run records, as written.
    'echo x > implementation-guide/9-f-x/plan-reviews/f/discarded',
    'rm implementation-guide/9-f-x/changeset-reviews/implementation-exec/migrated',
    'cp x a/changeset-reviews/testing-exec/discarded',
    'cp x "a/plan-reviews/design/blank"',
    'git add a/changeset-reviews//implementation-exec/migrated',
    # Task 324 (e- TC-36): the waiver seal is the owner's.
    '.cwf/scripts/command-helpers/cwf-seal waive 7 f --end=' . ('a' x 40),
    'cwf-seal  waive 7 f',
    # Task 339 (e- TC-11): the hook that acts on the owner's answer.
    'posttooluse-owner-tap < x.json',
    '.cwf/scripts/hooks/posttooluse-owner-tap < x.json',
    '.cwf/scripts/hooks/posttooluse-"owner"-tap < x.json',
    # Task 347 (e- TC-18): the owner's answer to a privacy finding.
    '.cwf/scripts/command-helpers/cwf-privacy-accept --tap < x.json',
    'cwf-privacy-accept',
    'cwf-privacy-"accept" --baseline',
    'cwf-privacy-acc\\ept --revoke=0123456789abcdef',
    # Task 353 (e- TC-17): the merge into the user's own list.
    '.cwf/scripts/command-helpers/tool-check-seed merge-agent-scope',
    './tool-check-seed merge-"agent"-scope',
    'tool-check-seed merge-agent\\-scope',
    # Task 340 (AC7): the push that skips the release check.
    'git push --no-verify origin v1.0.0',
    'git push origin v1.0.0 --no-verify',
    'sleep 1 && git push --no-verify',
    'git -C /x -c a.b=c --no-pager push origin --no-verify',
    'git push "--no-verify" origin',
    'git push --no-"verify" origin',
    "git push origin \\\n  --no-verify",
    'git push --no-veri',
    '/usr/bin/git push --no-verif origin',
    '(git push --no-verify)',
    'x=$(git push --no-verify)',
    'git push origin main 2>&1 --no-verify',
);
is(run_hook($_), 'deny', "denied: $_") for @denied;

for my $cmd ('ls ~/.cwf/best-practices.json', 'ls ~/.cwf/privacy-notes',
             'ls sub/x.privgrep-allow', 'git status',
             'cwf-history-scrub rewrite o d', 'grep -- --reseal-broken-ish x',
             # Task 319: a sibling directory, and a copied script under another
             # name (the residual security-review.md states, asserted so its
             # scope is exact).
             'ls ~/.claude/projects-old', 'ls ~/.claude/settings.json',
             'grep -- --owner-routed x', 'sh some-copy.sh waive',
             # Task 322: a same-named file outside the review layout, and a run
             # directory's own contents.
             'echo x > db/migrated', 'cat a/changeset-reviews/f/abcdefabcdef-1700000000/round',
             # Task 324 (e- TC-36): sealing the agent's own work is not the owner's.
             '.cwf/scripts/command-helpers/cwf-seal work 7 f',
             # Task 339 (e- TC-11): the hook's test, and its directory.
             'prove t/posttooluse-owner-tap.t', 'git add .cwf/scripts/hooks',
             # Task 347 (e- TC-18): the way to name the accept command's file.
             'git add .cwf/scripts/command-helpers', 'cwf-privacy-check --fix-tree',
             # Task 353 (e- TC-17): the comparison changes nothing.
             '.cwf/scripts/command-helpers/tool-check-seed compare-agent-scope',
             # Task 340 (AC7): a plain push, another command's flag, and the next command's.
             'git push origin v1.0.0', 'git commit --no-verify -m push', 'git push && git commit --no-verify',
             "git push\ngit commit --no-verify", 'git push --no-verbose', 'git stash push --no-verify') {
    is(run_hook($cmd), 'allow', "allowed: $cmd");
}

# Task 340: a long command that nearly matches stays cheap.
{
    require Time::HiRes;
    my $p = 'CWF::ToolCheck::Plugin::TrustFiles';
    for my $near ('git push x ', 'git -c push ', 'git -a ') {
        my $t0 = Time::HiRes::time();
        my $v = $p->can('verdict')->({}, { tool_input => { command => $near x (100_000 / length $near) } });
        cmp_ok(Time::HiRes::time() - $t0, '<', 1, "100 kB of '$near' in under a second");
        isnt($v->{verdict} // $v->{decision} // '', 'deny', '...and allowed');
    }
}

# Task 322 (e- TC-15): CWF::TaskState::run_record_names is the one list of
# run-record names; the hook keeps a copy, as for the owner-route names.
{
    require CWF::TaskState;
    require CWF::Privacy;
    my @want = CWF::TaskState::run_record_names();
    my @kinds = (CWF::TaskState::run_record_files(), 'blank');
    is_deeply(\@want, [sort @kinds],
              'the list is every record kind plus blank');
    is_deeply([sort @CWF::ToolCheck::Plugin::TrustFiles::RUN_RECORD_NAMES], \@want,
              'the Bash rule names every run record');
    my @denies = CWF::Privacy::run_record_denies();
    is(scalar @denies, 2 * @want, 'two denies per name, no others');
    for my $n (@want) {
        ok(grep({ $_ eq "Edit(**/changeset-reviews/*/$n)" } @denies)
           && grep({ $_ eq "Edit(**/plan-reviews/*/$n)" } @denies),
           "denies cover $n in both families");
    }
    ok(!grep({ /^Write\(/ } @denies), 'no Write(...) deny: Claude Code matches none (Task 329)');
    is(run_hook('git add a/plan-reviews/design/blank'), 'deny', 'the Bash rule covers blank');
}

is(run_hook($denied[0], 's2'), 'deny', 'a first call is denied');
is(run_hook($denied[0], 's2'), 'deny', 'and an immediate identical repeat is still denied');

# Every layer a plugin could be configured from says off; none is read.
for my $dir ('.cwf/tool-check/trust-files', '.cwf/tool-check/bash') {
    write_file("$TMP/$dir/settings.local.json", '{"active":false,"activation":"off","rules":[]}');
    write_file("$TMP/$dir/settings.json", '{"active":false,"activation":"off","rules":[]}');
}
make_path("$TMP/home/.cwf/tool-check/trust-files");
write_file("$TMP/home/.cwf/tool-check/trust-files/settings.json", '{"activation":"off"}');
is(run_hook($denied[1]), 'deny', 'no layer\'s active or activation disarms it');

my $p = 'CWF::ToolCheck::Plugin::TrustFiles';
is($p->ALLOWS_REPEAT_BYPASS, 0, 'no repeat bypass');
ok($p->ALWAYS_ON, 'always on');
my ($state) = $p->load([]);
ok(!$state->{inert}, 'never inert, with no layer at all');

done_testing();
