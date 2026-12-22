#!/usr/bin/env perl
#
# phase-set-history.t - CWF::PhaseSetHistory, the exhaustive (git-history) check
# of each task's recorded phase set (Task 286, e- TC-12 to TC-26).
#
# Every case builds a real temporary repository: templates under .cwf/templates
# (or .cig/templates), task plan files under implementation-guide/, commits made
# by commit_all with fixed dates. Nothing reads this repository's own history.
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
use CWFTest::Fixtures qw(isolate_git create_git_repo create_templates_tree commit_all
                         write_file read_file file_mode mode_guard permissions_enforced run_cmd
                         tap_utf8 git_fails_once git_calls);
use CWF::Common qw(capture_git);
tap_utf8();
use CWF::WorkflowFiles::V21 ();
use CWF::WorkflowFiles::V20 ();

use_ok('CWF::PhaseSetHistory');

local %ENV = %ENV;
my $HOME = tempdir(CLEANUP => 1);
isolate_git($HOME);
plan skip_all => 'git unavailable' unless create_git_repo(tempdir(CLEANUP => 1));

sub set_of { @{ CWF::WorkflowFiles::V21::get_workflow_files($_[0]) } }
my @BUG  = set_of('bugfix');
my @FEAT = set_of('feature');
my @BUG_H = ((grep { $_ ne 'j-retrospective.md' } @BUG), 'h-rollout.md', 'j-retrospective.md');
my @NO_C_H1 = grep { $_ ne 'c-design-plan.md' } @BUG;

# --- builders -------------------------------------------------------------

sub fresh_repo {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or die 'create_git_repo';
    make_path("$repo/implementation-guide");
    return $repo;
}

# Replace a type's template directory with links for @names (under .cwf, or
# the given root such as .cig).
sub templates {
    my ($repo, $type, $names, $root) = @_;
    $root //= '.cwf';
    remove_tree("$repo/$root/templates/$type");
    create_templates_tree("$repo/$root", $type, entries => [ map { "$_.template" } @$names ]);
    return;
}

