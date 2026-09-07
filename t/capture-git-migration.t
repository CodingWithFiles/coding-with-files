#!/usr/bin/env perl
#
# capture-git-migration.t — the migration's behavioural cases (Task 272).
#
# t/common.t owns CWF::Common::capture_git's own contract. This file owns what
# the MIGRATION had to preserve or change at the sites that adopted it: that a
# hostile ref name is data rather than command text (AC1), that branch_exists
# gained a third state, that tag_at refuses to tag on an unreadable tag list,
# that the one file deliberately left unmigrated stayed that way, and that the
# retired names are gone from the tree.
#
# EVERY git call in here decodes the child's status with POSIX::WIFEXITED rather
# than reading run_quiet's scalar `$? >> 8`. That is not fastidiousness: `>> 8`
# is 0 for a signal-killed child, which is the precise defect this task removes,
# and a fixture that used the shifted form would build a repository that was
# never built and then test against it — the defect demonstrating itself inside
# the demonstration. CWFTest::Fixtures::_git_or_undef makes the same argument in
# the same words, which is why create_git_repo is reused rather than reinvented.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use File::Temp ();
use File::Find ();
use POSIX ();
use Cwd ();

use CWF::Common ();
use CWF::TaskPath ();
use CWF::Versioning ();
use CWFTest::Fixtures qw(create_git_repo);

my $ROOT = Cwd::abs_path("$FindBin::Bin/..");

# Restore the process cwd however the scope is left. Without it a croak between
# `chdir $repo` and `chdir $saved` strands the process inside a File::Temp tree
# that CLEANUP then unlinks — the recorded worktree/cwd class, which turns one
# failing case into a confusing cascade.
{
    package CwdGuard;
    sub new  { my ($c) = @_; return bless { saved => Cwd::getcwd() }, $c }
    sub DESTROY { my ($s) = @_; chdir $s->{saved} if defined $s->{saved}; return }
}

# git, with the status DECODED. Dies on anything but a clean exit 0.
sub _git {
    my (@args) = @_;
    my (undef, $raw) = CWF::Common::run_quiet('git', @args);
    die "git @args: could not be run\n"      unless defined $raw;
    die "git @args: did not exit normally\n" unless POSIX::WIFEXITED($raw);
    my $code = POSIX::WEXITSTATUS($raw);
    die "git @args: exit $code\n" if $code != 0;
    return 1;
}

# A stub `git` earlier on PATH. capture_git and the unmigrated backticks alike
# reach git through PATH, which is what lets a test drive a specific failure
# rather than wait for one.
#
# The bin dir is created 0700 explicitly and lives under a File::Temp root, so
# there is no window in which another local user can write the file this test
# then puts first on PATH and executes.
sub _stub_git {
    my ($dir, $body) = @_;
    unless (-d $dir) {
        mkdir($dir, 0700) or die "mkdir $dir: $!";
    }
    my $bin = "$dir/git";
    open my $fh, '>', $bin or die "open $bin: $!";
    print { $fh } "#!/usr/bin/env perl\n", $body;
    close $fh or die "close $bin: $!";
    chmod 0700, $bin or die "chmod $bin: $!";
    return $dir;
}

#==============================================================================
# TC-15 — a hostile ref name is data, never command text (AC1)
#==============================================================================

# The names are the Task 271 whitespace class, EXTENDED with the two payloads
# that discriminate the two spellings this task removed: `;` reaches the shell
# through an UNQUOTED interpolation (task-workflow.d/delete:167) and `'` breaks
# out of the single-quoted ones (Versioning.pm:278, TaskPath.pm:933).
#
# CWFTest::Fixtures::whitespace_class_bases is not reused directly: it plants
# task-directory trees, and these are ref names. The character class is the same.
my @WHITESPACE_CLASS = (
    'my repo',                      # space
    "my\trepo",                     # tab
    'my[a-z]repo',                  # bracket pair
    'my{a,b}repo',                  # brace pair
    'my\\repo',                     # backslash
    'a*c',                          # star
);

