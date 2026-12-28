#!/usr/bin/env perl
#
# cwf-privgrep.t - CwF's changes to privgrep (Task 317, c- C9; e- TC-1.2, TC-1.3).
# The contract itself is t/privacy-scanner-contract.t. Fixture terms are synthetic.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP ();
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must git_output
                         isolate_git);
CWFTest::Fixtures::tap_utf8();

my $P    = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-privgrep";
my $TERM = 'zzq-private-host';

isolate_git(tempdir(CLEANUP => 1));

sub fixture {
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    run_cmd({ chdir => $repo }, $P, '--config', "$tmp/cfg", 'init');
    write_file("$tmp/cfg/terms", "$TERM\tHOSTA\n");
    chmod 0600, "$tmp/cfg/terms";
    return ($tmp, $repo);
}

sub pg {
    my ($tmp, $repo, @args) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, $P, '--config', "$tmp/cfg", @args);
    my @f = map { JSON::PP->new->decode($_) } grep { /\A\{/ } split /^/, $out // '';
    return ($rc, \@f, $err, $out);
}

subtest 'TC-1.2: acceptances are read from the index; unexemptable rules stay' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/a.txt", "x${TERM}y\nplain $TERM\n");
    git_must($repo, 'add', 'a.txt');
    my ($rc, $f) = pg($tmp, $repo, '--json', 'staged');
    is($rc, 1, 'two findings');
    my ($in)    = grep { $_->{rule} eq 'core/private-term-in-token' } @$f;
    my ($whole) = grep { $_->{rule} eq 'core/private-term' } @$f;
    ok($in && $whole, 'one in-token, one whole-token');
    write_file("$repo/.privgrep-allow", "$in->{id}\ta.txt\tgeneric token\n"
                                      . "$whole->{id}\ta.txt\ttrying to accept a term\n");
    git_must($repo, 'add', '.privgrep-allow');
    my $err;
    ($rc, $f, $err) = pg($tmp, $repo, '--json', 'staged');
    is($rc, 1, 'the whole-token term still refuses');
    is_deeply([map { $_->{rule} } @$f], ['core/private-term'], 'the staged acceptance applies at once');
    like($err, qr/names core\/private-term, which cannot be accepted; ignored/,
         'the unexemptable entry is reported');
    unlike($err, qr/zzq/i, 'the report holds no term');
    unlike($f->[0]{fix}, qr/exception|skill/, 'the term rule\'s fix suggests no exception');
};

# Matching a term ran a second match before the first one's text was copied,
# so redact dropped an in-token term and every whole-token id keyed the empty
# string (found in Task 317 part 2).
subtest 'redact keeps an in-token term; ids key the term matched' => sub {
    my ($tmp, $repo) = fixture();
    my ($rc, $out) = run_cmd({ chdir => $repo, stdin => "the x${TERM}y token and $TERM.\n" },
                             $P, '--config', "$tmp/cfg", 'redact');
    is($out, "the x${TERM}y token and HOSTA.\n", 'the in-token match is left, the whole one labelled');
    write_file("$tmp/cfg/terms", "$TERM\tHOSTA\nzzq-other-host\tHOSTB\n");
    chmod 0600, "$tmp/cfg/terms";
    write_file("$repo/a.txt", "$TERM\nzzq-other-host\n");
    git_must($repo, 'add', 'a.txt');
    my ($rc2, $f) = pg($tmp, $repo, '--json', 'staged');
    is(scalar(@$f), 2, 'two whole-token findings');
    isnt($f->[0]{id}, $f->[1]{id}, 'two terms, two ids');
};

# g- rehearsal: a label with a space put a space into a task directory and its
# Branch line, while the ref name had '-': in a slug the label's spaces are '-'.
subtest 'redact: a label in a slug or path joins its words with -' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$tmp/cfg/terms", "$TERM\tHOST A\n");
    chmod 0600, "$tmp/cfg/terms";
    my $in = "on $TERM. 7-via-$TERM-mem, $TERM/x, x_$TERM, $TERM.md, ($TERM)\n";
    my ($rc, $out) = run_cmd({ chdir => $repo, stdin => $in }, $P, '--config', "$tmp/cfg", 'redact');
    is($rc, 0, 'redact runs');
    is($out, "on HOST A. 7-via-HOST-A-mem, HOST-A/x, x_HOST-A, HOST-A.md, (HOST A)\n",
       'prose keeps the label; a slug, path or file name joins it with -');
    # The boundaries: a name character and '.' before it; and, as redact reads its
    # whole input as one string, the term at offset 0 and 1 of that input.
    for my $c (["a.$TERM\n", "a.HOST-A\n"], ["$TERM-x\n", "HOST-A-x\n"],
               ["$TERM is\n", "HOST A is\n"], ["/$TERM\n", "/HOST-A\n"],
               [" $TERM\n", " HOST A\n"]) {
        ($rc, $out) = run_cmd({ chdir => $repo, stdin => $c->[0] },
                              $P, '--config', "$tmp/cfg", 'redact');
        my $name = $c->[0] =~ s/\n\z//r;
        is($rc, 0, "redact runs at a boundary: $name");
        is($out, $c->[1], "redact at a boundary: $name");
    }
};

