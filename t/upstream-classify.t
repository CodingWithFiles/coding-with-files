#!/usr/bin/env perl
# CWF::Upstream::classify against fixture repositories (Task 309, d- Step 2.3;
# e- TC-1 to TC-6, TC-10, TC-11, TC-17, NFR5).
#
# Each fixture: a source repository with releases R1 and R2 in the source
# layout; an install repository whose Baseline commit C0 holds R1 laid down
# with its install record; an anchor C1 that adds the task plan naming C0; and
# an end tree that lays R2 down over it.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file isolate_git commit_all create_git_repo);
use CWF::Common ();
use CWF::Upstream qw(classify);
CWFTest::Fixtures::tap_utf8();

plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $PLAN = 'implementation-guide/1-feature-t/a-task-plan.md';

sub g {
    my ($dir, @args) = @_;
    my ($out, $code) = CWF::Common::capture_git({ chdir => $dir, stderr => 'discard' }, @args);
    die "git @args in $dir exited $code\n" if $code;
    chomp $out;
    return $out;
}

my %R1 = ('.cwf/a' => 'a1', '.cwf/drop' => 'd', '.cwf/scripts/x' => ["x\n", 0755],
          '.cwf/security/script-hashes.json' => 'h1', '.claude/skills/cwf-s/SKILL.md' => 's1');
my %R2 = ('.cwf/a' => 'a2', '.cwf/new' => 'n', '.cwf/scripts/x' => ["x\n", 0755],
          '.cwf/security/script-hashes.json' => 'h2', '.claude/skills/cwf-s/SKILL.md' => 's1');

sub put {
    my ($root, $rel, $spec) = @_;
    my ($text, $mode) = ref $spec ? @$spec : ($spec, 0644);
    write_file("$root/$rel", $text, $mode);
}

# One source repository for every fixture, so release ids are shared. Its root
# is its own (no shared README commit): a real release shares no history with
# the install, and classify refuses one that does.
my $SRC = tempdir(CLEANUP => 1);
g($SRC, 'init', '-q');
g($SRC, 'config', $_->[0], $_->[1]) for ['user.email', 'src@example.com'], ['user.name', 'Src'];
write_file("$SRC/NOTICE", "source\n");
my $EMPTY_REL = commit_all($SRC, 'source root', 1_600_000_000);    # nothing under the trees
my %rel;
for my $name ('R1', 'R2') {
    remove_tree("$SRC/.cwf", "$SRC/.claude");
    my $files = $name eq 'R1' ? \%R1 : \%R2;
    put($SRC, $_, $files->{$_}) for keys %$files;
    $rel{$name} = commit_all($SRC, $name, 1_600_000_000);
}

my %MAP = map { @$_ } CWF::Upstream::source_pairs();
sub dest_of { my ($s) = @_; for (sort keys %MAP) { return $MAP{$_} . substr($s, length $_) if index($s, "$_/") == 0 } die $s }

sub lay {
    my ($repo, $files, $sha, $ref) = @_;
    remove_tree(map { "$repo/$_" } values %MAP);
    put($repo, dest_of($_), $files->{$_}) for keys %$files;
    write_file("$repo/.cwf/version",
        "cwf_version=$ref\ncwf_method=read-tree\ncwf_ref=$ref\ncwf_sha=$sha\n");
}

sub plan_text {
    my ($base) = @_;
    return "# T - Task Plan\n\n## Task Reference\n- **Task ID**: internal-1\n"
         . "- **Baseline Commit**: $base\n- **Template Version**: 2.2\n\n## Goal\nx\n";
}

# build(%o) -> { repo, anchor, end, base }
#   c0       => sub { $repo }   before the Baseline commit
#   end      => sub { $repo }   after R2 is laid down, before the end tree
#   base     => sub { $c0 }     the Baseline value written in the plan
#   no_plan  => 1               the anchor is C0 itself
sub build {
    my (%o) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1));
    g($repo, 'fetch', '-q', $SRC, '+refs/heads/*:refs/remotes/src/*');
    lay($repo, \%R1, $rel{R1}, 'v1');
    $o{c0}->($repo) if $o{c0};
    my $c0 = commit_all($repo, 'install R1');
    my $anchor = $c0;
    unless ($o{no_plan}) {
        write_file("$repo/$PLAN", plan_text($o{base} ? $o{base}->($c0, $repo) : $c0));
        $anchor = commit_all($repo, 'task');
    }
    lay($repo, \%R2, $rel{R2}, 'v2');
    $o{end}->($repo) if $o{end};
    g($repo, 'add', '-A');
    my $end = g($repo, 'write-tree');
    return { repo => $repo, anchor => $anchor, end => $end, base => $c0 };
}

