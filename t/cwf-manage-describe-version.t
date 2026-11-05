#!/usr/bin/env perl
#
# cwf-manage-describe-version.t — Unit tests for git_describe_version
# (Task 159 FR1: cwf_version derivation) and for the thin capture_git_lines
# adapter that replaced this file's original subject.
#
# The capture contract itself moved to CWF::Common::capture_git in Task 272 and
# is tested once, in t/common.t. Porting the two subtests that used to live here
# would have given that contract a second, weaker home; what remains is the one
# thing still local to cwf-manage — the adapter's SHAPE.
#
# Loads cwf-manage via do() (main() does not run under do),
# then calls the two helpers directly against throwaway git repos. No network.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use Cwd qw(getcwd abs_path);
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWFTest::Fixtures qw(run_cmd write_file tap_utf8);
tap_utf8();

my $SCRIPT = File::Spec->catfile(
    $FindBin::Bin, '..', '.cwf', 'scripts', 'cwf-manage'
);

# Deterministic git identity for the throwaway repos built below.
local $ENV{GIT_AUTHOR_NAME}     = 'CWF Test';
local $ENV{GIT_AUTHOR_EMAIL}    = 'test@example.invalid';
local $ENV{GIT_COMMITTER_NAME}  = 'CWF Test';
local $ENV{GIT_COMMITTER_EMAIL} = 'test@example.invalid';

# Load the script: its `main() unless caller` keeps main() from running under do.
do $SCRIPT;
die "Failed to load $SCRIPT: $@" if $@;

# git_in($dir, @args) — run git, die on failure, return trimmed stdout.
# List form, no shell: a fixture path carrying a space or a `$` stays one argument.
sub git_in {
    my ($dir, @args) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $dir }, 'git', @args);
    die "git @args failed (exit $rc): $err" if $rc;
    $out =~ s/\s+\z//;
    return $out;
}

# A repo with a single commit tagged $tag.
sub repo_one_tag {
    my ($tag) = @_;
    my $dir = tempdir(CLEANUP => 1);
    git_in($dir, 'init', '-q');
    write_file("$dir/f", "x\n");
    git_in($dir, 'add', '-A');
    git_in($dir, 'commit', '-q', '-m', 'c1');
    git_in($dir, 'tag', $tag);
    return $dir;
}

#==============================================================================
# capture_git_lines — the adapter's shape, not the capture contract
#==============================================================================

subtest 'capture_git_lines: an arrayref of chomped lines, and the exit code' => sub {
    plan tests => 4;
    my $dir = repo_one_tag('v1.2.3');
    my ($out, $rc) = main::capture_git_lines('-C', $dir, 'rev-parse', '--show-toplevel');
    is($rc, 0, 'exit 0 on success');
    is(ref($out), 'ARRAY', 'the first value is an arrayref, which four call sites destructure');
    is(scalar @$out, 1, 'one line captured');
    is(abs_path($out->[0]), abs_path($dir), 'and it is chomped — abs_path would fail on a trailing newline');
};

subtest 'capture_git_lines: a failed read is non-zero with no stderr in the lines' => sub {
    plan tests => 3;
    my $dir = repo_one_tag('v1.2.3');
    # A well-formed but non-existent ref: git writes "fatal: ..." to stderr and
    # exits non-zero. The adapter must surface the non-zero exit and must not let
    # git's stderr reach the caller as data (it asks for stderr => 'discard').
    my ($out, $rc) = main::capture_git_lines('-C', $dir, 'rev-parse', '--verify', 'zzz-nope');
    isnt($rc, 0, 'non-zero exit on a bad ref');
    is(ref($out), 'ARRAY', 'the arrayref is returned on the failure path too, never undef');
    unlike(join("\n", @$out), qr/fatal/i, 'git stderr not captured into stdout');
};

# The property `split /^/` + `chomp` was chosen FOR, over the planned
# `split /\n/`: a final line with no terminator. Asserted here so it is a guard
# rather than, as the planned form had it, an accident in the other direction.
subtest 'capture_git_lines: a final line with no newline is still a line' => sub {
    plan tests => 2;
    my $tmp = tempdir(CLEANUP => 1);
    my $bin = "$tmp/bin";
    write_file("$bin/git", "#!/usr/bin/env perl\nprint \"one\\ntwo\";\n", 0700);

    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($out) = main::capture_git_lines('whatever');
    is(scalar @$out, 2, 'both lines are returned, terminator or not');
    is_deeply($out, ['one', 'two'], 'and neither carries a stray newline');
};

# The empty-output shape find_git_root's `$cd->[0] // ''` depends on: an empty
# capture must yield the EMPTY list, not a one-element list containing ''.
subtest 'capture_git_lines: empty output is the empty list' => sub {
    plan tests => 2;
    my $dir = repo_one_tag('v1.2.3');
    my ($out, $rc) = main::capture_git_lines('-C', $dir, 'tag', '-l', 'no-such-tag-*');
    is($rc, 0, 'the command itself succeeded');
    is(scalar @$out, 0, 'no lines at all, so find_git_root falls to its default');
};

#==============================================================================
# git_describe_version
#==============================================================================

subtest 'git_describe_version: SHA on a tag → the tag' => sub {
    plan tests => 1;
    my $dir = repo_one_tag('v1.2.3');
    my $sha = git_in($dir, 'rev-parse', 'HEAD');
    is(main::git_describe_version($dir, $sha), 'v1.2.3', 'exact tag returned');
};

subtest 'git_describe_version: SHA past a tag → long form' => sub {
    plan tests => 1;
    my $dir = repo_one_tag('v1.2.3');
    write_file("$dir/g", "y\n");
    git_in($dir, 'add', '-A');
    git_in($dir, 'commit', '-q', '-m', 'c2');
    my $sha = git_in($dir, 'rev-parse', 'HEAD');
    like(main::git_describe_version($dir, $sha), qr/^v1\.2\.3-\d+-g[0-9a-f]+$/,
        'nearest-ancestor long form (vX.Y.Z-N-gHASH)');
};

subtest 'git_describe_version: no tags reachable → abbreviated SHA (not a ref)' => sub {
    plan tests => 1;
    my $dir = tempdir(CLEANUP => 1);
    git_in($dir, 'init', '-q');
    write_file("$dir/f", "x\n");
    git_in($dir, 'add', '-A');
    git_in($dir, 'commit', '-q', '-m', 'untagged');
    my $sha = git_in($dir, 'rev-parse', 'HEAD');
    like(main::git_describe_version($dir, $sha), qr/^[0-9a-f]{7,}$/,
        '--always yields an abbreviated SHA when no tags exist');
};

subtest 'git_describe_version: bad committish → falls back to the input SHA' => sub {
    plan tests => 1;
    my $dir = repo_one_tag('v1.2.3');
    my $bogus = '0' x 40;   # well-formed but non-existent
    is(main::git_describe_version($dir, $bogus), $bogus,
        'non-zero describe exit returns the input SHA (never empty / never a bare ref)');
};

done_testing();
