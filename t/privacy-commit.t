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
            qr/cannot be vouched for.*cwf-claude-settings-merge, then this is run again/s,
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
    for my $form ([], ['--baseline']) {
        my ($rc, $out) = $run->(@$form);
        is($rc, 1, 'no terminal: refused');
        like($out, qr/its input or output is not one/, 'and says so');
    }
    for my $args (['--id=0123456789abcdef'], ['--all-paths'], ['--revoke=0123456789abcdef', '--baseline'],
                  ['--tap', '--baseline'], ['0123456789abcdef']) {
        is(($run->(@$args))[0], 2, "@$args: a usage error");
    }

    # Another install's tool, run here, refuses: the scanner it would run is
    # this tree's, which it did not verify (f- round 3, security-2).
    my ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge', stdin => '[]' },
                             "$REPO/$HELPERS/cwf-privacy-accept", '--tap');
    is($rc, 1, 'another install\'s tool: refused');
    like($out, qr/another repository's install/, 'and says so');

    # --revoke: a usage check here; the ledger change is TC-1.9's.
    ($rc, $out) = $run->('--revoke=xyz');
    like($out, qr/16 hex/, '--revoke with an id that is not 16 hex: refused');
    ($rc, $out) = $run->('--revoke=0123456789abcdef');
    is($rc, 1, '--revoke of an id the ledger lacks: refused');
    like($out, qr/not in your acceptance ledger for this repository/, 'and says so');

    my $pg = "$f->{repo}/$HELPERS/cwf-privgrep";
    write_file($pg, must_read_text($pg) . "# changed\n", 0700);
    ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge', stdin => '[]' }, $accept, '--tap');
    is($rc, 1, 'a modified scanner the manifest does not record: refused');
    like($out, qr/does not match its recorded hashes/, 'and says so');
};

# ---- Task 347 (e- TC-11 to TC-14)

sub record_of { my ($f) = @_; return -e "$f->{repo}/.privgrep-allow" ? must_read_text("$f->{repo}/.privgrep-allow") : '' }
sub noted_of { return @{ (CWF::Privacy::read_note($_[0]{repo}))[0] || [] } }
sub stage {
    my ($f, $rel, $text) = @_;
    write_file("$f->{repo}/$rel", $text);
    git_must($f->{repo}, 'add', '--', $rel);
    return;
}

# --tap with one answer for each [$noted, $choice, %changes].
sub tap {
    my ($f, @answers) = @_;
    my @a = map { my ($n, $choice, %o) = @$_;
                  +{ id => $n->{id}, choice => $choice, reason => 'generic',
                     fixed => CWF::Privacy::note_wording($n)->{fixed}, %o } } @answers;
    my ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge', stdin => JSON::PP->new->ascii->encode(\@a) },
                             "$f->{repo}/$HELPERS/cwf-privacy-accept", '--tap');
    return ($rc, $out // '');
}

