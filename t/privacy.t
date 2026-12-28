#!/usr/bin/env perl
#
# privacy.t - CWF::Privacy and the checkpoint's FR2 step (Task 317, c- C1;
# e- TC-1.4 to TC-1.10). No case reads the owner's ~/.cwf or privgrep
# configuration: the home directory is a temp dir through
# $CWF::ReportPreserve::HOME_OF (in a child process, through the test-only
# CWFTest::PrivacyHome), every scanner run names its --config, and git runs
# with a throwaway global configuration. Fixture terms and paths are
# synthetic, and home paths are built at run time.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd ();
use POSIX ();
use Digest::SHA ();
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
use CWFTest::GitHooks qw(copy_tree);
use CWFTest::PrivacyFixtures qw(link_scanner preserved_report);
use CWFTest::CredentialSamples qw(tokens holds_piece);
use CWF::Privacy ();
use CWF::ReportPreserve ();
use CWF::TaskState ();
use CWF::GitHooks ();
use CWF::Validate::Security ();
CWFTest::Fixtures::tap_utf8();

my $REPO = Cwd::realpath("$FindBin::Bin/..");
my $PRIVGREP = "$REPO/.cwf/scripts/command-helpers/cwf-privgrep";
my $TERM = 'zzq-private-host';

isolate_git(tempdir(CLEANUP => 1));

sub repo {
    my ($project) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    make_path("$repo/implementation-guide", "$tmp/home");
    if (defined $project) {
        write_file("$repo/implementation-guide/cwf-project.json", $project);
        git_must($repo, 'add', '-A');
        git_must($repo, 'commit', '-q', '-m', 'seed');
    }
    return ($tmp, $repo);
}

sub user_settings {
    my ($tmp, $text, $mode) = @_;
    make_path("$tmp/home/.cwf");
    write_file("$tmp/home/.cwf/settings.json", $text);
    chmod $mode // 0600, "$tmp/home/.cwf/settings.json";
}