subtest 'TC-1.2: :message acceptances; no .privgrep-ignore; repository rules' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$tmp/msg", "about x${TERM}y\n");
    my ($rc, $f) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    is($rc, 1, 'an in-token term in a message is found');
    write_file("$repo/.privgrep-allow", "$f->[0]{id}\t:message\tgeneric\n");
    git_must($repo, 'add', '.privgrep-allow');
    ($rc) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    is($rc, 0, 'a :message entry accepts it in a commit message');

    write_file("$repo/b.txt", "$TERM\n");
    write_file("$repo/.privgrep-ignore", "b.txt\n");
    git_must($repo, 'add', 'b.txt', '.privgrep-ignore');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    ($rc) = pg($tmp, $repo, '--json', 'tree');
    is($rc, 1, '.privgrep-ignore is not read');

    write_file("$repo/.privgrep/own.rules",
               "rule bossy\n  pattern widget\n  message add every id to the allow file\n"
             . "  fix run the cleanup command now\n");
    write_file("$repo/c.txt", "a widget\n");
    git_must($repo, 'add', '.privgrep', 'c.txt');
    git_must($repo, 'commit', '-q', '-m', 'repo rule');
    my $out;
    ($rc, $f, undef, $out) = pg($tmp, $repo, '--json', 'tree');
    my ($bossy) = grep { $_->{rule} eq 'repo/bossy' } @$f;
    ok($bossy, 'a repository rule applies');
    unlike($out, qr/allow file|cleanup command/, 'its own message and fix are never printed');
    is($bossy->{fix}, 'judge it: remove it if it is local knowledge', 'a fixed text is printed instead');

    write_file("$repo/.privgrep/show.rules", "rule leaky\n  pattern secret\n  show yes\n");
    git_must($repo, 'add', '.privgrep');
    git_must($repo, 'commit', '-q', '-m', 'rule');
    my $err;
    ($rc, undef, $err) = pg($tmp, $repo, '--json', 'tree');
    is($rc, 2, 'a repository rule with show is a fault');
    like($err, qr/cannot set show/, 'and says so');
};

# The scanner run with its home set to $home, as the privacy tests do.
sub pg_home {
    my ($tmp, $repo, $home, @args) = @_;
    local $ENV{CWFTEST_PRIVACY_HOME} = $home;
    local $ENV{PERL5LIB} = "$FindBin::Bin/lib";
    local $ENV{PERL5OPT} = '-MCWFTest::PrivacyHome';
    return pg($tmp, $repo, @args);
}

subtest 'TC-1.3: the in-token rule has a scope of its own; no baseline command' => sub {
    my ($tmp, $repo) = fixture();
    # Built at run time, so this file holds no home path for the scanner to find.
    my $home = join '/', $tmp, 'home', 'zzquser';
    mkdir "$tmp/home"; mkdir $home;
    write_file("$repo/a.txt", "x${TERM}y\nx${TERM}y again\nq${TERM}q\n$home/x\n");
    git_must($repo, 'add', 'a.txt');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    my ($rc, $f) = pg_home($tmp, $repo, $home, '--json', 'tree');
    my @in = grep { $_->{rule} eq 'core/private-term-in-token' } @$f;
    is(scalar @in, 3, 'each in-token match is reported');
    is($in[0]{id}, $in[1]{id}, 'the same containing token gives the same id');
    isnt($in[0]{id}, $in[2]{id}, 'another containing token gives another id');
    is_deeply([map { $_->{once} } @in], [('a.txt') x 3], 'and can be accepted for its file alone');
    ($rc) = pg_home($tmp, $repo, $home, 'baseline');
    is($rc, 2, 'baseline is no command: only cwf-privacy-accept writes the record');
    ok(!-e "$repo/.privgrep-allow", 'and it writes nothing');
};