subtest 'TC-15: hostile ref names reach git as data, and nothing executes' => sub {
    my $tmp  = File::Temp->newdir(CLEANUP => 1);
    my $repo = create_git_repo("$tmp") or die "create_git_repo failed";

    # THE SENTINEL PATH IS ABSOLUTE, and that is the whole reliability of this
    # case. A relative `touch SENTINEL` lands wherever the shell's cwd happened
    # to be, so a probe that only looks in the repo would report PASS on a live
    # injection the moment a site is called with `chdir` — fail-open, on the one
    # assertion standing behind AC1.
    my $sentinel = "$tmp/SENTINEL-WOULD-MEAN-EXECUTION";
    my @hostile  = ("x; touch $sentinel", "x'; touch $sentinel; '", @WHITESPACE_CLASS);

    plan tests => 3 * scalar(@hostile) + 1;

    my $guard = CwdGuard->new;
    chdir $repo or die "chdir $repo: $!";

    for my $name (@hostile) {
        # Site 1: CWF::TaskPath::branch_exists — the real migrated function.
        is(CWF::TaskPath::branch_exists($name), 0,
           "branch_exists answers 'absent' for a hostile name");

        # Site 2: the Versioning tag guard's call. tag_at itself needs a main
        # branch and a config (TC-17 drives that); the byte-level property here
        # is this exact capture, which is what :278 now runs.
        my (undef, $tag_code) =
            CWF::Common::capture_git({ stderr => 'discard' }, 'tag', '-l', $name);
        is($tag_code, 0, "the tag guard's read succeeds and finds nothing");

        # Site 3: task-workflow.d/delete:167's rev-parse — the unquoted one.
        #
        # `git rev-parse` ECHOES an argument it cannot resolve and exits 0, so
        # "non-zero" would be the wrong assertion — and the echo is the better
        # one: it proves the whole hostile string arrived as ONE argument, which
        # is exactly what the unquoted interpolation destroyed.
        my ($sha, $rp_code) =
            CWF::Common::capture_git({ stderr => 'discard' }, 'rev-parse', $name);
        chomp $sha;
        ok($rp_code != 0 || $sha eq $name,
           "rev-parse either rejects the name or echoes it back whole, never splits it");
    }

    ok(!-e $sentinel, 'no payload ever executed — the sentinel was never created');
};

#==============================================================================
# TC-16 — branch_exists has a third state
#==============================================================================

subtest 'TC-16: branch_exists distinguishes absent from unreadable' => sub {
    plan tests => 3;

    my $tmp  = File::Temp->newdir(CLEANUP => 1);
    my $repo = create_git_repo("$tmp") or die "create_git_repo failed";
    _git('-C', $repo, 'branch', 'feature/present');

    my $guard = CwdGuard->new;
    chdir $repo or die "chdir $repo: $!";
    my $present = CWF::TaskPath::branch_exists('feature/present');
    my $absent  = CWF::TaskPath::branch_exists('feature/absent');

    # Force the read itself to fail — the state that used to be indistinguishable
    # from "absent", and which at every caller gates a branch deletion.
    my $bin = _stub_git("$tmp/bin", "exit 128;\n");
    my $unreadable;
    {
        local $ENV{PATH} = "$bin:$ENV{PATH}";
        $unreadable = CWF::TaskPath::branch_exists('feature/present');
    }

    is($present, 1, 'a branch that exists is 1');
    is($absent,  0, 'a branch that does not exist is 0');
    is($unreadable, undef, 'a branch that could not be looked up is undef, not 0');
};

#==============================================================================
# TC-17 — tag_at refuses to tag on an unreadable tag list
#==============================================================================

subtest 'TC-17: tag_at will not tag blind when `tag -l` fails' => sub {
    plan tests => 3;

    my $tmp  = File::Temp->newdir(CLEANUP => 1);
    my $repo = create_git_repo("$tmp") or die "create_git_repo failed";

    # rev-parse answers 'main' so the branch guard passes and control reaches
    # the tag guard; `tag -l` fails; `tag -a` would touch a sentinel, so the
    # case can tell "refused" from "tagged anyway".
    my $bin = _stub_git("$tmp/bin", <<'STUB');
my $cmd = $ARGV[0] // '';
if ($cmd eq 'rev-parse') { print "main\n"; exit 0 }
if ($cmd eq 'tag') {
    if (grep { $_ eq '-a' } @ARGV) {
        open my $s, '>', "$ENV{CWF_TEST_SENTINEL}" or exit 1;
        close $s or exit 1;
        exit 0;
    }
    exit 128;   # the `tag -l` read fails
}
exit 0;
STUB

    my $cfg      = { wf_step_config => { retrospective => { tag_version => 1 } } };
    my $sentinel = "$tmp/TAGGED";

    my $guard = CwdGuard->new;
    chdir $repo or die "chdir $repo: $!";
    my $result;
    {
        local $ENV{PATH}              = "$bin:$ENV{PATH}";
        local $ENV{CWF_TEST_SENTINEL} = $sentinel;
        $result = CWF::Versioning::tag_at('v1.2.3', cfg => $cfg);
    }

    is($result->{status}, 'error', 'an unreadable tag list is an error, not a green light');
    like($result->{message}, qr/cannot read existing tags/,
         'and the message says which read failed');
    ok(!-e $sentinel, '`git tag -a` was never run');
};

