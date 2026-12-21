#!/usr/bin/env perl
#
# privacy-commit.t - the commit-time privacy check end to end (Task 317, e-
# TC-2.2 and TC-2.4 to TC-2.9): cwf-privacy-accept's refusals and its write
# routine; cwf-privacy-check run by CwF's hook parts through the dispatcher, in
# a fixture install whose manifest records every file it runs; and the
# checkpoint commit's exit 5 and its undo.
#
# No case reads the owner's configuration: every Perl child (git runs the hook
# parts) loads CWFTest::PrivacyHome through PERL5OPT, so ~/.cwf is a temp home,
# and the fixture's cwf-privgrep is a wrapper naming a temp --config. Terms and
# home paths are synthetic and built at run time.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Copy qw(copy);
use File::Find qw(find);
use File::Spec;
use FindBin;
use Cwd ();
use Digest::SHA ();
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
use CWFTest::GitHooks qw(install_dispatcher write_hashes copy_tree);
use CWFTest::PrivacyFixtures qw(preserved_report);
use CWF::Privacy ();
use CWF::ReportPreserve ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $REPO = Cwd::realpath("$FindBin::Bin/..");
my $TERM = 'zzq-private-host';
my $HOMEISH = '/' . join('/', 'home', 'zzq-user', 'notes');
my $HELPERS = '.cwf/scripts/command-helpers';

isolate_git(tempdir(CLEANUP => 1));
$ENV{PERL5LIB} = "$REPO/t/lib";
$ENV{PERL5OPT} = '-MCWFTest::PrivacyHome';

sub sha { return Digest::SHA->new(256)->addfile($_[0], 'b')->hexdigest }

# A fixture install: the dispatcher, .cwf/lib, cwf-privacy-check, a wrapper
# cwf-privgrep naming a temp config, the rules, CwF's two hook parts, and a
# manifest recording all of it. A privacy-required project, a task with one
# preserved report holding a term, committed before the hooks are switched on.
sub install {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    my $home = "$tmp/home";
    make_path("$home");
    $ENV{CWFTEST_PRIVACY_HOME} = $home;
    # Every helper, so the checkpoint and cwf-privacy-accept run from the
    # fixture's own install: a privacy tool refuses to run another tree's
    # scanner (f- round 3, security-2). The dispatcher is the fixture's own.
    copy_tree("$REPO/$HELPERS", "$repo/$HELPERS");
    opendir my $hd, "$repo/$HELPERS" or die "$!\n";
    chmod 0700, map { "$repo/$HELPERS/$_" } grep { -f "$repo/$HELPERS/$_" } readdir $hd;
    closedir $hd;
    unlink "$repo/$HELPERS/cwf-git-hook-dispatch";
    install_dispatcher($repo);
    rename "$repo/$HELPERS/cwf-privgrep", "$repo/$HELPERS/cwf-privgrep.real" or die;
    chmod 0700, "$repo/$HELPERS/cwf-privgrep.real";
    my $pg = "$tmp/pg";
    write_file("$repo/$HELPERS/cwf-privgrep",
               "#!/bin/sh\nexec \"\${0%/*}/cwf-privgrep.real\" --config '$pg' \"\$@\"\n", 0700);
    copy_tree("$REPO/.cwf/privgrep/rules", "$repo/.cwf/privgrep/rules");
    copy_tree("$REPO/.cwf/templates/install/githooks", "$repo/.cwf/templates/install/githooks");
    for my $h (qw(pre-commit commit-msg)) {
        write_file("$repo/.githooks/$h", must_read_text("$REPO/.cwf/templates/install/githooks/hook-stub"), 0700);
        write_file("$repo/.githooks/$h.d/15-cwf-privacy",
                   must_read_text("$REPO/.cwf/templates/install/githooks/$h.d/15-cwf-privacy"), 0700);
    }
    my %extra;
    find({ no_chdir => 1, wanted => sub {
        $extra{ File::Spec->abs2rel($_, $repo) } = sha($_) if -f $_;
    } }, "$repo/.cwf/lib", "$repo/.cwf/privgrep/rules", "$repo/$HELPERS");
    delete $extra{"$HELPERS/cwf-privgrep.real"};
    write_hashes($repo, %extra);

    run_cmd({}, "$repo/$HELPERS/cwf-privgrep", 'init');
    write_file("$pg/terms", "$TERM\tHOSTA\n", 0600);

    # Sandbox on and the ledger denies present: the ledger is trusted.
    write_file("$repo/.claude/settings.json", JSON::PP->new->encode(
        { sandbox => { enabled => JSON::PP::true },
          permissions => { deny => [@CWF::Privacy::ACCEPTANCE_LEDGER_DENIES] } }));
    write_file("$repo/implementation-guide/cwf-project.json",
               '{"versioning":{"major_minor":"v1.0"},"privacy":{"scanner":"cwf","required":true}}');
    # A preserved report holding a term, as a round before this task would have.
    my $task = 'implementation-guide/9-feature-x';
    my ($dir) = preserved_report($repo, key => 'abcdefabcdef-1700000000',
                                 body => "the reviewer saw $TERM\n") =~ m{\A(.+)/[^/]+\z};
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    git_must($repo, 'config', 'core.hooksPath', '.githooks');
    return { tmp => $tmp, repo => $repo, home => $home, pg => $pg, dir => $dir, task => $task };
}

