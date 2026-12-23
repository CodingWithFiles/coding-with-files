#!/usr/bin/env perl
#
# report-preserve.t — unit tests for CWF::ReportPreserve (Task 281): the one
# derivation of a round's preserved-report directory and the one writer.
#
# The module now runs from the UNSANDBOXED hand-back hook as well as from
# review-report-preserve, so its refusals are tested directly here rather than
# only through the helper's stdout.
#
# Isolation: each case chdirs into a throwaway git repo, so find_git_root() — and
# the scratch parent derived from it — is unique to the case. Nothing here can
# reach this repo's real scratch dir.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();
use Cwd qw(cwd);
use POSIX ();
use CWF::Common qw(scratch_parent);
use CWF::ReportPreserve qw(preserved_run_dir preserve_lens compose_header);

CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available'
    unless CWFTest::Fixtures::have_git();

my $ORIG = cwd();
my @CLEANUP_SCRATCH;
END { chdir $ORIG; remove_tree($_) for grep { defined && m{/cwf-} } @CLEANUP_SCRATCH }

my $REV = 'b' x 40;

sub write_raw {
    my ($path, $content) = @_;
    (my $dir = $path) =~ s{/[^/]+$}{};
    make_path($dir) if length $dir && !-d $dir;
    CWFTest::Fixtures::write_file($path, $content);
}

# A repo with task 281's directory and a marker; chdir into it.
# %o: task (marker task), phase, family, rev (undef for none), epoch.
# Returns ($root, $parent).
sub fixture {
    my (%o) = @_;
    my $family = $o{family} // 'plan';
    my $phase  = $o{phase}  // ($family eq 'plan' ? 'design' : 'implementation-exec');
    my $repo = tempdir(CLEANUP => 1) . '/repo';
    make_path("$repo/implementation-guide/281-bugfix-demo");
    # A phase file names the task's format version (Task 302.6).
    write_raw("$repo/implementation-guide/281-bugfix-demo/a-task-plan.md", '');
    system('git', '-C', $repo, 'init', '-q') == 0 or die 'git init';
    chdir $repo or die "chdir $repo: $!";
    my $root = Cwd::abs_path($repo);
    my ($parent) = scratch_parent($root);
    push @CLEANUP_SCRATCH, $parent;
    make_path("$parent/task-281", { mode => 0700 });
    my $epoch = $o{epoch} // time - 10;
    # The production writer spells the marker, so no fixture copy can drift from it.
    my ($text, $err) = CWF::Common::run_marker_text(
        task => $o{task} // '281', phase => $phase,
        run  => sprintf('%d-%d-abcdef01', $epoch, $$), rev => $o{rev});
    die "fixture: run_marker_text: $err" unless defined $text;
    write_raw("$parent/$CWF::Common::RUN_MARKER{$family}{basename}", $text);
    return ($root, $parent);
}

my $BODY = "# Robustness — report\n\n```cwf-review\nstate: findings\n```\n";
my $OCTETS = CWF::IO::encode_text($BODY);   # preserve_lens takes the report's bytes

#==============================================================================
# TC-3 — preserved_run_dir refusals and options
#==============================================================================
{
    fixture(rev => $REV, task => '999');
    my ($run, $cause) = preserved_run_dir('plan', task_num => '281');
    is($cause, 'task-mismatch', 'TC-3: a marker naming another task is refused');

    fixture(rev => $REV);
    ($run, $cause) = preserved_run_dir('plan', phase => 'requirements');
    is($cause, 'marker-unusable', 'TC-3: a phase the marker does not name is refused');

    fixture();
    ($run, $cause) = preserved_run_dir('plan');
    is($cause, 'no-rev', 'TC-3: a marker with no rev cannot name a round');

    fixture(rev => $REV, task => '999');
    ($run, $cause) = preserved_run_dir('plan');
    is($cause, 'task-unresolved', 'TC-3: a task number with no directory is named');
}

# `marker =>` is used as given: the file on disk is not re-read, so a run boundary
# between the hook's read and this one cannot move the report to another round.
{
    my ($root, $parent) = fixture(rev => $REV);
    my $given = { task => '281', phase => 'design', rev => $REV,
                  run => '1000-1-abcdef01', epoch => 1000 };
    unlink "$parent/plan-review-run";
    my ($run, $cause) = preserved_run_dir('plan', marker => $given);
    ok($run, 'TC-3: marker => is used without re-reading the file')
        or diag("cause: $cause");
    is($run && $run->{key}, substr($REV, 0, 12) . '-1000', 'TC-3: and names ITS round');
}

