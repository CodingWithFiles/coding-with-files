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
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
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
    like($bossy->{fix}, qr/ask the owner/, 'a fixed text is printed instead');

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

subtest 'TC-1.3: the in-token rule; baseline accepts it, never a term or own location' => sub {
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
    my $out;
    ($rc, undef, undef, $out) = pg_home($tmp, $repo, $home, 'baseline');
    is($rc, 1, 'baseline fails while the user\'s own location remains');
    like($out, qr/core\/home-path: not baselined: it must be removed/, 'the location is refused');
    my $allow = must_read_text("$repo/.privgrep-allow");
    is(scalar(() = $allow =~ /\tbaseline$/mg), 2, 'both in-token ids are baselined');
    unlike($allow . $out, qr/zzq/i, 'neither the record nor the output holds a term or the path');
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

    my $out;
    ($rc, undef, undef, $out) = pg_home($tmp, $repo, $home, 'baseline');
    is($rc, 1, 'baseline fails while the own location remains');
    my $allow = must_read_text("$repo/.privgrep-allow");
    like($allow, qr/\tother\.txt\tbaseline$/m,   'another home is baselined');
    unlike($allow, qr/\t(?:own(?:_dashed)?|scratch)\.txt\t/, 'the own location and temp base are not');
    git_must($repo, 'add', '.privgrep-allow');
    my ($own) = grep { $_->{path} eq 'own.txt' } @$f;
    write_file("$repo/.privgrep-allow", must_read_text("$repo/.privgrep-allow")
                                      . "$own->{id}\town.txt\ttrying\n");
    git_must($repo, 'add', '.privgrep-allow');
    my $err;
    ($rc, $f, $err) = pg_home($tmp, $repo, $home, '--json', 'tree');
    ok((grep { $_->{path} eq 'own.txt' } @$f), 'an entry for the own location is ignored');
    like($err, qr/cannot be accepted; ignored/, 'and reported');
    ok(!(grep { $_->{path} eq 'other.txt' } @$f), 'the accepted one is silent');
};

subtest 'a term in a file name is never printed, and never baselined' => sub {
    my ($tmp, $repo) = fixture();
    write_file("$repo/notes-${TERM}.txt", "plain\n");
    write_file("$repo/x${TERM}y.txt", "plain\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'seed');
    my ($rc, $f, $err, $out) = pg($tmp, $repo, '--json', 'tree');
    is($rc, 1, 'the file names are found');
    unlike($out, qr/zzq/i, 'no finding prints the term');
    ok((grep { ($_->{path} // '') =~ /HOSTA/ } @$f), 'the path is shown with its label');
    ($rc, undef, undef, $out) = pg($tmp, $repo, 'baseline');
    is($rc, 1, 'baseline refuses them');
    like($out, qr/file name holds a private term/, 'and says why');
    unlike($out, qr/zzq/i, 'its output holds no term');
    ok(!-e "$repo/.privgrep-allow", 'nothing is written to the acceptance record');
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

done_testing();