my $SALT = 0;
# Write a task's plan file. $path is the task-path (subtasks included); options:
#   record  => [names] | undef (no Phase Set line)   version => '2.1'
#   carrier => 'a-task-plan.md'                       header  => text | undef
#   heavy   => 1 (pad with unique text, so git cannot pair it as a rename)
sub task {
    my ($repo, $path, %o) = @_;
    my ($leaf) = (split m{/}, $path)[-1];
    my ($num, $type) = $leaf =~ /\A([0-9.]+)-([a-z]+)-/ or die "bad task path $path";
    my $carrier = $o{carrier} // 'a-task-plan.md';
    my $version = $o{version} // ($carrier eq 'a-task-plan.md' ? '2.1' : '2.0');
    my $header  = exists $o{header} ? $o{header} : "**Task**: $num ($type)";
    my $text = "# Task $num\n" . (defined $header ? "$header\n" : '') . "\n## Task Reference\n"
             . "- **Tracker ID**: internal-$num\n- **Template Version**: $version\n"
             . ($o{baseline} ? "- **Baseline Commit**: $o{baseline}\n" : '')
             . (exists $o{record} && !defined $o{record} ? ''
                : '- **Phase Set**: ' . join(', ', @{ $o{record} // \@BUG }) . "\n")
             . "\n## Goal\nGoal.\n";
    if ($o{heavy}) {
        $SALT++;
        $text .= join '', map { "filler $SALT line $_ " . ('x' x 60) . "\n" } 1 .. 60;
    }
    $text .= "\n## Status\n**Status**: In Progress\n";
    write_file("$repo/implementation-guide/$path/$carrier", $text);
    # A second phase file names the format for CWF::TaskPath::detect_format,
    # which otherwise warns about every one-file fixture directory.
    my $marker = $version eq '2.1' ? 'e-testing-plan.md' : 'e-testing.md';
    write_file("$repo/implementation-guide/$path/$marker",
               "# x\n\n## Task Reference\n- **Template Version**: $version\n\n## Status\n**Status**: Backlog\n");
    return "$repo/implementation-guide/$path";
}

sub git_in {
    my ($repo, @args) = @_;
    my ($out, $code) = capture_git({ chdir => $repo, stderr => 'discard' }, @args);
    die "git @args failed ($code)\n" if $code;
    return $out;
}

# Fixture carps (a record some case deliberately damages) are not under test here.
sub chk {
    local $SIG{__WARN__} = sub {};
    return CWF::PhaseSetHistory::check($_[0], base => "$_[0]/implementation-guide");
}

sub row {
    my ($r, $task) = @_;
    my ($row) = grep { $_->{task} eq $task } @{ $r->{tasks} };
    return $row // {};
}

sub class_of { my $x = row(@_); return join ' ', $x->{class} // '-', $x->{token} // '-' }

# A repository whose bugfix and feature templates are the current sets.
sub base_repo {
    my $repo = fresh_repo();
    templates($repo, 'bugfix',  \@BUG);
    templates($repo, 'feature', \@FEAT);
    commit_all($repo, 'templates');
    return $repo;
}

# --- TC-12: classes -------------------------------------------------------

subtest 'TC-12: agrees, narrowed, widened, both' => sub {
    my $repo = base_repo();
    my @no_c = grep { $_ ne 'c-design-plan.md' } @BUG;
    task($repo, '1-bugfix-agree');
    task($repo, '2-bugfix-narrow', record => \@no_c);
    task($repo, '3-bugfix-widen',  record => \@BUG_H);
    task($repo, '4-bugfix-both',   record => [ grep { $_ ne 'c-design-plan.md' } @BUG_H ]);
    commit_all($repo, 'tasks');
    my $r = chk($repo);
    is_deeply($r->{repo_wide}, [], 'no repo-wide token');
    is(class_of($r, '1-bugfix-agree'), 'agrees -', 'agrees');
    my $n = row($r, '2-bugfix-narrow');
    is($n->{class}, 'differs', 'narrowed differs');
    is_deeply($n->{history_only}, ['c-design-plan.md'], 'narrowed: history-only names');
    my $w = row($r, '3-bugfix-widen');
    is_deeply([ $w->{class}, $w->{record_only} ], [ 'differs', ['h-rollout.md'] ], 'widened');
    my $b = row($r, '4-bugfix-both');
    ok(@{ $b->{history_only} } && @{ $b->{record_only} }, 'both directions');
    is($r->{counts}{agrees}, 1, 'counts: 1 agrees');
    is($r->{counts}{differs}, 3, 'counts: 3 differs');

    my @v = CWF::PhaseSetHistory::violations($r);
    is_deeply([ sort map { $_->{file} } @v ], [ '2-bugfix-narrow', '4-bugfix-both' ],
              'narrowed is a violation; widened alone is not');
    like($v[0]{fix}, qr/approve-phase-set/, 'the fix names the approval route');
};

# --- TC-13: dating --------------------------------------------------------

subtest 'TC-13: a task is dated to its creation' => sub {
    my $repo = base_repo();
    task($repo, '5-bugfix-old');
    task($repo, '7-bugfix-readd');
    task($repo, '8-bugfix-edit', heavy => 1);
    task($repo, '10-bugfix-untracked');
    commit_all($repo, 'create', 1_700_000_100);

    templates($repo, 'bugfix', \@BUG_H);                 # the type gains h- later
    commit_all($repo, 'bugfix gains h-', 1_700_000_200);

    git_in($repo, 'mv', 'implementation-guide/5-bugfix-old', 'implementation-guide/5-bugfix-new');
    remove_tree("$repo/implementation-guide/7-bugfix-readd");
    git_in($repo, 'rm', '-q', '--cached', 'implementation-guide/10-bugfix-untracked/a-task-plan.md');
    commit_all($repo, 'move, delete, untrack', 1_700_000_300);

    task($repo, '7-bugfix-readd');
    remove_tree("$repo/implementation-guide/8-bugfix-edit");
    task($repo, '8-bugfix-edited', heavy => 1);          # moved AND rewritten
    commit_all($repo, 're-add, move+edit', 1_700_000_400);

    my $r = chk($repo);
    is(class_of($r, '5-bugfix-new'),    'agrees -', 'a moved directory is dated to its creation');
    is(class_of($r, '7-bugfix-readd'),  'agrees -', 'a delete then re-add keeps its earliest origin');
    is(class_of($r, '8-bugfix-edited'), 'agrees -', 'a move plus a heavy edit is linked by number');
    is(class_of($r, '10-bugfix-untracked'), 'agrees -',
       'committed then deleted from history, still on disk: judged against its origin');

    task($repo, '11-bugfix-new');
    commit_all($repo, 'a task created now', 1_700_000_500);
    is(row(chk($repo), '11-bugfix-new')->{class}, 'differs',
       'control: a task created after the change is measured against the new set');
};

subtest 'TC-13: a v1.0 plan.md -> a-plan.md move' => sub {
    my $repo = fresh_repo();
    my @v20 = @{ CWF::WorkflowFiles::V20::phase_set('bugfix')->{files} };
    templates($repo, 'bugfix', \@v20, '.cig');
    commit_all($repo, 'v2.0 templates');
    task($repo, '6-bugfix-x', carrier => 'plan.md', record => \@v20);
    commit_all($repo, 'v1.0 task');
    git_in($repo, 'mv', 'implementation-guide/6-bugfix-x/plan.md', 'implementation-guide/6-bugfix-x/a-plan.md');
    commit_all($repo, 'v2.0 migration');
    is(class_of(chk($repo), '6-bugfix-x'), 'agrees -', 'plan.md -> a-plan.md is the same carrier');
};

subtest 'TC-13: coexisting duplicate numbers are a broken tree (Task 289.2)' => sub {
    my $repo = base_repo();
    templates($repo, 'chore', [ set_of('chore') ]);
    commit_all($repo, 'chore templates');
    task($repo, '9-bugfix-a');
    commit_all($repo, 'first 9');
    task($repo, '9-chore-b', record => [ set_of('chore') ]);
    commit_all($repo, 'second 9');
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { chk($repo) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'the check is not run over them');
};

# --- TC-14: continuity and the D-before-A buffering -----------------------

subtest 'TC-14: type-changed and carrier-changed' => sub {
    my $repo = base_repo();
    task($repo, '12-feature-x', record => \@FEAT);
    task($repo, '13-bugfix-y');
    commit_all($repo, 'create');
    remove_tree("$repo/implementation-guide/12-feature-x");
    commit_all($repo, 'delete 12');
    task($repo, '12-bugfix-x', heavy => 1);
    git_in($repo, 'mv', 'implementation-guide/13-bugfix-y/a-task-plan.md',
                        'implementation-guide/13-bugfix-y/a-plan.md');
    commit_all($repo, 're-add 12 as bugfix; rename 13 carrier');
    my $r = chk($repo);
    my $t = row($r, '12-bugfix-x');
    is("$t->{class} $t->{token}", 'differs type-changed', 'a delete and re-add under another type');
    is("$t->{from_type} -> $t->{to_type}", 'feature -> bugfix', 'from and to types');
    is(class_of($r, '13-bugfix-y'), 'differs carrier-changed', 'a-task-plan.md renamed to a-plan.md');
    is(scalar(grep { $_->{file} =~ /\A1[23]-/ } CWF::PhaseSetHistory::violations($r)), 2,
       'both are violations');
};

subtest 'TC-14: a same-commit delete and re-add whose new path sorts first' => sub {
    my $repo = base_repo();
    task($repo, '286-feature-x', record => \@FEAT, heavy => 1);
    task($repo, '287-bugfix-zzz', heavy => 1);
    commit_all($repo, 'create');
    templates($repo, 'bugfix', \@BUG_H);
    commit_all($repo, 'bugfix gains h-');
    remove_tree("$repo/implementation-guide/286-feature-x");
    task($repo, '286-bugfix-x', heavy => 1);             # sorts before 286-feature-x
    remove_tree("$repo/implementation-guide/287-bugfix-zzz");
    task($repo, '287-bugfix-aaa', heavy => 1);           # sorts before 287-bugfix-zzz
    commit_all($repo, 'retype 286, reslug 287');
    my $log = git_in($repo, 'log', '-1', '--name-status', '--format=');
    like($log, qr/\AA\s+\S*286-bugfix-x/m, 'fixture: the A is printed before its D');
    my $r = chk($repo);
    is(class_of($r, '286-bugfix-x'), 'differs type-changed', 'the type change is still seen');
    is(class_of($r, '287-bugfix-aaa'), 'agrees -', 'the slug change keeps the earliest origin');
};

# --- TC-15: historical-set rules -----------------------------------------

subtest 'TC-15: the file-order rename, the .cig fallback, subtasks, pre-Task-4 names' => sub {
    my $repo = fresh_repo();
    my %old = ('e-testing-plan.md' => 'e-implementation-exec.md',
               'f-implementation-exec.md' => 'f-testing-plan.md');
    templates($repo, 'bugfix', [ sort map { $old{$_} // $_ } @BUG ]);
    templates($repo, 'chore',  [ set_of('chore') ], '.cig');
    templates($repo, 'feature', \@FEAT);
    commit_all($repo, 'old-order bugfix, chore only under .cig');
    task($repo, '20-bugfix-order');
    task($repo, '21-chore-cig', record => [ set_of('chore') ]);
    task($repo, '22-feature-p', record => \@FEAT);
    commit_all($repo, 'tasks');
    templates($repo, 'bugfix', \@BUG_H);
    commit_all($repo, 'bugfix gains h-');
    task($repo, '22-feature-p/22.1-bugfix-c');           # the OLD set, recorded after the change
    commit_all($repo, 'subtask');

    my $r = chk($repo);
    is(class_of($r, '20-bugfix-order'), 'agrees -', 'the file-order rename agrees (FR6)');
    is(class_of($r, '21-chore-cig'), 'agrees -', 'the .cig/templates fallback');
    my $s = row($r, '22-feature-p/22.1-bugfix-c');
    is($s->{class}, 'differs', 'a subtask after its parent\'s type changed templates differs');
    is_deeply($s->{history_only}, ['h-rollout.md'], 'measured against its own creation');

    my $pre = fresh_repo();
    my @v20 = @{ CWF::WorkflowFiles::V20::phase_set('bugfix')->{files} };
    templates($pre, 'bugfix', \@v20, '.cig');
    commit_all($pre, 'templates');
    my $old = "$pre/implementation-guide/bugfix/14-cig-thing";
    make_path($old);
    task($pre, 'bugfix/14-cig-thing', carrier => 'plan.md', record => \@v20, header => undef);
    commit_all($pre, 'pre-Task-4 layout');
    make_path("$pre/implementation-guide/14-bugfix-thing");
    git_in($pre, 'mv', 'implementation-guide/bugfix/14-cig-thing/plan.md',
                       'implementation-guide/14-bugfix-thing/a-plan.md');
    commit_all($pre, 'Task 4 layout');
    is(class_of(chk($pre), '14-bugfix-thing'), 'agrees -',
       'a pre-Task-4 1-cig-… name takes its type from the layout segment');
};

# --- TC-16: per-task tokens -----------------------------------------------

subtest 'TC-16: per-task tokens' => sub {
    my $repo = fresh_repo();
    templates($repo, 'feature', \@FEAT);
    commit_all($repo, 'feature templates only');
    task($repo, '30-bugfix-notpl');
    task($repo, '31-feature-v20', carrier => 'a-plan.md', record => ['a-plan.md']);
    task($repo, '32-spike-x', header => undef);
    commit_all($repo, 'tasks');
    git_in($repo, 'mv', 'implementation-guide/32-spike-x', 'implementation-guide/32-feature-x');
    commit_all($repo, 'rename spike');
    task($repo, '34-feature-ok', record => \@FEAT);
    commit_all($repo, '34');
    task($repo, '33-feature-fresh', record => \@FEAT);     # never committed
    my $r = chk($repo);
    is(class_of($r, '30-bugfix-notpl'), 'unverifiable no-templates', 'no-templates');
    is(class_of($r, '31-feature-v20'), 'differs version-mismatch', 'version-mismatch');
    is(class_of($r, '32-feature-x'), 'unverifiable no-type', 'no-type');
    is(class_of($r, '33-feature-fresh'), 'unverifiable not-committed', 'not-committed');
    my %v = map { $_->{file} => 1 } CWF::PhaseSetHistory::violations($r);
    ok($v{'31-feature-v20'} && $v{'32-feature-x'}, 'version-mismatch and no-type are violations');
    ok(!$v{'30-bugfix-notpl'} && !$v{'33-feature-fresh'}, 'no-templates and not-committed are reported');

    {
        no warnings 'redefine';
        my $real = \&CWF::PhaseSetHistory::_git;
        local *CWF::PhaseSetHistory::_git = sub {
            return ('', 128) if grep { $_ eq 'ls-tree' } @_ and grep { $_ eq '.cwf/templates/feature/' } @_;
            return $real->(@_);
        };
        my $f = chk($repo);
        is(class_of($f, '34-feature-ok'), 'failed git-failed', 'a failing ls-tree -> git-failed');
        is(class_of($f, '30-bugfix-notpl'), 'unverifiable no-templates', 'and the run continues');
        ok((grep { $_->{file} eq '34-feature-ok' } CWF::PhaseSetHistory::violations($f)),
           'git-failed is a violation');
    }

    my $root = tempdir(CLEANUP => 1);
    my $solo = "$root/solo";
    make_path($solo);
    git_in($solo, 'init', '-q');
    git_in($solo, 'config', 'user.email', 't@example.com');
    git_in($solo, 'config', 'user.name', 'T');
    git_in($solo, 'config', 'log.showRoot', 'false');
    git_in($solo, 'config', 'log.showSignature', 'true');
    templates($solo, 'bugfix', \@BUG);
    task($solo, '35-bugfix-root');
    commit_all($solo, 'root commit holds the task');
    is(class_of(chk($solo), '35-bugfix-root'), 'unverifiable root-commit',
       'root-commit, even with log.showRoot=false and log.showSignature=true');
};

# --- TC-17: repo-wide tokens ----------------------------------------------

sub repo_token {
    my ($r) = @_;
    return join ',', map { $_->{token} } @{ $r->{repo_wide} };
}

subtest 'TC-17: repo-wide tokens stop per-task work' => sub {
    my $plain = tempdir(CLEANUP => 1);
    make_path("$plain/implementation-guide");
    my $r = chk($plain);
    is(repo_token($r), 'not-a-work-tree', 'not-a-work-tree');
    is_deeply($r->{tasks}, [], 'no per-task work');

    my $empty = tempdir(CLEANUP => 1);
    git_in($empty, 'init', '-q');
    make_path("$empty/implementation-guide");
    is(repo_token(chk($empty)), 'no-commits', 'no-commits');

    my $src = base_repo();
    task($src, '40-bugfix-x');
    commit_all($src, 'second');
    my $clone = tempdir(CLEANUP => 1) . '/clone';
    my ($x) = run_cmd({}, 'git', 'clone', '-q', '--depth', '1', "file://$src", $clone);
    is($x, 0, 'fixture: shallow clone made');
    is(git_in($clone, 'rev-parse', '--is-shallow-repository'), "true\n", 'fixture: it is shallow');
    is(repo_token(chk($clone)), 'shallow', 'shallow: a --depth 1 clone');

    my $m2 = base_repo();
    write_file("$m2/.git/shallow", git_in($m2, 'rev-parse', 'HEAD'));
    is(repo_token(chk($m2)), 'shallow', 'shallow: a .git/shallow marker');

    {
        my $built = base_repo();                         # built while git is on PATH
        local $ENV{PATH} = tempdir(CLEANUP => 1);
        is(repo_token(chk($built)), 'git-unavailable', 'git-unavailable');
    }

    my $nb = base_repo();
    is(repo_token(CWF::PhaseSetHistory::check($nb, base => "$nb/nowhere")), 'no-task-base',
       'no-task-base');

  SKIP: {
        my $ur = base_repo();
        my $ig = "$ur/implementation-guide";
        skip 'directory modes are not enforced here', 2 unless permissions_enforced($ig);
        my $guard = mode_guard($ig);
        chmod 0000, $ig;
        my $u = chk($ur);
        undef $guard;
        is(repo_token($u), 'tree-unreadable', 'tree-unreadable');
        ok((grep { $_->{actual} eq 'tree-unreadable' } CWF::PhaseSetHistory::violations($u)),
           'tree-unreadable is a violation');
    }

    # Task 289.4 TC-12/12b/12c: an unreadable ancestor is not an absent base
    # or a missing git root.
  SKIP: {
        my $ar = base_repo();
        my $anc = "$ar/locked";
        make_path("$anc/ig");
        skip 'directory modes are not enforced here', 4 unless permissions_enforced($anc);
        for my $mode (0000, 0400) {
            my $guard = mode_guard($anc);
            chmod $mode, $anc or die "chmod: $!";
            is(repo_token(CWF::PhaseSetHistory::check($ar, base => "$anc/ig")), 'tree-unreadable',
               sprintf('base under a %04o ancestor: tree-unreadable', $mode));
            is(repo_token(CWF::PhaseSetHistory::check("$anc/repo")), 'tree-unreadable',
               sprintf('git root under a %04o ancestor: tree-unreadable', $mode));
        }
    }
    {
        my $f = tempdir(CLEANUP => 1) . '/file';
        write_file($f, "x\n");
        is(repo_token(CWF::PhaseSetHistory::check($f)), 'git-unavailable', 'git root a file: git-unavailable');
        is(repo_token(CWF::PhaseSetHistory::check("$f/repo")), 'git-unavailable',
           'git root under a file (ENOTDIR): git-unavailable');
    }

    # Task 289.2 (exec review): a symlinked task root, given as configured,
    # keeps every task in the history check. Enumeration resolves the root, so
    # without re-rooting each path the prefix tests drop them all, silently.
    {
        my $lr = base_repo();
        task($lr, '43-bugfix-linked');
        my $ig = "$lr/implementation-guide";
        rename $ig, "$lr/real-ig" or die "rename: $!";
        symlink 'real-ig', $ig or die "symlink: $!";
        commit_all($lr, 'task, under a symlinked root');
        my $r = CWF::PhaseSetHistory::check($lr, base => $ig);
        ok((grep { $_->{task} eq '43-bugfix-linked' } @{ $r->{tasks} }),
           'a symlinked task root: the task is still classified');
    }

    # Task 289.2 TC-6.6: an unreadable SUBTASK is a violation naming it, where it
    # used to be skipped with a warning only.
  SKIP: {
        my $us = base_repo();
        task($us, '42-bugfix-p');
        my $sub = "$us/implementation-guide/42-bugfix-p/42.1-chore-q";
        make_path($sub);
        write_file("$sub/a-task-plan.md", "# q\n");
        commit_all($us, 'task');
        skip 'directory modes are not enforced here', 2 unless permissions_enforced($sub);
        my $guard = mode_guard($sub);
        chmod 0000, $sub or die "chmod: $!";
        my $u = do { local $SIG{__WARN__} = sub { }; chk($us) };
        undef $guard;
        my @v = grep { $_->{actual} eq 'tree-unreadable' } CWF::PhaseSetHistory::violations($u);
        is(scalar @v, 1, 'an unreadable subtask is a tree-unreadable violation');
        is($v[0] && $v[0]{file}, 'implementation-guide/42-bugfix-p/42.1-chore-q/', '...naming it');
    }

    my $pb = base_repo();
    task($pb, '41-bugfix-x');
    commit_all($pb, 'task');
    {
        no warnings 'redefine';
        my $real = \&CWF::PhaseSetHistory::_git;
        local *CWF::PhaseSetHistory::_git = sub {
            return ("\x01" . ('a' x 40) . "\0A\0elsewhere/a-task-plan.md\0", 0)
                if grep { $_ eq 'log' } @_;
            return $real->(@_);
        };
        my $p = chk($pb);
        is(repo_token($p), 'git-failed', 'a parse-invariant breach -> git-failed');
        is_deeply($p->{tasks}, [], 'no per-task work');
        ok((grep { $_->{actual} eq 'git-failed: unexpected log output' } CWF::PhaseSetHistory::violations($p)),
           'repo-wide git-failed is a violation, saying what failed');
    }
    {
        no warnings 'redefine';
        local *CWF::PhaseSetHistory::_classify_task = sub { die "boom\nsecond line\n" };
        my $d = chk($pb);
        is(repo_token($d), 'internal-error', 'a die -> internal-error, distinct from git-failed');
        is($d->{repo_wide}[0]{detail}, 'boom', 'the detail is the first line only');
        is_deeply($d->{tasks}, [], 'no partial per-task result');
        ok((grep { $_->{actual} eq 'internal-error: boom' } CWF::PhaseSetHistory::violations($d)),
           'the violation carries the detail in Actual');
    }
    {
        # As cwf-manage's own rows (TC-B1): a false, empty die reads 'unknown'.
        package T295::Empty { use overload '""' => sub { '' }, 'bool' => sub { 0 }, fallback => 1; }
        no warnings 'redefine';
        local *CWF::PhaseSetHistory::_classify_task = sub { die bless {}, 'T295::Empty' };
        my $d = chk($pb);
        is(repo_token($d), 'internal-error', 'a false, empty die -> internal-error');
        ok((grep { $_->{actual} eq 'internal-error: unknown' } CWF::PhaseSetHistory::violations($d)),
           'its Actual reads unknown, not blank');
    }
};

subtest 'Task 334: a probe that fails is not an answer' => sub {
    my $repo = base_repo();
    task($repo, '1-bugfix-x');
    commit_all($repo, 'task');
    for my $c ([qr/--verify -q HEAD\z/, 'rev-parse HEAD'],
               [qr/--is-shallow-repository/, 'rev-parse --is-shallow-repository'],
               [qr/--absolute-git-dir/, 'rev-parse --absolute-git-dir'],
               [qr/--get-regexp/, 'config --get-regexp']) {
        my ($re, $name) = @$c;
        my $r = git_fails_once($re, ['', 128], sub { chk($repo) });
        is(repo_token($r), 'git-failed', "$name failing -> git-failed");
        is((CWF::PhaseSetHistory::violations($r))[0]{actual}, "git-failed: git $name exited 128",
           '...a violation naming the call');
        my $ok = git_fails_once($re, ['', 128], sub {
            eval { CWF::PhaseSetHistory::origin($repo, 'implementation-guide', 'implementation-guide/1-bugfix-x'); 1 } });
        ok(!$ok && $@->message =~ /cannot be read \(git \Q$name\E exited 128\)/, '...and origin refuses, naming it');
        is(repo_token(chk($repo)), '', '...and the next check runs');
    }
};

subtest 'Task 334: a failed template read is not kept for the next task' => sub {
    my $repo = base_repo();
    task($repo, "$_-bugfix-x$_") for 1, 2;
    commit_all($repo, 'tasks');
    my $r = git_fails_once(qr{ls-tree .*templates/bugfix/}, ['', 128], sub { chk($repo) });
    is_deeply([sort map { class_of($r, "$_-bugfix-x$_") } 1, 2], ['agrees -', 'failed git-failed'],
              'one task is git-failed, the other is answered');
};

subtest 'Task 334: a failed read of a migration commit does not advise removal' => sub {
    my $repo = base_repo();
    my $t = task($repo, '1-bugfix-m');
    commit_all($repo, 'task');
    set_header($t, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/1-bugfix-m.md", "# migration\n");
    write_file("$t/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'migrate', 1_700_000_100);
    is_deeply(chk($repo)->{provenance}, [], 'fixture: clean');
    my $r = git_fails_once(qr/show [0-9a-f]+\^:/, ['', 128], sub { chk($repo) });
    is($r->{provenance}[0]{why}, 'git-failed', 'git-failed, not a verdict on the record');
    my ($v) = grep { $_->{field} eq 'migrated-rounds record' } CWF::PhaseSetHistory::violations($r);
    like($v->{fix}, qr/git could not say .*re-run validate/, 'the advice is to re-run');
    unlike($v->{fix}, qr/remove/, 'and not to remove the record');

    # Created at 2.2 with a record: no plan file in the parent; then no parent at all.
    my $new = task($repo, '2-bugfix-n', version => '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/2-bugfix-n.md", "# m\n");
    write_file("$new/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'created', 1_700_000_200);
    is(chk($repo)->{provenance}[0]{why}, 'not-the-migration-commit', 'no plan file in the parent: a verdict');
    my $root = fresh_repo();
    my $o = task($root, '3-bugfix-o', version => '2.2');
    write_file("$root/implementation-guide/.migrations/v2.2/3-bugfix-o.md", "# m\n");
    write_file("$o/plan-reviews/design/migrated", "x\n");
    commit_all($root, 'root');
    is(chk($root)->{provenance}[0]{why}, 'not-the-migration-commit', 'a root commit: a verdict');
};

subtest 'Task 334: a migration commit is asked about once, and a failure is not kept' => sub {
    my $repo = base_repo();
    my $t = task($repo, '1-bugfix-m');
    commit_all($repo, 'task');
    set_header($t, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/1-bugfix-m.md", "# migration\n");
    write_file("$t/plan-reviews/design/$_", "$_\n") for qw(blank migrated);
    commit_all($repo, 'migrate', 1_700_000_100);
    my @asked = grep { /show [0-9a-f]+\^:/ }
        git_calls(sub { is_deeply(chk($repo)->{provenance}, [], 'both records are clean') });
    is(scalar @asked, 1, 'on one answer');
    my $r = git_fails_once(qr/show [0-9a-f]+\^:/, ['', 128], sub { chk($repo) });
    is_deeply([map { $_->{why} } @{ $r->{provenance} }], ['git-failed'], 'one record is git-failed, the other answered');
};

# --- TC-18, TC-19, TC-19a -------------------------------------------------

subtest 'TC-18: history rewriting and date skew do not change the result' => sub {
    my $repo = base_repo();
    my $parent = git_in($repo, 'rev-parse', 'HEAD');
    chomp $parent;
    task($repo, '50-bugfix-x');
    commit_all($repo, 'task', 1_700_000_900);            # dated BEFORE its parent below
    templates($repo, 'bugfix', \@BUG_H);
    commit_all($repo, 'bugfix gains h-', 1_600_000_000);  # dated before both
    remove_tree("$repo/implementation-guide/50-bugfix-x");
    commit_all($repo, 'delete', 1_500_000_000);
    task($repo, '50-bugfix-x');
    commit_all($repo, 're-add', 1_400_000_000);
    is(class_of(chk($repo), '50-bugfix-x'), 'agrees -', 'date-skewed history: --topo-order holds');

    my $head = git_in($repo, 'rev-parse', 'HEAD');
    chomp $head;
    git_in($repo, 'replace', $parent, $head);            # the reference commit, rewritten
    is(class_of(chk($repo), '50-bugfix-x'), 'agrees -', 'a git replace of the reference commit is ignored');
};

subtest 'TC-18: grafts and a shallow-file variable cannot rewrite or switch off the check' => sub {
    my $repo = base_repo();
    my $parent = git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+//r;
    # A side commit whose templates would agree with the narrowed record.
    git_in($repo, 'checkout', '-q', '-b', 'side');
    templates($repo, 'bugfix', \@NO_C_H1);
    commit_all($repo, 'templates agree with the record');
    my $forged = git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+//r;
    git_in($repo, 'checkout', '-q', '-');
    task($repo, '52-bugfix-x', record => \@NO_C_H1);
    commit_all($repo, 'narrowed task');
    my $task_commit = git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+//r;
    is(class_of(chk($repo), '52-bugfix-x'), 'differs -', 'control: narrowed');

    # Graft the task's creating commit onto the commit whose templates agree.
    my $graft = "$task_commit $forged\n";
    write_file("$repo/.git/info/grafts", $graft);
    my $r = chk($repo);
    is(repo_token($r), '', 'a .git/info/grafts file is not an off-switch');
    is(class_of($r, '52-bugfix-x'), 'differs -', 'and does not rewrite the history');
    unlink "$repo/.git/info/grafts";

    write_file("$HOME/grafts", $graft);
    {
        local $ENV{GIT_GRAFT_FILE} = "$HOME/grafts";
        is(class_of(chk($repo), '52-bugfix-x'), 'differs -', 'GIT_GRAFT_FILE is ignored');
    }
    write_file("$HOME/shallow", "$parent\n");
    {
        local $ENV{GIT_SHALLOW_FILE} = "$HOME/shallow";
        my $s = chk($repo);
        is(repo_token($s), '', 'GIT_SHALLOW_FILE is ignored');
        is(class_of($s, '52-bugfix-x'), 'differs -', 'and the task is still checked');
    }
};

subtest 'TC-17: a partial clone is reported, not failed' => sub {
    my $repo = base_repo();
    git_in($repo, 'config', 'extensions.partialClone', 'origin');
    is(repo_token(chk($repo)), 'partial-clone', 'extensions.partialClone');
    my $r2 = base_repo();
    git_in($r2, 'config', 'remote.origin.promisor', 'true');
    is(repo_token(chk($r2)), 'partial-clone', 'remote.<name>.promisor');
    ok(!(grep { $_->{actual} eq 'partial-clone' } CWF::PhaseSetHistory::violations(chk($r2))),
       'reported, not a violation');
};

subtest 'TC-13: coexisting same-number tasks deleted together keep their own origins' => sub {
    my $repo = base_repo();
    templates($repo, 'chore', [ set_of('chore') ]);
    commit_all($repo, 'chore templates');
    task($repo, '53-bugfix-a', heavy => 1);
    task($repo, '53-chore-b', record => [ set_of('chore') ], heavy => 1);
    commit_all($repo, 'two task 53s');
    templates($repo, 'bugfix', \@BUG_H);
    commit_all($repo, 'bugfix gains h-');
    remove_tree("$repo/implementation-guide/53-bugfix-a", "$repo/implementation-guide/53-chore-b");
    task($repo, '53-bugfix-a2', heavy => 1);             # both moved and rewritten at once
    task($repo, '53-chore-b2', record => [ set_of('chore') ], heavy => 1);
    commit_all($repo, 'move both');
    # Two current tasks sharing a number are a broken tree since Task 289.2, so
    # the check never classifies them.
    local $CWF::TaskPath::TRAP_BROKEN_TREE = 1;
    eval { chk($repo) };
    isa_ok($@, 'CWF::TaskPath::BrokenTree', 'two current task 53s');
};

subtest 'TC-19: an edited Baseline Commit changes no class' => sub {
    my $repo = base_repo();
    task($repo, '51-bugfix-x', record => [ grep { $_ ne 'c-design-plan.md' } @BUG ]);
    commit_all($repo, 'task');
    my $before = class_of(chk($repo), '51-bugfix-x');
    task($repo, '51-bugfix-x', record => [ grep { $_ ne 'c-design-plan.md' } @BUG ],
         baseline => git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+//r);
    commit_all($repo, 'baseline edited');
    is(class_of(chk($repo), '51-bugfix-x'), $before, 'unchanged');
};

subtest 'TC-19a: the type check runs first, for every committed task' => sub {
    my $repo = base_repo();
    task($repo, '60-bugfix-forged');
    task($repo, '61-bugfix-noset');
    task($repo, '62-chore-notpl', record => [ set_of('chore') ]);
    task($repo, '63-bugfix-nohdr');
    task($repo, '64-bugfix-plain');
    commit_all($repo, 'tasks');
    task($repo, '60-bugfix-forged', header => '**Task**: 60 (feature)', record => \@FEAT);
    task($repo, '61-bugfix-noset', header => '**Task**: 61 (feature)', record => undef);
    task($repo, '62-chore-notpl', header => '**Task**: 62 (feature)', record => \@FEAT);
    task($repo, '63-bugfix-nohdr', header => undef, record => [ grep { $_ ne 'c-design-plan.md' } @BUG ]);
    task($repo, '64-bugfix-plain', header => undef);
    commit_all($repo, 'forgeries');
    my $r = chk($repo);
    is(class_of($r, '60-bugfix-forged'), 'differs type-changed', 'a recorded type unlike history');
    is(class_of($r, '61-bugfix-noset'), 'differs type-changed', 'a forged header with the phase set deleted');
    is(class_of($r, '62-chore-notpl'), 'differs type-changed',
       'a changed type with no templates: type-changed, not unverifiable');
    is(row($r, '63-bugfix-nohdr')->{class}, 'differs', 'header deleted, set narrowed: still compared');
    ok((grep { $_->{file} eq '63-bugfix-nohdr' } CWF::PhaseSetHistory::violations($r)),
       'and still a violation');
    is(class_of($r, '64-bugfix-plain'), 'agrees -', 'no header: compared with the directory type');
};

# --- approvals (TC-20 to TC-26) -------------------------------------------

my $STORE = 'implementation-guide/phase-set-approvals.json';

sub store_json {
    my (@entries) = @_;
    return JSON::PP->new->canonical->encode({ approvals => \@entries });
}

sub put_store {
    my ($repo, $text, $commit) = @_;
    write_file("$repo/$STORE", $text);
    commit_all($repo, 'approvals') if $commit;
    return;
}

my @NO_C = grep { $_ ne 'c-design-plan.md' } @BUG;
my @NO_CD = grep { $_ ne 'd-implementation-plan.md' } @NO_C;

# One repository with a narrowed task, an agreeing task and two type forgeries.
sub approvals_repo {
    my $repo = base_repo();
    task($repo, '70-bugfix-n', record => \@NO_C);
    task($repo, '71-bugfix-t');
    task($repo, '72-bugfix-u');
    task($repo, '73-bugfix-ok');
    commit_all($repo, 'tasks');
    task($repo, '71-bugfix-t', header => '**Task**: 71 (feature)', record => \@FEAT);
    task($repo, '72-bugfix-u', header => '**Task**: 72 (feature)', record => undef);
    commit_all($repo, 'retype');
    return $repo;
}

require JSON::PP;

subtest 'TC-20/21: an approval applies, and every stale reason' => sub {
    my $repo = approvals_repo();
    put_store($repo, store_json(
        { task => '70-bugfix-n', phase_set => \@NO_C },
        { task => '71-bugfix-t', phase_set => \@FEAT, from_type => 'bugfix' },
        { task => '72-bugfix-u', phase_set => \@FEAT, from_type => 'bugfix' },
        { task => '73-bugfix-ok', phase_set => \@BUG },
        { task => '999-bugfix-none', phase_set => \@BUG },
    ), 1);
    my $r = chk($repo);
    is($r->{approvals}{state}, 'ok', 'the store is read');
    is(row($r, '70-bugfix-n')->{class}, 'approved', 'a narrowed task is approved');
    is(row($r, '71-bugfix-t')->{class}, 'approved', 'type-changed applies with a matching from_type');
    is_deeply([ sort @{ $r->{approvals}{applied} } ], [ '70-bugfix-n', '71-bugfix-t' ], 'applied list');
    my %stale = map { ($_->{task} // '(none)') => $_->{why} } @{ $r->{approvals}{stale} };
    is_deeply(\%stale, { '72-bugfix-u' => 'not-recorded', '73-bugfix-ok' => 'now-agrees',
                         '(none)' => 'no-such-task' }, 'stale: not-recorded, now-agrees, no-such-task');
    ok(!(grep { $_->{file} =~ /\A7[01]-/ } CWF::PhaseSetHistory::violations($r)),
       'approved tasks are not violations');

    # A whitespace-only edit keeps it; a name change voids it.
    my $plan = "$repo/implementation-guide/70-bugfix-n/a-task-plan.md";
    my $text = read_file($plan);
    $text =~ s/^(- \*\*Phase Set\*\*: )(.*)$/$1 . join(',', split m{, }, $2)/me;
    write_file($plan, $text);
    commit_all($repo, 'respace');
    is(row(chk($repo), '70-bugfix-n')->{class}, 'approved', 'a whitespace-only edit keeps it');
    task($repo, '70-bugfix-n', record => \@NO_CD);
    commit_all($repo, 'narrow further');
    my $r2 = chk($repo);
    is(row($r2, '70-bugfix-n')->{class}, 'differs', 'a name change voids it');
    ok((grep { ($_->{task} // '') eq '70-bugfix-n' && $_->{why} eq 'record-changed' }
            @{ $r2->{approvals}{stale} }), 'record-changed');

    for my $ft (undef, 'chore') {
        put_store($repo, store_json({ task => '71-bugfix-t', phase_set => \@FEAT,
                                      (defined $ft ? (from_type => $ft) : ()) }), 1);
        my $r3 = chk($repo);
        is(row($r3, '71-bugfix-t')->{class}, 'differs',
           'type-changed: from_type ' . ($ft // 'absent') . ' does not apply');
        is($r3->{approvals}{stale}[0]{why}, 'type-changed-since', 'type-changed-since');
    }
};

subtest 'TC-20: a no-type task can be approved, so its violation has a repair' => sub {
    my $repo = base_repo();
    task($repo, '32-spike-x', header => undef);
    commit_all($repo, 'unsupported type at creation');
    git_in($repo, 'mv', 'implementation-guide/32-spike-x', 'implementation-guide/32-feature-x');
    commit_all($repo, 'renamed');
    my $r = chk($repo);
    is(class_of($r, '32-feature-x'), 'unverifiable no-type', 'no-type');
    ok(CWF::PhaseSetHistory::approvable(row($r, '32-feature-x')), 'approvable');
    put_store($repo, store_json({ task => '32-feature-x', phase_set => \@BUG }), 1);
    $r = chk($repo);
    is(row($r, '32-feature-x')->{class}, 'approved', 'the approval applies');
    ok(!(grep { $_->{file} eq '32-feature-x' } CWF::PhaseSetHistory::violations($r)),
       'and the violation clears');
};

subtest 'TC-22: an unreadable store applies nothing' => sub {
    my $repo = approvals_repo();
    my $good = { task => '70-bugfix-n', phase_set => \@NO_C };
    my %bad = (
        'duplicate task' => store_json($good, $good),
        'bad JSON'       => '{ "approvals": [ ',
        'wrong shape'    => store_json({ %$good, note => 'x' }),
        'bad name'       => store_json({ task => '70-bugfix-n', phase_set => [ "a-x.md\nb" ] }),
    );
    for my $case (sort keys %bad) {
        put_store($repo, $bad{$case}, 1);
        my $r = chk($repo);
        is($r->{approvals}{state}, 'unreadable', "$case: unreadable");
        is(row($r, '70-bugfix-n')->{class}, 'differs', "$case: nothing applied");
    }
    unlink "$repo/$STORE";
    write_file("$repo/elsewhere.json", store_json($good));
    symlink('../elsewhere.json', "$repo/$STORE") or die $!;
    commit_all($repo, 'a symlinked store');
    my $r = chk($repo);
    is($r->{approvals}{state}, 'unreadable', 'a symlink committed at HEAD: unreadable');
    is(row($r, '70-bugfix-n')->{class}, 'differs', 'and nothing applied');
};

subtest 'TC-23/24: only the committed copy at HEAD applies' => sub {
    my $repo = approvals_repo();
    my $good = store_json({ task => '70-bugfix-n', phase_set => \@NO_C });
    put_store($repo, $good, 0);
    my $r = chk($repo);
    is_deeply([ $r->{approvals}{state}, $r->{approvals}{uncommitted} ], [ 'none', 1 ],
              'a working-tree-only store: uncommitted');
    is(row($r, '70-bugfix-n')->{class}, 'differs', 'and not applied');

    commit_all($repo, 'commit it');
    put_store($repo, store_json({ task => '73-bugfix-ok', phase_set => \@BUG }), 0);
    $r = chk($repo);
    is($r->{approvals}{uncommitted}, 1, 'a differing working copy: uncommitted');
    is(row($r, '70-bugfix-n')->{class}, 'approved', 'the committed copy still applies');

    unlink "$repo/$STORE";
    write_file("$repo/other.json", $good);
    symlink('../other.json', "$repo/$STORE") or die $!;
    is(chk($repo)->{approvals}{uncommitted}, 1, 'a working-copy symlink: uncommitted');
    unlink "$repo/$STORE";
    write_file("$repo/$STORE", $good);

    # TC-24: a replacement for the committed blob is ignored.
    my ($ls) = git_in($repo, 'ls-tree', 'HEAD', '--', $STORE) =~ /blob ([0-9a-f]+)\t/;
    write_file("$repo/forged.json", store_json({ task => '71-bugfix-t', phase_set => \@FEAT,
                                                 from_type => 'bugfix' }));
    my $forged = git_in($repo, 'hash-object', '-w', 'forged.json');
    chomp $forged;
    git_in($repo, 'replace', $ls, $forged);
    unlink "$repo/forged.json";
    $r = chk($repo);
    is(row($r, '70-bugfix-n')->{class}, 'approved', 'git replace: the committed content applies');
    is(row($r, '71-bugfix-t')->{class}, 'differs', 'and the replacement does not');
};

subtest 'TC-25: hostile store text is withheld' => sub {
    my $repo = approvals_repo();
    my $evil = "70-bugfix-n\n\e[31m[CWF] validate: OK";
    put_store($repo, store_json({ task => $evil, phase_set => \@NO_C }), 1);
    my $r = chk($repo);
    is_deeply($r->{approvals}{stale}, [ { task => undef, why => 'no-such-task' } ],
              'counted as a task-less stale entry; its text is not kept');
    is(row($r, '70-bugfix-n')->{class}, 'differs', 'and it approves nothing');
};

subtest 'TC-26: write_approval' => sub {
    my $repo = approvals_repo();
    my $base = "$repo/implementation-guide";
    my $w = \&CWF::PhaseSetHistory::write_approval;

    my $old = umask 022;
    $w->($base, '71-bugfix-t', \@FEAT, 'bugfix');
    umask $old;
    is(file_mode("$repo/$STORE"), 0600, 'a new store is written 0600 (mode preserve)');
    $w->($base, '70-bugfix-n', \@NO_C, undef);
    $w->($base, '71-bugfix-t', \@BUG, 'bugfix');
    my $data = JSON::PP->new->decode(read_file("$repo/$STORE"));
    is_deeply([ map { $_->{task} } @{ $data->{approvals} } ], [ '70-bugfix-n', '71-bugfix-t' ],
              'entries sorted by task');
    is_deeply($data->{approvals}[1]{phase_set}, \@BUG, 'the task\'s entry is replaced');
    ok(!exists $data->{approvals}[0]{from_type}, 'no from_type unless given');

    my $before = read_file("$repo/$STORE");
    chk($repo);
    is(read_file("$repo/$STORE"), $before, 'check never writes the store');

    write_file("$repo/$STORE", '{ not json');
    ok(!eval { $w->($base, '70-bugfix-n', \@NO_C, undef); 1 }, 'an unparseable store is refused');
    like($@, qr/\A\[CWF\] ERROR: phase-set-approvals\.json does not parse/, 'naming the file');
    is(read_file("$repo/$STORE"), '{ not json', 'and its bytes are unchanged');
};

subtest 'Task 289.5 TC-2: withheld paths keep their numbers, and no placeholder in a command' => sub {
    plan tests => 4;
    my $r = {
        repo_wide => [ { token => 'tree-unreadable', dir => "1-feature-a\e/1.1-bugfix-b" },
                       { token => 'tree-unreadable', dir => "1-feature-a\e/1.2-bugfix-c" } ],
        tasks     => [ { task => "2-feature-d\e", class => 'differs', token => 'type-changed',
                         to_type => 'bugfix', from_type => 'feature' },
                       { task => '3-feature-e', class => 'differs', token => 'type-changed',
                         to_type => 'bugfix', from_type => 'feature' } ],
    };
    my @v = CWF::PhaseSetHistory::violations($r);
    my @rows = sort map { $_->{file} } grep { $_->{actual} eq 'tree-unreadable' } @v;
    is_deeply(\@rows, [ 'implementation-guide/(unprintable task path) [1/1.1]/',
                        'implementation-guide/(unprintable task path) [1/1.2]/' ],
              'two withheld subtrees: two different rows, each with its numbers');
    my ($w) = grep { $_->{file} =~ /\A\(unprintable/ } @v;
    ok($w && $w->{file} eq '(unprintable task path) [2]', 'a withheld task is labelled with its number');
    ok($w && $w->{fix} !~ /`cwf-manage approve-phase-set/, 'no command to paste for a withheld task')
        or diag $w->{fix};
    my ($ok) = grep { $_->{file} eq '3-feature-e' } @v;
    like($ok->{fix}, qr/`cwf-manage approve-phase-set 3-feature-e`/, 'a clamped task keeps its command');
};

# --- Task 302.6 (D9): the format version against history --------------------

sub set_header {
    my ($dir, $version) = @_;
    my $f = "$dir/a-task-plan.md";
    my $t = read_file($f);
    $t =~ s/^- \*\*Template Version\*\*:.*\n//m;
    $t =~ s/^(## Task Reference\n)/$1- **Template Version**: $version\n/m if defined $version;
    write_file($f, $t);
}

sub version_rows { my ($r) = @_; return { map { $_->{task} => $_ } @{ $r->{versions} // [] } } }

subtest 'Task 302.6: format-version-changed and migration provenance' => sub {
    my $repo = base_repo();
    my $lowered = task($repo, '1-bugfix-lowered');
    my $deleted = task($repo, '2-bugfix-deleted', version => '2.2');
    my $t278    = task($repo, '3-bugfix-raised-from-two', version => '2.0');
    my $migr    = task($repo, '4-bugfix-migrated');
    my $raised  = task($repo, '5-bugfix-raised-by-hand');
    my $kept    = task($repo, '6-bugfix-kept');
    commit_all($repo, 'tasks');
    is_deeply(version_rows(chk($repo)), {}, 'freshly committed tasks are clean');

    set_header($lowered, '2.0');
    set_header($deleted, undef);
    set_header($t278, '2.1');
    set_header($raised, '2.2');
    set_header($migr, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/4-bugfix-migrated.md", "# migration\n");
    write_file("$migr/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'headers', 1_700_000_100);

    my $r = chk($repo);
    my $v = version_rows($r);
    is($v->{'1-bugfix-lowered'}{now}, '2.0', 'a lowered header is format-version-changed');
    ok(exists $v->{'2-bugfix-deleted'} && !defined $v->{'2-bugfix-deleted'}{now},
       'every header deleted from a v2.2 task is format-version-changed');
    ok(!exists $v->{'3-bugfix-raised-from-two'}, 'a task created at 2.0, raised to 2.1, is clean');
    ok(!exists $v->{'4-bugfix-migrated'}, '2.1 to 2.2 with its migration record is clean');
    is($v->{'5-bugfix-raised-by-hand'}{now}, '2.2', '2.1 to 2.2 with no migration record is not');
    ok(!exists $v->{'6-bugfix-kept'}, 'an unchanged task is clean');
    is_deeply($r->{provenance}, [], 'a record added by its migration commit is clean')
        or diag explain $r->{provenance};
    my @viol = grep { ($_->{actual} // '') =~ /\Aformat-version-changed/ }
               CWF::PhaseSetHistory::violations($r);
    is(scalar @viol, 3, 'each is a WORKFLOW violation');

    write_file("$migr/changeset-reviews/testing-exec/migrated", "late\n");
    write_file("$kept/plan-reviews/design/blank", "x\n");
    commit_all($repo, 'by hand', 1_700_000_200);
    $r = chk($repo);
    my %p = map { $_->{path} => $_->{why} } @{ $r->{provenance} };
    is($p{'implementation-guide/4-bugfix-migrated/changeset-reviews/testing-exec/migrated'},
       'not-the-migration-commit', 'a migrated record added after the migration commit is reported');
    is($p{'implementation-guide/6-bugfix-kept/plan-reviews/design/blank'}, 'no-migration',
       'a blank record in a tree never migrated is reported');
    ok((grep { ($_->{field} // '') eq 'migrated-rounds record' } CWF::PhaseSetHistory::violations($r)) == 2,
       'both are violations');

    # A migration record written by hand beside the records proves nothing: a tree
    # created at 2.2 had no 2.1 header to migrate from.
    write_file("$repo/implementation-guide/.migrations/v2.2/2-bugfix-deleted.md", "# forged\n");
    write_file("$deleted/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'forged', 1_700_000_300);
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/2-bugfix-deleted/plan-reviews/design/migrated'},
       'not-the-migration-commit', 'a hand-written migration record in the same commit is reported');

    # Round 2: a record changed after its migration commit, committed or not.
    write_file("$migr/plan-reviews/design/migrated", "x\nmore\n");
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/4-bugfix-migrated/plan-reviews/design/migrated'},
       'modified-after-migration', 'an uncommitted edit to a migrated record is reported');
    commit_all($repo, 'appended', 1_700_000_400);
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/4-bugfix-migrated/plan-reviews/design/migrated'},
       'modified-after-migration', 'a committed edit to a migrated record is reported');
    write_file("$kept/plan-reviews/design/migrated", "x\n");
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/6-bugfix-kept/plan-reviews/design/migrated'}, 'not-committed',
       'a record no commit holds is reported');
    run_cmd({ chdir => $repo }, 'git', 'add', '--', "$kept/plan-reviews/design/migrated");
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/6-bugfix-kept/plan-reviews/design/migrated'}, 'not-committed',
       'and so is one staged but not committed');
    run_cmd({ chdir => $repo }, 'git', 'rm', '-q', '--cached', '--', "$kept/plan-reviews/design/migrated");

    # Round 5: a record git ignores, and a committed one hidden by an index flag.
    write_file("$repo/.git/info/exclude", "migrated\n");
    %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{'implementation-guide/6-bugfix-kept/plan-reviews/design/migrated'}, 'not-committed',
       'an ignored record is reported too');
    unlink "$repo/.git/info/exclude", "$kept/plan-reviews/design/migrated";
};

subtest 'Task 302.6: a committed record is judged by its bytes, not the stat cache' => sub {
    my $repo = base_repo();
    my $t = task($repo, '1-bugfix-flagged');
    commit_all($repo, 'tasks');
    set_header($t, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/1-bugfix-flagged.md", "# migration\n");
    write_file("$t/plan-reviews/design/migrated", "a\n");
    write_file("$t/plan-reviews/design/blank", "b\n");
    commit_all($repo, 'migrate', 1_700_000_100);
    is_deeply(chk($repo)->{provenance}, [], 'clean once committed');

    my $rel = 'implementation-guide/1-bugfix-flagged/plan-reviews/design';
    run_cmd({ chdir => $repo }, 'git', 'update-index', '--skip-worktree', '--', "$t/plan-reviews/design/migrated");
    run_cmd({ chdir => $repo }, 'git', 'update-index', '--assume-unchanged', '--', "$t/plan-reviews/design/blank");
    is_deeply(chk($repo)->{provenance}, [], 'an index flag on an unchanged record is no violation');
    write_file("$t/plan-reviews/design/migrated", "z\n");
    write_file("$t/plan-reviews/design/blank", "y\n");
    my %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    is($p{"$rel/migrated"}, 'modified-after-migration', 'a same-size edit under skip-worktree is reported');
    is($p{"$rel/blank"}, 'modified-after-migration', 'and one under assume-unchanged');
};

subtest 'Task 302.6: only the first raise to 2.2 is a migration commit' => sub {
    my $repo = base_repo();
    my $headless = task($repo, '1-bugfix-headless');
    my $staged   = task($repo, '2-bugfix-staged');
    my $spaced   = task($repo, '3-bugfix-spaced');
    my $heading  = task($repo, '4-bugfix-heading');
    set_header($headless, undef);
    # A 2.2 header that the reader does not see: its section heading is missing.
    my $hf = "$heading/a-task-plan.md";
    write_file($hf, read_file($hf) =~ s/^## Task Reference\n/## Task Notes\n/mr
                                   =~ s/^(- \*\*Template Version\*\*:) 2\.1$/$1 2.2/mr);
    commit_all($repo, 'tasks');

    # Restoring only the heading makes it read 2.2: that commit is the first raise.
    write_file($hf, read_file($hf) =~ s/^## Task Notes\n/## Task Reference\n/mr);
    commit_all($repo, 'heading only', 1_700_000_040);
    set_header($heading, '2.1');
    commit_all($repo, 'lower heading', 1_700_000_045);
    set_header($heading, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/4-bugfix-heading.md", "# migration\n");
    write_file("$heading/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'raise heading again', 1_700_000_048);

    # A first raise in a spelling the header reader accepts, then a lower and
    # a raise in the usual spelling with a forged record: still not the first.
    my $f = "$spaced/a-task-plan.md";
    write_file($f, read_file($f) =~ s/^(- \*\*Template Version\*\*:) 2\.1$/$1\t2.2/mr);
    commit_all($repo, 'raise, spaced', 1_700_000_050);
    set_header($spaced, '2.1');
    commit_all($repo, 'lower spaced', 1_700_000_060);
    set_header($spaced, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/3-bugfix-spaced.md", "# migration\n");
    write_file("$spaced/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'raise spaced again', 1_700_000_070);

    # A header-less plan file the migration gives a header: its records are clean.
    set_header($headless, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/1-bugfix-headless.md", "# migration\n");
    write_file("$headless/plan-reviews/design/migrated", "x\n");
    # Raised, lowered, then raised again with a forged record: not the first raise.
    set_header($staged, '2.2');
    commit_all($repo, 'raise', 1_700_000_100);
    set_header($staged, '2.1');
    commit_all($repo, 'lower', 1_700_000_200);
    set_header($staged, '2.2');
    write_file("$repo/implementation-guide/.migrations/v2.2/2-bugfix-staged.md", "# migration\n");
    write_file("$staged/plan-reviews/design/migrated", "x\n");
    commit_all($repo, 'raise again', 1_700_000_300);

    my %p = map { $_->{path} => $_->{why} } @{ chk($repo)->{provenance} };
    ok(!exists $p{'implementation-guide/1-bugfix-headless/plan-reviews/design/migrated'},
       'a header-less tree migrated to 2.2 is clean');
    is($p{'implementation-guide/2-bugfix-staged/plan-reviews/design/migrated'},
       'not-the-migration-commit', 'a second raise is not the migration commit');
    is($p{'implementation-guide/3-bugfix-spaced/plan-reviews/design/migrated'},
       'not-the-migration-commit', 'nor is one after a first raise in another spelling');
    is($p{'implementation-guide/4-bugfix-heading/plan-reviews/design/migrated'},
       'not-the-migration-commit', 'nor one after a raise made by a heading alone');
};

# --- Task 326 (D4): origin and first_v22 exported for the seal chain's start ---

subtest 'TC-2: origin follows renames; uncommitted is undef; shallow refuses' => sub {
    my $repo = fresh_repo();
    my $IG = 'implementation-guide';
    task($repo, '4-bugfix-before');
    commit_all($repo, 'seed');
    is(CWF::PhaseSetHistory::origin($repo, $IG, "$IG/5-bugfix-new"), undef, 'not committed: undef');
    task($repo, '5-bugfix-new', version => '2.1', heavy => 1);
    commit_all($repo, 'add 5');
    my $first = git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+\z//r;
    my $o = CWF::PhaseSetHistory::origin($repo, $IG, "$IG/5-bugfix-new");
    is($o->{commit}, $first, 'plain add: the adding commit');
    is($o->{parent}, git_in($repo, 'rev-parse', 'HEAD^') =~ s/\s+\z//r, '...and its parent');
    git_in($repo, 'mv', "$IG/5-bugfix-new", "$IG/5-bugfix-renamed");
    set_header("$repo/$IG/5-bugfix-renamed", '2.2');
    commit_all($repo, 'rename and raise');
    $o = CWF::PhaseSetHistory::origin($repo, $IG, "$IG/5-bugfix-renamed");
    is($o->{commit}, $first, 'rename: still the first commit');
    is_deeply($o->{paths}, ["$IG/5-bugfix-new/a-task-plan.md", "$IG/5-bugfix-renamed/a-task-plan.md"],
              '...listing both paths');
    my $raise = git_in($repo, 'rev-parse', 'HEAD') =~ s/\s+\z//r;
    is(CWF::PhaseSetHistory::first_v22($repo, $o)->{sha}, $raise, 'TC-3: first_v22 across a rename and header edit');
    is(CWF::PhaseSetHistory::first_v22($repo, { paths => ["$IG/4-bugfix-before/a-task-plan.md"] })->{why},
       'not-the-migration-commit', 'TC-3: no 2.2 header: why');

    my $clone = tempdir(CLEANUP => 1) . '/c';
    my (undef, $cc) = capture_git({ stderr => 'discard' }, 'clone', '-q', '--depth', '1', "file://$repo", $clone);
    die 'clone failed' if $cc;
    my $e = eval { CWF::PhaseSetHistory::origin($clone, $IG, "$IG/5-bugfix-renamed"); 1 } ? undef : $@;
    ok(ref $e && $e->isa('CWF::TaskState::Refusal') && $e->kind eq 'history', 'shallow clone: Refusal history');
};

done_testing();