sub run_classify {
    my ($f, %over) = @_;
    return classify(git_root => $f->{repo}, anchor => $f->{anchor}, end => $f->{end},
                    task_plan => $PLAN, %over);
}

sub paths { return [ sort @{ $_[0]{paths} } ] }

subtest 'TC-1: a clean laydown sets aside exactly the release files' => sub {
    my $r = run_classify(build());
    is($r->{state}, 'ok', 'ok');
    is_deeply(paths($r), ['.cwf/a', '.cwf/drop', '.cwf/new'], 'changed, added and dropped files');
    is($r->{sha}, $rel{R2}, 'the release sha');
    is($r->{ref}, 'v2', 'the recorded ref');
    is($r->{cause}, undef, 'no cause');
};

subtest 'TC-8: the release records are never set aside' => sub {
    my $r = run_classify(build());
    ok(!grep({ $_ eq '.cwf/version' || $_ eq '.cwf/security/script-hashes.json' } @{ $r->{paths} }),
       'version and hash records reviewed');
};

subtest 'TC-2: anything not exactly the release is reviewed' => sub {
    my %case = (
        'edited'    => [ sub { write_file("$_[0]/.cwf/a", 'tampered') },        '.cwf/a' ],
        'added'     => [ sub { write_file("$_[0]/.cwf/extra", 'x') },           '.cwf/extra' ],
        'mode only' => [ sub { chmod 0755, "$_[0]/.cwf/a" },                     '.cwf/a' ],
        'symlink'   => [ sub { unlink "$_[0]/.cwf/new"; symlink 'n', "$_[0]/.cwf/new" }, '.cwf/new' ],
        'deleted, still shipped' => [ sub { unlink "$_[0]/.cwf/scripts/x" },    '.cwf/scripts/x' ],
    );
    for my $name (sort keys %case) {
        my ($mut, $path) = @{ $case{$name} };
        my $r = run_classify(build(end => $mut));
        is($r->{state}, 'ok', "$name: ok");
        ok(!grep({ $_ eq $path } @{ $r->{paths} }), "$name: $path reviewed");
    }
};

subtest 'TC-3: a deletion is set aside only for a file the release dropped' => sub {
    my $r = run_classify(build(c0 => sub { write_file("$_[0]/.cwf/local", 'mine') },
                               end => sub { unlink "$_[0]/.cwf/local" }));
    ok(!grep({ $_ eq '.cwf/local' } @{ $r->{paths} }), 'an adopter-added file deleted: reviewed');
    ok(grep({ $_ eq '.cwf/drop' } @{ $r->{paths} }), 'the dropped file still set aside');

    $r = run_classify(build(c0 => sub { write_file("$_[0]/.cwf/drop", 'edited') }));
    ok(!grep({ $_ eq '.cwf/drop' } @{ $r->{paths} }), 'edited before deletion: reviewed');

    my $gone = 'f' x 40;    # an old release that is not local
    $r = run_classify(build(c0 => sub {
        write_file("$_[0]/.cwf/version", "cwf_ref=v1\ncwf_sha=$gone\n") }));
    is($r->{state}, 'ok', 'old release absent: still ok');
    is_deeply(paths($r), ['.cwf/a', '.cwf/new'], 'old release absent: every deletion reviewed');
};

subtest 'TC-4: a fix round from the reviewed end classifies the laydown again' => sub {
    my $f = build();
    # The helper resets set-aside paths to the anchor in E, so round 2's anchor
    # holds round 1's anchor content at those paths, and the new record.
    my $repo = $f->{repo};
    my $round1 = run_classify($f);
    g($repo, 'checkout', '-q', $f->{anchor}, '--', '.cwf');
    unlink "$repo/.cwf/new";
    g($repo, 'add', '-A');
    my $e = commit_all($repo, 'round 1 end E');
    lay($repo, \%R2, $rel{R2}, 'v2');
    g($repo, 'add', '-A');
    my $r = run_classify({ %$f, anchor => $e, end => g($repo, 'write-tree') });
    is_deeply(paths($r), paths($round1), 'same set aside, dropped file included');
};

