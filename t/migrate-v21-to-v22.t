#!/usr/bin/env perl
#
# migrate-v21-to-v22.t — Task 302.6, D10 / TC-11: the v2.1 to v2.2 migration on
# fixture repositories (--base-dir), never this repository's own tree.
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
use CWFTest::Fixtures qw(write_file read_file run_cmd commit_all isolate_git create_git_repo);
use CWF::TaskState ();
use CWF::TaskPath ();

# The fixtures hold characters (an em dash in v2.1 block titles): written as UTF-8.
sub put { my ($path, $text) = @_; utf8::encode($text) if utf8::is_utf8($text); write_file($path, $text) }

my $SCRIPT = "$FindBin::Bin/../.cwf/scripts/migrations/migrate-v2.1-to-v2.2";
isolate_git(tempdir(CLEANUP => 1));
my $KEY = ('a' x 12) . '-1700000000';

sub wf {
    my (%o) = @_;
    return "# T\n**Task**: $o{num} (feature)\n\n## Task Reference\n"
         . (exists $o{version} && !defined $o{version} ? '' : '- **Template Version**: ' . ($o{version} // '2.1') . "\n")
         . ($o{roster} ? "- **Reviewers launched**: security\n" : '')
         . "\n## Goal\nx\n\n" . ($o{body} // '')
         . "## Status\n**Status**: " . ($o{status} // 'Finished') . "\n";
}

my $PLAN_BLOCK = sub {
    my ($type, $num) = @_;
    return "## Plan Review — $type\n\nPlan revision reviewed: `" . ('b' x 40) . "`\nRun key: `$KEY`\n\n"
         . "### Security Review\n\n**State**: findings\n\nSummary: one thing\n\n"
         . "Report: `implementation-guide/$num-feature-tree/plan-reviews/$type/$KEY/security.md`\n\n";
};
my $EXEC_SECTIONS = "## Security Review\n\n**State**: no findings\n\nno findings: clean\n\n";

# A committed repository with one v2.1 feature tree (task 1) and a v2.0 subtask.
# Returns ($repo, $base, $dir).
sub fixture {
    my (%o) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or plan skip_all => 'git unavailable';
    my $base = "$repo/implementation-guide";
    my $dir  = "$base/1-feature-tree";
    put("$dir/a-task-plan.md", wf(num => 1));
    put("$dir/b-requirements-plan.md", wf(num => 1, roster => 1, body => $PLAN_BLOCK->('requirements', 1)));
    put("$dir/c-design-plan.md", wf(num => 1, roster => 1, body => $PLAN_BLOCK->('design', 1),
                                           status => $o{c_status}));
    put("$dir/d-implementation-plan.md", wf(num => 1));
    put("$dir/f-implementation-exec.md", wf(num => 1, roster => 1, body => $EXEC_SECTIONS));
    put("$dir/j-retrospective.md", wf(num => 1, version => $o{j_header} ? '2.1' : undef));
    for my $t (qw(requirements design)) {
        put("$dir/plan-reviews/$t/$KEY/security.md", "<!-- report -->\nbody\n");
    }
    put("$dir/1.1-chore-old/a-plan.md", "# old\n\n## Task Reference\n- **Template Version**: 2.0\n");
    commit_all($repo, 'fixture');
    return ($repo, $base, $dir);
}

sub run_m { my ($repo, @a) = @_; return run_cmd({ cwd => $repo }, $SCRIPT, "--base-dir=$repo/implementation-guide", @a) }

sub status_of { my ($repo) = @_; my (undef, $o) = run_cmd({ cwd => $repo }, 'git', 'status', '--porcelain'); return $o }

subtest 'report mode writes only the migration record' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my ($rc, $out, $err) = run_m($repo);
    is($rc, 0, 'exit 0') or diag "$out$err";
    like($out, qr/1-feature-tree: report; \d+ change\(s\), 0 open item/, 'reported');
    is(status_of($repo), "?? implementation-guide/.migrations/\n", 'only the migration record is new');
    my $rec = read_file("$base/.migrations/v2.2/1-feature-tree.md");
    like($rec, qr/1\.1-chore-old: v2\.0, left untouched/, 'the v2.0 subtask is listed, untouched');
    like($rec, qr{c-design-plan\.md: review block converted; header 2\.2}, 'lists the block conversion');
    done_testing;
};

subtest '--write migrates the tree, and a second run is already v2.2' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my ($rc, $out, $err) = run_m($repo, '--write');
    is($rc, 0, 'exit 0') or diag "$out$err";
    like($out, qr/1-feature-tree: written/, 'written');
    is(CWF::TaskPath::detect_format($dir), '2.2', 'the tree reads 2.2');
    is(CWF::TaskPath::detect_format("$dir/1.1-chore-old"), '2.0', 'the v2.0 subtask is untouched');

    my $c = read_file("$dir/c-design-plan.md");
    like($c, qr/^## Review: design\n\nRun key: `\Q$KEY\E`\n\n### Security Review\n\n\*\*State\*\*: findings\n\nSummary: one thing\n\nReport: /m,
         'the plan block is in the D3a form, every state, summary and pointer kept');
    unlike($c, qr/Plan revision reviewed:/, 'without the revision line');
    my $f = read_file("$dir/f-implementation-exec.md");
    like($f, qr/^## Review: implementation-exec\n\n### Security Review\n\n\*\*State\*\*: no findings\n\nno findings: clean\n/m,
         'the exec sections are the block, lens level 3');
    my (undef, $states) = CWF::TaskState::review_states_of_lines([split /^/, $c], '2.2');
    is($states->{Security}{state}, 'findings', 'and read under v2.2');

    my $prev = CWF::TaskState::previous_round($dir, family => 'plan', phase => 'design');
    is($prev->{kind}, 'migrated', 'a migrated phase has no previous v2.2 round');
    ok(-f "$dir/plan-reviews/design/blank", 'a finished reviewed phase with no round record gets a blank record');
    ok(!-e "$dir/plan-reviews/implementation/blank", 'a phase that never ran a review gets none');
    is(CWF::TaskState::previous_round($dir, family => 'changeset', phase => 'testing-exec')->{kind}, 'none',
       'a not-started phase\'s first round is a first round');

    my $before = status_of($repo);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: already v2\.2/, 'a second run: already v2.2');
    commit_all($repo, 'migrated', 1_700_000_100);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: already v2\.2/, 'and after the commit');
    done_testing;
};

