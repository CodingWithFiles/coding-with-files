#!/usr/bin/env perl
#
# cwf-git-hook-dispatch.t - the git hook dispatcher (TC-D1..D9) and the stub
# (TC-S1), run as subprocesses in temp repos. TC-D10 (terminal stdin) is manual.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo isolate_git write_file read_file run_cmd run_cmd_bytes must_read_bytes
                         repo_root tap_utf8);
use CWFTest::GitHooks qw(install_dispatcher write_hashes);
tap_utf8();

my $REPO_ROOT = repo_root();

local %ENV = %ENV;
my $HOME = tempdir(CLEANUP => 1);
isolate_git($HOME);

# A temp repo with the dispatcher laid down, and $repo/log for parts to write.
sub fixture {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or BAIL_OUT('no git repo');
    install_dispatcher($repo);
    write_hashes($repo);
    return $repo;
}

sub part {
    my ($repo, $hook, $name, $body, $mode) = @_;
    return write_file("$repo/.githooks/$hook.d/$name", "#!/bin/sh\n$body\n", $mode // 0700);
}

sub logger { my ($repo, $name) = @_; return qq{echo $name >> "$repo/log"} }

# A CwF part and its template, recorded in the fixture's script-hashes.json.
sub cwf_part {
    my ($repo, $hook, $name, $body) = @_;
    my $content = "#!/bin/sh\n$body\n";
    write_file("$repo/.cwf/templates/install/githooks/$hook.d/$name", $content, 0400);
    write_hashes($repo);
    return write_file("$repo/.githooks/$hook.d/$name", $content, 0700);
}

sub dispatch {
    my ($repo, $opt, @args) = @_;
    return run_cmd({ chdir => $repo, %$opt },
        "$repo/.cwf/scripts/command-helpers/cwf-git-hook-dispatch", @args);
}

subtest 'TC-D1 order and names' => sub {
    my $repo = fixture();
    part($repo, 'post-checkout', $_, logger($repo, $_)) for qw(90-c 10-a 50-b);
    part($repo, 'post-checkout', $_, logger($repo, 'BAD'))
        for ('10-cwf-x~', '50-repo-default.orig', 'README');
    my ($exit, $out, $err) = dispatch($repo, {}, 'post-checkout');
    is($exit, 0, 'exit 0') or diag $err;
    is(read_file("$repo/log"), "10-a\n50-b\n90-c\n", 'parts ran once each, in slot order');
    unlike($err, qr/cwf-x|orig|README/, 'names failing the pattern are not printed');
};

subtest 'TC-D2 bad parts' => sub {
    my $repo = fixture();
    my $target = write_file("$repo/target", "#!/bin/sh\n" . logger($repo, 'LINKED') . "\n", 0700);
    make_path("$repo/.githooks/pre-commit.d");
    symlink($target, "$repo/.githooks/pre-commit.d/20-link") or die $!;
    make_path("$repo/.githooks/pre-commit.d/30-dir");
    part($repo, 'pre-commit', '40-noexec', logger($repo, 'NOEXEC'), 0600);
    part($repo, 'pre-commit', '90-ok', logger($repo, '90-ok'));
    my ($exit, $out, $err) = dispatch($repo, {}, 'pre-commit');
    is($exit, 1, 'exit 1');
    like($err, qr/20-link: not a regular file/, 'symlinked part named');
    like($err, qr/30-dir: not a regular file/,  'directory named');
    like($err, qr/40-noexec: not executable/,   'non-executable part named');
    is(read_file("$repo/log"), "90-ok\n", 'later part still ran; bad ones did not');
};

subtest 'TC-D3 input' => sub {
    my $repo = fixture();
    part($repo, 'pre-push', "$_-p",
         qq{printf '%s|' "\$@" > "$repo/args-$_"; cat > "$repo/in-$_"}) for qw(10 20);
    my $stdin = "refs/heads/a 1 refs/heads/a 2\n\0binary\xff\n";
    # Bytes: the hook's stdin is handed on unread, invalid UTF-8 included.
    my ($exit, undef, $err) = run_cmd_bytes({ chdir => $repo, stdin => $stdin },
        "$repo/.cwf/scripts/command-helpers/cwf-git-hook-dispatch", 'pre-push', 'origin', 'a b');
    is($exit, 0, 'exit 0') or diag $err;
    for (qw(10 20)) {
        is(read_file("$repo/args-$_"), 'origin|a b|', "part $_ got the arguments");
        is(must_read_bytes("$repo/in-$_"), $stdin, "part $_ got the whole of stdin");
    }
};

subtest 'TC-D4 early exit' => sub {
    my $repo = fixture();
    part($repo, 'pre-push', '10-early', 'exit 0');
    part($repo, 'pre-push', '20-full', qq{cat > "$repo/in"});
    my $stdin = 'x' x (256 * 1024);
    my ($exit, undef, $err) = dispatch($repo, { stdin => $stdin }, 'pre-push', 'o', 'u');
    is($exit, 0, 'dispatcher survives a part that reads nothing') or diag $err;
    is(length(read_file("$repo/in") // ''), length $stdin, 'next part received all of it');
};

subtest 'TC-D5 failure' => sub {
    my $repo = fixture();
    part($repo, 'commit-msg', '10-fail', 'exit 3');
    part($repo, 'commit-msg', '20-kill', 'kill -TERM $$');
    part($repo, 'commit-msg', '30-ok', logger($repo, '30-ok'));
    my ($exit, undef, $err) = dispatch($repo, {}, 'commit-msg', 'MSG');
    is($exit, 1, 'exit 1');
    like($err, qr/10-fail: exit 3/, 'failing part named with its status');
    like($err, qr/20-kill: signal 15/, 'signalled part named with its signal');
    is(read_file("$repo/log"), "30-ok\n", 'every part ran');
};

subtest 'TC-D6 hook names' => sub {
    my $repo = fixture();
    for my $name ('nope', 'proc-receive', 'fsmonitor-watchman', 'pre-receive',
                  'update', 'post-receive', 'post-update', 'push-to-checkout') {
        my ($exit, $out, $err) = dispatch($repo, {}, $name);
        is($exit, 2, "$name: exit 2");
        unlike($out . $err, qr/\Q$name\E/, "$name: not echoed");
    }
    my ($exit) = dispatch($repo, {});
    is($exit, 2, 'no hook name: exit 2');
};

subtest 'TC-D7 verification' => sub {
    my $repo = fixture();
    cwf_part($repo, 'post-commit', '10-cwf-good', logger($repo, 'good'));
    cwf_part($repo, 'post-commit', '11-cwf-bad', logger($repo, 'bad'));
    write_file("$repo/.githooks/post-commit.d/11-cwf-bad", "#!/bin/sh\n" . logger($repo, 'EDITED') . "\n", 0700);
    part($repo, 'post-commit', '12-cwf-orphan', logger($repo, 'ORPHAN'));
    part($repo, 'post-commit', '50-project', logger($repo, 'project'));

    my ($exit, undef, $err) = dispatch($repo, {}, 'post-commit');
    is($exit, 1, 'exit 1');
    like($err, qr/11-cwf-bad: refused: does not match/, 'wrong hash refused');
    like($err, qr/12-cwf-orphan: refused: no recorded template/, 'no template entry refused');
    is(read_file("$repo/log"), "good\nproject\n", 'verified CwF part and project part ran')
        or diag $err;

    for my $case (['unreadable', sub { unlink $_[0] or die $! }],
                  ['unparseable', sub { write_file($_[0], '{') }]) {
        my ($what, $break) = @$case;
        unlink "$repo/log";
        $break->("$repo/.cwf/security/script-hashes.json");
        my ($x, undef, $e) = dispatch($repo, {}, 'post-commit');
        is($x, 1, "$what manifest: exit 1");
        like($e, qr/10-cwf-good: refused/, "$what manifest: CwF part refused");
        is(read_file("$repo/log"), "project\n", "$what manifest: project part still ran");
    }
};

subtest 'TC-D8 swap' => sub {
    my $repo = fixture();
    cwf_part($repo, 'post-merge', '10-cwf-x', logger($repo, 'cwf'));
    part($repo, 'post-merge', '05-swap',
         qq{printf '%s\\n' '#!/bin/sh' 'echo SWAPPED >> "$repo/log"' > "$repo/.githooks/post-merge.d/10-cwf-x"});
    my ($exit, undef, $err) = dispatch($repo, {}, 'post-merge', '0');
    is($exit, 1, 'exit 1');
    like($err, qr/10-cwf-x: refused/, 'part rewritten by an earlier slot is refused');
    ok(!-e "$repo/log", 'rewritten part did not run');
};

subtest 'TC-D9 empty' => sub {
    my $repo = fixture();
    my ($exit) = dispatch($repo, {}, 'pre-commit');
    is($exit, 0, 'no .d: exit 0');
    make_path("$repo/.githooks/pre-commit.d");
    ($exit) = dispatch($repo, {}, 'pre-commit');
    is($exit, 0, 'empty .d: exit 0');
};

subtest 'TC-D11 a part with no #! line runs with /bin/sh, as git runs such a hook' => sub {
    my $repo = fixture();
    write_file("$repo/.githooks/pre-commit.d/50-repo-default", logger($repo, 'plain') . "\n", 0700);
    my ($exit, undef, $err) = dispatch($repo, {}, 'pre-commit');
    is($exit, 0, 'exit 0') or diag $err;
    is(read_file("$repo/log"), "plain\n", 'it ran');
};

subtest 'TC-S2 stub with no dispatcher' => sub {
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or BAIL_OUT('no git repo');
    write_file("$repo/.githooks/pre-commit",
               read_file("$REPO_ROOT/.cwf/templates/install/githooks/hook-stub"), 0500);
    my ($exit, undef, $err) = run_cmd({ chdir => $repo }, "$repo/.githooks/pre-commit");
    is($exit, 1, 'exit 1');
    like($err, qr{pre-commit: \.cwf/scripts/command-helpers/cwf-git-hook-dispatch is missing},
         'names the hook and what is missing');
};

subtest 'TC-S1 stub' => sub {
    my $repo = fixture();
    my $stub = read_file("$REPO_ROOT/.cwf/templates/install/githooks/hook-stub");
    ok(defined $stub, 'stub template exists') or return;
    write_file("$repo/.githooks/post-checkout", $stub, 0500);
    part($repo, 'post-checkout', '90-probe', qq{echo "\$#:\$3" > "$repo/probe"});
    run_cmd({ chdir => $repo }, 'git', 'config', 'core.hooksPath', '.githooks');
    my ($exit, undef, $err) = run_cmd({ chdir => $repo }, 'git', 'checkout', '-q', '-b', 'other');
    is($exit, 0, 'checkout ok') or diag $err;
    is(read_file("$repo/probe"), "3:1\n", 'probe ran with git\'s three arguments');
};

done_testing();
