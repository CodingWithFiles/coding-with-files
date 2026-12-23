#!/usr/bin/env perl
# A submodule and git's ignore settings (Task 335): no setting changes what a
# review round, the closure gate, a seal, a squash or `cwf-seal work` answers,
# and a submodule git left unstaged stops them. The helpers are the real ones.
#
# The expected answers are those of the same steps on a repository with no
# setting, so they are measured on this git, never written by hand.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(remove_tree);
use Cwd ();
use CWFTest::Fixtures qw(write_file must_read_text must_read_json run_cmd isolate_git);
use CWF::IO ();
use CWF::Seal ();
CWFTest::Fixtures::tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $ROOT    = Cwd::realpath("$FindBin::Bin/..");
my $HELPERS = "$ROOT/.cwf/scripts/command-helpers";
my $home    = tempdir(CLEANUP => 1);
local %ENV = %ENV;
isolate_git($home);
$CWF::Seal::HOME = $home;
$ENV{PERL5LIB} = "$ROOT/t/lib";
$ENV{PERL5OPT} = '-MCWFTest::PrivacyHome';
$ENV{CWFTEST_PRIVACY_HOME} = $home;
# Fixed, so a submodule's commits have the same ids in every repository.
$ENV{"GIT_$_"} = '2026-01-01T00:00:00Z' for qw(AUTHOR_DATE COMMITTER_DATE);
my $orig = Cwd::getcwd();
END { chdir $orig if defined $orig }

my $T    = 'implementation-guide/7-feature-x';
my $CP   = 'Task 7: Complete implementation exec phase';
my $ATTR = '--co-developed-by=A Model a-model-1';
my @PLACES = ('.gitmodules', 'submodule.<name>.ignore', 'diff.ignoreSubmodules');
my ($repo, $sub);

sub git { my ($rc, $out, $err) = run_cmd({}, 'git', @_); die "git @_: $rc $err" if $rc; chomp $out; $out }
git('config', '--global', 'user.email', 't@example.com');
git('config', '--global', 'user.name', 'T');
git('config', '--global', 'commit.gpgSign', 'false');

sub in_sub { my ($rc, undef, $err) = run_cmd({ chdir => $sub }, 'git', @_); die "git @_: $err" if $rc }
sub make_sub {
    ($sub) = @_;
    write_file("$sub/f", "1\n");
    in_sub('init', '-q', '-b', 'main');
    in_sub('add', 'f');
    in_sub('commit', '-qm', 'one');
}
sub head { git('rev-parse', 'HEAD') }
sub task { return { full_path => "$repo/$T", num => '7' } }