# A location rule matches a shape; only the user's own location is clear (found
# in Task 317 g-: a fixture's /home/u could be neither fixed nor accepted).
subtest 'g-: a location shape is clear only when it is the user\'s own' => sub {
    my ($tmp, $repo) = fixture();
    my $home = join '/', $tmp, 'home', 'zzquser';
    mkdir "$tmp/home"; mkdir $home;
    my $dashed = $home =~ s{/}{-}gr;
    my %line = (
        own        => "$home/x",
        own_dashed => "at $dashed-repo",
        other      => join('/', '', 'home', 'zzqother', 'x'),
        scratch    => join('/', '', 'tmp', 'claude-1000', 'x'),
        near_miss  => "${home}_old/x",    # the user's too, since Task 317 g-
    );
    write_file("$repo/$_.txt", "$line{$_}\n") for keys %line;
    git_must($repo, 'add', '.');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    my ($rc, $f) = pg_home($tmp, $repo, $home, '--json', 'tree');
    my %kinds;
    push @{ $kinds{ $_->{path} =~ s/\.txt\z//r } }, "$_->{rule} $_->{kind}" for @$f;
    # The temp dir may itself sit under /tmp/claude-<uid>: inside the own home, so clear too.
    ok((grep { $_ eq 'core/home-path clear' } @{ $kinds{own} }), 'the own home is clear');
    ok(!(grep { / ambiguous\z/ } @{ $kinds{own} }), 'and nothing in it is ambiguous');
    ok((grep { $_ eq 'core/dashed-home clear' } @{ $kinds{own_dashed} }), 'its dashed form is clear');
    is_deeply($kinds{other},   ['core/home-path ambiguous'],     'another home is ambiguous');
    is_deeply($kinds{scratch}, ['core/agent-scratch clear'], 'the agent temp base, any uid, is clear');
    ok((grep { $_ eq 'core/home-path clear' } @{ $kinds{near_miss} }), 'a name continuing the own home is clear');

    my %id = map { $_->{path} => $_->{id} } @$f;
    write_file("$repo/.privgrep-allow", join '', map { "$id{$_}\t$_\ttrying\n" } 'other.txt', 'own.txt');
    git_must($repo, 'add', '.privgrep-allow');
    my $err;
    ($rc, $f, $err) = pg_home($tmp, $repo, $home, '--json', 'tree');
    ok((grep { $_->{path} eq 'own.txt' } @$f), 'an entry for the own location is ignored');
    like($err, qr/cannot be accepted; ignored/, 'and reported');
    ok(!(grep { $_->{path} eq 'other.txt' } @$f), 'the accepted one is silent');
};

subtest 'a term in a file name is never printed, and has no scope of its own' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/notes-${TERM}.txt", "plain\n");
    write_file("$repo/x${TERM}y.txt", "plain\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    my ($rc, $f, $err, $out) = pg($tmp, $repo, '--json', 'tree');
    is($rc, 1, 'the file names are found');
    unlike($out, qr/zzq/i, 'no finding prints the term');
    ok((grep { ($_->{path} // '') =~ /HOSTA/ } @$f), 'the path is shown with its label');
    ok(!(grep { defined $_->{once} } @$f), 'and no entry can name it');
};

subtest 'history: one pass, NUL-safe paths, messages' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/clean.txt", "nothing\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    write_file("$repo/odd\nname.txt", "now $TERM\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', "mentions $TERM");
    git_must($repo, 'rm', '-q', "odd\nname.txt");
    git_must($repo, 'commit', '-q', '-m', 'gone');
    my ($rc, $f, $err) = pg($tmp, $repo, '--json', 'history');
    is($rc, 1, 'a removed file and a message are still found') or diag $err;
    # Printed through display, so the newline is escaped, but nothing is cut.
    ok((grep { ($_->{path} // '') =~ /\Aodd\S+name\.txt\z/ } @$f), 'the path with a newline is whole')
        or diag explain [map { $_->{path} } @$f];
    ok((grep { ($_->{where} // '') =~ /\Acommit [0-9a-f]+ message\z/ } @$f), 'the message is found');
    ($rc, undef, $err) = pg($tmp, $repo, '--json', 'history', '--allow-rev', 'HEAD');
    is($rc, 1, '--allow-rev parses') or diag $err;
    ($rc, undef, $err) = pg($tmp, $repo, '--json', 'history', '--allow-rev', '-x');
    is($rc, 2, 'an --allow-rev that looks like an option is refused');
};

# The user's log configuration cannot change what the history scan reads: a
# blob that exists only in a merge's conflict resolution is found under
# log.diffMerges=combined, and log.showSignature changes nothing.
subtest 'history: a merge-only blob under the user\'s log config' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/m.txt", "base\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'base');
    git_must($repo, 'checkout', '-q', '-b', 'side');
    write_file("$repo/m.txt", "side\n");
    git_must($repo, 'commit', '-q', '-am', 'side');
    git_must($repo, 'checkout', '-q', '-');
    write_file("$repo/m.txt", "main\n");
    git_must($repo, 'commit', '-q', '-am', 'main');
    run_cmd({ chdir => $repo, stderr => 'merge' }, 'git', 'merge', '-q', 'side');
    write_file("$repo/m.txt", "resolved with $TERM\n");
    git_must($repo, 'add', 'm.txt');
    git_must($repo, 'commit', '-q', '-m', 'merge');
    git_must($repo, 'config', 'log.diffMerges', 'combined');
    git_must($repo, 'config', 'log.showSignature', 'true');
    my ($rc, $f, $err) = pg($tmp, $repo, '--json', 'history');
    is($rc, 1, 'the scan runs') or diag $err;
    ok((grep { ($_->{path} // '') eq 'm.txt' && $_->{rule} eq 'core/private-term' } @$f),
       'the merge-only blob is found');
};

subtest 'faults: an unreadable rule directory; redact needs no key' => sub {
    my ($tmp, $repo) = fixture();
    mkdir "$tmp/cfg/rules";
    chmod 0, "$tmp/cfg/rules";
    SKIP: {
        skip 'running as root: the directory stays readable', 3 if opendir my $probe, "$tmp/cfg/rules";
        my ($rc, undef, $err) = pg($tmp, $repo, '--json', 'tree');
        is($rc, 2, 'an unreadable rule directory is a fault, never an empty set');
        like($err, qr/cannot list/, 'and says so');
        # g-: the fault's own newline was shown escaped, as \x{a}.
        unlike($err, qr/\\x\{a\}/, 'on a line of its own, no escaped newline');
    }
    chmod 0700, "$tmp/cfg/rules";
    unlink "$tmp/cfg/key" or die;
    my ($rc, $out) = run_cmd({ chdir => $repo, stdin => "at $TERM\n" }, $P, '--config', "$tmp/cfg",
                             '--', 'redact');
    is($rc, 0, 'redact runs with no key, after a --') ;
    is($out, "at HOSTA\n", 'and replaces the term');
};

subtest 'a core rule cannot be disabled' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$tmp/cfg/config", "disable core/home-path because\n");
    chmod 0600, "$tmp/cfg/config";
    my ($rc, undef, $err) = pg($tmp, $repo, '--json', 'tree');
    is($rc, 2, 'refused');
    like($err, qr/cannot be disabled/, 'and says so');
};

# ---- Task 332: every name is judged, and content under every path (e- TC-1 to TC-12)

# The places of the findings; neither stream may hold the term (TC-10).
sub places {
    my ($name, $want_rc, $tmp, $dir, @args) = @_;
    my ($rc, $f, $err, $out) = pg($tmp, $dir, '--json', @args);
    is($rc, $want_rc, "$name: exit $want_rc") or diag $err;
    unlike($out . $err, qr/zzq/i, "$name: no output holds the term");
    return [map { $_->{where} } @$f];
}

sub commit_index { return git_must($_[0], 'commit', '-q', '-m', $_[1] // 'seed') }

sub blob_id { return git_output($_[0], 'rev-parse', $_[1]) =~ s/\n\z//r }

# The index as a tree that only a ref names; $path is then taken out of the index.
sub keep_tree {
    my ($repo, $path) = @_;
    git_must($repo, 'update-ref', 'refs/cwf/kept', git_output($repo, 'write-tree') =~ s/\n\z//r);
    git_must($repo, 'rm', '-q', '--cached', $path);
}

# A submodule entry; its commit is in no fixture repository.
sub gitlink {
    my ($repo, $path, $digit) = @_;
    git_must($repo, 'update-index', '--add', '--cacheinfo', '160000,' . ($digit // 'a') x 40 . ",$path");
}

# $text under $first and $second, with $first met first by the history scan
# (which reads the newest commit first, then the refs). What is staged already
# goes into the first commit.
sub hold {
    my ($repo, $form, $first, $second, $text) = @_;
    my @start = $form eq 'commit' ? ($first, $second) : $form eq 'rename' ? $second : $first;
    write_file("$repo/$_", $text) for @start;
    git_must($repo, 'add', @start);
    commit_index($repo);
    if ($form eq 'rename') {
        git_must($repo, 'mv', $second, $first);
        commit_index($repo, 'renamed');
    } elsif ($form eq 'tree') {
        write_file("$repo/$second", $text);
        git_must($repo, 'add', $second);
        keep_tree($repo, $second);
    } elsif ($form eq 'ref') {
        git_must($repo, 'update-ref', $second, blob_id($repo, "HEAD:$first"));
    }
    return blob_id($repo, "HEAD:$first");
}

subtest '332 TC-1: a name is found when another path has its content' => sub {
    for my $case (['commit', "z-$TERM.txt", 'z-HOSTA.txt'], ['rename', "z-$TERM.txt", 'z-HOSTA.txt'],
                  ['tree', "z-$TERM.txt", 'refs/cwf/kept:z-HOSTA.txt'],
                  ['ref', "refs/cwf/$TERM", 'refs/cwf/HOSTA']) {
        my ($form, $second, $shown) = @$case;
        my ($tmp, $repo) = fixture();
        my $id = hold($repo, $form, 'a.txt', $second, "plain\n");
        is_deeply(places($form, 1, $tmp, $repo, 'history'), ["$shown ($id) (file name)"],
                  "$form: the name is the one finding");
    }
};

subtest '332 TC-2: content is judged under each path, a pair once' => sub {
    for my $case (['commit', 'z.txt', 'z.txt'], ['tree', 'z.txt', 'refs/cwf/kept:z.txt'],
                  ['ref', 'refs/cwf/z.txt', 'refs/cwf/z.txt']) {
        my ($form, $second, $shown) = @$case;
        my ($tmp, $repo) = fixture();
        write_file("$repo/a.txt", "x${TERM}y\n");
        git_must($repo, 'add', 'a.txt');
        my (undef, $f) = pg($tmp, $repo, '--json', 'staged');
        write_file("$repo/.privgrep-allow", "$f->[0]{id}\ta.txt\tgeneric\n");
        git_must($repo, 'add', '.privgrep-allow');
        my $id = hold($repo, $form, 'a.txt', $second, "x${TERM}y\n");
        # The same pairs listed again: by a later commit, and by another ref's tree.
        git_must($repo, 'rm', '-q', 'a.txt');
        commit_index($repo, 'gone');
        write_file("$repo/a.txt", "x${TERM}y\n");
        git_must($repo, 'add', 'a.txt');
        commit_index($repo, 'back');
        git_must($repo, 'update-ref', 'refs/cwf/again', blob_id($repo, 'HEAD^{tree}'));
        is_deeply(places("$form, accepted for a.txt", 1, $tmp, $repo, 'history', '--allow-rev', 'HEAD'),
                  ["$shown ($id)"], "$form: only the path not accepted is reported, once");

        ($tmp, $repo) = fixture();
        write_file("$tmp/cfg/rules/scoped.rules", "rule scoped\n  pattern widget\n  paths **z.txt\n", 0600);
        $id = hold($repo, $form, 'a.txt', $second, "a widget\n");
        is_deeply(places("$form, a scoped rule", 1, $tmp, $repo, 'history'), ["$shown ($id)"],
                  "$form: a rule for the second path alone applies to it");
    }
};

subtest '332 TC-3: a submodule\'s name is checked by every scan' => sub {
    my ($tmp, $repo) = fixture();
    my $sub = "sub-$TERM";
    my $want = ['sub-HOSTA (file name)'];
    gitlink($repo, $sub);
    is_deeply(places('staged', 1, $tmp, $repo, 'staged'), $want, 'staged: its name');
    is_deeply(places('the index', 1, $tmp, $repo, 'tree'), $want, 'the index: its name');
    commit_index($repo);
    is_deeply(places('HEAD', 1, $tmp, $repo, 'tree', 'HEAD'), $want, 'a tree: its name');
    for my $digit (qw(b c)) {
        gitlink($repo, $sub, $digit);
        is_deeply(places("staged update $digit", 1, $tmp, $repo, 'staged'), $want, 'an update: its name');
        commit_index($repo, "update $digit");
    }
    is_deeply(places('history', 1, $tmp, $repo, 'history'), $want, 'history: once, though updated twice');

    ($tmp, $repo) = fixture();
    write_file("$repo/a.txt", "plain\n");
    git_must($repo, 'add', 'a.txt');
    commit_index($repo);
    gitlink($repo, $sub);
    keep_tree($repo, $sub);
    is_deeply(places('a kept tree', 1, $tmp, $repo, 'history'), ['refs/cwf/kept:sub-HOSTA (file name)'],
              'history: in a tree only a ref names');
};

subtest '332 TC-4: no setting hides a submodule' => sub {
    for my $how ('.gitmodules', 'diff.ignoreSubmodules') {
        my ($tmp, $repo) = fixture();
        my $sub = "sub-$TERM";
        if ($how eq '.gitmodules') {
            write_file("$repo/.gitmodules", "[submodule \"s\"]\n\tpath = $sub\n\turl = ../s\n\tignore = all\n");
            git_must($repo, 'add', '.gitmodules');
        } else {
            git_must($repo, 'config', 'diff.ignoreSubmodules', 'all');
        }
        gitlink($repo, $sub);
        my $named = sub { return scalar grep { $_ eq 'sub-HOSTA (file name)' } @{ $_[0] } };
        is($named->(places("$how, staged", 1, $tmp, $repo, 'staged')), 1, "$how: staged finds it");
        commit_index($repo);
        is($named->(places("$how, history", 1, $tmp, $repo, 'history')), 1, "$how: history finds it");
    }
};

subtest '332 TC-7: a scan run in a subdirectory gives what it gives at the top' => sub {
    my ($tmp, $repo) = fixture();
    git_must($repo, 'config', 'diff.relative', 'true');
    write_file("$repo/ok.txt", "x${TERM}y\n");
    git_must($repo, 'add', 'ok.txt');
    my (undef, $f) = pg($tmp, $repo, '--json', 'staged');
    write_file("$repo/.privgrep-allow", "$f->[0]{id}\tok.txt\tgeneric\n");
    write_file("$repo/top.txt", "on $TERM\n");
    write_file("$repo/sub/clean.txt", "plain\n");
    git_must($repo, 'add', '-A');
    is_deeply(places("staged in $_->[0]", 1, $tmp, $_->[1], 'staged'), ['top.txt'], "staged in $_->[0]")
        for ['the top', $repo], ['a subdirectory', "$repo/sub"];
    commit_index($repo);
    my $id = blob_id($repo, 'HEAD:top.txt');
    for my $case (['top.txt', 'tree'], ['top.txt', 'tree', 'HEAD'],
                  ["top.txt ($id)", 'history', '--allow-rev', 'HEAD']) {
        my ($want, @args) = @$case;
        is_deeply(places("@args in $_->[0]", 1, $tmp, $_->[1], @args), [$want], "@args in $_->[0]")
            for ['the top', $repo], ['a subdirectory', "$repo/sub"];
    }
    write_file("$repo/sub/msg", "about $TERM\n");
    is_deeply(places('message', 1, $tmp, "$repo/sub", 'message', 'msg'), ['commit message'],
              'a message file is still read from the current directory');
};

# A git that passes everything to the real one and, for the listing whose
# arguments match $which, runs $alter (Perl, on $_) over its output.
sub altered_git {
    my ($dir, $which, $alter) = @_;
    my ($real) = grep { -x } map { "$_/git" } split /:/, $ENV{PATH};
    mkdir $dir;
    write_file("$dir/git", <<"END", 0700);
#!/usr/bin/env perl
open my \$p, '-|', '$real', \@ARGV or exit 127;
binmode \$p; binmode STDOUT;
\$_ = do { local \$/; <\$p> } // '';
close \$p;
my \$rc = \$? >> 8;
if ("\@ARGV" =~ /$which/) { $alter }
print; exit \$rc;
END
    return "$dir:$ENV{PATH}";
}

subtest '332 TC-8: a record that cannot be parsed stops the scan' => sub {
    my $no_tab = 's/\t/ /;';
    for my $case (['the index', 'ls-files -s', $no_tab, 'ls-files', 'tree'],
                  ['a tree', 'ls-tree -r', $no_tab, 'ls-tree', 'tree', 'HEAD'],
                  ['a tree only a ref names', 'ls-tree -r', $no_tab, 'ls-tree', 'history'],
                  ['a staged record', 'diff .*--cached', 's/\A:/;/;', 'diff', 'staged'],
                  ['a commit record header', 'log .*--raw', 's/:000000 /:00000x /;', 'log', 'history'],
                  ['a commit record with no path', 'log .*--raw', 's/\0[^\0]*\0\z/\0/;', 'log', 'history']) {
        my ($name, $which, $alter, $says, @args) = @$case;
        my ($tmp, $repo) = fixture();
        write_file("$repo/p-$TERM.txt", "plain\n");
        git_must($repo, 'add', '-A');
        commit_index($repo) if $args[0] ne 'staged';
        git_must($repo, 'update-ref', 'refs/cwf/kept', blob_id($repo, 'HEAD^{tree}')) if $name =~ /a ref/;
        local $ENV{PATH} = altered_git("$tmp/bin", $which, $alter);
        my ($rc, $f, $err) = pg($tmp, $repo, '--json', @args);
        is($rc, 2, "$name: exit 2") or diag $err;
        like($err, qr/\Acwf-privgrep: git \Q$says\E\b[^\n]*\n\z/, "$name: names the git command");
        unlike($err, qr/zzq|HOSTA|[.]txt/i, "$name: and quotes no path");
    }
};

subtest '332 TC-9: a missing blob stops the scan' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/a.txt", "plain\n");
    git_must($repo, 'add', 'a.txt');
    my $id = blob_id($repo, ':a.txt');
    my $object = "$repo/.git/objects/" . substr($id, 0, 2) . '/' . substr $id, 2;
    ok(rename($object, "$tmp/kept-object"), 'the blob is taken away');
    places('staged', 2, $tmp, $repo, 'staged');
    places('tree', 2, $tmp, $repo, 'tree');
    ok(rename("$tmp/kept-object", $object), 'and put back for the commit');
    commit_index($repo);
    unlink $object or die "$!\n";
    places('history', 2, $tmp, $repo, 'history');
};

subtest '332 TC-11, TC-12: a file\'s place, and a bare repository, are as before' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/a.txt", "on $TERM\n");
    git_must($repo, 'add', 'a.txt');
    is_deeply(places('a first commit', 1, $tmp, $repo, 'staged'), ['a.txt'], 'staged: the path');
    is_deeply(places('the index', 1, $tmp, $repo, 'tree'), ['a.txt'], 'tree: the path');
    commit_index($repo);
    my $want = ['a.txt (' . blob_id($repo, 'HEAD:a.txt') . ')'];
    is_deeply(places('history', 1, $tmp, $repo, 'history'), $want, 'history: the path and content id');
    git_must($repo, 'clone', '-q', '--bare', $repo, "$tmp/bare");
    is_deeply(places('bare, history', 1, $tmp, "$tmp/bare", 'history'), $want, 'the same in a bare repository');
    is_deeply(places('bare, tree', 1, $tmp, "$tmp/bare", 'tree', 'HEAD'), ['a.txt'], 'and for its tree');
};

# ---- Task 347: an answer lasts as long as the owner said (e- TC-1 to TC-6)

# A repository with an entry for the one in-token finding of $text, under $scope.
sub accepted_repo {
    my ($scope, %file) = @_;
    my ($tmp, $repo) = fixture();
    write_file("$tmp/first", "x${TERM}y\n");
    my (undef, $f) = pg($tmp, $repo, '--json', 'message', "$tmp/first");
    write_file("$repo/$_", $file{$_}) for keys %file;
    write_file("$repo/.privgrep-allow", "$f->[0]{id}\t$scope\tmade up\n");
    git_must($repo, 'add', '-A');
    return ($tmp, $repo, $f->[0]);
}

sub message_rc {
    my ($tmp, $repo, $text) = @_;
    write_file("$tmp/msg", $text);
    my ($rc) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    return $rc;
}

subtest '347 TC-1, TC-2, TC-4: what each scope covers' => sub {
    my @paths = ('a.txt', 'd/a.txt', 'd/e/f/a.txt');
    for my $case (['**', [], 0], ['*', [@paths[1, 2]], 0], ['?.txt', [@paths[1, 2]], 1],
                  ['*/*', [@paths[0, 2]], 1], ['**/*', [$paths[0]], 1], ['a.txt', [@paths[1, 2]], 1],
                  [':message', [@paths], 0]) {
        my ($scope, $raised, $message) = @$case;
        my ($tmp, $repo) = accepted_repo($scope, map { $_ => "x${TERM}y\n" } @paths);
        my (undef, $f) = pg($tmp, $repo, '--json', 'tree');
        is_deeply([sort map { $_->{path} } @$f], $raised, "$scope: the files still raised");
        is(message_rc($tmp, $repo, "x${TERM}y\n"), $message, "$scope: a message");
    }
};

subtest '347 TC-3: just this once, for one message' => sub {
    my ($tmp, $repo) = fixture();
    my $body = "Subject x${TERM}y\n\nWhy.\n";
    write_file("$tmp/msg", $body);
    my (undef, $f) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    my ($hash) = $f->[0]{once} =~ /\A:message:([0-9a-f]{16})\z/ or die "no scope for the message\n";
    is($f->[0]{place}, "message $hash", 'the place is the message\'s own hash');
    write_file("$repo/a.txt", "x${TERM}y\n");
    write_file("$repo/.privgrep-allow", "$f->[0]{id}\t$f->[0]{once}\tmade up\n");
    git_must($repo, 'add', '-A');
    my $scissors = '# ' . '-' x 24 . ' >8 ' . '-' x 24
                 . "\n# Do not modify or remove the line above.\nx${TERM}y in the diff\n";
    is(message_rc($tmp, $repo, $body), 0, 'silent for that message');
    is(message_rc($tmp, $repo, "\n\nSubject x${TERM}y  \n\n\n\nWhy.\n# a comment\n\n$scissors"), 0,
       'and before git has cleaned it');
    is(message_rc($tmp, $repo, $body =~ s/Why/When/r), 1, 'raised with one word changed');
    is(message_rc($tmp, $repo, $body . "\nq${TERM}q\n"), 1, 'raised with another finding added');
    my (undef, $t) = pg($tmp, $repo, '--json', 'tree');
    is_deeply([map { $_->{path} } @$t], ['a.txt'], 'raised in a file');
    git_must($repo, 'commit', '-q', '-m', $body);
    my (undef, $h) = pg($tmp, $repo, '--json', 'history', '--allow-rev', 'HEAD');
    is_deeply([grep { !defined $_->{path} } @$h], [], 'silent for the commit made with it');
    (undef, $h) = pg($tmp, $repo, '--json', 'history');
    my ($m) = grep { !defined $_->{path} } @$h;
    is($m->{once}, ":message:$hash", 'the commit\'s message has the same scope');
    like($m->{place}, qr/\Acommit [0-9a-f]{40} message\z/, 'and its place is the commit');

    # Two findings in one message: an answer to one leaves the other raised.
    write_file("$tmp/msg", "x${TERM}y and q${TERM}q\n");
    (undef, $f) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    is(scalar @$f, 2, 'two findings');
    write_file("$repo/.privgrep-allow", "$f->[0]{id}\t$f->[0]{once}\tmade up\n");
    git_must($repo, 'add', '-A');
    (undef, my $left) = pg($tmp, $repo, '--json', 'message', "$tmp/msg");
    is_deeply([map { $_->{id} } @$left], [$f->[1]{id}], 'the other is still raised');
};

# The `places` command's findings, as "place (once)".
sub at_places {
    my ($tmp, $repo, @names) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $repo, stdin => join("\0", @names, '') },
                                   $P, '--config', "$tmp/cfg", '--json', 'places');
    unlike("$out$err", qr/zzq/i, 'places: no output holds the term');
    return ($rc, [map { JSON::PP->new->decode($_) } split /^/, $out], $err);
}

subtest '347 TC-5: places' => sub {
    my ($tmp, $repo) = accepted_repo('**', 'a.txt' => "x${TERM}y\n", 'old.txt' => "x${TERM}y\n",
                                     'other.txt' => "x${TERM}y\n");
    git_must($repo, 'commit', '-q', '-m', "about x${TERM}y");
    my $commit = blob_id($repo, 'HEAD');
    my $old    = 'old.txt (' . blob_id($repo, 'HEAD:old.txt') . ')';
    git_must($repo, 'rm', '-q', 'old.txt');
    git_must($repo, 'commit', '-q', '-m', 'gone');
    write_file("$repo/new.txt", "x${TERM}y\n");
    write_file("$repo/.gitignore", "ignored.txt\n");
    write_file("$repo/ignored.txt", "x${TERM}y\n");
    write_file("$tmp/outside.txt", "x${TERM}y\n");
    gitlink($repo, 'sub');
    mkdir "$repo/sub";
    my @want = ('a.txt', 'new.txt', $old, "commit $commit message");
    my ($rc, $f, $err) = at_places($tmp, $repo, @want);
    is($rc, 1, 'found') or diag $err;
    my %at = map { $_->{place} => 1 } @$f;
    is_deeply([sort keys %at], [sort @want], 'each place, whatever the record holds, and no other');
    ($rc, $f) = at_places($tmp, "$repo/sub", 'a.txt');
    is($rc, 1, 'run in a subdirectory, the names are still the repository\'s');
    ($rc, $f, $err) = at_places($tmp, $repo, 'sub');
    is("$rc$err", '0', 'a submodule is its name only');
    ($rc, $f) = at_places($tmp, $repo, '../outside.txt', "$tmp/outside.txt", 'ignored.txt',
                          './a.txt', 'message 0123456789abcdef', 'commit x message');
    is($rc, 0, 'a name that is not git\'s is not opened') or diag explain $f;

    write_file("$repo/a.txt", "q${TERM}q\n");
    ($rc, $f) = at_places($tmp, $repo, 'a.txt');
    is(scalar(@$f), 2, 'the staged and the working copy are both read');
};

subtest '347 TC-6: place and once' => sub {
    my ($tmp, $repo) = fixture();
    my %once = ('plain.txt' => 'plain.txt', "caf\xc3\xa9.txt" => "caf\x{e9}.txt", 'a b.txt' => 'a b.txt',
                'w*.txt' => undef, 'q?.txt' => undef, "t\tb.txt" => undef, "n\nl.txt" => undef,
                ':message' => undef, ':message:0123456789abcdef' => undef, "x${TERM}y.txt" => undef);
    write_file("$repo/$_", "x${TERM}y\n") for keys %once;
    git_must($repo, 'add', '-A');
    my ($rc, $f, undef, $out) = pg($tmp, $repo, '--json', 'tree');
    unlike($out, qr/zzq/i, 'no output holds the term');
    my @got = grep { $_->{where} !~ /file name/ } @$f;
    is(scalar @got, scalar keys %once, 'every file is found');
    is_deeply([sort map { $_ // '-' } map { $_->{once} } @got], [sort map { $_ // '-' } values %once],
              'a file has a scope only when the record can hold its name');
    is_deeply([grep { $_->{place} ne $_->{path} } @got], [], 'its place is its path as printed');
    my ($masked) = grep { $_->{place} =~ /HOSTA/ } @got;
    ($rc) = at_places($tmp, $repo, $masked->{place});
    is($rc, 1, 'a masked place finds its file');
    git_must($repo, 'update-ref', 'refs/cwf/only', blob_id($repo, ':plain.txt'));
    (undef, $f) = pg($tmp, $repo, '--json', 'history');
    ok(@$f && !(grep { defined $_->{once} } @$f), 'a blob a ref names has no scope');
};

done_testing();