subtest 'TC-5: mismatched record, downgrade, stray record' => sub {
    my $r = run_classify(build(end => sub {
        write_file("$_[0]/.cwf/version", "cwf_ref=v1\ncwf_sha=$rel{R1}\n") }));
    is_deeply(paths($r), [], 'R2 laid down, R1 named: nothing set aside');

    $r = run_classify(build(end => sub {
        lay($_[0], \%R1, $rel{R1}, 'v1');
        write_file("$_[0]/.cwf/a", 'a1');
        write_file("$_[0]/.cwf/version", "cwf_ref=v0\ncwf_sha=$rel{R2}\n") }));
    is_deeply(paths($r), [], 'a downgrade naming another release: nothing set aside');

    $r = run_classify(build(end => sub {
        lay($_[0], \%R1, $rel{R1}, 'v1');
        write_file("$_[0]/.cwf/extra", 'x');
        write_file("$_[0]/.cwf/version", "cwf_ref=v2\ncwf_sha=$rel{R2}\n") }));
    is_deeply(paths($r), [], 'a stray record over files it did not lay down: nothing set aside');
};

subtest 'TC-6: the gate' => sub {
    my %case = (
        'no install record at the Baseline' => [ c0 => sub { unlink "$_[0]/.cwf/version" } ],
        'no task plan in the anchor'        => [ no_plan => 1 ],
        'Baseline HEAD'                     => [ base => sub { 'HEAD' } ],
        'Baseline a branch name'            => [ base => sub { 'master' } ],
        'Baseline option-shaped'            => [ base => sub { "-$_[0]" } ],
        'historical non-install record'     => [ c0 => sub {
            write_file("$_[0]/.cwf/version", "cwf_version=v0.2.1\n") } ],
        'Baseline not an ancestor of HEAD'  => [ base => sub {
            my ($c0, $repo) = @_;
            g($repo, 'checkout', '-q', '-b', 'side', "$c0^");
            write_file("$repo/.cwf/version", "cwf_sha=$rel{R1}\n");
            my $side = commit_all($repo, 'side');
            g($repo, 'checkout', '-q', '-');
            $side } ],
    );
    for my $name (sort keys %case) {
        my $r = run_classify(build(@{ $case{$name} }));
        is($r->{state}, 'none', $name);
        is_deeply($r->{paths}, [], "$name: nothing set aside");
    }

    # A record added in the window: the Baseline has none.
    my $f = build(c0 => sub { unlink "$_[0]/.cwf/version" });
    is(run_classify($f)->{state}, 'none', 'a record added in the window');
};

subtest 'no CwF-owned change: none, and no further git call' => sub {
    my $f = build();
    my $tree = g($f->{repo}, 'rev-parse', "$f->{anchor}^{tree}");
    is(run_classify($f, end => $tree)->{state}, 'none', 'none');
};

subtest 'TC-10: each cause, past the gate' => sub {
    my %case = (
        'record-absent'      => sub { unlink "$_[0]/.cwf/version" },
        'record-unreadable'  => sub { write_file("$_[0]/.cwf/version", "garbage\n") },
        'sha-malformed'      => sub { write_file("$_[0]/.cwf/version", "cwf_sha=abc\n") },
        'commit-absent'      => sub { write_file("$_[0]/.cwf/version", 'cwf_sha=' . ('e' x 40) . "\n") },
        'release-unreadable' => sub { write_file("$_[0]/.cwf/version", "cwf_sha=$EMPTY_REL\n") },
    );
    for my $cause (sort keys %case) {
        my $r = run_classify(build(end => $case{$cause}));
        is($r->{state}, 'unavailable', "$cause: unavailable");
        is($r->{cause}, $cause, "$cause: the cause");
        is_deeply($r->{paths}, [], "$cause: nothing set aside");
    }
    # A "release" from this repository's own history: an ordinary commit of the
    # edited file, named by the record. Refused, whether HEAD's ancestor or not.
    for my $where ('on HEAD', 'on a side branch') {
        my $r = run_classify(build(end => sub {
            my ($repo) = @_;
            write_file("$repo/.cwf/a", 'tampered');
            g($repo, 'checkout', '-q', '-b', 'side') if $where eq 'on a side branch';
            my $own = commit_all($repo, 'own release');
            g($repo, 'checkout', '-q', '-') if $where eq 'on a side branch';
            write_file("$repo/.cwf/a", 'tampered');
            write_file("$repo/.cwf/version", "cwf_ref=v9.9.9\ncwf_sha=$own\n");
        }));
        is_deeply([@$r{qw(state cause)}], ['unavailable', 'release-in-history'],
                  "release-in-history: a commit $where");
        is_deeply($r->{paths}, [], "release-in-history $where: nothing set aside");
    }

    my $f = build();
    my $r = run_classify($f, end => 'd' x 40);
    is_deeply([@$r{qw(state cause)}], ['unavailable', 'git-failed-diff-tree'], 'a failed diff-tree, held to the gate');
    $r = run_classify({ %$f, anchor => $f->{base} }, end => 'd' x 40);
    is($r->{state}, 'none', 'the same failure with the gate failing: silent');
};

