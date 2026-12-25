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
                         repo_root install_cwf write_file_bytes must_read_bytes tap_utf8
                         git_must git_output mode_guard permissions_enforced);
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
# Whether script(1) passes a closed stdin on to the pty as end of input.
# Time-bounded: on a script(1) that does not, the read would wait for ever
# (run_cmd's reader ends and reaps the child when the alarm dies).
my $PTY_EOF = $HAVE_PTY && do {
    my $ok = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 10;
        my ($rc) = run_cmd({ stdin => '' }, 'script', '-c', 'read x; test $? -ne 0', '-qe', '/dev/null');
        alarm 0;
        $rc == 0;
    };
    alarm 0;
    # Only the timeout means "does not"; anything else is a real failure.
    die $@ if !defined $ok && $@ !~ /\Atimeout\b/;
    $ok;
};
sub run_write_at_tty {
    my ($repo, $answer, $during, $stdout_file) = @_;
    local $ENV{CWF_T_SCRIPT} = $SCRIPT;
    local $ENV{CWF_T_BASE}   = "$repo/implementation-guide";
    # With $stdout_file the run's stdout is a file, not the pty (FR1).
    local $ENV{CWF_T_OUT}    = $stdout_file // '/dev/stdout';
    local $SIG{PIPE} = 'IGNORE';
    my $pid = IPC::Open3::open3(my $to, my $from, undef,
        'script', '-c', '"$CWF_T_SCRIPT" --base-dir="$CWF_T_BASE" --write > "$CWF_T_OUT"', '-qe', '/dev/null');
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
        } elsif (defined $answer && !print {$to} "$answer\n") {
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

    ok(-f "$dir/plan-reviews/design/blank", 'a finished reviewed phase with no round record gets a blank record');
    ok(!-e "$dir/plan-reviews/implementation/blank", 'a phase that never ran a review gets none');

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

sub fill_reason {
    my ($rec, $kind, $reason) = @_;
    my $t = read_file($rec);
    $t =~ s/^(### \Q$kind\E:\S+\n(?:.*\n)*?)reason: \n/${1}reason: $reason\n/m or die "no empty $kind reason";
    put($rec, $t);
}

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
    like($out, qr/stopped at another commit; do not commit its output\. To undo it:\n  restore the tree's files /,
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

# FR3 / D4: a report run after the judgement commit leaves HEAD's record alone.
subtest 'report mode keeps a committed record that still describes the plan' => sub {
    my ($repo, $base, $dir) = fixture();
    my $rec = "$base/.migrations/v2.2/1-feature-tree.md";
    run_m($repo);
    fill_reason($rec, 'header-less', 'the migration writes the header');
    commit_all($repo, 'judgement', 1_700_000_100);
    my $head = read_file($rec);
    my ($rc, $out) = run_m($repo);
    like($out, qr/record unchanged: /, 'record unchanged') or diag $out;
    is(read_file($rec), $head, 'byte-identical to HEAD');
    is(status_of($repo), '', 'nothing to commit');
    ($rc, $out) = run_m($repo, '--write');
    like($out, qr/1-feature-tree: written/, '--write then writes the tree, no restore step') or diag $out;

    # Working copy missing: written back from HEAD's reasons.
    ($repo, $base, $dir) = fixture(c_status => 'In Progress', j_header => 1);
    run_m($repo);
    fill_reason($rec = "$base/.migrations/v2.2/1-feature-tree.md", 'phase-open', 'kept');
    commit_all($repo, 'judgement', 1_700_000_100);
    unlink $rec or die;
    ($rc, $out) = run_m($repo);
    like(read_file($rec), qr/reason: kept\n/, 'a missing working copy is rewritten with HEAD\'s reason');

    # Working copy not valid UTF-8: refused, never overwritten.
    write_file_bytes($rec, "\xff\n");
    ($rc, $out) = run_m($repo);
    is($rc, 2, 'an undecodable working copy: exit 2');
    like($out, qr/^1-feature-tree: not migrated: its migration record cannot be read \(not valid UTF-8\); fix or remove it$/m,
         'naming the cause');
    is(must_read_bytes($rec), "\xff\n", 'and not overwritten');
    ($rc, $out) = run_m($repo, '--write');
    is($rc, 2, '--write refuses it too');
    is(must_read_bytes($rec), "\xff\n", 'and does not overwrite it');
    SKIP: {
        skip 'modes do not bind root', 2 if $> == 0;
        chmod 0000, $rec;
        ($rc, $out) = run_m($repo);
        chmod 0600, $rec;
        is($rc, 2, 'an unreadable working copy: exit 2');
        like($out, qr/cannot be read \(Permission denied\)/, 'naming the permission cause');
    }

    # A changed plan (an item removed) is rewritten, with commit advice.
    run_cmd({ chdir => $repo }, 'git', 'checkout', '--', '.');
    put("$dir/c-design-plan.md", read_file("$dir/c-design-plan.md") =~ s/In Progress/Finished/r);
    commit_all($repo, 'c finished', 1_700_000_200);
    ($rc, $out) = run_m($repo);
    like($out, qr/record written: .*\n  the migration record differs from HEAD: commit it, then run --write/,
         'a record that no longer describes the plan is rewritten, saying commit it') or diag $out;
    unlike($out, qr/restore/, 'never saying restore');
    done_testing;
};

# D3: the remedy for a stopped run names only the steps that apply.
subtest 'a stopped run is undone by steps that apply to it' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my $rec = "$base/.migrations/v2.2/1-feature-tree.md";
    run_m($repo, '--write');
    put($rec, read_file($rec) =~ s/^State: written$/State: writing/mr =~ s/^HEAD: \S+$/HEAD: ${\('0' x 40)}/mr);
    put("$dir/plan-reviews/design/notes", "unrelated\n");
    my ($rc, $out) = run_m($repo);
    is($rc, 2, 'refused, exit 2');
    like($out, qr/^  restore the tree's files to HEAD and remove its migration record/m, 'no record at HEAD: remove it');
    like($out, qr{^    implementation-guide/1-feature-tree/plan-reviews/design/blank$}m, 'lists the blank record it created');
    unlike($out, qr{design/notes}, 'not an unrelated untracked file');
    unlike($out, qr/`|\\$/m, 'no command printed');

    # HEAD holds a record: restore both, nothing to remove.
    my ($r2, $b2) = fixture(j_header => 1);
    my $rec2 = "$b2/.migrations/v2.2/1-feature-tree.md";
    run_m($r2);
    commit_all($r2, 'report', 1_700_000_100);
    put($rec2, read_file($rec2) =~ s/^State: report$/State: writing\n\nHEAD: ${\('0' x 40)}/mr);
    ($rc, $out) = run_m($r2);
    is($rc, 2, 'HEAD holds a record: exit 2');
    like($out, qr/^  restore the tree's files and its migration record \(\S+\) to HEAD$/m, 'restore both');
    unlike($out, qr/remove its migration record/, 'not remove it');

    # Its output committed: a revert, and nothing written.
    put($rec, read_file($rec) =~ s/^HEAD: \S+$/HEAD: 1/mr);
    commit_all($repo, 'stopped output', 1_700_000_300);
    unlink $rec;
    ($rc, $out) = run_m($repo);
    is($rc, 2, 'a committed stopped run: exit 2');
    like($out, qr/HEAD holds a stopped --write's output.*revert the commit/, 'saying revert');
    ok(!-e $rec, 'nothing written');
    done_testing;
};

# NFR2: a tree name is printed through display on every changed line.
subtest 'a tree name with controls is escaped' => sub {
    my ($repo, $base) = fixture(j_header => 1);
    my $evil = "2-feature-x\e[31m\x{202e}\x{061c}";
    put("$base/$evil/a-task-plan.md", wf(num => 2));
    commit_all($repo, 'evil', 1_700_000_100);
    my ($rc, $out) = run_m($repo);
    unlike($out, qr/[\e\x{202e}\x{061c}]/, 'no raw control or bidi byte');
    done_testing;
};

# ---- Task 343: the target is not trusted ----------------------------------------

my $BASE_REL = 'implementation-guide';
my $TREE_REL = "$BASE_REL/1-feature-tree";

# A program that notes its name in $dir/hits, then ends as $then says. It must not
# read: as a transport it would wait for git, and git for it.
sub marker {
    my ($dir, $name, $then) = @_;
    my $path = "$dir/$name";
    write_file($path, "#!/bin/sh\necho '$name' >> '$dir/hits'\n" . ($then // 'exit 1') . "\n", 0700);
    return $path;
}
sub hits { my ($dir) = @_; return -e "$dir/hits" ? join(' ', sort keys %{ { map { $_ => 1 } split /\n/, read_file("$dir/hits") } }) : '' }

# Take an object away, as in a partial clone. The fixtures hold loose objects only.
sub drop_object {
    my ($repo, $spec) = @_;
    my $id = git_output($repo, 'rev-parse', $spec) =~ s/\n\z//r;
    unlink("$repo/.git/objects/" . substr($id, 0, 2) . '/' . substr($id, 2)) or die "no loose object for $spec: $!";
    return $id;
}
sub promisor {
    my ($repo, %c) = @_;
    my %all = ('core.repositoryformatversion' => 1, 'extensions.partialClone' => 'p', 'remote.p.promisor' => 'true',
               'remote.p.partialclonefilter' => 'blob:none', 'remote.p.url' => "$repo/none", %c);
    git_must($repo, 'config', $_, $all{$_}) for sort keys %all;
}
# A record of a --write that stopped at another commit.
sub stop_elsewhere {
    my ($repo) = @_;
    put("$repo/$BASE_REL/.migrations/v2.2/1-feature-tree.md",
        "# x\n\nState: writing\n\nHEAD: " . '0' x 40 . "\n\n## Judgement items\n\n(none)\n");
}

# Each sets up one route from the target to a marker. One target a route: the
# first to run could hide the others.
my @HOOKS = qw(applypatch-msg fsmonitor-watchman post-applypatch post-checkout post-commit post-index-change
               post-merge post-rewrite pre-applypatch pre-auto-gc pre-commit pre-merge-commit pre-push
               pre-rebase prepare-commit-msg commit-msg reference-transaction sendemail-validate);
my $C_BLOB = "HEAD:$TREE_REL/c-design-plan.md";
sub filtered {
    my ($repo, $dir) = @_;
    put("$repo/.gitattributes", "*.f filter=e\n");
    put("$dir/x.f", "x\n");
    commit_all($repo, 'a filtered file', 1_700_000_100);
    # Its stat data is stale, so a status has to compare it.
    utime 1_600_000_000, 1_600_000_000, "$dir/x.f" or die "utime: $!";
}
my %ROUTE = (
    monitor => sub { my ($repo, $dir, $m) = @_; git_must($repo, 'config', 'core.fsmonitor', marker($m, 'monitor')) },
    'clean filter' => sub { my ($repo, $dir, $m) = @_; filtered($repo, $dir); git_must($repo, 'config', 'filter.e.clean', marker($m, 'clean', 'exec cat')) },
    'process filter' => sub { my ($repo, $dir, $m) = @_; filtered($repo, $dir); git_must($repo, 'config', 'filter.e.process', marker($m, 'process')) },
    submodule => sub {
        my ($repo, $dir, $m) = @_;
        git_must($repo, 'init', '-q', "$dir/sub");
        git_must("$dir/sub", 'config', "user.$_", 'x@example.com') for qw(name email);
        put("$dir/sub/f", "x\n");
        commit_all("$dir/sub", 'sub');
        commit_all($repo, 'a submodule', 1_700_000_100);
        git_must("$dir/sub", 'config', 'core.fsmonitor', marker($m, 'submodule'));
    },
    hooks => sub {
        my ($repo, $dir, $m) = @_;
        my $prog = marker($m, 'hook');
        for my $h (@HOOKS) { unlink "$repo/.git/hooks/$h"; symlink $prog, "$repo/.git/hooks/$h" or die "symlink: $!" }
    },
    uploadpack => sub { my ($repo, $dir, $m) = @_; drop_object($repo, $C_BLOB); promisor($repo, 'remote.p.uploadpack' => marker($m, 'uploadpack')) },
    'ssh command' => sub { my ($repo, $dir, $m) = @_; drop_object($repo, $C_BLOB); promisor($repo, 'remote.p.url' => 'ssh://x.invalid/y', 'core.sshCommand' => marker($m, 'ssh')) },
    'ext transport' => sub { my ($repo, $dir, $m) = @_; drop_object($repo, $C_BLOB); promisor($repo, 'remote.p.url' => 'ext::' . marker($m, 'ext'), 'protocol.ext.allow' => 'always') },
    'transport alias' => sub { my ($repo, $dir, $m) = @_; drop_object($repo, $C_BLOB); promisor($repo, 'remote.p.url' => 'none::x', 'alias.remote-none' => '!' . marker($m, 'alias')) },
    'missing commit' => sub { my ($repo, $dir, $m) = @_; drop_object($repo, 'HEAD'); promisor($repo, 'remote.p.uploadpack' => marker($m, 'uploadpack')) },
);

# The exit status of each run, so that one ending early for another reason cannot
# pass: a report, a report on a run stopped at another commit, a --write.
my %RC = ((map { $_ => [0, 2, 0] } 'monitor', 'clean filter', 'process filter', 'hooks'), submodule => [0, 2, 2],
          (map { $_ => [2, 2, 2] } 'uploadpack', 'ssh command', 'ext transport', 'transport alias'),
          'missing commit' => [1, 1, 1]);
subtest 'no program that the target names is started' => sub {
    for my $route (sort keys %ROUTE) {
        my @want = @{ $RC{$route} };
        for my $run ('report', 'report on a run stopped at another commit', '--write') {
            my ($repo, $base, $dir) = fixture(j_header => 1);
            my $m = tempdir(CLEANUP => 1);
            $ROUTE{$route}->($repo, $dir, $m);
            stop_elsewhere($repo) if $run =~ /stopped/;
            my ($rc, $out, $err) = run_m($repo, $run eq '--write' ? '--write' : ());
            is(hits($m), '', "$route, $run: nothing started") or diag "$out$err";
            is($rc, shift @want, "$route, $run: its exit status") or diag "$out$err";
        }
    }
    done_testing;
};

subtest 'a bundle the target names is not fetched' => sub {
    for my $run ('report', '--write') {
        my ($repo) = fixture(j_header => 1);
        git_must($repo, 'bundle', 'create', '-q', "$repo/.git/b", 'HEAD');
        my $id = drop_object($repo, $C_BLOB);
        promisor($repo, 'fetch.bundleURI' => "$repo/.git/b");
        my ($rc, $out) = run_m($repo, $run eq '--write' ? '--write' : ());
        is($rc, 2, "$run: refused");
        # The check itself must not fetch it.
        git_must($repo, 'config', '--unset', $_) for qw(extensions.partialClone remote.p.promisor fetch.bundleURI);
        my ($have) = run_cmd({ chdir => $repo }, 'git', 'cat-file', '-e', $id);
        isnt($have, 0, "$run: the object is still missing");
    }
    done_testing;
};

subtest "the operator's environment does not bring the target's programs back" => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my $m = tempdir(CLEANUP => 1);
    $ROUTE{monitor}->($repo, $dir, $m);
    {
        local $ENV{GIT_COMMON_DIR} = "$repo/.git";
        my ($rc, $out, $err) = run_m($repo, '--write');
        is(hits($m), '', 'GIT_COMMON_DIR set to the target: nothing started');
        like($out, qr/1-feature-tree: written/, 'and the tree is written') or diag "$out$err";
    }
    ($repo, $base, $dir) = fixture(j_header => 1);
    my $home = tempdir(CLEANUP => 1);
    marker($m, 'relative');
    symlink "$m/relative", "$repo/.git/hooks/mon" or die "symlink: $!";
    put("$home/.gitconfig", "[core]\n\tfsmonitor = .git/hooks/mon\n");
    local $ENV{HOME} = $home;
    my ($rc, $out) = run_m($repo, '--write');
    is(hits($m), '', "a relative monitor path in the operator's config: nothing started");
    is($rc, 0, 'and the tree is written') or diag $out;
    done_testing;
};

subtest 'the status map is that of the repository the migration runs from' => sub {
    my $map = sub { qq({"workflow":{"status-values":{"Finished":100,"Drafted":$_[0]}}}\n) };
    my ($target, $base, $dir) = fixture(j_header => 1, c_status => 'Drafted');
    put("$base/cwf-project.json", $map->(50));
    commit_all($target, 'config', 1_700_000_100);
    my ($from, $from_base) = fixture(j_header => 1);
    put("$from_base/cwf-project.json", $map->(0));
    commit_all($from, 'config', 1_700_000_100);
    my (undef, $out) = run_cmd({ chdir => $from }, $SCRIPT, "--base-dir=$base");
    like($out, qr/1-feature-tree: report; .* 0 open item/, 'not started there: no open item');
    (undef, $out) = run_cmd({ chdir => $target }, $SCRIPT, "--base-dir=$base");
    like($out, qr/1-feature-tree: report; .* 1 open item/, 'started here: an open item');
    done_testing;
};

subtest 'what --write accepts beside identical files' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    filtered($repo, $dir);
    symlink 'a-task-plan.md', "$dir/link" or die "symlink: $!";
    put("$dir/tool", "x\n");
    put("$repo/.gitignore", "*.ign\n");
    commit_all($repo, 'more files', 1_700_000_200);
    git_must($repo, 'config', 'filter.e.clean', 'tr x y');
    put("$dir/a.ign", "x\n");
    put("$repo/.git/info/exclude", "*.exc\n");
    put("$dir/a.exc", "x\n");
    chmod 0700, "$dir/tool" or die "chmod: $!";
    my ($rc, $out, $err) = run_m($repo, '--write');
    is($rc, 0, 'a filtered file with HEAD\'s bytes, a link, ignored files and a changed executable bit') or diag "$out$err";
    is((stat "$dir/tool")[2] & 0777, 0700, 'the bit is kept');
    done_testing;
};

# Each changes one thing in a clean tree which also holds a plain file, a link, and
# a file with a line-ending attribute; [what is printed for it, the change].
my $flag = sub { my ($repo, $f) = @_; git_must($repo, 'update-index', '--skip-worktree', '--', $f) };
my @REFUSED = (
    ['an edit', qr{/notes\.txt$}m, sub { put("$_[1]/notes.txt", "edited\n") }],
    ['an edit behind an index flag', qr{/notes\.txt \(git status shows it unchanged: an index flag}, sub { put("$_[1]/notes.txt", "edited\n"); $flag->($_[0], "$_[1]/notes.txt") }],
    ['a line-ending conversion', qr{/eol\.crlf \(git status shows it unchanged: .*line-ending conversion\)\n.*its attributes give it a filter or a line-ending conversion}, sub { unlink "$_[1]/eol.crlf" or die; git_must($_[0], 'checkout', '--', "$_[1]/eol.crlf"); must_read_bytes("$_[1]/eol.crlf") =~ /\r/ or die 'not converted' }],
    ['a missing file, not called unreadable', qr{/notes\.txt$}m, sub { unlink "$_[1]/notes.txt" or die }],
    ['a missing file behind an index flag', qr{/notes\.txt$}m, sub { $flag->($_[0], "$_[1]/notes.txt"); unlink "$_[1]/notes.txt" or die }],
    ['a file replaced by a link', qr{/notes\.txt$}m, sub { unlink "$_[1]/notes.txt" or die; symlink 'a-task-plan.md', "$_[1]/notes.txt" or die }],
    ['a link to another target', qr{/link$}m, sub { unlink "$_[1]/link" or die; symlink 'b', "$_[1]/link" or die }],
    ['a link to another target behind an index flag', qr{/link$}m, sub { $flag->($_[0], "$_[1]/link"); unlink "$_[1]/link" or die; symlink 'b', "$_[1]/link" or die }],
    ['a staged edit', qr{/notes\.txt$}m, sub { put("$_[1]/notes.txt", "edited\n"); git_must($_[0], 'add', "$_[1]/notes.txt") }],
    ['an edit staged and then undone on disk', qr{/notes\.txt$}m, sub { put("$_[1]/notes.txt", "edited\n"); git_must($_[0], 'add', "$_[1]/notes.txt"); put("$_[1]/notes.txt", "plain\n") }],
    ['a staged removal', qr{/notes\.txt$}m, sub { git_must($_[0], 'rm', '-q', '--cached', "$_[1]/notes.txt") }],
    ['a staged executable bit', qr{/notes\.txt$}m, sub { chmod 0700, "$_[1]/notes.txt" or die; git_must($_[0], 'add', "$_[1]/notes.txt") }],
    ['an intent to add', qr{/new\.txt$}m, sub { put("$_[1]/new.txt", "x\n"); git_must($_[0], 'add', '-N', "$_[1]/new.txt") }],
    ['an untracked file', qr{/new\.txt$}m, sub { put("$_[1]/new.txt", "x\n") }],
    ['a clean submodule', qr{/sub \(a submodule: }, sub { $ROUTE{submodule}->($_[0], $_[1], tempdir(CLEANUP => 1)) }],
    ['a dirty submodule', qr{/sub \(a submodule: }, sub { $ROUTE{submodule}->($_[0], $_[1], tempdir(CLEANUP => 1)); put("$_[1]/sub/f", "edited\n") }],
    ['a file that cannot be read', qr{/notes\.txt \(cannot be read\)$}m, sub { chmod 0000, "$_[1]/notes.txt" or die }, 'modes'],
    ['a directory that cannot be read', qr{more.*(?:Permission denied|cannot be read)}i, sub { chmod 0000, "$_[1]/more" or die }, 'modes'],
);
subtest 'what --write refuses, by name, writing nothing' => sub {
    for my $case (@REFUSED) {
        my ($label, $want, $change, $modes) = @$case;
        SKIP: {
            my ($repo, $base, $dir) = fixture(j_header => 1);
            put("$dir/notes.txt", "plain\n");
            put("$dir/more/file.txt", "plain\n");
            put("$dir/eol.crlf", "one\ntwo\n");
            put("$repo/.gitattributes", "*.crlf text eol=crlf\n");
            symlink 'a-task-plan.md', "$dir/link" or die "symlink: $!";
            commit_all($repo, 'more files', 1_700_000_100);
            skip "$label: modes are not enforced here", 5 if $modes && !permissions_enforced("$dir/more");
            my @guard = $modes ? map { mode_guard($_) } "$dir/more", "$dir/notes.txt" : ();
            $change->($repo, $dir);
            # In this order: this status refreshes the index, and the run must not.
            my $status = status_of($repo);
            my $index  = must_read_bytes("$repo/.git/index");
            my ($rc, $out, $err) = run_m($repo, '--write');
            ok(must_read_bytes("$repo/.git/index") eq $index, "$label: the index is untouched");
            is($rc, 2, "$label: exit 2");
            like($out, $want, "$label: named") or diag "$out$err";
            unlike($out, qr/ls-files|check-attr/, "$label: no git command to run in the target");
            is(status_of($repo), $status, "$label: nothing written");
        }
    }
    done_testing;
};

subtest 'a link in place of a phase file or a review report is refused' => sub {
    for my $rel ('c-design-plan.md', "plan-reviews/design/$KEY/security.md") {
        my ($repo, $base, $dir) = fixture(j_header => 1);
        my $outside = tempdir(CLEANUP => 1);
        my $was = read_file("$dir/$rel");
        put("$outside/f", $was);
        unlink "$dir/$rel" or die;
        symlink "$outside/f", "$dir/$rel" or die "symlink: $!";
        for my $when ('uncommitted', 'committed') {
            commit_all($repo, 'link', 1_700_000_100) if $when eq 'committed';
            my ($rc, $out) = run_m($repo, '--write');
            is($rc, 2, "$rel, $when: exit 2") or diag $out;
            like($out, qr/^1-feature-tree: not written: the tree differs.*\/\Q$rel\E$/ms, "$rel, $when: named as the difference") or diag $out;
            is(read_file("$outside/f"), $was, "$rel, $when: the link's target is unchanged");
        }
    }
    done_testing;
};

# An object HEAD needs is missing: never read as absent (FR5).
subtest 'a missing object refuses the tree and ends the run' => sub {
    my %missing = (
        "a phase file's"          => [$C_BLOB, qr{read \Q$TREE_REL\E/c-design-plan\.md at HEAD}],
        "the task directory's"    => ["HEAD:$TREE_REL", qr{read \Q$TREE_REL\E/ at HEAD}],
        "a subdirectory's"        => ["HEAD:$TREE_REL/plan-reviews/design", qr{read \Q$TREE_REL\E/ at HEAD}],
        "the committed record's"  => ["HEAD:$BASE_REL/.migrations/v2.2/1-feature-tree.md", qr{read \Q$BASE_REL\E/\.migrations/v2\.2/1-feature-tree\.md at HEAD}],
    );
    for my $which (sort keys %missing) {
        for my $run ('report', '--write') {
            my ($repo, $base, $dir) = fixture(j_header => 1);
            put("$base/2-feature-later/a-task-plan.md", wf(num => 2));
            run_m($repo) if $which =~ /record/;
            commit_all($repo, 'more', 1_700_000_100);
            my $file = read_file("$dir/c-design-plan.md");
            drop_object($repo, $missing{$which}[0]);
            my @arg = $run eq '--write' ? '--write' : ();
            my ($rc, $out, $err) = run_m($repo, @arg);
            is($rc, 2, "$which, $run: exit 2") or diag "$out$err";
            like($out, qr/^1-feature-tree: not migrated: git cannot $missing{$which}[1]: its object is missing.*full clone/m, "$which, $run: named, with the remedy") or diag "$out$err";
            like($out, qr/^the run stopped here; no later task was examined$/m, "$which, $run: says that it stopped");
            is(read_file("$dir/c-design-plan.md"), $file, "$which, $run: the tree is unchanged");
            ok(-e "$base/.migrations" ? $which =~ /record/ : 1, "$which, $run: no record written");
            ($rc, $out) = run_m($repo, '--exclude=1-feature-tree', @arg);
            like($out, qr/^2-feature-later: /m, "$which, $run: --exclude reaches the later task");
        }
    }
    # The hint for a run stopped elsewhere ends the same way.
    my ($repo) = fixture(j_header => 1);
    stop_elsewhere($repo);
    drop_object($repo, "HEAD:$TREE_REL");
    my ($rc, $out) = run_m($repo);
    is($rc, 2, 'a run stopped at another commit: exit 2');
    like($out, qr/To undo it:/, 'with its remedy');
    done_testing;
};

subtest 'SHA-256, a split index, a linked worktree' => sub {
    SKIP: {
        local $ENV{GIT_DEFAULT_HASH} = 'sha256';
        my ($repo) = fixture(j_header => 1);
        skip 'this git makes no SHA-256 repository', 1 unless git_output($repo, 'rev-parse', 'HEAD') =~ /\A[0-9a-f]{64}\n\z/;
        my ($rc, $out, $err) = run_m($repo, '--write');
        is($rc, 0, 'SHA-256: written') or diag "$out$err";
    }
    my ($repo) = fixture(j_header => 1);
    git_must($repo, 'update-index', '--split-index');
    my ($rc, $out, $err) = run_m($repo, '--write');
    is($rc, 0, 'split index: written') or diag "$out$err";
    ($repo) = fixture(j_header => 1);
    my $wt = tempdir(CLEANUP => 1) . '/wt';
    git_must($repo, 'worktree', 'add', '-q', '--detach', $wt);
    ($rc, $out, $err) = run_m($wt, '--write');
    is($rc, 0, 'linked worktree: written') or diag "$out$err";
    is(status_of($repo), '', 'and the main work tree is untouched');
    done_testing;
};

subtest 'the private git directory is removed, and its failure stops the run' => sub {
    my ($repo, $base, $dir) = fixture(j_header => 1);
    my $tmp = tempdir(CLEANUP => 1);
    my $left = sub { opendir(my $dh, $tmp) or die; return scalar grep { !/\A\.\.?\z/ } readdir $dh };
    local $ENV{TMPDIR} = $tmp;
    run_m($repo);
    is($left->(), 0, 'after a report');
    drop_object($repo, $C_BLOB);
    my ($rc) = run_m($repo);
    is($rc, 2, 'a missing object ends the run');
    is($left->(), 0, 'and leaves nothing behind');
    # A git that cannot answer the set-up: no tree is looked at.
    my ($bin, $git) = (tempdir(CLEANUP => 1), (grep { -x } map { "$_/git" } split /:/, $ENV{PATH})[0]);
    write_file("$bin/git", qq(#!/bin/sh\nfor a; do [ "\$a" = --git-path ] && exit 3; done\nexec '$git' "\$\@"\n), 0700);
    local $ENV{PATH} = "$bin:$ENV{PATH}";
    ($rc, my $out, my $err) = run_m($repo, '--write');
    is($rc, 1, 'set-up fails: exit 1');
    like($err, qr/cannot make a private git directory: .*--git-path objects exited 3/, 'with the cause');
    is($out // '', '', 'before any tree');
    write_file("$bin/git", qq(#!/bin/sh\nfor a; do [ "\$a" = cat-file ] && kill -9 \$\$; done\nexec '$git' "\$\@"\n), 0700);
    ($rc, $out) = run_m((fixture(j_header => 1))[0]);
    is($rc, 2, 'git killed while it reads an object: exit 2');
    like($out, qr/git cannot read \S+ at HEAD: it did not run, or did not finish; re-run$/m, 'not called a missing object');
    done_testing;
};

subtest 'record converters' => sub {
    my ($plan) = CWF::TaskState::compose_round(family => 'plan', task => 1, letter => 'd',
        lenses => [['security', 'findings']], masked => 'c' x 64);
    my ($new, $st, $old, $dig) = CWF::TaskState::migrate_round_record($plan,
        family => 'plan', num => 1, letter => 'd', key => $KEY);
    is($st, 'resealed', 'a v2.1 plan record is resealed');
    unlike($new, qr/^(?:start|end) /m, 'no trees recorded');
    isnt($old, $dig, 'listed with old and new digests');
    my ($cs) = CWF::TaskState::compose_round(family => 'changeset', task => 1, letter => 'f',
        lenses => [['security', 'no findings']], start => 'a' x 40, end => 'b' x 40);
    (undef, $st) = CWF::TaskState::migrate_round_record($cs, family => 'changeset', num => 1,
        letter => 'f', key => $KEY);
    is($st, 'resealed', 'an exec record is resealed without its trees');
    (my $bad = $cs) =~ s/lens security no findings/lens security findings/;
    ($new, $st) = CWF::TaskState::migrate_round_record($bad, family => 'changeset', num => 1,
        letter => 'f', key => $KEY);
    is($st, 'unverifiable', 'a record that does not verify is not repaired');
    like($new, qr/\Atask 1 phase f\nrun \Q$KEY\E\nthis record could not be verified\n\z/,
         'its identity kept, its body replaced');
    # AC4: the per-lens detail survives the reseal, in every partial form.
    my $sha = 'd' x 12;
    for my $d ({ count => 3, security => [1, 2], body => [120, $sha] },
               { count => 2, security => [] }, { count => 1, security => [], body => [40, $sha] }) {
        my ($v21) = CWF::TaskState::compose_round(family => 'plan', task => 1, letter => 'd',
            lenses => [['security', 'findings', $d], ['robustness', 'no findings']], masked => 'c' x 64);
        my ($want) = $v21 =~ /^(lens security findings.*)$/m;
        ($new, $st) = CWF::TaskState::migrate_round_record($v21, family => 'plan', num => 1,
            letter => 'd', key => $KEY);
        is($st, 'resealed', "resealed: $want");
        like($new, qr/^\Q$want\E$/m, "the lens line is kept: $want");
    }
    done_testing;
};

done_testing;