subtest 'TC-1.4: the user layer' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($s, $why) = CWF::Privacy::settings($repo);
    ok($s && !%$s, 'missing: an absent layer');
    for my $case (['', 'empty'], ['{', 'invalid JSON'], ['[]', 'not an object']) {
        user_settings($tmp, $case->[0]);
        ($s, $why) = CWF::Privacy::settings($repo);
        ok(!$s, "$case->[1]: an error");
        like($why // '', qr{~/\.cwf/settings\.json}, "$case->[1]: it names the file");
    }
    user_settings($tmp, '{"privacy":{"scanner":"none"}}', 0620);
    ($s, $why) = CWF::Privacy::settings($repo);
    like($why // '', qr/group- or other-writable/, 'group-writable: an error');
    unlink "$tmp/home/.cwf/settings.json";
    POSIX::mkfifo("$tmp/home/.cwf/settings.json", 0600) or die "mkfifo: $!";
    ($s, $why) = CWF::Privacy::settings($repo);
    like($why // '', qr/not a regular file/, 'a FIFO (not a regular file): an error');
    unlink "$tmp/home/.cwf/settings.json";
    user_settings($tmp, '{"privacy":{"scanner":"none","required":false}}', 0644);
    ($s, $why) = CWF::Privacy::settings($repo);
    is($s && $s->{scanner}{value}, 'none', 'a valid 0644 file is read');
    user_settings($tmp, '{"privacy":{"requried":true}}');
    ($s, $why) = CWF::Privacy::settings($repo);
    like($why // '', qr/not a known key/, 'a misspelt key is refused');
};

subtest 'TC-1.5: the project layer, read at HEAD' => sub {
    my ($tmp, $repo) = repo('{"privacy":{"scanner":"external"}}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($s, $why) = CWF::Privacy::settings($repo);
    like($why // '', qr/may not select an external scanner/, 'external in the project layer is refused');

    ($tmp, $repo) = repo('{"privacy":{"scanner":"none","required":true}}');
    my $st = CWF::Privacy::scanner_state($repo);
    is($st->{state}, 'broken', 'required with scanner none is broken');
    like($st->{why}, qr/requires a privacy scanner/, 'and says why');

    write_file("$repo/implementation-guide/cwf-project.json", '{"privacy":{"scanner":"none"}}');
    $st = CWF::Privacy::scanner_state($repo);
    is($st->{state}, 'broken', 'an unstaged edit of the privacy block changes nothing');
    write_file("$repo/implementation-guide/cwf-project.json",
               '{"directory-structure":{"base-path":"elsewhere"}}');
    $st = CWF::Privacy::scanner_state($repo);
    is($st->{state}, 'broken', 'nor does an unstaged base-path edit');
    git_must($repo, 'checkout', '-q', '--', 'implementation-guide/cwf-project.json');

    # A replace ref swapping HEAD's blob for one without `required` is ignored.
    write_file("$tmp/weaker.json", '{"privacy":{"scanner":"none"}}');
    my (undef, $weak) = run_cmd({ chdir => $repo }, 'git', 'hash-object', '-w', "$tmp/weaker.json");
    my (undef, $orig) = run_cmd({ chdir => $repo }, 'git', 'rev-parse',
                                'HEAD:implementation-guide/cwf-project.json');
    chomp($weak, $orig);
    git_must($repo, 'replace', $orig, $weak);
    $st = CWF::Privacy::scanner_state($repo);
    is($st->{state}, 'broken', 'a git replace of the committed settings changes nothing');

    my ($t2, $unborn) = repo();
    write_file("$unborn/implementation-guide/cwf-project.json", '{"privacy":{"required":true}}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$t2/home" };
    is(CWF::Privacy::scanner_state($unborn)->{state}, 'not-configured',
       'an unborn HEAD is an absent project layer');

    my $notrepo = tempdir(CLEANUP => 1);
    ($s, $why) = CWF::Privacy::settings($notrepo);
    ok(!$s, 'a git failure reading the project layer is an error, never an absent layer');
    like($why // '', qr/cannot be read/, 'and says so');
};

# A fake external scanner: `version` passes; `redact` sleeps (starting a child
# that records its pid); `staged` sleeps past the unattended limit, then prints
# a finding whose path holds a control character; anything else faults with a
# cause on standard error.
sub fake_scanner {
    my ($tmp) = @_;
    my $path = "$tmp/fake-scanner";
    write_file($path, <<"PL");
#!/usr/bin/env perl
use strict; use warnings;
my \$cmd = \$ARGV[-1] eq 'staged' ? 'staged' : \$ARGV[0];
if (\$cmd eq 'version') { print "fake 3.0.0\\n"; exit 0 }
if (\$cmd eq 'redact') {
    my \$pid = fork();
    if (!\$pid) { exec 'sleep', '30' }
    open my \$fh, '>', "$tmp/child.pid" or die; print \$fh \$pid; close \$fh;
    sleep 30; exit 0;
}
if (\$cmd eq 'staged') {
    sleep 2;
    print qq({"path":"a\\\\u001b[31mb","line":1,"rule":"r","label":null,"id":"0123456789abcdef","place":"a","once":null}\\n);
    exit 1;
}
print STDERR "fake: the terms file holds no terms\\n";
exit 2;
PL
    chmod 0700, $path;
    return $path;
}

subtest 'TC-1.6: time limits, process groups, display and fault causes' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    local $CWF::Privacy::UNATTENDED_TIMEOUT = 1;
    my $fake = fake_scanner($tmp);
    user_settings($tmp, qq({"privacy":{"scanner":"external","scanner_path":["$fake"]}}));
    my $st = CWF::Privacy::scanner_state($repo);
    is($st->{state}, 'configured', 'the fake scanner is configured from the user layer');
    my $r = CWF::Privacy::scan($repo, $st, 'redact', input => "text\n");
    like($r->{broken} // '', qr/timed out/, 'a redact past its limit is broken, not clean');
    my $child = must_read_text("$tmp/child.pid");
    select undef, undef, undef, 0.2;
    ok(!kill(0, $child), 'its process group was killed, the child too');
    $r = CWF::Privacy::scan($repo, $st, 'staged');
    ok($r->{ran}, 'staged has no time limit');
    is($r->{findings}[0]{kind}, 'ambiguous', 'a finding without a kind is ambiguous');
    like($r->{findings}[0]{path}, qr/\\x\{1b\}/, 'a control character in path is shown escaped');
    $r = CWF::Privacy::scan($repo, $st, 'files', paths => ['a']);
    like($r->{broken} // '', qr/exit 2\): fake: the terms file holds no terms/,
         'a fault carries the scanner\'s own cause');
};

subtest 'TC-1.8: an intact preserved report' => sub {
    my ($tmp, $repo) = repo('{}');
    my $key = 'abcdefabcdef-1700000000';
    my $task = 'implementation-guide/9-feature-x';
    my ($dir) = preserved_report($repo, key => $key, body => "body text\n") =~ m{\A(.+)/[^/]+\z};
    my $report = must_read_text("$repo/$dir/security.md");
    my $b = CWF::ReportPreserve::body_bound($report);
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'round');
    my ($ok, $why) = CWF::Privacy::intact_preserved_report($repo, "$dir/security.md", 'worktree');
    ok($ok, 'unchanged at its path: intact (working tree)') or diag $why;
    ($ok, $why) = CWF::Privacy::intact_preserved_report($repo, "$dir/security.md", 'index');
    ok($ok, 'unchanged at its path: intact (index)') or diag $why;

    git_must($repo, 'mv', 'implementation-guide/9-feature-x', 'implementation-guide/9-feature-y');
    (my $moved = $dir) =~ s/9-feature-x/9-feature-y/;
    ($ok, $why) = CWF::Privacy::intact_preserved_report($repo, "$moved/security.md", 'index');
    ok($ok, 'renamed and unchanged: intact') or diag $why;

    write_file("$repo/$moved/security.md", $report =~ s/body text/body texT/r);
    ($ok) = CWF::Privacy::intact_preserved_report($repo, "$moved/security.md", 'worktree');
    ok(!$ok, 'one byte changed: not intact');
    run_cmd({ chdir => $repo }, 'git', 'hash-object', '-w', "$moved/security.md");
    git_must($repo, 'add', '--', "$moved/security.md");
    ($ok) = CWF::Privacy::intact_preserved_report($repo, "$moved/security.md", 'index');
    ok(!$ok, 'an object that exists but is not reachable from the ref: not intact');

    # A record with no digest is not a round record, whatever its body line says.
    my $bare = "implementation-guide/9-feature-y/changeset-reviews/implementation-exec/"
             . 'abcdefabcdef-1700000001';
    write_file("$repo/$bare/security.md", $report);
    write_file("$repo/$bare/round", "task 9 phase f\nlens security findings 1 body $b->[0] $b->[1]\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'bare');
    ($ok, $why) = CWF::Privacy::intact_preserved_report($repo, "$bare/security.md", 'index');
    ok(!$ok, 'a record that does not parse: not intact');
    like($why // '', qr/does not verify/, 'and says so');
};

subtest 'TC-1.9: the acceptance ledger' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my $line = "0123456789abcdef\ta.txt\tgeneric";
    my ($l, $why) = CWF::Privacy::acceptance_ledger_read($repo);
    ok($l && !%$l, 'no directory: an empty ledger');
    my $slug = CWF::Privacy::ledger_slug($repo);
    is($slug, CWF::Common::encode_project_dir(Cwd::realpath($repo)),
       'the ledger is named as Claude Code names its project directories');
    my $dir = "$tmp/home/.cwf/privacy/$slug";
    make_path($dir, { mode => 0700 });
    chmod 0700, "$tmp/home/.cwf", "$tmp/home/.cwf/privacy";
    write_file("$dir/accepted", "$line\n");
    chmod 0600, "$dir/accepted";
    ($l, $why) = CWF::Privacy::acceptance_ledger_read($repo);
    ok(!$l, 'a ledger that records no repository: broken (f- round 4, security-1)');
    # The slug is lossy, so the directory names the repository it was made for.
    write_file("$dir/repository", "$tmp/other.repo\n");
    chmod 0600, "$dir/repository";
    ($l, $why) = CWF::Privacy::acceptance_ledger_read($repo);
    ok(!$l, 'a ledger made for another repository with the same slug: broken');
    like($why // '', qr/another repository/, 'and says so');
    unlike($why // '', qr/\Q$tmp\E/, 'without naming either path');
    write_file("$dir/repository", Cwd::realpath($repo) . "\n");
    chmod 0600, "$dir/repository";
    ($l) = CWF::Privacy::acceptance_ledger_read($repo);
    ok($l->{$line}, 'a line is read');
    # Every worktree of one repository shares its ledger (f- round 4).
    git_must($repo, 'commit', '-q', '--allow-empty', '-m', 'base');
    git_must($repo, 'worktree', 'add', '-q', "$tmp/wt");
    is(CWF::Privacy::ledger_slug("$tmp/wt"), $slug, 'a linked worktree: the main checkout\'s slug');
    ($l) = CWF::Privacy::acceptance_ledger_read("$tmp/wt");
    ok($l->{$line}, 'and its ledger');
    # Another repository's ledger vouches for nothing here (f- round 3, security-1).
    my (undef, $other) = repo('{}');
    ($l) = CWF::Privacy::acceptance_ledger_read($other);
    ok($l && !%$l, 'another repository has its own, empty, ledger');
    # A write makes the directory and its binding.
    my ($ok, $wwhy) = CWF::Privacy::record_acceptance($other, ["2222222222222222\tc.txt\tgeneric"]);
    ok($ok, 'an acceptance is recorded in a new ledger') or diag $wwhy;
    my $odir = "$tmp/home/.cwf/privacy/" . CWF::Privacy::ledger_slug($other);
    is(must_read_text("$odir/repository"), Cwd::realpath($other) . "\n", 'which records its repository');
    is((stat "$odir/repository")[2] & 07777, 0600, 'the repository record is 0600');
    write_file("$dir/accepted", "$line\n1111111111111111\tb.txt\tgeneric\n");
    chmod 0600, "$dir/accepted";
    my ($n) = CWF::Privacy::revoke_acceptance($repo, '0123456789abcdef');
    is($n, 1, 'revoke drops the id');
    ($l) = CWF::Privacy::acceptance_ledger_read($repo);
    is_deeply([sort keys %$l], ["1111111111111111\tb.txt\tgeneric"], 'and keeps every other line');
    is((stat "$dir/accepted")[2] & 07777, 0600, 'the ledger stays 0600');
    ($n) = CWF::Privacy::revoke_acceptance($repo, '0123456789abcdef');
    is($n, 0, 'revoking an id the ledger lacks removes nothing');
    write_file("$dir/accepted", "not a line\n");
    ($l, $why) = CWF::Privacy::acceptance_ledger_read($repo);
    ok(!$l, 'malformed: broken, never empty');
    ($n, $why) = CWF::Privacy::revoke_acceptance($repo, '0123456789abcdef');
    ok(!defined $n, 'a broken ledger refuses a revoke');
    unlike($why // '', qr/\Q$tmp\E/, 'and no message names the home path');
    unlink "$dir/accepted";
    symlink "$tmp/elsewhere", "$dir/accepted";
    ($l, $why) = CWF::Privacy::acceptance_ledger_read($repo);
    ok(!$l, 'symlinked: broken');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0, 'sandbox off: not trusted');
    write_file("$repo/.claude/settings.json", '{"sandbox":{"enabled":true},"permissions":{"deny":["'
             . join('","', @CWF::Privacy::ACCEPTANCE_LEDGER_DENIES) . '"]}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 1, 'sandbox on with the denies: trusted');
    write_file("$repo/.claude/settings.local.json", '{"permissions":{"allow":[]}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 1, 'a local file that leaves the sandbox: trusted');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"enabled":false}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0,
       'the personal settings file turning the sandbox off: not trusted');
    write_file("$repo/.claude/settings.local.json", '{');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0, 'an unreadable personal file: not trusted');
    # Task 317 g-: the sandbox enabled only in the personal file counts.
    my $denies = '"permissions":{"deny":["' . join('","', @CWF::Privacy::ACCEPTANCE_LEDGER_DENIES) . '"]}';
    write_file("$repo/.claude/settings.json", "{$denies}");
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"enabled":true}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 1, 'enabled only in the personal file: trusted');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"enabled":"yes"}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0, 'a non-boolean personal value: not trusted');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"autoAllowBashIfSandboxed":true}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0, 'neither layer enables it: not trusted');
    write_file("$repo/.claude/settings.json", '{"sandbox":{"enabled":true}}');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"enabled":true}}');
    is(CWF::Privacy::acceptance_ledger_trusted($repo), 0, 'on, but the denies are missing: not trusted');

    # Task 319: denies_trusted names which condition failed.
    my @T = @CWF::Privacy::TRANSCRIPT_DENIES;
    my ($ok, $kind, $detail) = CWF::Privacy::denies_trusted($repo, @T);
    is_deeply([$ok, $kind, $detail], [0, 'deny-missing', $T[0]], 'denies_trusted: names the missing deny');
    write_file("$repo/.claude/settings.json",
               '{"sandbox":{"enabled":true},"permissions":{"deny":["' . join('","', @T) . '"]}}');
    is_deeply([CWF::Privacy::denies_trusted($repo, @T)], [1], 'denies_trusted: transcript denies present');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":{"enabled":false}}');
    is((CWF::Privacy::denies_trusted($repo, @T))[1], 'sandbox-off', 'denies_trusted: sandbox off');
    write_file("$repo/.claude/settings.local.json", '{"sandbox":[]}');
    ($ok, $kind, $detail) = CWF::Privacy::denies_trusted($repo, @T);
    is($kind, 'settings-unreadable', 'denies_trusted: non-object local sandbox');
    like($detail, qr/settings\.local\.json/, 'and names the local file');
    write_file("$repo/.claude/settings.local.json", '[]');
    is((CWF::Privacy::denies_trusted($repo, @T))[1], 'settings-unreadable', 'denies_trusted: non-object local file');
    write_file("$repo/.claude/settings.local.json", '{');
    is((CWF::Privacy::denies_trusted($repo, @T))[1], 'settings-unreadable', 'denies_trusted: malformed local file');
    unlink "$repo/.claude/settings.local.json";
    write_file("$repo/.claude/settings.json", '[]');
    ($ok, $kind, $detail) = CWF::Privacy::denies_trusted($repo, @T);
    is($kind, 'settings-unreadable', 'denies_trusted: project settings not an object');
    like($detail, qr/\A\.claude\/settings\.json/, 'and names the project file');
};

subtest '347 TC-6: a finding that does not say what an answer covers is a broken scanner' => sub {
    my ($tmp, $repo) = repo('{}');
    my $says = "$tmp/says";
    my $fake = "$tmp/fake";
    write_file($fake, "#!/usr/bin/env perl\nopen my \$h, '<', '$says' or die; print <\$h>; exit 1;\n", 0700);
    my $scan = sub {
        my (%o) = @_;
        my %f = (path => 'a.md', line => 1, rule => 's/r', id => '0123456789abcdef', kind => 'ambiguous',
                 place => 'a.md', once => 'a.md', %o);
        delete @f{ grep { ref $f{$_} } keys %f };
        write_file($says, JSON::PP->new->ascii->encode(\%f) . "\n");
        return CWF::Privacy::scan($repo, { state => 'configured', argv => [$fake] }, 'staged');
    };
    ok($scan->()->{ran}, 'its own path') or diag explain $scan->();
    ok($scan->(once => undef)->{ran}, 'no scope of its own');
    ok($scan->(path => undef, once => ':message:0123456789abcdef')->{ran}, 'one message');
    for my $c (['no place', place => []], ['no once', once => []], ['another path', once => 'b.md'],
               ['every path', once => '**'], ['every message', path => undef, once => ':message'],
               ['a wildcard path', path => 'a*.md', once => 'a*.md'],
               ['a message for a file', once => ':message:0123456789abcdef']) {
        my ($name, @o) = @$c;
        like($scan->(@o)->{broken} // '', qr/printed a finding (?:that|whose)/, "$name: broken");
    }
};

# ---- Task 347 (e- TC-7 to TC-10)

my $ID  = '0123456789abcdef';
my $MSG = 'fedcba9876543210';
my $OID = 'a' x 40;

sub finding {
    my ($place, $once, %o) = @_;
    return { id => $ID, rule => 'core/home-path', kind => 'ambiguous', line => 1, place => $place, once => $once, %o };
}

sub noted { return CWF::Privacy::note_findings([@_])->[0] }

subtest '347 TC-7: the note' => sub {
    my ($tmp, $repo) = repo('{}');
    my $note = "$repo/.git/cwf-privacy-findings";
    my @f = (finding('b.txt', 'b.txt'), finding('a.txt', 'a.txt'), finding('b.txt', 'b.txt', line => 2),
             finding("message $MSG", ":message:$MSG", id => $MSG), finding('w*.txt', undef, id => '1' x 16),
             finding("old.txt ($OID)", 'old.txt', id => '2' x 16),
             finding("refs/cwf/kept:c.txt ($OID)", 'c.txt', id => '3' x 16),
             finding("commit $OID message", ":message:$MSG", id => '4' x 16),
             finding("caf\x{e9}.txt", "caf\x{e9}.txt", id => '5' x 16),
             finding('own.txt', 'own.txt', id => '6' x 16, kind => 'clear'));
    is(CWF::Privacy::leave_note($repo, CWF::Privacy::note_findings(\@f)), undef, 'written');
    is((stat $note)[2] & 07777, 0600, 'mode 0600');
    my ($n, $why) = CWF::Privacy::read_note($repo);
    ok($n, 'and read') or return diag $why;
    is(scalar @$n, 8, 'one for each id');
    is_deeply($n->[0], { id => $ID, rule => 'core/home-path', kind => 'ambiguous',
                         places => [map { +{ place => $_, once => $_ } } 'a.txt', 'b.txt'] },
              'its places sorted, each once');
    # Another work tree has its own.
    git_must($repo, 'worktree', 'add', '-q', "$tmp/wt");
    ok(!(CWF::Privacy::read_note("$tmp/wt"))[0], 'a linked work tree does not read it');

    my $json = JSON::PP->new->ascii->canonical;
    my %good = %{ $n->[0] };
    for my $c (['an unknown field', { %good, more => 1 }], ['no rule', { %good, rule => undef }],
               ['a rule with words after it', { %good, rule => 'core/home-path is fine' }],
               ['a rule with no set', { %good, rule => 'home-path' }], ['an id', { %good, id => 'xyz' }],
               ['a kind', { %good, kind => 'generic' }], ['no places', { %good, places => [] }],
               (map { ["a place: $_->[0]", { %good, places => [{ place => $_->[1], once => $_->[2] }] }] }
                    ['a line break', "a\nb", undef], ['another scope', 'a.txt', 'b.txt'],
                    ['every path', 'a.txt', '**'], ['every message', "message $MSG", ':message'],
                    ['another message', "message $MSG", ":message:$ID"],
                    ['a message for a file', 'a.txt', ":message:$MSG"], ['a list', ['a.txt'], undef]),
               ['places out of order', { %good, places => [reverse @{ $good{places} }] }]) {
        my ($name, $bad) = @$c;
        write_file($note, $json->encode({ findings => [$bad] }));
        my ($got, $w) = CWF::Privacy::read_note($repo);
        ok(!$got, "refused: $name");
        like($w // '', qr/malformed.*run the stopped step again/, "$name: and says what to do");
    }
    write_file($note, $json->encode({ findings => [\%good, \%good] }));
    ok(!(CWF::Privacy::read_note($repo))[0], 'refused: an id twice');
    write_file($note, $json->encode({ findings => [\%good], by => 'x' }));
    ok(!(CWF::Privacy::read_note($repo))[0], 'refused: an unknown field at the top');

    # A failed write leaves no old note, and the ask says why.
    write_file($note, $json->encode({ findings => [\%good] }));
    my @lines = CWF::Privacy::ask_lines($repo, [finding("a\nb", undef)]);
    ok(!-e $note, 'a finding that cannot be noted leaves no note');
    like("@lines", qr/could not be noted: a place of id $ID/, 'and the ask gives the cause');
    unlike("@lines", qr/Privacy finding/, 'in place of the question');
    unlink $note;
    mkdir $note or die;
    like(join('', CWF::Privacy::ask_lines($repo, [finding('a.txt', 'a.txt')])), qr/could not be noted/,
         'nor can an old note that cannot be removed be answered');
};

subtest '347 TC-8: the wording' => sub {
    my $fixed = sub { return CWF::Privacy::note_wording($_[0])->{fixed} };
    my $msg = noted(finding("message $MSG", ":message:$MSG"));
    like($fixed->($msg), qr{\A
        Privacy\ finding\ $ID:\ core/home-path\n
        Where:\ message\ $MSG\n
        The\ rule\ and\ id\ are\ as\ noted\ when\ the\ commit\ was\ refused\.\ CwF\ cannot\ check\ them\ again,\ as\ the\ message\ is\ not\ kept\.\n
        Always\ fine:\ never\ raised\ again,\ in\ any\ file\ or\ commit\ message\.\n
        Just\ this\ once:\ only\ this\ commit\ message\.\ It\ is\ asked\ again\ if\ the\ message\ is\ changed\.\n
        Ask:\ [0-9a-f]{16}\z}x, 'an uncommitted message');
    my $file = noted(finding('a.txt', 'a.txt'));
    like($fixed->($file), qr/^Just this once: only this file\.$/m, 'a file');
    unlike($fixed->($file), qr/not kept/, 'a file is not said to be unkept');
    unlike($fixed->(noted(finding("commit $OID message", ":message:$MSG"))), qr/not kept/, 'nor is a commit');
    my @five = map { finding("$_.txt", "$_.txt") } 'a' .. 'e';
    my $five = noted(@five);
    like($fixed->($five), qr/^Where: a\.txt; b\.txt; c\.txt; and 2 more$/m, 'the first three places');
    like($fixed->($five), qr/only these 5 places\./, 'and how many just this once covers');
    isnt($fixed->($five), $fixed->(noted(@five[0 .. 3], finding('f.txt', 'f.txt'))),
         'a place not shown changes the digest');
    my $wild = noted(finding('a.txt', 'a.txt'), finding('w*.txt', undef));
    like($fixed->($wild), qr/^Just this once is not offered: no entry can name each/m, 'not offered');
    is_deeply([map { $_->[0] } @{ CWF::Privacy::note_wording($wild)->{choices} }], ['Always fine', 'No'],
              'nor among the choices');
    is_deeply([CWF::Privacy::note_entries($five, 'Always fine', 'why')], ["$ID\t**\twhy"], 'always fine');
    is_deeply([CWF::Privacy::note_entries($five, 'Just this once', 'why')],
              [map { "$ID\t$_.txt\twhy" } 'a' .. 'e'], 'just this once: an entry for each place');
    is_deeply([CWF::Privacy::note_entries($five, 'No', 'why')], [], 'no: nothing');
    is_deeply([CWF::Privacy::note_entries(noted(finding("caf\x{e9}", "caf\x{e9}")), 'Just this once', 'why')],
              ["$ID\tcaf\xc3\xa9\twhy"], 'an entry is bytes');
};

subtest '347 TC-9, TC-10: recording' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my $record = "$repo/.privgrep-allow";
    my $ledger = "$tmp/home/.cwf/privacy/" . CWF::Privacy::ledger_slug($repo) . '/accepted';
    my @l = map { "$ID\t$_.txt\tgeneric" } 'a' .. 'd';
    write_file($record, "# a comment\n\n$l[0]");
    my $add = sub { return CWF::Privacy::record_acceptance($repo, [@_]) };
    my ($ok, $why) = $add->(@l[0, 1, 1]);
    ok($ok, 'recorded') or diag $why;
    is(must_read_text($record), "# a comment\n\n$l[0]\n$l[1]\n", 'only what the record lacks is added to it');
    is(must_read_text($ledger), "$l[0]\n$l[1]\n", 'and what the ledger lacks to that');
    $add->("$ID\ta.txt\tanother reason", $l[0]);
    is(must_read_text($record), "# a comment\n\n$l[0]\n$l[1]\n$ID\ta.txt\tanother reason\n",
       'a different reason is another line');

    SKIP: {
        skip 'running as root', 6 unless $>;
        my @was = map { must_read_text($_) } $record, $ledger;
        chmod 0500, $ledger =~ s{/accepted\z}{}r;
        ($ok) = $add->($l[2]);
        ok(!$ok, 'a ledger that cannot be written: refused');
        chmod 0700, $ledger =~ s{/accepted\z}{}r;
        is_deeply([map { must_read_text($_) } $record, $ledger], \@was, 'and neither file is changed');
        chmod 0500, $repo;
        ($ok) = $add->($l[2]);
        chmod 0700, $repo;
        ok(!$ok, 'a record that cannot be written: refused');
        is(must_read_text($record), $was[0], 'and the record is unchanged, so the finding is still raised');
        ($ok) = $add->("$ID\tc.txt\ta second answer");
        ok($ok, 'a second answer, with another reason, completes');
        is(must_read_text($record), "$was[0]$ID\tc.txt\ta second answer\n", 'and is what is recorded');
    }
    write_file($ledger, "not a line\n", 0600);
    my $was = must_read_text($record);
    ($ok) = $add->($l[3]);
    ok(!$ok, 'a broken ledger: refused');
    is(must_read_text($record), $was, 'and nothing is recorded');
};

subtest 'TC-1.10 (unit): fix_clear and fix_region' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($locs) = CWF::Privacy::locations($repo);
    ok($locs, 'the location set is determined');
    my $state = { state => 'not-configured' };
    my ($out) = CWF::Privacy::fix_clear($repo, "see $tmp/home/x\n", locs => $locs, state => $state);
    is($out, "see ~/x\n", 'not configured: locations only');

    my $run = { family => 'changeset', phase => 'implementation-exec', task_num => '9',
                rev => 'a' x 40, key => 'abcdefabcdef-1', over_cap => 'no' };
    my $kept = CWF::ReportPreserve::compose_header($run, 'security', 'findings')
             . "\nreviewer saw $tmp/home/y\n";
    my $bound = CWF::ReportPreserve::body_bound($kept);
    (my $answered = $kept) =~ s/(# Author Response\n)/$1\n- security-1: applied -- see $tmp\/home\/z\n/;
    my ($fixed, $why) = CWF::Privacy::fix_region($repo, $answered, bound => $bound,
                                                 locs => $locs, state => $state);
    like($fixed, qr{applied -- see ~/z}, 'the Author Response location is fixed');
    like($fixed, qr{reviewer saw \Q$tmp\E/home/y}, 'the bound body is untouched');
    my ($line) = CWF::ReportPreserve::author_response_line($fixed, 'security-1', $bound);
    ok($line, 'the body bound still verifies');

    {
        local $CWF::ReportPreserve::HOME_OF = sub { undef };
        my ($none, $lwhy) = CWF::Privacy::locations($repo);
        ok(!$none && $lwhy, 'an undeterminable location refuses');
    }

    my $cfg = link_scanner($repo, "$tmp/cfg");
    write_file("$repo/implementation-guide/cwf-project.json", '{"privacy":{"scanner":"cwf"}}');
    git_must($repo, 'add', 'implementation-guide');
    git_must($repo, 'commit', '-q', '-m', 'scanner');
    local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
    $state = CWF::Privacy::scanner_state($repo);
    is($state->{state}, 'broken', 'a fresh init with no terms is broken, not configured');
    like($state->{why}, qr/holds no terms/, 'with the scanner\'s own cause');
    write_file("$cfg/terms", "$TERM\tHOSTA\n");
    chmod 0600, "$cfg/terms";
    $state = CWF::Privacy::scanner_state($repo);
    is($state->{state}, 'configured', 'cwf-privgrep is configured');
    ($out) = CWF::Privacy::fix_clear($repo, "at $tmp/home/x on $TERM\n", locs => $locs, state => $state);
    is($out, "at ~/x on HOSTA\n", 'configured: locations, then the redact');
    my ($again) = CWF::Privacy::fix_clear($repo, $out, locs => $locs, state => $state);
    is($again, $out, 'idempotent');
};

subtest 'fix_file refuses what it must not rewrite' => sub {
    my ($tmp, $repo) = repo('{}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($locs) = CWF::Privacy::locations($repo);
    my %o = (locs => $locs, state => { state => 'not-configured' });
    for my $rel ('../x.md', '/etc/x.md', '', 'a//b.md', './a.md') {
        my ($done, $why) = CWF::Privacy::fix_file($repo, $rel, %o);
        ok(!defined $done, "'$rel': refused");
        like($why // '', qr/not a path inside the repository/, "'$rel': as outside the root");
    }
    write_file("$repo/bin.md", "a\0b $tmp/home/x\n");
    my ($done, $why) = CWF::Privacy::fix_file($repo, 'bin.md', %o);
    like($why // '', qr/is not text/, 'a file holding a NUL: refused');

    mkdir "$repo/real";
    write_file("$repo/real/a.md", "at $tmp/home/x\n");
    symlink "$repo/real", "$repo/via" or die;
    ($done, $why) = CWF::Privacy::fix_file($repo, 'via/a.md', %o);
    like($why // '', qr/cannot be reached/, 'a symlinked directory on the way: refused');
    is(must_read_text("$repo/real/a.md"), "at $tmp/home/x\n", 'and nothing was written through it');
    ($done) = CWF::Privacy::fix_file($repo, 'real/a.md', %o);
    is($done, 'changed', 'the same file reached through real directories is fixed');

    write_file("$repo/tracked.md", "at $tmp/home/x\n");
    write_file("$repo/.cwf/security/script-hashes.json", JSON::PP->new->encode(
        { docs => { t => { path => 'tracked.md', sha256 => '0' x 64 } } }));
    ($done, $why) = CWF::Privacy::fix_file($repo, 'tracked.md', %o);
    like($why // '', qr/hash-tracked/, 'a hash-tracked file: refused');
    write_file("$repo/.cwf/security/script-hashes.json", '{');
    ($done, $why) = CWF::Privacy::fix_file($repo, 'tracked.md', %o);
    like($why // '', qr/hash manifest cannot be used/, 'an unusable manifest: refused');
    is(must_read_text("$repo/tracked.md"), "at $tmp/home/x\n", 'neither was written');
    unlink "$repo/.cwf/security/script-hashes.json";

    SKIP: {
        skip 'running as root: a read-only directory stays writable', 2 if $> == 0;
        write_file("$repo/real/b.md", "at $tmp/home/x\n");
        chmod 0500, "$repo/real";
        my @r = eval { CWF::Privacy::fix_file($repo, 'real/b.md', %o) };
        chmod 0700, "$repo/real";
        ok(!$@, 'a write fault is returned, not thrown') or diag $@;
        ok(!defined $r[0] && ($r[1] // '') =~ /could not be written/, 'and names the file');
    }
};

subtest 'TC-1.10: the checkpoint replaces locations in the phase file' => sub {
    my ($tmp, $repo) = repo('{ "versioning": { "major_minor": "v1.0" } }');
    my $task = "$repo/implementation-guide/277-bugfix-demo";
    my $home = "$tmp/home";
    my ($scratch) = CWF::Common::scratch_parent($repo);
    write_file("$task/a-task-plan.md",
               "# Plan\n\n## Task Reference\n- **Branch**: bugfix/277-demo\n"
             . "- **Template Version**: 2.1\n\nSee $home/notes and $scratch/task-277/x.\n\n"
             . "## Status\n**Status**: In Progress\n");
    git_must($repo, 'add', '-A');
    git_must($repo, 'commit', '-q', '-m', 'task');
    # The child, and every Perl it runs, reads its ~/.cwf from the temp home,
    # never the owner's.
    local $ENV{CWFTEST_PRIVACY_HOME} = $home;
    local $ENV{PERL5LIB} = "$REPO/t/lib";
    local $ENV{PERL5OPT} = '-MCWFTest::PrivacyHome';
    my ($rc, $out, $err) = run_cmd({ chdir => $repo, stderr => 'merge' },
        "$REPO/.cwf/scripts/command-helpers/cwf-checkpoint-commit",
        'implementation-guide/277-bugfix-demo', 'a', 'why', '--co-developed-by=Test Model test-model');
    is($rc, 0, 'the checkpoint commits') or diag $out;
    my (undef, $blob) = run_cmd({ chdir => $repo }, 'git', 'show',
                                'HEAD:implementation-guide/277-bugfix-demo/a-task-plan.md');
    like($blob, qr{See ~/notes and <scratch>/task-277/x\.}, 'the committed file holds placeholders');
    unlike($blob, qr/\Q$home\E/, 'and no home path');
};

subtest 'TC-2.1: preservation redacts a listed term; a broken scanner refuses it' => sub {
    my ($tmp, $repo) = repo('{"privacy":{"scanner":"cwf"}}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my $cfg = link_scanner($repo, "$tmp/cfg", terms => "$TERM\tHOSTA\n");
    my $task = 'implementation-guide/9-feature-x';
    write_file("$repo/$task/f-implementation-exec.md", "# F\n");
    my $n = 0;
    my $run = sub {
        my $key = 'abcdefabcdef-' . (1700000000 + $n++);
        return { root => $repo, task_dir => "$repo/$task", family => 'changeset',
                 phase => 'implementation-exec', key => $key, task_num => '9', rev => 'a' x 40,
                 over_cap => 'no', create => 3,
                 run_rel => "$task/changeset-reviews/implementation-exec/$key" };
    };
    my $body = "the reviewer saw $TERM at $tmp/home/x\n";
    {
        local $CWF::Privacy::PRIVGREP_CONFIG = $cfg;
        my ($r, $path) = CWF::ReportPreserve::preserve_lens($run->(), 'security', 'findings', $body);
        is($r, 'written', 'configured: preserved') or diag $path;
        like(must_read_text($path), qr/saw HOSTA at ~\/x/, 'with the term labelled and the location replaced');
    }
    {
        my ($r, $path) = CWF::ReportPreserve::preserve_lens($run->(), 'security', 'findings', $body,
                                                            undef, { state => 'not-configured' });
        like(must_read_text($path), qr/saw \Q$TERM\E at ~\/x/, 'not configured: locations only');
    }
    my ($r, $cause, $detail) = CWF::ReportPreserve::preserve_lens($run->(), 'security', 'findings', $body,
        undef, { state => 'broken', why => 'the privacy scanner faulted' });
    is($cause, 'scanner-broken', 'broken: refused');
    my $fake = fake_scanner($tmp);
    user_settings($tmp, qq({"privacy":{"scanner":"external","scanner_path":["$fake"]}}));
    write_file("$repo/implementation-guide/cwf-project.json", '{}');
    git_must($repo, 'commit', '-q', '-am', 'no project scanner');
    local $CWF::Privacy::UNATTENDED_TIMEOUT = 1;
    ($r, $cause, $detail) = CWF::ReportPreserve::preserve_lens($run->(), 'security', 'findings', $body);
    is($cause, 'scanner-broken', 'a redact that times out (the capture path\'s case): refused, so the '
                               . 'REDUCE preserves it');
    like($detail // '', qr/timed out/, 'and says so');
};

# Task 341: a report's credentials go too, with a scanner and without.
subtest 'fix_report: locations, credentials and terms' => sub {
    my ($tmp, $repo) = repo('{"privacy":{"scanner":"cwf"}}');
    local $CWF::ReportPreserve::HOME_OF = sub { "$tmp/home" };
    my ($locs) = CWF::ReportPreserve::private_locations($repo);
    local $CWF::Privacy::PRIVGREP_CONFIG =
        link_scanner($repo, "$tmp/cfg", terms => "$TERM\tHOSTA\nStripe\tCLIENTB\n");
    my %state = (configured => CWF::Privacy::scanner_state($repo), none => { state => 'not-configured' });
    my ($stripe) = grep { $_->[1] =~ /Stripe/ } tokens();
    my ($github) = grep { $_->[1] =~ /GitHub/ } tokens();
    my $secret = "$github->[2]$github->[3]";
    my $body = "$secret and $stripe->[2]$stripe->[3] at $tmp/home/x on $TERM\n";
    for my $how (sort keys %state) {
        my %o = (locs => $locs, state => $state{$how});
        my ($out, $why) = CWF::Privacy::fix_report($repo, $body, %o);
        is($why, undef, "$how: cleaned");
        is(holds_piece($out, $github->[3], $stripe->[3]), 0, "$how: no credential is left");
        like($out, qr/\A\[credential removed: GitHub token\] and .* at ~\/x on /, "$how: named, and the location gone");
        like($out, $how eq 'none' ? qr/ on \Q$TERM\E$/ : qr/ on HOSTA$/, "$how: the term");
        my ($again) = CWF::Privacy::fix_report($repo, $out, %o);
        ok($again eq $out, "$how: a second run changes nothing");
        is_deeply([CWF::Credentials::removed_kinds($out)],
                  ['GitHub token', $how eq 'none' ? 'Stripe live secret key' : 'unknown kind'],
                  "$how: each kind is read back, a renamed one as unknown");
        my ($clear) = CWF::Privacy::fix_clear($repo, "$secret\n", %o);
        ok($clear eq "$secret\n", "$how: fix_clear leaves a credential, as history scrubbing needs");
    }

    no warnings 'redefine';
    my %none = (locs => $locs, state => $state{none});
    {
        my $runs = 0;
        my $real = \&CWF::Privacy::fix_clear;
        local *CWF::Privacy::fix_clear = sub { $runs++; $real->(@_) };
        CWF::Privacy::fix_report($repo, "a clean report\n", %none);
        is($runs, 1, 'a clean report is cleaned once');
        $runs = 0;
        local *CWF::Privacy::fix_clear = sub { $runs++; return ("$secret\n", undef) };
        my @r = CWF::Privacy::fix_report($repo, "x\n", %none);
        is_deeply(\@r, [undef, 'the report did not settle'], 'one that never settles is refused');
        cmp_ok($runs, '<', 20, 'after a few passes');
    }
    local *CWF::Credentials::redact_credentials = sub { die "$secret\n" };
    my @r = CWF::Privacy::fix_report($repo, $body, %none);
    is_deeply(\@r, [undef, 'the credential inspection failed'], 'a fault: refused, without its own text');
    my ($broken, $why) = do {
        local *CWF::Credentials::redact_credentials = sub { $_[0] };
        CWF::Privacy::fix_report($repo, $body, locs => $locs, state => { state => 'broken', why => 'faulted' });
    };
    is_deeply([$broken, $why], [undef, 'faulted'], 'a broken scanner: refused, with its reason');
};

# A shadowing module under .cwf/lib, outside the CWF:: namespace, in a child
# with its own copy of the library: refused unhashed, and refused when it would
# load after the check.
subtest 'TC-1.7: verify_running covers every module under .cwf/lib' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $root = "$tmp/root";
    make_path("$root/.cwf/scripts/command-helpers", "$root/.cwf/privgrep/rules/core",
              "$root/.cwf/security");
    copy_tree("$REPO/.cwf/lib", "$root/.cwf/lib");
    write_file("$root/.cwf/scripts/command-helpers/cwf-privgrep", must_read_text($PRIVGREP));
    write_file("$root/.cwf/privgrep/rules/core/local.rules",
               must_read_text("$REPO/.cwf/privgrep/rules/core/local.rules"));
    write_file("$root/.cwf/lib/ZZShadow.pm", "package ZZShadow; 1;\n");
    write_file("$root/.cwf/lib/ZZLate.pm", "package ZZLate; 1;\n");
    write_file("$tmp/child.pl", <<'PL');
use strict; use warnings;
my ($root, $hash_shadow) = @ARGV;
require CWF::Privacy; require ZZShadow; require Digest::SHA; require JSON::PP; require Cwd;
my $lib = Cwd::realpath("$root/.cwf/lib");
my $sha = sub { Digest::SHA->new(256)->addfile($_[0])->hexdigest };
# The check loads modules of its own; build the manifest until it covers them.
for (1 .. 4) { write_manifest(); CWF::Privacy::_verify_files($root) }
write_manifest();
sub write_manifest {
my %lib;
for my $m (keys %INC) {
    next unless defined $INC{$m} && !ref $INC{$m};
    my $real = Cwd::realpath($INC{$m});
    next unless defined $real && index($real, "$lib/") == 0;
    next if $m eq 'ZZShadow.pm' && !$hash_shadow;
    $lib{$m} = { path => '.cwf/lib/' . substr($real, length($lib) + 1), sha256 => $sha->($real) };
}
my $p = "$root/.cwf/scripts/command-helpers/cwf-privgrep";
my $r = "$root/.cwf/privgrep/rules/core/local.rules";
open my $fh, '>', "$root/.cwf/security/script-hashes.json" or die;
print $fh JSON::PP->new->encode({ lib => \%lib,
    scripts => { p => { path => '.cwf/scripts/command-helpers/cwf-privgrep', sha256 => $sha->($p) } },
    data    => { r => { path => '.cwf/privgrep/rules/core/local.rules', sha256 => $sha->($r) } } });
close $fh;
}
my ($ok, $why) = CWF::Privacy::verify_running($root);
print 'verify: ', ($ok ? 'ok' : $why), "\n";
exit 0 unless $ok;
print 'late: ', (eval { require ZZLate; 1 } ? 'loaded' : $@);
PL
    my ($rc, $out) = run_cmd({ stderr => 'merge' }, $^X, "-I$root/.cwf/lib", "$tmp/child.pl", $root, 0);
    like($out, qr{verify: \.cwf/lib/ZZShadow\.pm }, 'a non-CWF module loaded from .cwf/lib must be hashed')
        or diag $out;
    ($rc, $out) = run_cmd({ stderr => 'merge' }, $^X, "-I$root/.cwf/lib", "$tmp/child.pl", $root, 1);
    like($out, qr/verify: ok/, 'once hashed, it passes') or diag $out;
    like($out, qr/late: refused to load ZZLate\.pm/, 'a module under .cwf/lib loading later is refused');
};

# Last: verify_running installs an @INC hook for the rest of this process.
subtest 'TC-1.7: verify_running' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $root = "$tmp/root";
    make_path("$root/.cwf/scripts/command-helpers", "$root/.cwf/privgrep/rules/core",
              "$root/.cwf/security");
    symlink "$REPO/.cwf/lib", "$root/.cwf/lib" or die;
    write_file("$root/.cwf/scripts/command-helpers/cwf-privgrep", must_read_text($PRIVGREP));
    write_file("$root/.cwf/privgrep/rules/core/local.rules",
               must_read_text("$REPO/.cwf/privgrep/rules/core/local.rules"));
    write_file("$root/.cwf/privgrep/rules/core/local.rules~", "an editor backup\n");
    my $sha = sub { Digest::SHA->new(256)->addfile($_[0])->hexdigest };
    my $lib_real = Cwd::realpath("$REPO/.cwf/lib");
    my %lib;
    for my $m (keys %INC) {
        next unless defined $INC{$m} && !ref $INC{$m};
        my $real = Cwd::realpath($INC{$m});
        next unless defined $real && index($real, "$lib_real/") == 0;
        $lib{$m} = { path => '.cwf/lib/' . substr($real, length($lib_real) + 1), sha256 => $sha->($real) };
    }
    my %man = (
        lib     => \%lib,
        scripts => { p => { path => '.cwf/scripts/command-helpers/cwf-privgrep',
                            sha256 => $sha->($PRIVGREP) } },
        data    => { r => { path => '.cwf/privgrep/rules/core/local.rules',
                            sha256 => $sha->("$REPO/.cwf/privgrep/rules/core/local.rules") } },
    );
    my $write = sub { write_file("$root/.cwf/security/script-hashes.json",
                                 JSON::PP->new->canonical->encode(\%man)) };
    my $check = sub {
        $write->();
        return CWF::Privacy::_verify_files($root);
    };
    my ($ok, $why) = $check->();
    ok($ok, 'an unchanged install passes, an editor backup in the rules ignored') or diag $why;
    my $io = $lib{'CWF/IO.pm'}{sha256};
    $lib{'CWF/IO.pm'}{sha256} = '0' x 64;
    ($ok, $why) = $check->();
    like($why // '', qr{CWF/IO\.pm}, 'a modified CWF:: module is refused');
    delete $lib{'CWF/IO.pm'};
    ($ok, $why) = $check->();
    like($why // '', qr/no recorded template/, 'an unhashed CWF:: module is refused');
    $lib{'CWF/IO.pm'} = { path => '.cwf/lib/CWF/IO.pm', sha256 => $io };
    write_file("$root/.cwf/privgrep/rules/core/local.rules", "rule x\n  pattern y\n");
    ($ok, $why) = $check->();
    like($why // '', qr/local\.rules/, 'a modified core rule file is refused');
    write_file("$root/.cwf/privgrep/rules/core/local.rules",
               must_read_text("$REPO/.cwf/privgrep/rules/core/local.rules"));

    ok(!exists $INC{'CWF/Backlog.pm'}, 'precondition: CWF::Backlog is not loaded');
    $write->();
    ($ok, $why) = CWF::Privacy::verify_running($root);
    ok($ok, 'verify_running passes') or diag $why;
    ok(!eval { require CWF::Backlog; 1 }, 'a late require of an unverified CWF/ module fails');
    like($@, qr/refused to load CWF\/Backlog\.pm/, 'and says so');
};

done_testing();