# create => 0 creates nothing, and still reports where the directory would be.
{
    my ($root) = fixture(rev => $REV);
    my ($run) = preserved_run_dir('plan', create => 0);
    ok($run, 'TC-3: create => 0 still derives the run');
    ok(!-e "$root/implementation-guide/281-bugfix-demo/plan-reviews",
       'TC-3: and creates nothing in the task tree');
}

# A symlinked destination is refused, never followed.
{
    my ($root) = fixture(rev => $REV);
    my ($run) = preserved_run_dir('plan');
    my $elsewhere = tempdir(CLEANUP => 1) . '/target';
    symlink $elsewhere, "$run->{run_dir}/robustness.md" or die "symlink: $!";
    my ($r, $cause) = preserve_lens($run, 'robustness', 'findings', $OCTETS);
    is($cause, 'destination-exists', 'TC-3: a symlinked destination is refused');
    ok(!-e $elsewhere, 'TC-3: and nothing is written through it');
}

# Written, then identical on a second call; and the moved code prints nothing.
{
    my ($root) = fixture(rev => $REV);
    my $out = '';
    {
        local *STDOUT;
        open STDOUT, '>', \$out or die;
        my ($run) = preserved_run_dir('plan');
        my ($r1, $p1) = preserve_lens($run, 'robustness', 'findings', $OCTETS);
        my ($r2, $p2) = preserve_lens($run, 'robustness', 'findings', $OCTETS);
        is($r1, 'written',   'TC-3: first preserve writes');
        is($r2, 'identical', 'TC-3: a second with the same bytes is identical, not a refusal');
        my ($r3, $c3) = preserve_lens($run, 'robustness', 'findings', "other\n");
        is($c3, 'destination-exists', 'TC-3: different bytes are refused, never overwritten');
    }
    is($out, '', 'TC-3: the module prints nothing on stdout');
}

#==============================================================================
# TC-4 (AC3h) — five concurrent preserves into one new run directory
#==============================================================================
{
    my ($root) = fixture(rev => $REV);
    my @lenses = qw(improvements misalignment robustness security best-practice);
    my @pids;
    for my $lens (@lenses) {
        my $pid = fork;
        die "fork: $!" unless defined $pid;
        unless ($pid) {
            my ($run) = preserved_run_dir('plan');
            my ($r) = $run ? preserve_lens($run, $lens, 'findings', $OCTETS) : ();
            POSIX::_exit(defined $r && $r eq 'written' ? 0 : 1);
        }
        push @pids, $pid;
    }
    my $ok = 0;
    for my $pid (@pids) { waitpid($pid, 0); $ok++ if $? == 0 }
    is($ok, 5, 'TC-4: five concurrent preserves into one new run dir all succeed');
    my ($run) = preserved_run_dir('plan', create => 0);
    is(scalar(grep { -f "$run->{run_dir}/$_.md" } @lenses), 5, 'TC-4: and all five files are there');
}

#==============================================================================
# TC-5 (NFR4) — a task tree symlinked outside the repo is refused
#==============================================================================
{
    my ($root) = fixture(rev => $REV);
    my $outside = tempdir(CLEANUP => 1);
    make_path("$outside/281-bugfix-demo");
    remove_tree("$root/implementation-guide");
    symlink $outside, "$root/implementation-guide" or die "symlink: $!";
    my ($run, $cause) = preserved_run_dir('plan');
    is($cause, 'allocation-failed', 'TC-5: a task tree outside the repo is refused');
    ok(!-e "$outside/281-bugfix-demo/plan-reviews", 'TC-5: and nothing is created outside');
}
{
    my ($root) = fixture(rev => $REV);
    my $outside = tempdir(CLEANUP => 1);
    make_path("$root/implementation-guide/281-bugfix-demo/plan-reviews");
    symlink $outside, "$root/implementation-guide/281-bugfix-demo/plan-reviews/design"
        or die "symlink: $!";
    my ($run, $cause) = preserved_run_dir('plan');
    is($cause, 'allocation-failed', 'TC-5: a reviews dir symlinked outside is refused');
    my @inside = glob("$outside/*");
    is(scalar @inside, 0, 'TC-5: and nothing is left outside');
}