# A repository on task 7's branch whose exec chain is waived, so nothing in it is
# unreviewed. %o: place and value of an ignore setting; path of the submodule;
# absent => 1 leaves the submodule out; version; config => the project config.
sub repo {
    my (%o) = @_;
    my ($place, $path, $version) = ($o{place} // '', $o{path} // 'vendor/sub', $o{version} // '2.2');
    $repo = Cwd::abs_path(tempdir(CLEANUP => 1));
    chdir $repo or die;
    CWFTest::Fixtures::scratch_leaf($repo, 7);
    git('init', '-q', '-b', 'main');
    mkdir "$repo/.cwf";    # its diagnostics stay out of the shared log
    write_file("$repo/.git/info/exclude", ".cwf/\n");
    write_file("$repo/.gitmodules", "[submodule \"s\"]\n\tpath = $path\n\turl = ./x\n"
        . ($place eq '.gitmodules' ? "\tignore = $o{value}\n" : ''));
    git('config', 'submodule.s.ignore', $o{value})   if $place eq 'submodule.<name>.ignore';
    git('config', 'diff.ignoreSubmodules', $o{value}) if $place eq 'diff.ignoreSubmodules';
    write_file("$repo/lib/x.pm", "1\n");
    write_file("$repo/implementation-guide/cwf-project.json", $o{config}) if $o{config};
    git('add', '--', '.gitmodules', 'lib', $o{config} ? 'implementation-guide' : ());
    make_sub("$repo/$path");
    git('-c', 'advice.addEmbeddedRepo=false', '--literal-pathspecs', 'add', '-f', '--', $path) unless $o{absent};
    git('commit', '-qm', 'base');
    my $line = CWFTest::Fixtures::baseline_line($repo);
    git('checkout', '-q', '-b', 'feature/7-x');
    for my $f (qw(a-task-plan b-requirements-plan c-design-plan d-implementation-plan e-testing-plan
                  f-implementation-exec g-testing-exec j-retrospective)) {
        write_file("$repo/$T/$f.md", "# X\n**Task**: 7 (feature)\n\n## Task Reference\n"
            . "- **Template Version**: $version\n" . ($f =~ /\Aa/ ? $line : '')
            . "\n## Status\n**Status**: " . ($f =~ /\Aj/ ? 'In Progress' : 'Finished') . "\n");
    }
    git('add', '--', $T);
    git('commit', '-qm', 'task 7');
    CWF::Seal::seal_waiver(task(), 'f', head()) if $version eq '2.2';
    return;
}

# What each state does to the submodule in the working tree; [stage] what makes
# the index follow, whatever is set.
my %STATE = (
    added    => [sub { }, sub { git('-c', 'advice.addEmbeddedRepo=false', 'add', '-f', '--', 'vendor/sub') }],
    removed  => [sub { remove_tree($sub) }, sub { git('rm', '-q', '--cached', '--', 'vendor/sub') }],
    moved    => [sub { in_sub('commit', '-q', '--allow-empty', '-m', 'two') },
                 sub { git('add', '-f', '--', 'vendor/sub') }],
    edited   => [sub { write_file("$sub/f", "edited\n") }],
    untracked => [sub { write_file("$sub/new", "x\n") }],
);

# ---- the answers ---------------------------------------------------------------
sub closure { return shown(join ' | ', CWF::Seal::closure(task(), 'f', @_)) }
sub hook {
    write_file("$repo/.git/msg", "$CP\n");
    my ($rc, undef, $err) = run_cmd({}, "$HELPERS/cwf-commit-closure-check", "--message=$repo/.git/msg");
    return shown("$rc $err");
}
sub shown { my ($s) = @_; return $s =~ s/\Q$repo\E/REPO/gr =~ s/[0-9a-f]{40}/SHA/gr }
# A round's answer (a v2.1 task keeps only plan rounds): its refusal, or the diff the reviewers read and its counts.
sub round {
    my $stem = $_[0] // 'implementation-exec';
    my ($rc, $out, $err) = run_cmd({}, "$HELPERS/security-review-changeset", "--phase-stem=$stem", '--task-num=7');
    return shown("$rc $err") if $rc;
    my ($file) = $out =~ /^security-review-changeset: wrote \d+ lines to (.+)$/m or die "no artefact: $out$err";
    my $body = must_read_text($file) =~ s/\A.*^# changeset-context: end\n//msr;
    my ($count) = "$out$err" =~ /^(reviewed \d+ files, \d+ lines \(\d+ production\))/m;
    $count .= ', includes uncommitted' if "$out$err" =~ /^reviewed .*, includes uncommitted/m;
    return "$count\n$body";
}
sub work {
    my ($letter, @more) = @_;
    my $h = head();
    my ($rc, $out, $err) = run_cmd({}, "$HELPERS/cwf-seal", 'work', '7', $letter // 'f', $ATTR, @more);
    return { rc => $rc, out => shown($out), err => shown($err), moved => head() ne $h ? 1 : 0 };
}

# Every FR1 answer for one state, in the order a change goes through: on disk,
# staged, committed.
sub answers {
    my ($state, %setting) = @_;
    repo(%setting, absent => $state eq 'added');
    my ($change, $stage) = @{ $STATE{$state} };
    my %a;
    $change->();
    @a{'on disk: round', 'on disk: gate'} = (round(), closure());
    return \%a unless $stage;
    $stage->();
    @a{'staged: round', 'staged: gate', 'staged: commit hook'} = (round(), closure(), hook());

    # A waiver commit that carries the change: a seal may change no such file.
    my $h = head();
    git('update-ref', 'HEAD', git('commit-tree', '-p', $h, '-m',
        "x\n\nCwF-Seal: waiver\nCwF-Phase: f\nCwF-Start: " . git('log', '-1', '--format=%H', $h)
        . "\nCwF-End: $h", git('write-tree')));
    $a{'in a seal commit: gate'} = closure();
    git('update-ref', 'HEAD', $h);

    my $w = work();
    $a{'staged: cwf-seal work'} = "$w->{rc} $w->{moved} $w->{out}";
    git('commit', '-qm', 'f work') unless $w->{moved};
    @a{'committed: round', 'committed: gate', 'committed: squash', 'committed: squash, at a commit',
       'committed: commit hook'}
        = (round(), closure(), closure(squash => 1), closure(squash => 1, end => head()), hook());
    git('commit', '-q', '--allow-empty', '-m', $CP);
    $a{'committed: phase reads as'} = shown(join ' ', map { $_ // '-' }
        CWF::Seal::phase_close_state(task(), 'f-implementation-exec.md'));
    return \%a;
}

# answers() for each setting, side by side in child processes: for speed only.
sub answers_for {
    my ($state, @settings) = @_;
    my @children = map {
        my ($setting, $out) = ($_, tempdir(CLEANUP => 1) . '/answers');
        my $pid = fork() // die "fork: $!";
        unless ($pid) {
            CWF::IO::write_json($out, answers($state, @$setting), mode => 0600);
            exit 0;
        }
        [$pid, $out];
    } @settings;
    return map { waitpid($_->[0], 0); die "a child failed\n" if $?; must_read_json($_->[1]) } @children;
}

for my $state (qw(added removed moved)) {
    my ($want, @got) = answers_for($state, [], map { [place => $_, value => 'all'] } @PLACES);
    subtest "TC-2..5, TC-12: $state, no setting" => sub {
        for my $k (sort keys %$want) {
            next if $state eq 'added' && $k =~ /\Aon disk/;    # an untracked repository is not work under review
            my $re = $k =~ /cwf-seal work/     ? qr/\A0 1 .*^committed SHA/ms
                   : $k eq 'committed: round' ? qr/\Areviewed 1 files.*^[-+]Subproject commit /ms
                   : $k =~ /reads as/          ? qr/\A- .*work changed.*vendor\/sub/
                   :                             qr/vendor\/sub/;
            like($want->{$k}, $re, $k);
        }
    };
    for my $place (@PLACES) {
        my $got = shift @got;
        subtest "TC-2..5, TC-12: $state, `all` in $place" => sub {
            is($got->{$_}, $want->{$_}, $_) for sort keys %$want;
        };
    }
}

subtest 'TC-6: an edited submodule, and one holding only an untracked file' => sub {
    for my $c (['edited', 'dirty'], ['untracked', 'none']) {
        my ($state, $value) = @$c;
        my @settings = map { my $p = $_; map { [place => $p, value => $_] } 'all', $value } @PLACES;
        my ($want, @got) = answers_for($state, [], @settings);
        for my $k (sort keys %$want) {
            if ($state eq 'edited') { like($want->{$k}, qr/vendor\/sub/, "edited, no setting: $k names it") }
            else                    { unlike($want->{$k}, qr/vendor\/sub/, "untracked-only, no setting: $k does not") }
        }
        is_deeply(shift @got, $want, "$state, `$_->[3]` in $_->[1]") for @settings;
    }
};

subtest 'TC-6: the advice for an edited submodule clears the refusal' => sub {
    repo(place => '.gitmodules', value => 'all');
    $STATE{edited}[0]->();
    like($_, qr/commit or put away the changes inside it/, 'the refusal says what to do')
        for round(), closure();
    in_sub('commit', '-qam', 'edit');
    is(work()->{moved}, 1, 'committed inside, cwf-seal work takes the new commit');
    like(round(), qr/\Areviewed 1 files/, 'and the round opens');

    repo(place => '.gitmodules', value => 'all');
    $STATE{edited}[0]->();
    in_sub('checkout', '--', 'f');
    like(round(), qr/\Areviewed 0 files/, 'put away, the round opens');
    is(closure(), '', 'and the gate passes');
};

# ---- a git that does not stage the submodule ------------------------------------
# A stand-in first on PATH. SHIM_SKIP: `add` without -f leaves that tracked
# submodule's entry as it was, as git does from the release that honours
# ignore=all when staging. SHIM_FAIL / SHIM_GARBLE: a call whose arguments match
# fails / answers what no reader can parse.
my $bin = tempdir(CLEANUP => 1);
{
    my ($real) = grep { -x } map { "$_/git" } split /:/, $ENV{PATH};
    my $perl = $^X;
    write_file("$bin/git", <<"END", 0755);
#!$perl
use strict;
my \$all = join ' ', \@ARGV;
my (\$skip, \$fail, \$garble) = \@ENV{qw(SHIM_SKIP SHIM_FAIL SHIM_GARBLE)};
exit 128 if length \$fail && \$all =~ /\$fail/;
if (length \$garble && \$all =~ /\$garble/) { print "garbled\\0x\\0"; exit 0 }
if (length \$skip && (grep { \$_ eq 'add' } \@ARGV) && !grep { \$_ eq '-f' } \@ARGV) {
    my \$entry = sub { open my \$p, '-|', '$real', '--literal-pathspecs', 'ls-files', '-s', '-z', '--', \$skip or die;
                     local \$/; my \$o = <\$p>; close \$p; \$o // '' };
    my \$was = \$entry->();
    system '$real', \@ARGV;
    my \$rc = \$? >> 8;
    if (length \$was && length \$entry->()) {
        my (\$mode, \$id) = split / /, \$was;
        system '$real', 'update-index', '--cacheinfo', "\$mode,\$id,\$skip";
    }
    exit \$rc;
}
exec '$real', \@ARGV;
END
}
sub with_git(&%) {
    my ($code, %shim) = @_;
    local $ENV{PATH} = "$bin:$ENV{PATH}";
    local @ENV{map { "SHIM_$_" } keys %shim} = values %shim;
    return $code->();
}
my @ALL = (place => '.gitmodules', value => 'all');
sub replace_file { unlink "$repo/lib/x.pm" or die; make_sub("$repo/lib/x.pm") }

subtest 'TC-7: v2.2, staging leaves the submodule out' => sub {
    repo(@ALL);
    $STATE{moved}[0]->();
    write_file("$repo/lib/x.pm", "2\n");
    with_git {
        my $w = work();
        is($w->{rc}, 1, 'cwf-seal work stops');
        like($w->{err}, qr/\Acwf-seal: .*vendor\/sub.*nothing was committed/s, 'it names the submodule');
        like($w->{err}, qr/git add -f -- <path>/, 'and says how to stage it');
        unlike($w->{out}, qr/nothing to commit/, 'it does not say there is nothing to commit');
        is($w->{moved}, 0, 'nothing was committed');
        like(round(), qr/\A1 .*uncommitted: work under review differs from HEAD \(lib\/x\.pm, vendor\/sub\).*git add -f/s,
             'the round refuses, naming it');
        like(closure(), qr/vendor\/sub.*git add -f/, 'so does the gate');
        git('add', '-f', '--', 'vendor/sub');
        is(work()->{moved}, 1, 'after the advice, cwf-seal work commits');
        like(round(), qr/\Areviewed 2 files.*Subproject commit/s, 'and the round opens with both changes');
    } SKIP => 'vendor/sub';

    repo(@ALL);
    replace_file();
    my $w = with_git(sub { work() }, SKIP => 'lib/x.pm');
    is($w->{rc}, 1, 'a file replaced by a submodule: cwf-seal work stops');
    like($w->{err}, qr/\Acwf-seal: .*lib\/x\.pm.*nothing was committed.*git add -f/s, 'and names it');
};

subtest 'TC-8: v2.1, staging leaves the submodule out' => sub {
    repo(@ALL, version => '2.1');
    replace_file();
    like(with_git(sub { round('implementation-plan') }, SKIP => 'lib/x.pm'),
         qr/\A1 .*^security-review-changeset: .*lib\/x\.pm.*no review round is opened/ms,
         'a file replaced by a submodule: the round stops, naming it');

    for my $where ('the main checkout', 'a linked worktree') {
        repo(@ALL, version => '2.1');
        my $main = $repo;
        if ($where ne 'the main checkout') {
            my $wt = Cwd::abs_path(tempdir(CLEANUP => 1)) . '/wt';
            git('worktree', 'add', '-q', '-b', 'feature/7-y', $wt);
            chdir $wt or die;
            make_sub("$wt/vendor/sub");
        }
        $STATE{moved}[0]->();
        with_git {
            my $r = round('implementation-plan');
            like($r, qr/\A1 .*^security-review-changeset: .*vendor\/sub.*no review round is opened/ms, "$where: the round stops, naming it");
            like($r, qr/git add -f -- <path>/, "$where: and says how to stage it");
            git('add', '-f', '--', 'vendor/sub');
            like(round('implementation-plan'), qr/\Areviewed [^\n]*, includes uncommitted\n.*Subproject commit/s, "$where: after the advice it opens with the change");
        } SKIP => 'vendor/sub';
        chdir $main or die;
    }
};

subtest 'TC-9: what does not stop' => sub {
    repo(@ALL);
    $STATE{edited}[0]->();
    write_file("$repo/lib/x.pm", "2\n");
    is(work()->{moved}, 1, 'work beside an edited submodule is committed');

    repo(@ALL);
    $STATE{moved}[0]->();
    write_file("$repo/$T/d-implementation-plan.md", must_read_text("$repo/$T/d-implementation-plan.md") . "\nmore\n");
    is(with_git(sub { work('d') }, SKIP => 'vendor/sub')->{moved}, 1,
       'a planning phase commits beside a moved submodule');

    repo(@ALL, version => '2.1',
         config => '{"security":{"review":{"exclude-paths":{"review":["vendor/**"]}}}}' . "\n");
    $STATE{moved}[0]->();
    like(with_git(sub { round('implementation-plan') }, SKIP => 'vendor/sub'), qr/\Areviewed /,
         'a v2.1 round with an exclusion rule over it opens');
};

subtest 'TC-10: a submodule whose name reads as a pattern' => sub {
    my $name = 'v[1]*';
    repo(@ALL, path => $name);
    $STATE{moved}[0]->();
    for my $as ($name, "./$name", "$repo/$name") {
        my $w = with_git(sub { work('d', "--add=$as") }, SKIP => $name);
        my $what = $as eq "$repo/$name" ? 'the absolute path' : $as;
        is($w->{rc}, 1, "cwf-seal work --add, given $what, stops");
        like($w->{err}, qr/\Q$name\E.*nothing was committed/s, 'and names it');
    }
};

subtest 'TC-11: a check that cannot run stops' => sub {
    repo();
    write_file("$repo/lib/x.pm", "2\n");
    for my $c (['the submodule check fails', FAIL => 'ignore-submodules=dirty'],
               ['the submodule check answers nonsense', GARBLE => 'ignore-submodules=dirty'],
               ['the staged check fails', FAIL => 'diff .*--cached --quiet']) {
        my ($what, @shim) = @$c;
        my $w = with_git(sub { work() }, @shim);
        is($w->{rc}, 1, "$what: cwf-seal work exits 1");
        like($w->{err}, qr/^cwf-seal: .*nothing was committed/m, "$what: it says so");
        is($w->{moved}, 0, "$what: nothing was committed");
    }
    repo(version => '2.1');
    for my $k (qw(FAIL GARBLE)) {
        like(with_git(sub { round('implementation-plan') }, $k => 'ignore-submodules=dirty'),
             qr/\A1 .*^security-review-changeset: .*no review round is opened/ms, "$k: a v2.1 round stops");
    }
};

subtest 'TC-13: the command the changelog gives' => sub {
    repo(@ALL);
    my %did;
    my $commit = sub { my ($what) = @_; git('commit', '-qm', $what); $did{ git('rev-parse', '--short', 'HEAD') } = $what };
    git('checkout', '-q', '-b', 'side');
    $STATE{moved}[0]->();
    $STATE{moved}[1]->();
    $commit->('moved');
    $STATE{removed}[1]->();
    $commit->('removed');
    git('checkout', '-q', 'feature/7-x');
    write_file("$repo/lib/x.pm", "2\n");
    git('add', 'lib/x.pm');
    $commit->('file only');
    my @listed = git('log', '--all', '-m', '--oneline', '--raw', '--ignore-submodules=none',
                     '-G^Subproject commit ') =~ /^[0-9a-f]+ (.+)$/mg;
    is_deeply([sort @listed], ['base', 'moved', 'removed'], 'it lists each add, move and removal, on any branch');
};

subtest 'TC-14: git status with a hidden submodule' => sub {
    for my $state (qw(moved edited untracked)) {
        my @want;
        for my $s ([], map { [place => $_, value => 'all'] } @PLACES) {
            repo(@$s);
            $STATE{$state}[0]->();
            my ($recs) = CWF::Common::status_records({ chdir => $repo }, [], 'vendor');
            push @want, $recs;
            is_deeply($recs, $want[0], "$state: " . (@$s ? "`all` in $s->[1]" : 'no setting'));
        }
        is(scalar @{ $want[0] }, 1, "$state: listed");
    }

    # cwf-manage's list of uncommitted changes, before an update replaces them.
    write_file("$home/dirty", "#!$^X\nuse lib '$ROOT/.cwf/lib';\nrequire '$ROOT/.cwf/scripts/cwf-manage';\n"
        . "print \"\$_\\n\" for dirty_records(\@ARGV, []);\n", 0755);
    for my $state (qw(moved edited untracked)) {
        for my $s ([], map { [place => $_, value => 'all'] } @PLACES) {
            repo(@$s, path => '.cwf/sub');
            $STATE{$state}[0]->();
            my ($rc, $out, $err) = run_cmd({}, "$home/dirty", $repo);
            is("$rc $out", "0  M .cwf/sub\n", "cwf-manage, $state: " . (@$s ? "`all` in $s->[1]" : 'no setting'))
                or diag $err;
        }
    }
};

chdir $orig;
done_testing;
