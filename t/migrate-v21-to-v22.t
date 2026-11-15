#!/usr/bin/env perl
#
# migrate-v21-to-v22.t — Task 302.6, D10 / TC-11: the v2.1 to v2.2 migration on
# fixture repositories (--base-dir), never this repository's own tree.
#
use strict;
use warnings;
use utf8;
use Test::More;
use IO::Select;
use IPC::Open3 ();
use POSIX ();
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file read_file run_cmd commit_all isolate_git create_git_repo
                         repo_root install_cwf write_file_bytes must_read_bytes tap_utf8);
use CWF::TaskState ();
use CWF::TaskPath ();
tap_utf8();

# The fixtures hold characters (an em dash in v2.1 block titles): written as UTF-8.
sub put { my ($path, $text) = @_; write_file($path, $text) }

my $REPO   = repo_root();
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
my $EXEC_ERROR    = "## Security Review\n\n**State**: error\n\nerror: no report\n\n";
my $KEY2   = ('d' x 12) . '-1700000001';
my $REASON = 'waived: this evidence intentionally blank for historical reasons';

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
    # $o{refuse}: a Finished phase the v2.1 closure gate refuses. A plan round
    # whose block names a key with no record (its records converted), or an exec
    # round whose one lens is non-terminal (no record, a blank one composed).
    my $unusable = ($o{refuse} // '') eq 'round-end-unusable';
    put("$dir/d-implementation-plan.md", $unusable
        ? wf(num => 1, roster => 1, body => $PLAN_BLOCK->('implementation', 1)) : wf(num => 1));
    if ($unusable) {
        my ($rec) = CWF::TaskState::compose_round(family => 'plan', task => 1, letter => 'd',
            lenses => [['security', 'findings']], masked => 'c' x 64);
        put("$dir/plan-reviews/implementation/$KEY2/round", $rec);
        put("$dir/plan-reviews/implementation/$KEY2/security.md", "<!-- report -->\nbody\n");
    }
    put("$dir/f-implementation-exec.md", wf(num => 1, roster => 1,
        body => ($o{refuse} // '') eq 'evidence-free' ? $EXEC_ERROR : $EXEC_SECTIONS));
    if ($o{validate}) {
        install_cwf($repo);
        system('cp', '-p', "$REPO/implementation-guide/cwf-project.json", "$base/cwf-project.json") == 0
            or die "cp config: wait status $?";
    }
    put("$dir/j-retrospective.md", wf(num => 1, version => $o{j_header} ? '2.1' : undef));
    for my $t (qw(requirements design)) {
        put("$dir/plan-reviews/$t/$KEY/security.md", "<!-- report -->\nbody\n");
    }
    put("$dir/1.1-chore-old/a-plan.md", "# old\n\n## Task Reference\n- **Template Version**: 2.0\n"
                                            . "\n## Status\n**Status**: Finished\n");
    commit_all($repo, 'fixture');
    return ($repo, $base, $dir);
}

# run_cmd's stdin is a file, not a terminal, as in an agent's shell.
sub run_m { my ($repo, @a) = @_; return run_cmd({ chdir => $repo }, $SCRIPT, "--base-dir=$repo/implementation-guide", @a) }

# A --write at a terminal: script(1) gives it a pty. The command is literal; the
# paths reach it through the environment. $answer is typed only once the prompt
# is up, after $during if given, so a change can be timed into the wait (run_cmd
# writes all of stdin before the child starts). No prompt, no answer: the
# child's output then says why.
my $HAVE_PTY = (run_cmd({ stdin => "y\n" }, 'script', '-c', 'read x && test "$x" = y', '-qe', '/dev/null'))[0] == 0;
sub run_write_at_tty {
    my ($repo, $answer, $during) = @_;
    local $ENV{CWF_T_SCRIPT} = $SCRIPT;
    local $ENV{CWF_T_BASE}   = "$repo/implementation-guide";
    local $SIG{PIPE} = 'IGNORE';
    my $pid = IPC::Open3::open3(my $to, my $from, undef,
        'script', '-c', '"$CWF_T_SCRIPT" --base-dir="$CWF_T_BASE" --write', '-qe', '/dev/null');
    my ($out, $sel) = ('', IO::Select->new($from));
    # Reads until $stop matches, EOF, or 30 seconds of silence.
    my $read_until = sub {
        my ($stop) = @_;
        while ($out !~ $stop && $sel->can_read(30)) {
            sysread($from, $out, 4096, length $out) or last;
        }
        return $out =~ $stop;
    };
    my $died = '';
    if ($read_until->(qr/Type '[^']*' to write it: /)) {
        if (!eval { $during->() if $during; 1 }) {
            $died = $@ || 'died';
        } elsif (!print {$to} "$answer\n") {
            $died = "answer not typed: $!";
        }
    }
    close $to;
    $read_until->(qr/(?!)/);    # never matches: read to EOF
    close $from;
    my $rc = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 30;
        waitpid $pid, 0;
        alarm 0;
        POSIX::WIFEXITED($?) ? POSIX::WEXITSTATUS($?) : -2;
    };
    unless (defined $rc) {
        kill 'KILL', $pid;
        waitpid $pid, 0;
        $died ||= 'the --write did not exit';
    }
    die $died if $died;
    $out =~ s/\r//g;
    return ($rc, $out, '');
}

sub status_of { my ($repo) = @_; my (undef, $o) = run_cmd({ chdir => $repo }, 'git', 'status', '--porcelain'); return $o }

subtest 'report mode writes only the migration record' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my ($rc, $out, $err) = run_m($repo);
    is($rc, 0, 'exit 0') or diag "$out$err";
    like($out, qr/1-feature-tree: report; \d+ change\(s\), 0 open item/, 'reported');
    is(status_of($repo), "?? implementation-guide/.migrations/\n", 'only the migration record is new');
    my $rec = read_file("$base/.migrations/v2.2/1-feature-tree.md");
    like($rec, qr{1-feature-tree/1\.1-chore-old: unsupported: it uses the old v2\.0 phase-file names, which this version of CwF no longer reads, left untouched},
         'the v2.0 subtask is listed as unsupported, untouched');
    like($rec, qr{c-design-plan\.md: review block converted; header 2\.2}, 'lists the block conversion');
    done_testing;
};

# Task 308: a v2.0 tree is named as unsupported, its name clamped.
subtest 'a v2.0 tree is listed as unsupported' => sub {
    my ($repo, $base) = fixture(j_header => 1);
    for my $t ('2-feature-old', "3-feature-\x{e9}vil") {
        CWFTest::Fixtures::create_v20_task("$base/$t", 'Finished');
    }
    commit_all($repo, 'v2.0 trees');
    my ($rc, $out, $err) = run_m($repo);
    is($rc, 0, 'exit 0') or diag "$out$err";
    like($out, qr/^2-feature-old: unsupported: it uses the old v2\.0 phase-file names/m, 'named');
    like($out, qr/^\(withheld\): unsupported/m, 'a hostile name is withheld');
    unlike($out, qr/\x{e9}vil/, 'and never printed');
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
    fill_reason($rec, 'header-less', 'the migration writes the header');
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: written/, 'resolved by its reason, the tree is written');
    like(read_file($rec), qr/- state: resolved\n\nreason: the migration writes the header/, 'the reason is kept');
    is(CWF::WorkflowFiles::template_version("$dir/j-retrospective.md"), '2.2', 'and the header written');
    done_testing;
};