subtest 'TC-11: partial clone' => sub {
    my $f = build(c0 => sub { unlink "$_[0]/.cwf/version" });
    g($f->{repo}, 'config', 'remote.origin.promisor', 'true');
    is(run_classify($f)->{state}, 'none', '(a) config set, no record: silent');

    $f = build();
    g($f->{repo}, 'config', 'remote.origin.promisor', 'true');
    my $r = run_classify($f);
    # A git too old for --no-lazy-fetch cannot read the gate safely, so the
    # gate fails silently there; a newer one reports the cause.
    my (undef, $old_git) = CWF::Common::capture_git({ stderr => 'discard' }, '--no-lazy-fetch', 'version');
    is_deeply([@$r{qw(state cause)}],
              $old_git ? ['none', undef] : ['unavailable', 'partial-clone'],
              '(b) config set, record: ' . ($old_git ? 'silent (git lacks --no-lazy-fetch)' : 'partial-clone'));
    is_deeply($r->{paths}, [], '(b) nothing set aside');

    # (c) A real filtered clone whose Baseline blobs are missing, the source kept
    # reachable so a lazy fetch would succeed and show as fewer missing objects.
    # Holds on every git: one too old for --no-lazy-fetch rejects the option.
    my $f2 = build();
    my $repo2 = $f2->{repo};
    g($repo2, 'config', 'uploadpack.allowFilter', 'true');
    g($repo2, 'config', 'uploadpack.allowAnySHA1InWant', 'true');
    g($repo2, 'commit', '-q', '-m', 'end');    # the end state, so the clone has its tree
    my $end_tree = g($repo2, 'rev-parse', 'HEAD^{tree}');
    my $dir = tempdir(CLEANUP => 1);
    my (undef, $cc) = CWF::Common::capture_git({ chdir => $dir, stderr => 'discard' },
        'clone', '-q', '--no-checkout', '--filter=blob:none', "file://$repo2", 'pc');
    SKIP: {
        skip 'filtered clone unavailable here: known gap, recorded in g-', 2 if $cc;
        my $count = sub { scalar(() = g("$dir/pc", 'rev-list', '--objects', '--all', '--missing=print') =~ /^\?/mg) };
        my $missing = $count->();
        my $r = classify(git_root => "$dir/pc", anchor => $f2->{anchor}, end => $end_tree,
                         task_plan => $PLAN);
        is($r->{state}, 'none', '(c) missing Baseline blob: silent');
        is($count->(), $missing, '(c) and nothing was fetched');
    }
};

subtest 'TC-17: replace refs and grafts change nothing' => sub {
    my $f = build(end => sub { write_file("$_[0]/.cwf/a", 'tampered') });
    my $repo = $f->{repo};
    # A planted release whose .cwf/a is the tampered content, replacing R2.
    my $planted_dir = tempdir(CLEANUP => 1);
    my $p = create_git_repo($planted_dir);
    put($p, $_, $R2{$_}) for keys %R2;
    write_file("$p/.cwf/a", 'tampered');
    my $planted = commit_all($p, 'planted');
    g($repo, 'fetch', '-q', $p, "+HEAD:refs/planted");
    g($repo, 'replace', $rel{R2}, $planted);
    my $r = run_classify($f);
    ok(!grep({ $_ eq '.cwf/a' } @{ $r->{paths} }), 'a replace of the release is ignored');

    write_file("$repo/.git/info/grafts", "$f->{anchor}\n");
    is(run_classify($f)->{state}, 'ok', 'a grafts file does not cut the Baseline off HEAD');
};

subtest 'NFR5: umask and core.autocrlf do not change the result' => sub {
    my $want = paths(run_classify(build()));
    my $old = umask 0077;
    my $r077 = paths(run_classify(build()));
    umask $old;
    is_deeply($r077, $want, 'umask 0077');
    my $f = build();
    g($f->{repo}, 'config', 'core.autocrlf', 'true');
    is_deeply(paths(run_classify($f)), $want, 'core.autocrlf=true');
};

done_testing();