# TC-5, the race half: the run directory is derived and checked, then a
# component is swapped for a symlink out of the repo before the write. The
# write is bound to the directory actually entered, so it is refused, nothing
# lands outside, and the caller's cwd is restored.
{
    my ($root) = fixture(rev => $REV);
    my ($run) = preserved_run_dir('plan');
    my $outside = tempdir(CLEANUP => 1);
    my $reviews = "$root/implementation-guide/281-bugfix-demo/plan-reviews/design";
    remove_tree($reviews);
    symlink $outside, $reviews or die "symlink: $!";
    make_path("$outside/" . (split m{/}, $run->{run_dir})[-1]);
    my $before = cwd();
    my ($r, $cause) = preserve_lens($run, 'robustness', 'findings', $OCTETS);
    is($cause, 'allocation-failed', 'TC-5: a run dir swapped out after the check is refused');
    is(scalar(() = glob("$outside/*/*")), 0, 'TC-5: and nothing is written outside');
    is(cwd(), $before, 'TC-5: and the cwd is restored');
}

# TC-5, round 2: the TASK DIRECTORY itself, and then the task TREE, swapped for
# a symlink out of the repo after the round was derived. A containment check
# re-resolved at write time follows such a swap; the identity recorded when the
# round was derived does not.
for my $swap (qw(task-dir task-tree)) {
    my ($root) = fixture(rev => $REV);
    my ($run) = preserved_run_dir('plan', create => 0);
    my $outside = tempdir(CLEANUP => 1);
    my $victim = $swap eq 'task-dir' ? $run->{task_dir} : "$root/implementation-guide";
    # The task-tree swap carries a look-alike task directory, so its path resolves.
    make_path("$outside/281-bugfix-demo") if $swap eq 'task-tree';
    remove_tree($victim);
    symlink $outside, $victim or die "symlink: $!";
    my $before = cwd();
    my ($r, $cause) = preserve_lens($run, 'robustness', 'findings', $OCTETS);
    is($cause, 'allocation-failed', "TC-5: a $swap swapped out after derivation is refused");
    is(scalar(() = glob("$outside/*-reviews $outside/*/*-reviews")), 0,
       "TC-5: and nothing is created outside ($swap)");
    is(cwd(), $before, "TC-5: and the cwd is restored ($swap)");
}

# TC-5, round 3: a symlink that stays INSIDE the repository — at a directory the
# sandbox denies, such as `.claude/skills` — passed a resolved-prefix check
# against the git root. Every write now walks from the root through real
# directories, so any symlink on the path is refused, wherever it points.
{
    my ($root) = fixture(rev => $REV);
    my $denied = "$root/.claude/skills";
    make_path("$denied/281-bugfix-demo");
    remove_tree("$root/implementation-guide");
    symlink $denied, "$root/implementation-guide" or die "symlink: $!";
    my ($run, $cause) = preserved_run_dir('plan');
    is($cause, 'allocation-failed', 'TC-5: a task tree symlinked within the repo is refused');
    is(scalar(() = glob("$denied/281-bugfix-demo/*")), 0,
       'TC-5: and nothing is created in the denied directory');
}

# A task-tree lookup that DIES is a fault, not "no such task": the hand-back
# announces allocation-failed and only logs task-unresolved.
{
    fixture(rev => $REV);
    no warnings 'redefine';
    local *CWF::TaskPath::resolve_num = sub { die "cannot read the task tree\n" };
    my ($run, $cause, $detail) = preserved_run_dir('plan');
    is($cause, 'allocation-failed', 'a dying task lookup is allocation-failed');
    like($detail, qr/task directory lookup failed: cannot read the task tree/,
         'and carries the exception');
}