#==============================================================================
# TC-8 — output is raw bytes, asserted against a real non-ASCII ref name
#==============================================================================

subtest 'TC-8: a non-ASCII branch name comes back as bytes, not characters' => sub {
    plan tests => 3;

    my $tmp  = File::Temp->newdir(CLEANUP => 1);
    my $repo = create_git_repo("$tmp") or die "create_git_repo failed";
    _git('-C', $repo, 'branch', "caf\xc3\xa9");

    # The control is a raw pipe open reading the same listing — the bytes git
    # actually emits, whatever this platform and PERL5OPT=-CDSLA between them did
    # to the name on the way in. Comparing against that rather than against a
    # literal makes this a test of capture_git's decoding rather than of the
    # fixture's encoding.
    open(my $ph, '-|', 'git', '-C', $repo, 'branch', '--list') or die "control open: $!";
    binmode $ph, ':raw';
    my $control = do { local $/; <$ph> };
    close $ph or die "control `git branch --list` failed\n";

    my ($out, $code) =
        CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' }, 'branch', '--list');
    is($code, 0, 'the listing succeeded');
    ok(!utf8::is_utf8($out), 'the captured scalar carries no decoded-character flag');
    is($out, $control, 'and is byte-for-byte what git wrote, despite PERL5OPT=-CDSLA');
};

#==============================================================================
# TC-30 — cwf-detect-merges stayed unmigrated (owner decision 2)
#==============================================================================

subtest 'TC-30: cwf-detect-merges keeps its local copy and its no-abort contract' => sub {
    plan tests => 4;

    my $script = "$ROOT/.cwf/scripts/command-helpers/cwf-detect-merges";
    ok(-x $script, 'the detector is present and executable');

    open my $fh, '<:raw', $script or die "open $script: $!";
    my $src = do { local $/; <$fh> };
    close $fh;

    # Asserted, not trusted: the decision is that a broken lib tree must not be
    # able to kill this script at compile time, and that property is invisible
    # until the day the lib tree IS broken.
    unlike($src, qr/^use\s+(?:lib|CWF::)/m,
           'it takes no library dependency, so a half-written lib tree cannot abort it');

    # DECODED, not shifted. The contract under test is "ALWAYS exits 0", and
    # `$? >> 8` is 0 for a signal-killed child — so the scalar form would let a
    # crashed detector pass the very assertion that exists to prove it does not
    # crash. This case is the sole evidence for owner decision 2.
    my (undef, $raw) = CWF::Common::run_quiet($script, '--help');
    ok(POSIX::WIFEXITED($raw), 'it exits normally rather than dying on a signal');
    is(POSIX::WEXITSTATUS($raw), 0, 'and it still exits 0');
};

#==============================================================================
# TC-31 — the retired names are gone, unconditionally (owner decision 3)
#==============================================================================

subtest 'TC-31: neither retired name survives anywhere under .cwf/ or t/' => sub {
    plan tests => 1;

    my @hits;
    File::Find::find({
        no_chdir => 1,
        wanted   => sub {
            return unless -f $File::Find::name;
            # A file that cannot be read is an EXCEPTION, and this case's whole
            # claim is that it has none. Skipping it silently would grow an
            # exclusion list at runtime — invisibly, which is worse than the
            # declared one the case was written to retire.
            open my $fh, '<:raw', $File::Find::name
                or die "TC-31: cannot read $File::Find::name: $!\n";
            my $src = do { local $/; <$fh> };
            close $fh;
            return unless defined $src;
            # Word-bounded: _find_git_captures and git_capture_interpolation are
            # longer identifiers that merely CONTAIN the retired spelling.
            push @hits, $File::Find::name if $src =~ /\bgit_capture\b|\bcapture_git_z\b/;
        },
    }, "$ROOT/.cwf", "$ROOT/t");

    is_deeply(\@hits, [], 'zero hits, with nothing excepted')
        or diag(explain(\@hits));
};

done_testing();