# At a terminal that types @$lines: ($exit, what the terminal showed).
my $HAVE_TTY = (run_cmd({ stdin => "y\n" }, 'script', '-c', 'read x && test "$x" = y', '-qe', '/dev/null'))[0] == 0;
sub typed {
    my ($f, $lines, @args) = @_;
    local $ENV{CWF_T_RUN} = write_file("$f->{tmp}/run", "#!/bin/sh\nexec '$f->{repo}/$HELPERS/cwf-privacy-accept' @args\n", 0700);
    my ($rc, $out) = run_cmd({ chdir => $f->{repo}, stdin => join('', map { "$_\n" } @$lines), stderr => 'merge' },
                             'script', '-c', '"$CWF_T_RUN"', '-qe', '/dev/null');
    return ($rc, ($out // '') =~ s/\r\n/\n/gr);
}

subtest '347 TC-14, TC-20: a refused commit asks, and an answer lets it through' => sub {
    my $f = install();
    write_file("$f->{repo}/one.md", "ok\n");
    git_must($f->{repo}, 'add', 'one.md');
    my $msg = "about $HOMEISH";
    my ($rc, $out) = commit($f, $msg);
    isnt($rc, 0, 'a message with a home path: refused');
    like($out, qr/reword it if you can.*^Privacy finding.*^Always fine:.*^Just this once: only this commit message/ms,
         'rewording first, then both choices and what they cover');
    my ($n) = noted_of($f);
    unlike(must_read_text("$f->{repo}/.git/cwf-privacy-findings"), qr/zzq-user/, 'the note does not hold the text');
    ($rc, $out) = tap($f, [$n, 'Just this once']);
    is($rc, 0, 'answered') or diag $out;
    like(record_of($f), qr/\A$n->{id}\t:message:[0-9a-f]{16}\tgeneric\n\z/, 'for that message alone');
    ($rc, $out) = commit($f, $msg);
    is($rc, 0, 'the same commit goes through') or diag $out;
    ($rc) = commit($f, "$msg, again");
    git_must($f->{repo}, 'commit', '-q', '--allow-empty', '-m', 'a clean one');
    isnt((commit_empty($f, "$msg, again"))[0], 0, 'another message with it is asked about');

    stage($f, 'a.md', "see $HOMEISH\n");
    stage($f, 'host.md', "on $TERM\n");
    ($rc, $out) = commit($f, 'two');
    isnt($rc, 0, 'a file with a home path and one with a term: refused');
    is(scalar(() = $out =~ /^Privacy finding/mg), 1, 'only the home path is a question');
    like($out, qr/^Just this once: only this file\./m, 'for that file');
    unlike($out, qr/reword it if you can/, 'and rewording is not suggested for a file');
    my ($clear) = grep { $_->{kind} eq 'clear' } noted_of($f);
    ($rc, $out) = tap($f, [$clear, 'Always fine']);
    is($rc, 1, 'an answer to a listed term: refused');
    like($out, qr/id $clear->{id}: it is private, so it is to be fixed/, 'and says why');

    unlink "$f->{repo}/.git/cwf-privacy-findings";
    ($rc, $out) = run_cmd({ chdir => $f->{repo}, stderr => 'merge' }, "$f->{repo}/$HELPERS/cwf-privacy-check", '--fix-tree');
    ok(!-e "$f->{repo}/.git/cwf-privacy-findings", 'the clean-up of the tree leaves no note');
    unlike($out, qr/^Privacy finding/m, 'and prints no question');
};

sub commit_empty {
    my ($f, $msg) = @_;
    return run_cmd({ chdir => $f->{repo}, stderr => 'merge' }, 'git', 'commit', '-q', '--allow-empty', '-m', $msg);
}

subtest '347 TC-12: each refusal, and one bad answer records none' => sub {
    my $f = install();
    # Two homes, so two ids; one is in two files.
    my $other = $HOMEISH =~ s/zzq-user/zzq-other/r;
    stage($f, 'a.md', "see $HOMEISH\n");
    stage($f, 'b.md', "see $HOMEISH\n");
    stage($f, 'w*.md', "see $other\n");
    isnt((commit($f, 'x'))[0], 0, 'refused');
    my %n = map { $_->{places}[0]{place} => $_ } noted_of($f);
    my ($good, $wild) = @n{'a.md', 'w*.md'};
    is(scalar @{ $good->{places} }, 2, 'one finding for both files');
    my %gone = (%$good, id => '0' x 16);
    for my $c (['an id not in the note', qr/not in the note/, [\%gone, 'Always fine']],
               ['a changed fixed part', qr/CwF's own words/, [$wild, 'Always fine', fixed => 'Privacy finding']],
               ['just this once with no scope', qr/not offered/, [$wild, 'Just this once']],
               ['an unknown choice', qr/not one of the choices/, [$wild, 'Yes']],
               ['an empty reason', qr/reason is empty/, [$wild, 'Always fine', reason => ' ']],
               ['a tab in the reason', qr/no tab/, [$wild, 'Always fine', reason => "a\tb"]],
               ['a long reason', qr/at most 500 bytes/, [$wild, 'Always fine', reason => 'x' x 501]],
               ['an invisible reason', qr/invisible character/, [$wild, 'Always fine', reason => "a\x{200b}b"]]) {
        my ($name, $re, $bad) = @$c;
        my ($rc, $out) = tap($f, [$good, 'Always fine'], $bad);
        is($rc, 1, "$name: refused");
        like($out, qr/id $bad->[0]{id}: .*$re/, "$name: named by id, with the cause");
        is(record_of($f), '', "$name: the good answer beside it is not recorded");
    }
    is((tap($f, [$good, 'No'], [$good, 'No']))[0], 1, 'an id answered twice: refused');
    is((tap($f, [$good, 'No'], [$wild, 'No']))[0], 0, 'all No: nothing to do');
    is(record_of($f), '', 'and nothing recorded');

    my $settings = must_read_text("$f->{repo}/.claude/settings.json");
    write_file("$f->{repo}/.claude/settings.json", '{}');
    my ($rc, $out) = tap($f, [$good, 'Always fine']);
    like($out, qr/ledger is not trusted here.*nothing was recorded/s, 'an untrusted ledger: refused');
    write_file("$f->{repo}/.claude/settings.json", $settings);
    write_file("$f->{repo}/.privgrep-allow", "not a line\n");
    ($rc, $out) = tap($f, [$good, 'Always fine']);
    is($rc, 1, 'a record that does not parse: refused');
    is(record_of($f), "not a line\n", 'and left alone');
    unlink "$f->{repo}/.privgrep-allow";

    ($rc, $out) = tap($f, [$good, 'Always fine']);
    is($rc, 0, 'always fine: recorded') or diag $out;
    is(record_of($f), "$good->{id}\t**\tgeneric\n", 'for every path');
    ($rc, $out) = tap($f, [$good, 'Just this once', reason => 'these two']);
    is($rc, 0, 'just this once after it: recorded') or diag $out;
    like($out, qr/also accepted always, and that entry still stands.*--revoke=$good->{id}/, 'with how to end the wider one');

    stage($f, 'b.md', "gone\n");
    ($rc, $out) = tap($f, [$good, 'Always fine', reason => 'late']);
    is($rc, 1, 'a finding no longer where the note says: refused');
    like($out, qr/no longer found where it was/, 'and says so');
};

subtest '347 TC-11, TC-13: at the terminal' => sub {
    plan skip_all => 'no util-linux script(1), so no terminal to answer at' unless $HAVE_TTY;
    my $f = install();
    my $other = $HOMEISH =~ s/zzq-user/zzq-other/r;
    stage($f, 'a.md', "see $HOMEISH\n");
    stage($f, 'b.md', "see $other\n");
    commit($f, 'x');
    my %n = map { $_->{places}[0]{place} => $_ } noted_of($f);
    my @order = map { $_->{places}[0]{place} } noted_of($f);
    my %answer = ('a.md' => ['j', 'an example'], 'b.md' => ['x', 'a', '', 'a public name']);
    my @say = map { @{ $answer{$_} } } @order;
    my ($rc, $out) = typed($f, [@say, 'accept 1']);
    is($rc, 1, 'a wrong confirmation: refused') or diag $out;
    my ($trc, $tout) = typed($f, [], ">'$f->{tmp}/out'");
    is($trc, 1, 'only the input is a terminal: refused');
    like($tout, qr/its input or output is not one/, 'and says so');
    is(record_of($f), '', 'and nothing recorded');
    ($rc, $out) = typed($f, [@say]);
    is(record_of($f), '', 'no confirmation: nothing recorded');
    ($rc, $out) = typed($f, [@say, 'accept 2']);
    is($rc, 0, 'confirmed') or diag $out;
    like($out, qr/This will be recorded:\n  \*\* ALWAYS FINE.*?$n{'b.md'}{id}.*?  Just this once: id $n{'a.md'}{id}/s,
         'the list has always-fine first, and marked');
    is(record_of($f), "$n{'b.md'}{id}\t**\ta public name\n$n{'a.md'}{id}\ta.md\tan example\n", 'both recorded at once');
    ($rc, $out) = commit($f, 'x');
    is($rc, 0, 'and the commit goes through') or diag $out;

    # The baseline: the tree's findings, each for its own file. The seed report's
    # term is not acceptable, so it is summarised.
    my $third = $HOMEISH =~ s/zzq-user/zzq-third/r;
    stage($f, 'c.md', "see $third\n");
    stage($f, 'd.md', "see $third\n");
    # The fixture install's own files hold a few too.
    ($rc, $out) = typed($f, ['no'], '--baseline');
    my ($count) = $out =~ /Type '(accept \d+)'/;
    ($rc, $out) = typed($f, [$count // ''], '--baseline');
    is($rc, 1, 'baseline: exit 1 while a term is left') or diag $out;
    like($out, qr/recorded, and staged/, 'but the rest is recorded');
    like($out, qr/^not baselined: 1 x core\/private-term \[id [0-9a-f]{16}\]: it must be removed\n    first at \S/m,
         'what cannot be accepted is summarised, with a count and the first place');
    unlike($out, qr/\Q$TERM\E/, 'and no line holds the term');
    unlike($out, qr/\bedit/, 'editing a reason is not suggested');
    like(record_of($f), qr/^([0-9a-f]{16})\tc\.md\tbaseline\n\1\td\.md\tbaseline\n\z/m, 'an entry for each file');
    unlike(record_of($f), qr/\t\*\*\tbaseline/, 'none for every path');
    ($rc, $out) = typed($f, [], '--baseline');
    like($out, qr/no new entries to accept/, 'run again: nothing new');
};

subtest '347 TC-17, TC-20: an answer in the dialog is recorded by the hook' => sub {
    my $f = install();
    my $hooks = '.cwf/scripts/hooks';
    write_file("$f->{repo}/$hooks/$_", must_read_text("$REPO/$hooks/$_"), 0700)
        for qw(posttooluse-owner-tap pretooluse-bash-tool-check);
    my $q = sub {
        my ($n) = @_;
        my $w = CWF::Privacy::note_wording($n);
        return { question => "From a manual.\nReason: an example \x{2014} generic\n$w->{fixed}", header => 'Privacy',
                 multiSelect => JSON::PP::false, options => [map { +{ label => $_->[0] } } @{ $w->{choices} }] };
    };
    my $hook = sub {
        my ($name, %with) = @_;
        my (undef, $out) = run_cmd({ chdir => $f->{tmp}, stdin => JSON::PP->new->ascii->encode(
            { tool_name => 'AskUserQuestion', session_id => 's', %with }) }, "$f->{repo}/$hooks/$name");
        return '' unless length($out // '');
        my $h = JSON::PP->new->decode($out)->{hookSpecificOutput};
        return $h->{additionalContext} // $h->{permissionDecisionReason};
    };
    my $answer = sub {
        my ($qs, $choices, %with) = @_;
        my %a = ref $choices eq 'HASH' ? %$choices : map { $qs->[$_]{question} => $choices->[$_] } 0 .. $#$qs;
        return $hook->('posttooluse-owner-tap', tool_input => { questions => $qs, answers => \%a },
                       tool_response => { questions => $qs, answers => \%a, annotations => {}, %with });
    };
    # Three findings in files, then one in the message.
    stage($f, "$_.md", 'see ' . ($HOMEISH =~ s/zzq-user/zzq-$_/r) . "\n") for qw(one two three);
    isnt((commit($f, "about $HOMEISH"))[0], 0, 'refused');
    my @file = noted_of($f);
    is(scalar @file, 3, 'three findings in files');
    my @qs = map { $q->($_) } @file;
    is($hook->('pretooluse-bash-tool-check', hook_event_name => 'PreToolUse', tool_input => { questions => \@qs }), '',
       'the questions may be shown');
    like($hook->('pretooluse-bash-tool-check', hook_event_name => 'PreToolUse', tool_input => {
        questions => [{ %{ $qs[0] }, question => $qs[0]{question} =~ s/never raised/hardly raised/r }] }),
        qr/not what CwF printed/, 'one with other words may not');

    my $none = sub {
        my ($name, $want, @args) = @_;
        my $said = $answer->(@args);
        ref $want ? like($said, $want, "$name: says why") : is($said, $want, "$name: says nothing");
        is(record_of($f), '', "$name: nothing is recorded, for any");
    };
    my @ok = ('Always fine', 'Just this once', 'No');
    $none->('all No', '', \@qs, ['No', 'No', 'No']);
    $none->('own words', qr/Nothing was recorded.*own words.*\n! \S+cwf-privacy-accept\z/s, \@qs, [@ok[0, 1], 'what is it?']);
    $none->('own words alone', '', \@qs, [('what is it?') x 3]);
    $none->('a note', qr/added a note/, \@qs, \@ok, annotations => { $qs[0]{question} => { notes => 'hm' } });
    $none->('a missing answer', qr/one answer to each/, \@qs, { $qs[0]{question} => 'Always fine' });
    $none->('an answer to something else', qr/one answer to each/, \@qs,
            { (map { $qs[$_]{question} => $ok[$_] } 0, 1), Other => 'No' });
    $none->('a timeout', '', \@qs, \@ok, afkTimeoutMs => 60000);
    my $note = must_read_text("$f->{repo}/.git/cwf-privacy-findings");
    write_file("$f->{repo}/.git/cwf-privacy-findings", $note =~ s/one\.md/two.md/gr);
    $none->('a note changed since the question', qr/not what CwF printed/, \@qs, \@ok);
    write_file("$f->{repo}/.git/cwf-privacy-findings", $note);

    my $said = $answer->(\@qs, \@ok);
    like($said, qr/\AThe owner answered, and CwF recorded it\..*Commit without naming paths/s, 'recorded, with what is next');
    is(record_of($f), "$file[0]{id}\t**\tan example \x{2014} generic\n"
                    . "$file[1]{id}\t$file[1]{places}[0]{place}\tan example \x{2014} generic\n", 'each as it was answered');
    my ($rc, $out) = commit($f, "about $HOMEISH");
    is($rc, 1, 'the one answered No still refuses the commit');
    $answer->([$q->(noted_of($f))], ['Always fine']);
    ($rc, $out) = commit($f, "about $HOMEISH");
    isnt($rc, 0, 'then the message is refused');
    like($answer->([$q->(noted_of($f))], ['Just this once']), qr/recorded it/, 'and waived');
    ($rc, $out) = commit($f, "about $HOMEISH");
    is($rc, 0, 'the same commit goes through') or diag $out;

    # Failing and slow.
    stage($f, 'four.md', "see " . ($HOMEISH =~ s/zzq-user/zzq-four/r) . "\n");
    commit($f, 'x');
    my @last = ([$q->(noted_of($f))], ['Always fine']);
    my $settings = must_read_text("$f->{repo}/.claude/settings.json");
    write_file("$f->{repo}/.claude/settings.json", '{}');
    like($answer->(@last), qr/did not finish recording it\. It failed, with exit code 1\..*not trusted here.*\n! \S+cwf-privacy-accept\z/s,
         'a failure names the plain terminal command');
    write_file("$f->{repo}/.claude/settings.json", $settings);
    write_file("$f->{repo}/$HELPERS/cwf-privacy-accept", "#!/bin/sh\nsleep 30\n", 0700);
    like($answer->(@last), qr/It was stopped after 4 seconds.*\n! \S+cwf-privacy-accept\z/s, 'and so does a timeout');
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