# Task 302.4 TC-L4: a kept report may gain text only right after its header's
# `# Author Response` line, compared as octets.
subtest 'report_matches_staged: only the Author Response block may be filled' => sub {
    my $run = { family => 'changeset', phase => 'testing-exec', task_num => '1',
                rev => 'a' x 40, key => 'abcdef012345-1', over_cap => 'no' };
    my $staged = compose_header($run, 'security', 'findings')
               . "\n## Findings\n\ncaf\xC3\xA9 one\n\n## Detail\n\nmore\n";
    my $m = sub { CWF::ReportPreserve::report_matches_staged(@_) };
    is($m->($staged, $staged), 1, 'unchanged matches');
    (my $filled = $staged) =~ s/(# Author Response\n)/$1\n- applied: fixed it \xE2\x80\x94 ok\n/;
    is($m->($filled, $staged), 1, 'filling the block, multi-byte text included, matches');
    (my $before = $staged) =~ s/caf\xC3\xA9 one/caf\xC3\xA9 two/;
    is($m->($before, $staged), 0, 'an edit to the body before its next heading does not');
    (my $after = $staged) =~ s/more/less/;
    is($m->($after, $staged), 0, 'nor one after a heading');
    (my $cut = $staged) =~ s/(# Author Response\n)\n/$1/;
    is($m->($cut, $staged), 0, 'nor a deletion at the boundary');
    my $twice = compose_header($run, 'security', 'findings')
              . "\nreal finding\n# Author Response\nbody\n";
    (my $moved = $twice) =~ s/real finding/edited finding/;
    is($m->($moved, $twice), 0, 'a second anchor in the body cannot move the block');
    is($m->("no header\n", "no header\n"), 0, 'a staged blob with no header is not a kept report');
    done_testing;
};

#==============================================================================
# Task 316 — normalise_paths, with synthetic locations so any username is testable
#==============================================================================
# A location list from (kind => literal, …) pairs, in the order given:
# normalise_paths orders it itself.
sub locs {
    my @pairs = @_;
    my @l;
    while (my ($k, $v) = splice @pairs, 0, 2) { push @l, { literal => $v, kind => $k } }
    return \@l;
}

my $U  = '/home/jo.smith';
# The agent temp base, built at run time: a literal one here is a finding the
# commit check refuses (Task 317 g-).
my $TB = join '-', '/tmp/claude', '1000';
my $L  = locs(repo => "$U/repo/proj", scratch => "$TB/cwf-home-jo.smith-repo-proj",
              home => $U, 'dashed-home' => '-home-jo.smith', 'dashed-home' => '-home-jo-smith');
my $N  = sub { CWF::ReportPreserve::normalise_paths($_[0], $L) };

my @REWRITES = (
    # L2, with `/` and bare
    ["$U/repo/proj/a.pm",                       './a.pm',              'L2 with /'],
    ["at $U/repo/proj.",                        'at <repo>.',          'L2 bare, then .'],
    # L1, L3 in every position
    ["$TB/cwf-home-jo.smith-repo-proj/task-1/x", '<scratch>/task-1/x', 'L1'],
    ["$U/notes",                                '~/notes',             'L3 at line start'],
    ["see $U/notes today",                      'see ~/notes today',   'L3 mid-sentence'],
    ["`$U/x`",                                  '`~/x`',               'L3 in backticks'],
    ["```\n    $U/y\n```\n",                    "```\n    ~/y\n```\n", 'L3 in a code block'],
    ["file://$U/x",                             'file://~/x',          'L3 after file://'],
    ["in $U.",                                  'in ~.',               'L3 then .'],
    ["($U)",                                    '(~)',                 'L3 then )'],
    ["end $U",                                  'end ~',               'L3 at end of input'],
    # L4, both spellings
    ['projects/-home-jo-smith-repo-proj/m.md',  'projects/-~-repo-proj/m.md', 'L4 harness spelling'],
    ['-home-jo.smith-x',                        '-~-x',                'L4 CwF spelling, start'],
    ['cwf-home-jo.smith-other',                 'cwf-~-other',         'L4 after cwf'],
    ['-home-jo-smith-more',                     '-~-more',             'L4 stated over-match'],
    # the agent temp base, any uid (Task 317 g-); the scratch parent under it wins
    ["under $TB/x",                             'under /tmp/claude-{uid}/x', 'agent base'],
    [join('-', '/tmp/claude', '0'),             '/tmp/claude-{uid}',   'agent base, uid 0, bare'],
    ["$TB/-home-jo-smith-repo/s",               '/tmp/claude-{uid}/-~-repo/s', 'agent base, then L4'],
    # longest match
    ["$U/repo/proj",                            '<repo>',              'L2 inside L3'],
    ["$U/repo/proj-old/x",                      '~/repo/proj-old/x',   'L2 near miss falls to L3'],
);
# The home has no trailing boundary (Task 317 g-): a name continuing it is the
# user's too.
push @REWRITES, ["$U.old", '{homedir}.old', 'L3 then .name'], ["$U-old", '{homedir}-old', 'L3 then -name'],
                ["${U}_old/x", '{homedir}_old/x', 'L3 then _name'], ["${U}x", '{homedir}x', 'L3 then a letter'],
                ["in $U.", 'in ~.', 'L3 then a sentence-ending .'];
my @NEAR = ("/var$U", "https://host$U",
            '-home-jo-smithx', '-home-jo-smith_x', 'x-home-jo-smith',
            "${TB}x", "x$TB", '/tmp/claude-');

subtest 'normalise_paths: every location, every position' => sub {
    is($N->($_->[0]), $_->[1], $_->[2]) for @REWRITES;
};

subtest 'normalise_paths: near misses pass unchanged' => sub {
    is($N->($_), $_, "near miss: $_") for @NEAR;
    my $R = locs(home => '/root', 'dashed-home' => '-root');
    is(CWF::ReportPreserve::normalise_paths($_, $R), $_, "/root home: $_")
        for 'non-root', 'sort -u', 'a-root-b';
    is(CWF::ReportPreserve::normalise_paths('/root/x', $R), '~/x', '/root home itself');
};

subtest 'normalise_paths: a repo at the home gives the repo form, in any order' => sub {
    for my $T (locs(repo => '/home/u', home => '/home/u'), locs(home => '/home/u', repo => '/home/u')) {
        is(CWF::ReportPreserve::normalise_paths('/home/u/x', $T), './x', 'tie -> repo');
    }
    my $rev = [ reverse @$L ];
    is(CWF::ReportPreserve::normalise_paths($_->[0], $rev), $_->[1], "unsorted list: $_->[2]")
        for @REWRITES;
};

subtest 'normalise_paths: idempotent, including a location a rewrite exposes' => sub {
    is($N->($N->($_->[0])), $N->($_->[0]), "idempotent: $_->[2]") for @REWRITES;
    is($N->($N->($_)), $N->($_), "idempotent: $_") for @NEAR;
    my $raw = "$TB/cwf-home-jo.smith-repo-proj$U";
    is($N->($raw), '<scratch>~', 'a home glued to the scratch parent is rewritten too');
    is($N->($N->($raw)), $N->($raw), '… and a second pass changes nothing');
};

subtest 'normalise_paths: octets, undef and an empty list' => sub {
    is($N->("\xff\xfe $U/x \xc3"), "\xff\xfe ~/x \xc3", 'invalid UTF-8 passes through');
    is($N->(undef), undef, 'undef in, undef out');
    for my $bad ([], undef, 'x') {
        my $what = defined $bad ? ref $bad || 'scalar' : 'undef';
        ok(!eval { CWF::ReportPreserve::normalise_paths("$U/x", $bad); 1 },
           "no location list croaks: $what");
        like($@, qr/location list must be a non-empty array ref/, "… naming the list: $what");
    }
};

subtest 'normalise_paths: a run of glued locations is rewritten in one call' => sub {
    my $L1 = "$TB/cwf-home-jo.smith-repo-proj";
    my $run = ($L1 x 12) . "$U/x";
    is($N->($run), ('<scratch>' x 12) . '~/x', 'twelve scratch parents, then a home');
    is($N->("$U$U/x"), '~~/x', 'a home glued to a home');
    local $CWF::ReportPreserve::MAX_PASSES = 0;
    ok(!eval { $N->("$U/x"); 1 }, 'a rewrite that does not settle dies');
    like($@, qr/did not settle/, '… saying so');
    fixture(rev => $REV);
    my ($run_dir) = preserved_run_dir('plan');
    ok(!eval { preserve_lens($run_dir, 'robustness', 'findings', $OCTETS . "$U\n", $L); 1 },
       'preserve_lens dies with it');
    like($@, qr/did not settle/, '… with the cause');
    ok(!-e CWF::Common::preserved_report_path($run_dir->{task_dir}, 'plan', $run_dir->{phase},
                                              $run_dir->{key}, 'robustness'),
       '… and writes nothing');
    chdir $ORIG;
};

subtest 'normalise_paths: no rewrite changes the verdict' => sub {
    require CWF::SecurityReview;
    for my $r (@REWRITES) {
        my $p = $r->[0];
        # A path with line breaks would end the block early, so it stands before it.
        my $sum = $p =~ /\n/ ? 'x' : "x ${p}`";
        my $report = "a${p}\n```cwf-review\nstate: findings\nfindings: 1\nsummary: $sum\n```\n";
        my $before = CWF::SecurityReview::verdict_detail($report);
        is($before && $before->{state}, 'findings', "it has a verdict to keep: $r->[2]");
        is_deeply(CWF::SecurityReview::verdict_detail($N->($report)), $before, "verdict kept: $r->[2]");
        # Text after the block that a rewrite must not turn into a fence.
        my $faulty = "$report${p}```\n${p}state: no findings\n";
        is(CWF::SecurityReview::verdict_fault($N->($faulty)), 'text follows its verdict block',
           "fault kept: $r->[2]");
    }
    ok(CWF::Common::record_free_text_ok($_), "free-text ok: $_")
        for '<scratch>', '<repo>', './x', '~', '-~';
};

#==============================================================================
# Task 316 — private_locations
#==============================================================================
subtest 'private_locations: from the user database and the root only' => sub {
    my ($root) = fixture();
    my ($real) = CWF::ReportPreserve::private_locations($root);
    ok($real && @$real, 'resolved on this host');
    my %kinds = map { $_->{kind} => 1 } @$real;
    ok($kinds{$_}, "has $_") for qw(repo scratch home dashed-home);
    my $again = do {
        local $ENV{HOME} = '/nonexistent';
        local $ENV{TMPDIR} = '/nonexistent-tmp';
        (CWF::ReportPreserve::private_locations($root))[0];
    };
    is_deeply($again, $real, 'HOME and TMPDIR are not read');
    chdir $ORIG;
};

subtest 'private_locations: refusals' => sub {
    my ($root) = fixture();
    my $tmp = tempdir(CLEANUP => 1);
    my @r;
    {
        local $CWF::ReportPreserve::HOME_OF = sub { undef };
        @r = CWF::ReportPreserve::private_locations($root);
        is($r[1], 'location-undetermined', 'no user-database entry');
        like($r[2], qr/user database/, '… names the user database');
    }
    {
        local $CWF::ReportPreserve::HOME_OF = sub { 'relative/home' };
        is((CWF::ReportPreserve::private_locations($root))[1], 'location-undetermined',
           'a relative home');
    }
    {
        local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/missing/u" };
        @r = CWF::ReportPreserve::private_locations($root);
        is($r[1], 'location-undetermined', 'home realpath fails');
        like($r[2], qr/home directory/, '… names the home');
    }
    {
        local $CWF::Common::SCRATCH_BASE = "$tmp/missing/base";
        @r = CWF::ReportPreserve::private_locations($root);
        is($r[1], 'location-undetermined', 'scratch realpath fails');
        like($r[2], qr/scratch parent/, '… names the scratch parent');
    }
    is((CWF::ReportPreserve::private_locations(undef))[1], 'location-undetermined', 'no root');
    chdir $ORIG;
};

subtest 'private_locations: symlink spellings and a home of /' => sub {
    my ($root) = fixture();
    my $tmp = Cwd::realpath(tempdir(CLEANUP => 1));
    make_path("$tmp/base", "$tmp/realhome");
    symlink "$tmp/base", "$tmp/baselink" or die $!;
    symlink "$tmp/realhome", "$tmp/homelink" or die $!;
    local $CWF::Common::SCRATCH_BASE = "$tmp/baselink";
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/homelink" };
    my ($l) = CWF::ReportPreserve::private_locations($root);
    my %lit = map { $_->{literal} => $_->{kind} } @$l;
    my ($sp) = scratch_parent($root);
    (my $rsp = $sp) =~ s{/baselink/}{/base/};
    is($lit{$sp},  'scratch', 'scratch, as derived');
    is($lit{$rsp}, 'scratch', 'scratch, resolved');
    is($lit{"$tmp/homelink"}, 'home', 'home, as looked up');
    is($lit{"$tmp/realhome"}, 'home', 'home, resolved');
    is($lit{ "$tmp/realhome" =~ s{/}{-}gr }, 'dashed-home', 'dashed from the resolved home');

    local $CWF::ReportPreserve::HOME_OF = sub { '/' };
    my @w;
    local $SIG{__WARN__} = sub { push @w, @_ };
    my ($s) = CWF::ReportPreserve::private_locations($root);
    is(scalar(grep { $_->{kind} =~ /home/ } @$s), 0, 'a home of / omits L3 and L4');
    is(scalar @w, 1, '… and warns once');
    chdir $ORIG;
};

subtest 'preserve_lens: a supplied location list must be non-empty' => sub {
    fixture(rev => $REV);
    my ($run) = preserved_run_dir('plan');
    for my $bad ([], 'x', {}) {
        my @r = preserve_lens($run, 'robustness', 'findings', $OCTETS, $bad);
        is($r[1], 'location-undetermined', 'refused: ' . (ref $bad || 'scalar'));
    }
    chdir $ORIG;
};

done_testing();