subtest 'judgement items: nothing is written while one is open' => sub {
    my ($repo, $base, $dir) = fixture(c_status => 'In Progress', j_header => 1);
    my ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'a reviewed phase In Progress blocks the tree');
    is(CWF::TaskPath::detect_format($dir), '2.1', 'nothing converted');
    like(read_file("$base/.migrations/v2.2/1-feature-tree.md"),
         qr/### phase-open:\S+c-design-plan\.md\n\n- kind: reviewed phase not finished.*?- state: open\n\nreason: \n/s,
         'the item is recorded with an empty reason line');

    ($repo, $base, $dir) = fixture();
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'a header-less phase file is an item');
    my $rec = "$base/.migrations/v2.2/1-feature-tree.md";
    my $t = read_file($rec);
    $t =~ s/^(### header-less:\S+\n(?:.*\n)*?)reason: \n/${1}reason: the migration writes the header\n/m;
    put($rec, $t);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: written/, 'resolved by its reason, the tree is written');
    like(read_file($rec), qr/- state: resolved\n\nreason: the migration writes the header/, 'the reason is kept');
    is(CWF::WorkflowFiles::template_version("$dir/j-retrospective.md"), '2.2', 'and the header written');
    done_testing;
};

subtest 'a dirty tree is refused, a stopped write is undone and redone byte-identically' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    put("$dir/d-implementation-plan.md", read_file("$dir/d-implementation-plan.md") . "edit\n");
    my ($rc, $out) = run_m($repo, '--write');
    is($rc, 2, 'exit 2');
    like($out, qr/differs from HEAD.*d-implementation-plan\.md/s, 'naming the dirty file');
    is(CWF::TaskPath::detect_format($dir), '2.1', 'nothing written');
    # An edit hidden from `git status` by an index flag is still a difference.
    run_cmd({ cwd => $repo }, 'git', 'update-index', '--assume-unchanged', '--',
            "$dir/d-implementation-plan.md");
    ($rc, $out) = run_m($repo, '--write');
    is($rc, 2, 'an assume-unchanged file with an edit is refused too');
    like($out, qr/d-implementation-plan\.md \(git status shows it unchanged: an index flag/,
         'named, with why a commit or restore will not clear it');

    # A flag on a file whose bytes match HEAD blocks nothing.
    my ($fr, $fb, $fd) = fixture(j_header => 1);
    run_cmd({ cwd => $fr }, 'git', 'update-index', '--skip-worktree', '--', "$fd/d-implementation-plan.md");
    ($rc, $out) = run_m($fr, '--write');
    is($rc, 0, 'a skip-worktree file that matches HEAD is no difference') or diag $out;
    # Nor does a committed symlink the migration never reads.
    my ($lr, undef, $ld) = fixture(j_header => 1);
    symlink('a-task-plan.md', "$ld/notes-link") or die "symlink: $!";
    commit_all($lr, 'a link', 1_700_000_100);
    ($rc, $out) = run_m($lr, '--write');
    is($rc, 0, 'a committed link outside what the migration reads is no difference') or diag $out;

    # A staged rename is shown by git status: no index-flag note on its source.
    my ($mr, undef, $md) = fixture(j_header => 1);
    run_cmd({ cwd => $mr }, 'git', 'mv', '--', "$md/d-implementation-plan.md", "$md/d-moved.md");
    ($rc, $out) = run_m($mr, '--write');
    is($rc, 2, 'a staged rename is refused');
    like($out, qr/d-moved\.md$/m, 'naming it');
    unlike($out, qr/git status shows it unchanged/, 'without the index-flag note');

    my ($r2, $b2, $d2) = fixture(j_header => 1);
    my $rec = "$b2/.migrations/v2.2/1-feature-tree.md";
    my %head = map { $_ => read_file("$d2/$_") } qw(c-design-plan.md j-retrospective.md);
    run_m($r2, '--write');
    my $snap = sub { my ($d) = @_; join "\n", map { "$_:" . read_file("$d/$_") }
                     qw(c-design-plan.md f-implementation-exec.md j-retrospective.md) };
    my $done = $snap->($d2);
    # Interrupted in the header pass: a reviewed file and the last file still
    # hold HEAD's bytes, and the record still says `writing`.
    put("$d2/$_", $head{$_}) for keys %head;
    put($rec, read_file($rec) =~ s/^State: written$/State: writing/mr);
    ($rc, $out) = run_m($r2, '--write');
    is($rc, 0, 'a partly written tree is undone and redone') or diag $out;
    is($snap->($d2), $done, 'byte-identical to an uninterrupted run');
    like(read_file($rec), qr/^State: written$/m, 'and the record is finished');

    # A stopped run whose tree also holds another edit is not undone.
    put($rec, read_file($rec) =~ s/^State: written$/State: writing/mr);
    put("$d2/c-design-plan.md", read_file("$d2/c-design-plan.md") . "someone else's line\n");
    ($rc, $out) = run_m($r2, '--write');
    is($rc, 2, 'a stopped run beside a foreign edit is refused');
    like($out, qr/not resumed: .*c-design-plan\.md/s, 'naming the file');
    like(read_file("$d2/c-design-plan.md"), qr/someone else's line/, 'and the edit is kept');
    put("$d2/c-design-plan.md", read_file("$d2/c-design-plan.md") =~ s/someone else's line\n//r);

    # A run recorded as stopped at another commit is not undone: restore first.
    put($rec, read_file($rec) =~ s/^State: written$/State: writing/mr =~ s/^HEAD: \S+$/HEAD: ${\('0' x 40)}/mr);
    ($rc, $out) = run_m($r2, '--write');
    is($rc, 2, 'a run stopped at another commit is refused');
    like($out, qr/stopped at another commit; restore the tree's files to HEAD \(do not commit them\)/,
         'saying to restore, not commit');

    # The same bytes written by hand, with no run recorded as writing, are not
    # a resume: the closure gate is never skipped.
    my ($r3, $b3, $d3) = fixture(j_header => 1);
    put("$d3/c-design-plan.md", read_file("$d2/c-design-plan.md"));
    ($rc, $out) = run_m($r3, '--write');
    is($rc, 2, 'hand-written migration output is refused');
    like($out, qr/differs from HEAD.*c-design-plan\.md/s, 'naming the file');
    done_testing;
};

subtest 'a reviewed phase whose status sits outside its section, or reads as nothing' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my $c = read_file("$dir/c-design-plan.md");
    $c =~ s/^\*\*Status\*\*: Finished$/**Status**: Gone fishing/m;
    put("$dir/c-design-plan.md", "**Status**: Finished (quoted)\n$c");
    commit_all($repo, 'odd status', 1_700_000_100);
    my (undef, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'an unrecognised status blocks the tree');
    like(read_file("$base/.migrations/v2.2/1-feature-tree.md"),
         qr/### phase-open:\S+c-design-plan\.md\n\n.*\n.*\n- found: Status: Gone fishing/,
         'read from its Status section, not the first line that looks like one');
    done_testing;
};

subtest 'symlinks and --exclude' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my $outside = tempdir(CLEANUP => 1);
    remove_tree("$dir/plan-reviews/design");
    symlink($outside, "$dir/plan-reviews/design") or die $!;
    commit_all($repo, 'link', 1_700_000_100);
    my ($rc, $out) = run_m($repo, '--write');
    isnt($rc, 0, 'a symlinked review directory stops the write');
    opendir(my $dh, $outside) or die;
    is(scalar(grep { !/\A\.\.?\z/ } readdir $dh), 0, 'nothing is written at the target');

    ($rc, undef, my $err) = run_m($repo, '--exclude=../x');
    is($rc, 1, 'a malformed --exclude is a usage error');
    ($rc, $out) = run_m($repo, '--exclude=1-feature-tree');
    like($out, qr/1-feature-tree: excluded/, 'an excluded tree is named and left');
    done_testing;
};

# D10: --write is the owner's one confirmation per run, so no shipped allowlist
# seed may admit it (or the script by a wildcard).
subtest 'the allowlist seeds never admit --write' => sub {
    for my $seed ("$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-claude-settings-merge",
                  "$FindBin::Bin/../.claude/settings.json") {
        my $t = read_file($seed) // '';
        unlike($t, qr/migrate-v2\.1-to-v2\.2[^"\n]*(?:--write|\*)/, "$seed admits no --write");
    }
    done_testing;
};

subtest 'record converters' => sub {
    my ($plan) = CWF::TaskState::compose_round(family => 'plan', task => 1, letter => 'd',
        lenses => [['security', 'findings']], masked => 'c' x 64);
    my ($new, $st, $old, $dig) = CWF::TaskState::migrate_round_record($plan,
        family => 'plan', num => 1, letter => 'd', key => $KEY);
    is($st, 'resealed', 'a v2.1 plan record is resealed');
    like($new, qr/^start not recorded\nend not recorded\n/m, 'its trees not recorded');
    isnt($old, $dig, 'listed with old and new digests');
    my ($cs) = CWF::TaskState::compose_round(family => 'changeset', task => 1, letter => 'f',
        lenses => [['security', 'no findings']], start => 'a' x 40, end => 'b' x 40);
    (undef, $st) = CWF::TaskState::migrate_round_record($cs, family => 'changeset', num => 1,
        letter => 'f', key => $KEY);
    is($st, 'unchanged', 'an exec record already in the v2.2 shape is unchanged');
    (my $bad = $cs) =~ s/lens security no findings/lens security findings/;
    ($new, $st) = CWF::TaskState::migrate_round_record($bad, family => 'changeset', num => 1,
        letter => 'f', key => $KEY);
    is($st, 'unverifiable', 'a record that does not verify is not repaired');
    like($new, qr/\Atask 1 phase f\nrun \Q$KEY\E\nthis record could not be verified\n\z/,
         'its identity kept, its body replaced');
    done_testing;
};

done_testing;