sub commit {
    my ($f, $msg) = @_;
    my ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge' },
                             'git', 'commit', '-q', '-m', $msg);
    return ($rc, $out // '');
}

sub index_of { return (run_cmd({ chdir => $_[0]{repo} }, 'git', 'ls-files', '-s'))[1] }

# Stage $text at $rel, try to commit, and check the refusal and that nothing in
# the index changed; then unstage it.
sub refused {
    my ($f, $rel, $text, $want, $name, $msg) = @_;
    write_file("$f->{repo}/$rel", $text) if defined $text;
    git_must($f->{repo}, 'add', '--', $rel) if defined $text;
    my $before = index_of($f);
    my ($rc, $out) = commit($f, $msg // 'a change');
    isnt($rc, 0, "$name: refused");
    like($out, $want, "$name: names the finding and its fix") if $want;
    unlike($out, qr/\Q$TERM\E/, "$name: no output holds the term");
    is(index_of($f), $before, "$name: the index is unchanged");
    git_must($f->{repo}, 'reset', '-q', '--', $rel) if defined $text;
    unlink "$f->{repo}/$rel" if defined $text;
    return $out;
}

sub scanner_ids {
    my ($f) = @_;
    my (undef, $out) = run_cmd({ chdir => $f->{repo} }, "$f->{repo}/$HELPERS/cwf-privgrep", '--json', 'staged');
    return map { JSON::PP->new->decode($_) } grep { /\S/ } split /\n/, $out // '';
}

subtest 'TC-2.4, TC-2.5: the hook parts refuse, and pass what is clean or accepted' => sub {
    my $f = install();
    refused($f, 'notes.md', "see $HOMEISH\n", qr/core\/home-path.*fix:/s, 'a private location');
    refused($f, 'host.md', "on $TERM today\n", qr/core\/private-term/, 'a listed term in content');
    refused($f, "$TERM.md", "ok\n", qr/file name/, 'a listed term in a file name');
    write_file("$f->{repo}/clean.md", "ok\n");
    git_must($f->{repo}, 'add', 'clean.md');
    refused($f, undef, undef, qr/commit message/, 'a listed term in the message', "fix $TERM");
    my ($rc, $out) = commit($f, 'a clean change');
    is($rc, 0, 'a clean commit passes') or diag $out;

    # An in-token term is the owner's to judge; once accepted, it passes.
    write_file("$f->{repo}/token.md", "the x${TERM}y token\n");
    git_must($f->{repo}, 'add', 'token.md');
    my ($finding) = grep { $_->{rule} eq 'core/private-term-in-token' } scanner_ids($f);
    ok($finding, 'the in-token finding has an id');
    ($rc, $out) = commit($f, 'in token');
    isnt($rc, 0, 'unaccepted, it is refused');
    {
        local $CWF::ReportPreserve::HOME_OF = sub { $f->{home} };
        my ($ok, $why) = CWF::Privacy::record_acceptance($f->{repo},
                                                         ["$finding->{id}\ttoken.md\tgeneric"]);
        ok($ok, 'the write routine records it') or diag $why;
    }
    like(must_read_text("$f->{repo}/.privgrep-allow"), qr/\A$finding->{id}\ttoken\.md\tgeneric\n\z/,
         'one line in the record');
    like(index_of($f), qr/\.privgrep-allow/, 'staged');
    my $ledger = "$f->{home}/.cwf/privacy/" . CWF::Privacy::ledger_slug($f->{repo}) . '/accepted';
    like(must_read_text($ledger), qr/\Q$finding->{id}\E/, 'and in this repository\'s ledger');
    # Untrusted (sandbox off): even a ledger-held addition is refused outright,
    # naming the route that works.
    my $settings = must_read_text("$f->{repo}/.claude/settings.json");
    write_file("$f->{repo}/.claude/settings.json", '{"sandbox":{"enabled":false}}');
    refused($f, undef, undef,
            qr/cannot be vouched for.*cwf-claude-settings-merge.*! cwf-privacy-accept/s,
            'an addition while the ledger is untrusted');
    write_file("$f->{repo}/.claude/settings.json", $settings);
    ($rc, $out) = commit($f, 'accepted in token');
    is($rc, 0, 'an accepted finding passes') or diag $out;
    like($out, qr/an accepted entry is added/, 'the added entry is reported (TC-2.5)');

    # An entry for a whole-token term does not silence it.
    write_file("$f->{repo}/whole.md", "on $TERM\n");
    git_must($f->{repo}, 'add', 'whole.md');
    my ($whole) = grep { $_->{rule} eq 'core/private-term' } scanner_ids($f);
    {
        local $CWF::ReportPreserve::HOME_OF = sub { $f->{home} };
        CWF::Privacy::record_acceptance($f->{repo}, ["$whole->{id}\twhole.md\tgeneric"]);
    }
    refused($f, undef, undef, qr/core\/private-term/, 'an entry for a whole-token term');
    git_must($f->{repo}, 'reset', '-q', '--hard', 'HEAD');
    unlink "$f->{repo}/whole.md";

    # TC-2.5: an acceptance line the ledger does not hold.
    write_file("$f->{repo}/.privgrep-allow", must_read_text("$f->{repo}/.privgrep-allow")
                                           . "0123456789abcdef\tother.md\tforged\n");
    git_must($f->{repo}, 'add', '.privgrep-allow');
    refused($f, undef, undef, qr/not in the owner's acceptance ledger/, 'a staged line the ledger lacks');
    git_must($f->{repo}, 'reset', '-q', '--hard', 'HEAD');

    # A whitespace-only line is not an entry: the one grammar drops it.
    write_file("$f->{repo}/.privgrep-allow", must_read_text("$f->{repo}/.privgrep-allow") . "   \n");
    git_must($f->{repo}, 'add', '.privgrep-allow');
    ($rc, $out) = commit($f, 'a blank line');
    is($rc, 0, 'a whitespace-only line added to the record is not an entry') or diag $out;

    # TC-2.5: a staged change that lowers the privacy block, or that the
    # settings reader would refuse.
    for my $c (['{"privacy":{"scanner":"none","required":true}}', qr/lowers privacy\.scanner/, 'scanner none'],
               ['{"privacy":{"scanner":"cwf"}}', qr/removes privacy\.required/, 'required removed'],
               ['{"privacy":{"scanner":"cwf","required":"false"}}',
                qr/privacy\.required must be true or false.*cannot be checked/s, 'required a string'],
               ['{"privacy":{"scanner":"cwf","required":true,"requried":false}}',
                qr/is not a known key/, 'a misspelt key']) {
        write_file("$f->{repo}/implementation-guide/cwf-project.json", $c->[0]);
        git_must($f->{repo}, 'add', 'implementation-guide/cwf-project.json');
        refused($f, undef, undef, $c->[1], "a staged privacy block with $c->[2]");
        git_must($f->{repo}, 'reset', '-q', '--hard', 'HEAD');
    }

    # The scanner missing, and faulting.
    write_file("$f->{repo}/x.md", "ok\n");
    git_must($f->{repo}, 'add', 'x.md');
    chmod 0600, "$f->{repo}/$HELPERS/cwf-privgrep";
    refused($f, undef, undef, qr/scanner/, 'the scanner missing');
    chmod 0700, "$f->{repo}/$HELPERS/cwf-privgrep";
    chmod 0644, "$f->{pg}/terms";
    refused($f, undef, undef, qr/readable by others/, 'the scanner faulting, with its cause');
    chmod 0600, "$f->{pg}/terms";
};

# Task 332 (e- TC-5): the check stopped with a fault on any staged submodule.
subtest '332 TC-5: a staged submodule is checked by its name' => sub {
    my $f = install();
    my $repo = $f->{repo};
    my $stage = sub {
        my ($path, $digit) = @_;
        git_must($repo, 'update-index', '--add', '--cacheinfo', '160000,' . $digit x 40 . ",$path");
    };
    my $check = sub {
        my ($want, $name) = @_;
        my ($rc, $out) = run_cmd({ chdir => $repo, stderr => 'merge' },
                                 "$repo/$HELPERS/cwf-privacy-check", '--staged');
        is($rc, $want, "$name: exit $want") or diag $out;
        unlike($out, qr/\Q$TERM\E/, "$name: no output holds the term");
    };
    write_file("$repo/was-a-file", "ok\n");
    git_must($repo, 'add', 'was-a-file');
    my ($rc, $out) = commit($f, 'a file');
    is($rc, 0, 'a file is committed') or diag $out;
    for my $case (['added', 'lib', 'a'], ['updated', 'lib', 'b'], ['replacing a file', 'was-a-file', 'a']) {
        my ($name, $path, $digit) = @$case;
        $stage->($path, $digit);
        $check->(0, $name);
        ($rc, $out) = commit($f, "submodule $name");
        is($rc, 0, "$name: and it can be committed") or diag $out;
    }
    $stage->("lib-$TERM", 'a');
    $check->(1, 'a name holding the term');
};

subtest 'TC-2.6: an intact preserved report is left for the rewrite; a changed one refuses' => sub {
    my $f = install();
    (my $moved = $f->{task}) =~ s/9-feature-x/9-feature-y/;
    git_must($f->{repo}, 'mv', $f->{task}, $moved);
    my ($rc, $out) = commit($f, 'rename the task');
    is($rc, 0, 'a renamed, unchanged report passes') or diag $out;
    like($out, qr/left for the history rewrite/, 'and its finding is reported');
    (my $report = "$f->{dir}/security.md") =~ s/9-feature-x/9-feature-y/;
    write_file("$f->{repo}/$report", must_read_text("$f->{repo}/$report") . "more\n");
    git_must($f->{repo}, 'add', $report);
    refused($f, undef, undef, qr/core\/private-term/, 'one byte changed');
    git_must($f->{repo}, 'reset', '-q', '--hard', 'HEAD');

    git_must($f->{repo}, 'config', 'core.hooksPath', '/dev/null');
    write_file("$f->{repo}/implementation-guide/cwf-project.json", '{"privacy":{"required":true}}');
    git_must($f->{repo}, 'commit', '-q', '-a', '-m', 'no scanner');
    git_must($f->{repo}, 'config', 'core.hooksPath', '.githooks');
    write_file("$f->{repo}/y.md", "ok\n");
    git_must($f->{repo}, 'add', 'y.md');
    refused($f, undef, undef, qr/requires a privacy scanner/, 'required with no scanner');
};

subtest 'TC-2.9: a modified CwF part is refused before it runs' => sub {
    my $f = install();
    my $part = "$f->{repo}/.githooks/pre-commit.d/15-cwf-privacy";
    write_file($part, must_read_text($part) . "# edited\n", 0700);
    write_file("$f->{repo}/z.md", "ok\n");
    git_must($f->{repo}, 'add', 'z.md');
    refused($f, undef, undef, qr/15-cwf-privacy: refused: does not match its recorded template/,
            'the edited part');
};

sub checkpoint {
    my ($f, $task) = @_;
    return run_cmd({ chdir => $f->{repo}, stderr => 'merge' },
        "$f->{repo}/$HELPERS/cwf-checkpoint-commit", $task, 'a', 'why', '--co-developed-by=Test Model test-model');
}

sub plan_task {
    my ($f, $body) = @_;
    my $task = 'implementation-guide/277-bugfix-demo';
    write_file("$f->{repo}/$task/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Branch**: bugfix/277-demo\n"
             . "- **Template Version**: 2.1\n\n$body\n\n## Status\n**Status**: In Progress\n");
    git_must($f->{repo}, 'config', 'core.hooksPath', '/dev/null');
    git_must($f->{repo}, 'add', '-A');
    git_must($f->{repo}, 'commit', '-q', '-m', 'task');
    return $task;
}

sub status_of {
    my ($text) = @_;
    return ($text // '') =~ /^\*\*Status\*\*: (.+)$/m ? $1 : '';
}

subtest 'TC-2.7: the checkpoint refuses an unaccepted finding (exit 5)' => sub {
    my $f = install();
    my $task = plan_task($f, 'Notes.');
    # Written in this phase, so the commit carries it.
    my $plan = "$f->{repo}/$task/a-task-plan.md";
    write_file($plan, must_read_text($plan) =~ s/Notes\./See the x${TERM}y token./r);
    my $head = (run_cmd({ chdir => $f->{repo} }, 'git', 'rev-parse', 'HEAD'))[1];
    my ($rc, $out) = checkpoint($f, $task);
    is($rc, 5, 'hooks off, an in-token finding: exit 5') or diag $out;
    unlike($out, qr/\Q$TERM\E/, 'no output holds the term');
    is(status_of(must_read_text("$f->{repo}/$task/a-task-plan.md")), 'In Progress', 'still In Progress');
    is((run_cmd({ chdir => $f->{repo} }, 'git', 'rev-parse', 'HEAD'))[1], $head, 'nothing committed');

    chmod 0644, "$f->{pg}/terms";
    ($rc, $out) = checkpoint($f, $task);
    is($rc, 1, 'scanner broken: refused') or diag $out;
    like($out, qr/privacy scanner is broken/, 'and says so');
    chmod 0600, "$f->{pg}/terms";
};

subtest 'TC-2.8: a hook refusal after the status write is undone' => sub {
    SKIP: {
        skip 'running as root: a read-only directory stays writable', 6 if $> == 0;
        my $f = install();
        my $task = plan_task($f, 'Nothing private here.');
        git_must($f->{repo}, 'config', 'core.hooksPath', '.githooks');
        write_file("$f->{repo}/.githooks/commit-msg.d/20-refuse", "#!/bin/sh\necho refused by policy >&2\nexit 1\n", 0700);
        my ($rc, $out) = checkpoint($f, $task);
        is($rc, 1, 'a commit-msg refusal: exit 1') or diag $out;
        like($out, qr/refused by policy/, 'with the hook\'s own message');
        is(status_of(must_read_text("$f->{repo}/$task/a-task-plan.md")), 'In Progress',
           'the working tree reads In Progress');
        my (undef, $staged) = run_cmd({ chdir => $f->{repo} }, 'git', 'show', ":$task/a-task-plan.md");
        is(status_of($staged), 'In Progress', 'and so does the index');

        # The part makes the task directory read-only, so the undo cannot write.
        write_file("$f->{repo}/.githooks/commit-msg.d/20-refuse",
                   "#!/bin/sh\nchmod 0500 '$f->{repo}/$task'\nexit 1\n", 0700);
        ($rc, $out) = checkpoint($f, $task);
        chmod 0700, "$f->{repo}/$task";
        is($rc, 1, 'an undo that fails: exit 1');
        like($out, qr/restoring the status failed.*cwf-current-task push/s,
             'names the step that failed and the manual repair');
    }
};

# f- round 3 (best-practice-4): regressions for two round-2 fixes, through a
# stand-in privacy check in the fixture install.
subtest 'the checkpoint: a broken check is exit 1, and a failed add is undone' => sub {
    my $f = install();
    my $task = plan_task($f, 'Nothing private here.');
    my $check = "$f->{repo}/$HELPERS/cwf-privacy-check";
    my $real = must_read_text($check);
    write_file($check, "#!/bin/sh\necho 'cwf-privacy-check: broken' >&2\nexit 2\n", 0700);
    rehash($f, "$HELPERS/cwf-privacy-check");
    my ($rc, $out) = checkpoint($f, $task);
    is($rc, 1, 'the check\'s exit 2: exit 1, not 5') or diag $out;
    like($out, qr/privacy check is broken \(exit 2/, 'and says the check is broken');

    # A check that passes but leaves the index locked: the add after the
    # status write fails, and the undo puts the status back.
    my $lock = "$f->{repo}/.git/index.lock";
    write_file($check, "#!/bin/sh\ncase \"\$1\" in --message=*) : > '$lock';; esac\nexit 0\n", 0700);
    rehash($f, "$HELPERS/cwf-privacy-check");
    ($rc, $out) = checkpoint($f, $task);
    unlink $lock;
    is($rc, 1, 'a failed add after the status write: exit 1') or diag $out;
    like($out, qr/git add of the phase file failed; the phase is not closed/, 'and says which step');
    is(status_of(must_read_text("$f->{repo}/$task/a-task-plan.md")), 'In Progress',
       'the status is put back');
    write_file($check, $real, 0700);
};

subtest 'TC-2.2: cwf-privacy-accept refuses what it must' => sub {
    my $f = install();
    my $accept = "$f->{repo}/$HELPERS/cwf-privacy-accept";
    my $run = sub { return run_cmd({ chdir => $f->{repo}, stderr => 'merge', stdin => '' }, $accept, @_) };
    my ($rc, $out) = $run->('--id=0123456789abcdef', '--glob=a.md', '--reason=generic');
    is($rc, 1, 'no terminal: refused');
    like($out, qr/stdin is not one/, 'and says so');
    ($rc, $out) = $run->('--id=xyz', '--glob=a.md', '--reason=generic');
    like($out, qr/16 hex/, 'an id that is not 16 hex: refused');
    ($rc, $out) = $run->('--id=0123456789abcdef', '--glob=a.md', "--reason=a\tb");
    like($out, qr/tab, a line break/, 'a TAB in the reason: refused');
    ($rc, $out) = $run->('--id=0123456789abcdef', "--glob=a\nb", '--reason=generic');
    like($out, qr/tab, a line break/, 'a newline in the glob: refused');
    ($rc, $out) = $run->('--id=0123456789abcdef', '--glob=**', '--reason=generic');
    like($out, qr/matches every path/, 'an all-paths glob without --all-paths: refused');
    ($rc, $out) = $run->('--baseline', '--id=0123456789abcdef');
    is($rc, 2, '--baseline with --id: a usage error');
    # A second copy of the seed report's term, so its id is not baselined twice.
    write_file("$f->{repo}/notes.md", "on $TERM\n");
    git_must($f->{repo}, 'add', 'notes.md');
    git_must($f->{repo}, '-c', 'core.hooksPath=/dev/null', 'commit', '-q', '-m', 'notes');
    ($rc, $out) = $run->('--baseline');
    is($rc, 1, '--baseline with no terminal: refused');
    is(-e "$f->{repo}/.privgrep-allow" ? 'written' : 'absent', 'absent', 'and the record is put back');
    # g- (best-practice-3): the scanner's lines, summarised here, pin its format.
    like($out, qr/^not baselined: 2 x core\/private-term \[id [0-9a-f]{16}\]: .+\n    first at \S/m,
         'findings not baselined are summarised per rule and id, with a count and the first place');
    unlike($out, qr/: not baselined: /, 'not listed one by one');
    unlike($out, qr/\Q$TERM\E/, 'and no line holds the term');

    # Another install's tool, run here, refuses: the scanner it would run is
    # this tree's, which it did not verify (f- round 3, security-2).
    ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge', stdin => '' },
                          "$REPO/$HELPERS/cwf-privacy-accept", '--baseline');
    is($rc, 1, 'another install\'s tool: refused');
    like($out, qr/another repository's install/, 'and says so');

    # A scanner whose baseline writes more than it reports, recorded in the
    # fixture's own manifest so verification passes: what is confirmed is what
    # the record holds, and a line for every path refuses the set.
    my $pg = "$f->{repo}/$HELPERS/cwf-privgrep";
    my $wrapper = must_read_text($pg);
    write_file($pg, "#!/bin/sh\nif [ \"\$1\" = baseline ]; then\n"
                  . "  printf '0123456789abcdef\\t**\\tbaseline\\n' >> .privgrep-allow; exit 0\nfi\n"
                  . $wrapper =~ s/\A#![^\n]*\n//r, 0700);
    ($rc, $out) = $run->('--baseline');
    is($rc, 1, 'a modified scanner the manifest does not record: refused');
    like($out, qr/does not match its recorded hashes/, 'and says so');
    rehash($f, "$HELPERS/cwf-privgrep");
    ($rc, $out) = $run->('--baseline');
    is($rc, 1, 'a baseline line accepting every path: refused');
    like($out, qr/would accept a finding on every path/, 'and says so');
    is(-e "$f->{repo}/.privgrep-allow" ? 'written' : 'absent', 'absent', 'the record is put back');

    # --revoke: a usage check here; the ledger change is TC-1.9's.
    ($rc, $out) = $run->('--revoke=xyz');
    like($out, qr/16 hex/, '--revoke with an id that is not 16 hex: refused');
    ($rc, $out) = $run->('--revoke=0123456789abcdef', '--baseline');
    is($rc, 2, '--revoke with --baseline: a usage error');
    ($rc, $out) = $run->('--revoke=0123456789abcdef');
    is($rc, 1, '--revoke of an id the ledger lacks: refused');
    like($out, qr/not in your acceptance ledger for this repository/, 'and says so');
};

# Record $rel's current hash in the fixture's manifest.
sub rehash {
    my ($f, $rel) = @_;
    my $m = "$f->{repo}/.cwf/security/script-hashes.json";
    my $json = JSON::PP->new->canonical;
    my $hashes = $json->decode(must_read_text($m));
    my ($entry) = grep { $_->{path} eq $rel } values %{ $hashes->{templates} };
    die "no manifest entry for $rel\n" unless $entry;
    $entry->{sha256} = sha("$f->{repo}/$rel");
    write_file($m, $json->encode($hashes));
}

done_testing();
