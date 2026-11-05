#!/usr/bin/env perl
#
# skill-root-anchor.t — Task 204. Verifies the repo-root anchor idiom that each
# CWF skill runs as its first Bash action: it makes the shell cwd the MAIN repo
# root so subsequent relative `.cwf/...` calls resolve from any cwd; it is a no-op
# at root; it is worktree-safe (anchors to the MAIN root, like find_git_root); and
# it is a tolerant no-op outside a git repo (never `cd ""` to a wrong target).
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use FindBin;
use Cwd qw(abs_path);
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWFTest::Fixtures qw(create_git_repo write_file run_cmd tap_utf8);
tap_utf8();

# The canonical anchor idiom — byte-identical to the block inserted into skills.
my $ANCHOR = <<'SH';
gcd=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
if [ -n "$gcd" ]; then r=$(cd "$(dirname "$gcd")" && pwd); [ "$PWD" = "$r" ] || cd "$r"; fi
SH

# Write a script that runs the anchor then prints the resulting pwd; return path.
sub anchor_pwd_script {
    my ($base) = @_;
    return write_file("$base/anchor-pwd.sh", "#!/bin/sh\n" . $ANCHOR . "pwd\n", 0700);
}

# Run a shell script file by its shebang with cwd = $cwd; return ($exit, $stdout chomped).
sub sh_in {
    my ($cwd, $script_file) = @_;
    my ($rc, $o) = run_cmd({ chdir => $cwd }, $script_file);
    chomp $o;
    return ($rc, $o);
}

# Add a runnable probe at .cwf/scripts/hooks/probe in $repo.
sub add_probe {
    my ($repo) = @_;
    make_path("$repo/.cwf/scripts/hooks");
    write_file("$repo/.cwf/scripts/hooks/probe", "#!/bin/sh\necho probe-ran\n", 0755);
}

plan tests => 4;

subtest 'TC-1: at repo root the anchor is a no-op' => sub {
    plan tests => 1;
    my $base = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($base) or do { plan skip_all => 'git unavailable'; return };
    my (undef, $pwd) = sh_in($repo, anchor_pwd_script($base));
    is(abs_path($pwd), abs_path($repo), 'cwd unchanged (still repo root)');
};

subtest 'TC-2: from a subdir — relative call fails, then succeeds after the anchor' => sub {
    plan tests => 2;
    my $base = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($base) or do { plan skip_all => 'git unavailable'; return };
    add_probe($repo);
    my $sub = "$repo/implementation-guide/204-x";
    make_path($sub);
    # (a) bare relative call from the subdir → not found (the bug)
    my ($rc_bare) = run_cmd({ chdir => $sub }, '.cwf/scripts/hooks/probe');
    isnt($rc_bare, 0, 'bare relative .cwf call fails from a subdir (exit non-zero)');
    # (b) anchor, then the same relative call → runs (two-halves regression)
    my $f = write_file("$base/anchor-call.sh", "#!/bin/sh\n" . $ANCHOR . ".cwf/scripts/hooks/probe\n", 0700);
    my ($rc2, $out2) = sh_in($sub, $f);
    is("$rc2|$out2", "0|probe-ran", 'anchor-then-relative-call succeeds and runs the probe');
};

subtest 'TC-3: from a linked worktree the anchor resolves the MAIN root' => sub {
    plan tests => 1;
    my $base = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($base) or do { plan skip_all => 'git unavailable'; return };
    my $wt = "$base/wt";
    (run_cmd({ chdir => $repo }, 'git', 'worktree', 'add', '-q', $wt, '-b', 'wtb'))[0] == 0
        or do { plan skip_all => 'git worktree unavailable'; return };
    my (undef, $pwd) = sh_in($wt, anchor_pwd_script($base));
    is(abs_path($pwd), abs_path($repo), 'anchored to MAIN root, not the worktree');
};

subtest 'TC-4: outside any git repo the anchor is a tolerant no-op' => sub {
    plan tests => 1;
    my $base = tempdir(CLEANUP => 1);
    my $non  = "$base/notrepo";
    make_path($non);
    my (undef, $pwd) = sh_in($non, anchor_pwd_script($base));
    is(abs_path($pwd), abs_path($non), 'cwd unchanged outside a git repo (no cd "")');
};

done_testing();