# Task 303.4: the owner's committed reason waives a closure refusal, and only
# the refusal it was given for.
sub fill_reason {
    my ($rec, $kind, $reason) = @_;
    my $t = read_file($rec);
    $t =~ s/^(### \Q$kind\E:\S+\n(?:.*\n)*?)reason: \n/${1}reason: $reason\n/m or die "no empty $kind reason";
    put($rec, $t);
}

subtest 'closure items: the owner\'s committed reason settles them' => sub {
    for my $class (qw(round-end-unusable evidence-free)) {
        my ($repo, $base, $dir) = fixture(j_header => 1, refuse => $class, validate => 1);
        my $rec = "$base/.migrations/v2.2/1-feature-tree.md";
        my ($rc, $out, $err) = run_m($repo);
        like($out, qr/report; \d+ change\(s\), 1 open item\(s\), 0 settled by reason, 0 closure refusal\(s\) waived/,
             "$class: one open item")
            or diag "$out$err";
        like(read_file($rec), qr/### closure:\S+\n\n.*\n.*\n- found: \Q$class\E\n- options: the owner gives a reason.*\n- state: open\n/,
             "$class: the closure item is open, its options naming the owner's reason");
        ($rc, $out) = run_m($repo, '--write');
        like($out, qr/not written \(open items\)/, "$class: --write leaves the tree");
        is(CWF::TaskPath::detect_format($dir), '2.1', "$class: nothing converted");

        fill_reason($rec, 'closure', $REASON);
        commit_all($repo, 'the owner\'s reason', 1_700_000_100);
        ($rc, $out, $err) = run_m($repo, '--write');
        is($rc, 2, "$class: with no terminal, exit 2") or diag "$out$err";
        like($out, qr/^1-feature-tree: not written: 1 closure refusal\(s\) waived, which the owner confirms at a terminal: /m,
             "$class: the waived write waits for the owner");
        is(CWF::TaskPath::detect_format($dir), '2.1', "$class: nothing converted");
        is(status_of($repo), '', "$class: nothing written, the record included");
        SKIP: {
        skip 'script(1) cannot type into a pseudo-terminal here', 15 unless $HAVE_PTY;
        ($rc, $out, $err) = run_write_at_tty($repo, 'yes');
        is($rc, 2, "$class: a wrong answer, exit 2") or diag "$out$err";
        like($out, qr/not written: the confirmation did not match/, "$class: saying why");
        is(status_of($repo), '', "$class: a wrong answer writes nothing");
        # A change made while the prompt waits refuses the right answer.
        my %during = (
            'the migration record' => sub { put($rec, read_file($rec) . "\n") },
            'the tree'             => sub { put("$dir/a-task-plan.md", read_file("$dir/a-task-plan.md") . "\n") },
            'HEAD'                 => sub { put("$repo/unrelated", "x\n"); commit_all($repo, 'unrelated', 1_700_000_150) },
        );
        for my $what (sort keys %during) {
            ($rc, $out) = run_write_at_tty($repo, '1-feature-tree 1', $during{$what});
            is($rc, 2, "$class: $what changed during the wait, exit 2") or diag $out;
            like($out, qr/not written: \Q$what\E (?:changed|moved) while waiting/, "$class: saying so");
            (run_cmd({ chdir => $repo }, 'git', 'checkout', '--', '.'))[0] == 0 or die "$what: the reset failed";
        }
        ($rc, $out, $err) = run_write_at_tty($repo, '1-feature-tree 1');
        is($rc, 0, "$class: exit 0") or diag "$out$err";
        like($out, qr/1-feature-tree: written; \d+ change\(s\), 0 settled by reason, 1 closure refusal\(s\) waived/,
             "$class: written, the waiver counted apart");
        unlike($out, qr/\Q$REASON\E/, "$class: the reason text is not printed");
        like(read_file($rec), qr/- state: resolved\n\nreason: \Q$REASON\E\n/, "$class: the item resolved, its reason kept");
        is(CWF::TaskPath::detect_format($dir), '2.2', "$class: the tree reads 2.2");
        commit_all($repo, 'migrated', 1_700_000_200);
        ($rc, $out, $err) = run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/cwf-manage", 'validate');
        is($rc, 0, "$class: validate passes on the migrated tree") or diag "$out$err";
        }
    }

    # A reason written but not committed settles nothing.
    my ($repo, $base, $dir) = fixture(j_header => 1, refuse => 'evidence-free');
    my $rec = "$base/.migrations/v2.2/1-feature-tree.md";
    run_m($repo);
    commit_all($repo, 'report', 1_700_000_100);
    fill_reason($rec, 'closure', $REASON);
    my ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'a reason only in the working tree leaves the item open');
    like($out, qr/^  closure:\S+: reason not counted: not committed$/m, 'saying why');

    # A committed record git cannot read, or that does not decode, is named as such.
    commit_all($repo, 'reason', 1_700_000_200);
    my (undef, $blob) = run_cmd({ chdir => $repo }, 'git', 'rev-parse', 'HEAD:implementation-guide/.migrations/v2.2/1-feature-tree.md');
    chomp $blob;
    my $obj = "$repo/.git/objects/" . substr($blob, 0, 2) . '/' . substr($blob, 2);
    SKIP: {
        # Root reads a mode-0000 object, and the --write would then migrate the tree.
        skip 'modes do not bind root', 1 if $> == 0;
        chmod 0000, $obj or die "chmod $obj: $!";
        ($rc, $out) = run_m($repo, '--write');
        chmod 0400, $obj;
        like($out, qr/^  closure:\S+: reason not counted: git could not read the committed record$/m,
             'a git failure is not reported as not committed');
    }
    my $good = read_file($rec);
    write_file_bytes($rec, must_read_bytes($rec) . "\xff\n");
    commit_all($repo, 'a record that does not decode', 1_700_000_300);
    put($rec, $good);
    ($rc, $out, my $err) = run_m($repo, '--write');
    like($out, qr/^  closure:\S+: reason not counted: the committed record is not valid UTF-8$/m,
         'an undecodable committed record is named as such');
    like($err, qr/record for 1-feature-tree at HEAD is not valid UTF-8/, 'and the warning names HEAD\'s copy');

    # A reason given for another refusal settles nothing, and is dropped, so
    # committing the regenerated record cannot carry it over.
    ($repo, $base, $dir) = fixture(j_header => 1, refuse => 'evidence-free');
    run_m($repo);
    fill_reason($rec = "$base/.migrations/v2.2/1-feature-tree.md", 'closure', $REASON);
    put($rec, read_file($rec) =~ s/^- found: evidence-free$/- found: post-round-change/mr);
    commit_all($repo, 'reason for another refusal', 1_700_000_100);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'a reason recorded for another class leaves the item open');
    like($out, qr/^  closure:\S+: reason dropped: given for post-round-change, the gate now reports evidence-free;/m,
         'saying why');
    like(read_file($rec), qr/- found: evidence-free\n.*\n- state: open\n\nreason: \n/, 'the reason is dropped from the record');
    commit_all($repo, 'the regenerated record', 1_700_000_200);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'and committing the regenerated record does not re-bind it');

    # A record's own text reaches the terminal escaped, and a missing found: is named.
    fill_reason($rec, 'closure', $REASON);
    put($rec, read_file($rec) =~ s/^- found: evidence-free$/- found: x\e[2Jy/mr);
    ($rc, $out, $err) = run_m($repo);
    unlike($out, qr/\e/, 'no raw escape in the output');
    like($out, qr/given for x\\x\{1b\}\[2Jy,/, 'the control character shown escaped');
    unlike($err, qr/^(?!\[CWF\] notice: ).+/m, 'a report run writes only notices to stderr');
    fill_reason($rec, 'closure', $REASON);
    put($rec, read_file($rec) =~ s/^- found: evidence-free\n//mr);
    ($rc, $out) = run_m($repo);
    like($out, qr/given for no recorded refusal,/, 'a missing found: is named');

    # Trailing white space on found: (an editor, a CRLF checkout) keeps the reason.
    ($repo, $base, $dir) = fixture(j_header => 1, refuse => 'evidence-free');
    run_m($repo);
    fill_reason($rec = "$base/.migrations/v2.2/1-feature-tree.md", 'closure', $REASON);
    put($rec, read_file($rec) =~ s/^- found: evidence-free$/- found: evidence-free \r/mr);
    like(read_file($rec), qr/^- found: evidence-free \r$/m, 'the record carries the trailing space');
    commit_all($repo, 'reason, found: with trailing space', 1_700_000_100);
    ($rc, $out, $err) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: not written: 1 closure refusal\(s\) waived/, 'the reason still counts')
        or diag "$out$err";

    # Only a closure item, among the kinds a reason did not settle before, takes one.
    ($repo, $base, $dir) = fixture(c_status => 'In Progress', j_header => 1);
    run_m($repo);
    fill_reason($rec = "$base/.migrations/v2.2/1-feature-tree.md", 'phase-open', $REASON);
    commit_all($repo, 'reason on phase-open', 1_700_000_100);
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/not written \(open items\)/, 'a phase-open item with a reason stays open');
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
    run_cmd({ chdir => $repo }, 'git', 'update-index', '--assume-unchanged', '--',
            "$dir/d-implementation-plan.md");
    ($rc, $out) = run_m($repo, '--write');
    is($rc, 2, 'an assume-unchanged file with an edit is refused too');
    like($out, qr/d-implementation-plan\.md \(git status shows it unchanged: an index flag/,
         'named, with why a commit or restore will not clear it');

    # A flag on a file whose bytes match HEAD blocks nothing.
    my ($fr, $fb, $fd) = fixture(j_header => 1);
    run_cmd({ chdir => $fr }, 'git', 'update-index', '--skip-worktree', '--', "$fd/d-implementation-plan.md");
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
    run_cmd({ chdir => $mr }, 'git', 'mv', '--', "$md/d-implementation-plan.md", "$md/d-moved.md");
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

# Task 303.1.2 (FR6, D10): a failure after the first write lists what was
# written and what was not. The task directory refuses the body pass's temp
# files; the record pass writes under plan-reviews/, which stays writable.
subtest 'a write that stops part way lists wrote: and not written:' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    chmod 0500, $dir or die "chmod: $!";
    my ($rc, $out) = run_m($repo, '--write');
    chmod 0700, $dir;
    is($rc, 2, 'exit 2');
    like($out, qr/write stopped at /, 'the stop is reported');
    like($out, qr{^  wrote: \S+/plan-reviews/design/blank$}m, 'the record pass is listed as written');
    like($out, qr{^  not written: \S+/c-design-plan\.md$}m, 'and a body file as not written');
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
