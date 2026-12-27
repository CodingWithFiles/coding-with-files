package CWFTest::Fixtures;
#
# CWFTest::Fixtures - Shared test helpers for the CWF Perl test suite
#
# Provides shared helpers used across multiple test tiers:
#   create_task_dir       - build a v2.1 task directory with workflow files
#   create_git_repo       - initialise a minimal git repo for Tier C tests
#   create_config         - write a minimal cwf-project.json
#   create_templates_tree - build a template pool plus per-type symlink sets
#   create_fence_fixtures - build the markdown fence corpus (byte-exact)
#

use strict;
use warnings;
use utf8;
use Cwd ();
use Exporter 'import';
use File::Basename ();
use File::Path qw(make_path);
use File::Spec;
use POSIX ();
use Time::HiRes ();
use lib File::Spec->catdir(
    File::Basename::dirname(__FILE__), '..', '..', '..', '.cwf', 'lib');
use CWF::WorkflowFiles::V21;
use Carp ();
use Encode ();
use CWF::IO ();
use CWF::Common ();
use File::Temp ();

# A test file leaves nothing in the temp area (Task 346). The process works in a
# temp directory of its own, and that directory's random name is also in the name
# of all scratch made for a repository inside it, so the sweep at exit needs no
# list of what a test, helper or hook made.
{
    my ($maker, $own, $scratch);
    my $made = File::Temp::tempdir('cwf-test-XXXXXXXXXX', TMPDIR => 1);
    my $path = Cwd::abs_path($made) // '';
    # Before scratch_parent: given an empty path, it answers for the checkout.
    die "no path for the temp directory $made\n"
        unless File::Basename::basename($path) eq File::Basename::basename($made);
    ($own, $scratch) = ($path, CWF::Common::scratch_parent($path));
    $ENV{TMPDIR} = $own;
    $maker = $$;

    my $unlisted;
    my $left = sub {
        my ($base, $name) = $scratch =~ m{\A(.*)/([^/]+)\z}s;
        my @names;
        if (opendir my $dh, $base) { @names = readdir $dh }
        elsif (!$!{ENOENT})        { $unlisted = "$base: $!" }
        return ((map { "$base/$_" } grep { $_ eq $name || index($_, "$name-") == 0 } @names),
                grep { -e } $own);
    };
    END {
        if (defined $maker && $$ == $maker) {    # not in a forked child
            chdir '/';
            my @why;
            for my $path ($left->()) {
                File::Path::remove_tree($path, { error => \my $errors });
                push @why, map { join ": ", %$_ } @{ $errors // [] };
            }
            my @still = map { "not removed: $_" } $left->();
            push @still, @why if @still;
            push @still, "cannot list $unlisted" if defined $unlisted;
            print STDERR "# $_\n" for @still;
            $? ||= 1 if @still;
        }
    }
}

# No test reads the owner's ~/.cwf (Task 317, NFR3). CWF::Privacy finds the
# home through the user database, so every test that loads this module gets a
# temp privacy home: in process through CWF::ReportPreserve's hook, and in every
# Perl child (git-run hook parts included) through PERL5OPT. -I rather than
# PERL5LIB, so a child whose PERL5LIB a test pins still finds the module.
{
    my $tlib = File::Spec->rel2abs(File::Spec->catdir(File::Basename::dirname(__FILE__), '..'));
    $ENV{CWFTEST_PRIVACY_HOME} //= File::Temp::tempdir('cwf-privacy-home-XXXXXX',
                                                       TMPDIR => 1, CLEANUP => 1);
    my $opt = "-I$tlib -MCWFTest::PrivacyHome=$ENV{CWFTEST_PRIVACY_HOME}";
    $ENV{PERL5OPT} = join ' ', grep { defined && length } $ENV{PERL5OPT}, $opt
        unless ($ENV{PERL5OPT} // '') =~ /CWFTest::PrivacyHome/;
    no warnings 'once';
    $CWF::ReportPreserve::HOME_OF = sub { $ENV{CWFTEST_PRIVACY_HOME} };
}

our @EXPORT_OK = qw(run_printed_line strip_runtime_files create_task_dir create_task_chain close_planning create_v20_task create_git_repo git_must git_output create_config
                    create_templates_tree create_fence_fixtures
                    whitespace_class_bases mode_guard permissions_enforced
                    sealed_disposition add_phase_set_record commit_all
                    provision_manifest_paths repo_with validate_repo install_cwf
                    isolate_git write_file read_file file_mode run_cmd repo_root reseal
                    scratch_leaf changeset_artefact $FREE_TEXT_PROBE baseline_line no_prior_closure waive_seed
                    tap_utf8 must_read_bytes must_read_text must_read_json
                    write_file_bytes run_cmd_bytes collect_sink text_sink record_sink
                    held_by_child git_fails_once git_calls);

# git_calls(sub { … }) - run the code; the arguments of each git call it made
# through capture_git, one joined string a call.
sub git_calls {
    my ($code) = @_;
    my @calls;
    my $real = \&CWF::Common::capture_git;
    no warnings 'redefine';
    local *CWF::Common::capture_git = sub { push @calls, join ' ', @_[1 .. $#_]; return $real->(@_) };
    $code->();
    return @calls;
}

# git_fails_once(qr/…/, [$out, $code, $detail, $err], sub { … }) - run the code
# with the first git call whose arguments match giving that answer instead, then
# the sub's results. Dies when no call matched, so a test cannot pass unexercised.
sub git_fails_once {
    my ($re, $answer, $code) = @_;
    my $hit;
    my $real = \&CWF::Common::capture_git;
    no warnings 'redefine';
    local *CWF::Common::capture_git = sub {
        return $real->(@_) if $hit || join(' ', @_[1 .. $#_]) !~ $re;
        $hit = 1;
        return @$answer;
    };
    my @r = $code->();
    die "git_fails_once: no git call matched $re\n" unless $hit;
    return wantarray ? @r : $r[0];
}

# held_by_child(sub { my ($held) = @_; … }) -> $pid, returning once the child
# has called $held. The child runs the code (typically: take a lock, call
# $held, then sleep or act) and exits; the caller kills and reaps it. A pipe is
# the handshake, so a test never races the child to the lock.
sub held_by_child {
    my ($code) = @_;
    pipe(my $r, my $w) or die "pipe: $!";
    binmode $_, ':raw' for $r, $w;
    my $pid = fork // die "fork: $!";
    if ($pid == 0) {
        close $r;
        $code->(sub { syswrite $w, '1'; close $w });
        POSIX::_exit(0);
    }
    close $w;
    my $got = sysread $r, my $signal, 1;
    close $r;
    die "held_by_child: the child exited before holding\n" unless $got;
    return $pid;
}

# tap_utf8() - UTF-8 layers on Test::More's output handles. A TAP test calls it
# in place of CWF::IO::init_script: Test::Builder duplicates STDOUT and STDERR
# when it loads, so a later binmode of those leaves its own handles without the
# layer, and a non-ASCII test name then prints as Latin-1 unless PERL5OPT is set.
sub tap_utf8 {
    binmode $_, ':encoding(UTF-8)'
        for map { Test::More->builder->$_ } qw(output failure_output todo_output);
    return;
}

# Free text that the shell would act on if it ever reached one: quotes, a
# command substitution, backticks, a variable, a heredoc word, a leading dash
# and non-ASCII (Task 299). Multi-line; single-line surfaces use its first line.
our $FREE_TEXT_PROBE = "it's `echo A` \$(echo B) \$HOME won't\n"
                     . "say \"hi\" \\ back\\slash\n"
                     . "EOF\n"
                     . "-leading dash \x{2014} em dash\n";

# scratch_leaf($repo [, $num]) - create the CwF scratch leaf for a test repo, as
# the templates prescribe (`mkdir -m 0700 -p <scratch>/task-<num>`). Returns the
# leaf's path.
sub scratch_leaf {
    my ($repo, $num) = @_;
    # A throwaway repo only: the checkout's own parent holds the live review
    # markers, ledger and capture records.
    die "scratch_leaf: refusing the CwF checkout itself\n"
        if Cwd::abs_path($repo) eq Cwd::abs_path(repo_root());
    my ($parent) = CWF::Common::scratch_parent(Cwd::abs_path($repo));
    my $leaf = "$parent/task-" . ($num // 1);
    make_path($leaf, { mode => 0700 });
    return $leaf;
}

# Seals (Task 324): closure needs a start and an empty range since the chain's
# tip. baseline_line($repo) builds a verifiable prior task (Task 326 D8): task
# 900's directory (901 on a second call, and so on), its checkpoints branch
# carrying a j waiver seal, and the squash commit `Task 900: fixture` on top of
# HEAD (a new root commit when there is none), all by plumbing; HEAD moves to
# the squash and the prior task's files go into the working tree and index. It
# returns the a-task-plan Task Reference line naming the squash, informational
# now the start is derived. waive_seed($repo, $task_dir, @letters) then writes
# one waiver seal per letter's chain over the seed, as the owner would, so a
# fixture starts with nothing unreviewed.
sub baseline_line {
    my ($repo) = @_;
    my $git = sub {
        my ($rc, $out, $err) = run_cmd({ chdir => $repo }, 'git', '-c', 'commit.gpgSign=false', @_);
        die "baseline_line: git $_[0] failed: " . ($err // '') . "\n" if $rc;
        chomp $out;
        return $out;
    };
    my (undef, $head) = run_cmd({ chdir => $repo, stderr => 'merge' }, 'git', 'rev-parse', '--verify', '-q', 'HEAD');
    chomp($head //= '');
    my $parent = $head =~ /\A[0-9a-f]{40}\z/
        ? $head : $git->('commit-tree', '-m', 'root', '4b825dc642cb6eb9a060e54bf8d69288fbee4904');   # git's empty tree
    my $n = 900;
    $n++ while -e "$repo/implementation-guide/$n-chore-fixture";
    my $PRIOR_REL = "implementation-guide/$n-chore-fixture";
    write_file("$repo/$PRIOR_REL/a-task-plan.md", "# Fixture - Task Plan\n**Task**: $n (chore)\n\n"
        . "## Task Reference\n- **Branch**: chore/$n-fixture\n- **Template Version**: 2.2\n\n"
        . "## Status\n**Status**: Finished\n");
    my $blob = $git->('hash-object', '-w', "$PRIOR_REL/a-task-plan.md");
    my $tree = do {
        local $ENV{GIT_INDEX_FILE} = File::Temp::tempdir(CLEANUP => 1) . '/index';
        $git->('read-tree', "$parent^{tree}");
        $git->('update-index', '--add', '--cacheinfo', "100644,$blob,$PRIOR_REL/a-task-plan.md");
        my $t = $git->('write-tree');
        unlink $ENV{GIT_INDEX_FILE};
        $t;
    };
    my $a = $git->('commit-tree', '-p', $parent, '-m', "Task $n: Complete task plan phase", $tree);
    require CWF::Seal;
    my $msg = CWF::Seal::_message({ num => $n }, 'j', 'waiver', $parent, $a);
    my $w = $git->('commit-tree', '-p', $a, '-m', $msg, $tree);
    $git->('update-ref', "refs/heads/chore/$n-fixture-checkpoints", $w);
    my $squash = $git->('commit-tree', '-p', $parent, '-m', "Task $n: fixture", $tree);
    $git->('update-ref', 'HEAD', $squash);
    $git->('update-index', '--add', '--cacheinfo', "100644,$blob,$PRIOR_REL/a-task-plan.md");
    return "- **Baseline Commit**: $squash\n";
}

# no_prior_closure($repo) -> the line for a repository whose history holds no
# squash commit (FR11): an empty commit on HEAD, or the root commit.
sub no_prior_closure {
    my ($repo) = @_;
    my ($rc) = run_cmd({ chdir => $repo }, 'git', '-c', 'commit.gpgSign=false', 'commit', '-q',
                       '--allow-empty', '-m', 'baseline');
    die "no_prior_closure: git commit failed\n" if $rc;
    my (undef, $sha) = run_cmd({ chdir => $repo }, 'git', 'rev-parse', 'HEAD');
    chomp $sha;
    return "- **Baseline Commit**: $sha\n";
}

sub waive_seed {
    my ($repo, $task_dir, @letters) = @_;
    my $seal = repo_root() . '/.cwf/scripts/command-helpers/cwf-seal';
    for my $l (@letters ? @letters : ('f')) {
        my (undef, $head) = run_cmd({ chdir => $repo }, 'git', 'rev-parse', 'HEAD');
        chomp $head;
        my ($rc, $out, $err) = run_cmd({ chdir => $repo }, $seal, 'waive', $task_dir, $l, "--end=$head");
        die "waive_seed: cwf-seal waive $l failed: $err\n" if $rc;
    }
    return;
}

# The CwF checkout the tests run from.
sub repo_root {
    return File::Spec->rel2abs(
        File::Spec->catdir(File::Basename::dirname(__FILE__), '..', '..', '..'));
}

# Point git at a throwaway HOME and away from the system file, and drop every
# GIT_* variable. Call inside `local %ENV = %ENV;`. Without it a developer's own
# ~/.gitconfig (a global core.hooksPath, say) changes what a test sees, and a
# global-scope case would write to the developer's real file. HOME rather than
# GIT_CONFIG_GLOBAL, because CWF::Common::capture_git scrubs GIT_CONFIG_GLOBAL.
sub isolate_git {
    my ($home) = @_;
    make_path("$home/.config");
    delete $ENV{$_} for grep { /\AGIT_/ } keys %ENV;
    $ENV{HOME}                = $home;
    $ENV{XDG_CONFIG_HOME}     = "$home/.config";
    $ENV{GIT_CONFIG_NOSYSTEM} = 1;
    return;
}

# write_file($path, $text, $mode) / write_file_bytes($path, $bytes, $mode) - write
# through CWF::IO, creating parents; replaces an existing (possibly read-only)
# file. $mode when given, else what a plain create under this umask would give.
# Text is encoded as UTF-8; bytes are written as they are.
sub write_file {
    my ($path, $text, $mode) = @_;
    _replaceable($path);
    CWF::IO::write_text($path, $text, mode => $mode // (0666 & ~umask));
    return $path;
}

sub write_file_bytes {
    my ($path, $bytes, $mode) = @_;
    _replaceable($path);
    CWF::IO::write_bytes($path, $bytes, mode => $mode // (0666 & ~umask));
    return $path;
}

sub _replaceable {
    my ($path) = @_;
    make_path(File::Basename::dirname($path));
    unlink $path;
    return;
}

# A file's text, or undef when it is absent; any other failure, invalid UTF-8
# included, croaks naming the path, so `read_file(...) // ''` cannot read a
# corrupt file as empty. follow => 1: a test reads through a fixture's symlink.
sub read_file {
    my ($path) = @_;
    my ($text, $why, undef, $detail) = CWF::IO::read_text($path, follow => 1);
    return $text if defined $text;
    return undef if $why eq 'absent';
    Carp::croak("$path: $why ($detail)");
}

# must_read_bytes($path) / must_read_text($path) - a file's bytes or decoded
# text through CWF::IO, or die naming the path and why. For a fixture the test
# needs: a read that fails is the test's own failure, never an empty string.
sub must_read_bytes {
    my ($path) = @_;
    my ($b, $why, undef, $detail) = CWF::IO::read_bytes($path);
    Carp::croak("$path: $why ($detail)") unless defined $b;
    return $b;
}

sub must_read_text {
    my ($path) = @_;
    my ($t, $why, undef, $detail) = CWF::IO::read_text($path);
    Carp::croak("$path: $why ($detail)") unless defined $t;
    return $t;
}

sub must_read_json {
    my ($path) = @_;
    my ($d, $why, undef, $detail) = CWF::IO::read_json($path);
    Carp::croak("$path: $why ($detail)") unless defined $d;
    return $d;
}

sub file_mode { my @st = lstat $_[0]; return @st ? $st[2] & 07777 : undef }

# changeset_artefact(%o) - a changeset artefact's context block as
# security-review-changeset writes it, legend lines included: their indent alone
# keeps them from reading as records. %o:
#   task          the header's task path (default `x`)
#   records       [[window-prefix, end], ...] — `# window-record` lines (default none)
#   breach        window-prefix — a `# breach` line, and `breach yes` in `# cap`
#   anchor        rev12 — an `# anchor` line
#   credited      [text, ...] — `# credited` lines (default one, `none record-absent`,
#                 as the producer writes on every run since Task 302.3)
#   unterminated  drop the `# changeset-context: end` line
#   body          the text after the block (the diff)
sub changeset_artefact {
    my (%o) = @_;
    my @credited = exists $o{credited} ? @{ $o{credited} } : ('none record-absent');
    return join '',
        '# changeset-context: v1 ' . ($o{task} // 'x') . "\n",
        "#   breach window <sha> phase <a-j> production <n> cap <n> files <n>\n",
        "#   window-record window <sha> phase <a-j> production <n> cap <n> files <n> end <tree>\n",
        "#   credited none <reason>\n",
        (defined $o{anchor} ? "# anchor $o{anchor} step 1 recorded-field\n" : ()),
        (map { "# credited $_\n" } @credited),
        (defined $o{breach} ? "# breach $o{breach}\n" : ()),
        (map { "# window-record $_->[0] end $_->[1]\n" } @{ $o{records} || [] }),
        '# cap production 10 cap 1000 breach ' . (defined $o{breach} ? 'yes' : 'no') . "\n",
        ($o{unterminated} ? () : "# changeset-context: end\n"),
        $o{body} // '';
}

# Re-record $rel's sha256 in $root's script-hashes.json after a fixture changed it
# (or drop the entry when the fixture removed the file), so the laid-down tree
# still passes its own integrity check.
sub reseal {
    my ($root, $rel) = @_;
    require CWF::ArtefactHelpers;
    my $mf  = "$root/.cwf/security/script-hashes.json";
    my ($doc) = CWF::IO::read_json($mf);
    die "reseal: cannot read $mf\n" unless $doc;
    for my $section (grep { ref eq 'HASH' } values %$doc) {   # scripts, lib, data, agents
        for my $k (keys %$section) {
            next unless ref $section->{$k} eq 'HASH' && ($section->{$k}{path} // '') eq $rel;
            if (-e "$root/$rel") {
                $section->{$k}{sha256} = CWF::ArtefactHelpers::compute_file_sha256("$root/$rel");
            } else {
                delete $section->{$k};
            }
        }
    }
    CWF::IO::write_json($mf, $doc, mode => 'preserve');
    return;
}

# run_cmd(\%opt, @cmd) -> ($exit, $out, $err): run @cmd with no shell, even for
# one string, and return its output as text; invalid UTF-8 on either stream
# dies naming the command, the stream and the exit status. run_cmd_bytes is the
# same with bytes in and out. The environment passes through unchanged: tests
# arm variables the product must scrub. The option names follow
# CWF::IO::capture_cmd's; any other croaks.
#   stdin       => text (bytes for run_cmd_bytes); default /dev/null
#   chdir       => run the child there
#   stderr      => 'merge': stderr joins stdout in write order; $err is ''
#   stdout_sink => $sink, stderr_sink => $sink: a stream given its own sink
#                  returns undef (see collect_sink, text_sink, record_sink)
# $exit is the exit code, -2 for a child that did not exit normally, as in
# CWF::IO::capture_cmd. A failed fork dies, unlike capture_cmd's -1: a test
# checking only for a non-zero exit would pass without the command having run.
my %RUN_OPTS = map { $_ => 1 } qw(stdin chdir stderr stdout_sink stderr_sink);

# Fixed at load, so a test may set the child's TMPDIR to anything, a relative
# or unwritable one included, without moving the runner's own stdin file.
my $RUN_TMPDIR = File::Spec->tmpdir;

sub run_cmd {
    my ($opt, @cmd) = @_;
    my %o = _run_opts($opt);
    $o{stdin} = CWF::IO::encode_text($o{stdin}, 'run_cmd stdin') if defined $o{stdin};
    my ($out, $err) = (undef, $o{stderr} ? '' : undef);
    $o{stdout_sink} //= text_sink(\$out, "$cmd[0] stdout");
    $o{stderr_sink} //= text_sink(\$err, "$cmd[0] stderr") unless $o{stderr};
    return (_spawn(\%o, @cmd), $out, $err);
}

sub run_cmd_bytes {
    my ($opt, @cmd) = @_;
    my %o = _run_opts($opt);
    my ($out, $err) = (undef, $o{stderr} ? '' : undef);
    $o{stdout_sink} //= collect_sink(\$out);
    $o{stderr_sink} //= collect_sink(\$err) unless $o{stderr};
    return (_spawn(\%o, @cmd), $out, $err);
}

sub _run_opts {
    my ($opt) = @_;
    my %o = %{ $opt // {} };
    for my $k (sort keys %o) { Carp::croak("run_cmd: unrecognised option '$k'") unless $RUN_OPTS{$k} }
    Carp::croak("run_cmd: stderr must be 'merge'")
        if defined $o{stderr} && $o{stderr} ne 'merge';
    Carp::croak('run_cmd: stderr => merge leaves stderr_sink nothing to read')
        if $o{stderr} && $o{stderr_sink};
    return %o;
}

# The child writes to two pipes (one under merge); the parent hands each chunk
# to its stream's sink, then undef at end of stream. Whatever dies in the read
# loop or the final wait (a sink, an alarm handler, a read error) ends the child
# and reaps it before the error goes on, with the exit status appended. The
# capture ends at end of stream, so a process the child leaves holding its
# stdout or stderr keeps it open; a test that starts one closes those first.
sub _spawn {
    my ($o, @cmd) = @_;
    require File::Temp;
    require IO::Select;
    my $in;
    if (defined $o->{stdin}) {
        # A file, not a pipe: the parent never writes and reads at once.
        (my $ifh, $in) = File::Temp::tempfile(DIR => $RUN_TMPDIR, UNLINK => 1);
        binmode $ifh, ':raw';
        print {$ifh} $o->{stdin} or die "run_cmd stdin: $!";
        close $ifh or die "run_cmd stdin: $!";
    }
    pipe(my $or, my $ow) or die "run_cmd pipe: $!";
    my ($er, $ew);
    pipe($er, $ew) or die "run_cmd pipe: $!" unless $o->{stderr};

    my $pid = fork;
    die "run_cmd: fork for $cmd[0]: $!\n" unless defined $pid;
    if ($pid == 0) {
        # POSIX::_exit on every failure: a die here would run the test's code and
        # its END blocks in the child.
        close $or;
        close $er if $er;
        if (defined $o->{chdir}) { chdir $o->{chdir} or POSIX::_exit(126) }
        open STDIN, '<', (defined $in ? $in : '/dev/null') or POSIX::_exit(126);
        open STDOUT, '>&', $ow or POSIX::_exit(126);
        open STDERR, '>&', ($ew // $ow) or POSIX::_exit(126);
        { no warnings 'exec'; exec { $cmd[0] } @cmd; }
        POSIX::_exit(127);
    }
    close $ow;
    close $ew if $ew;
    my %sink = (fileno $or => $o->{stdout_sink}, ($er ? (fileno $er => $o->{stderr_sink}) : ()));
    my $sel = IO::Select->new($or, $er // ());
    my $ok = eval {
        while ($sel->count) {
            for my $fh ($sel->can_read) {
                my $n = sysread $fh, my $buf, 65536;
                unless (defined $n) {
                    next if $!{EINTR};
                    die "run_cmd: read from $cmd[0]: $!\n";
                }
                my $sink = $sink{ fileno $fh };
                if ($n) { $sink->($buf); next }
                $sel->remove($fh);
                close $fh;
                $sink->(undef);
            }
        }
        waitpid($pid, 0) == $pid or die "run_cmd: waitpid $pid: $!\n";
        1;
    };
    unless ($ok) {
        my $e = $@;
        close $_ for $sel->handles;
        my $st = _end_child($pid);
        chomp $e;
        die "$e ($cmd[0]: " . _status_text($st) . ")\n";
    }
    return POSIX::WIFEXITED($?) ? POSIX::WEXITSTATUS($?) : -2;
}

# TERM, a short wait, then KILL; reaped either way. Returns the raw status.
sub _end_child {
    my ($pid) = @_;
    kill 'TERM', $pid;
    for (1 .. 40) {
        return $? if waitpid($pid, POSIX::WNOHANG()) == $pid;
        Time::HiRes::sleep(0.05);
    }
    kill 'KILL', $pid;
    waitpid($pid, 0);
    return $?;
}

sub _status_text {
    my ($st) = @_;
    return POSIX::WIFEXITED($st)   ? 'exit ' . POSIX::WEXITSTATUS($st)
         : POSIX::WIFSIGNALED($st) ? 'signal ' . POSIX::WTERMSIG($st)
         :                           "status $st";
}

# Sinks: each is called with a chunk of bytes, then once with undef at end of
# stream. collect_sink keeps the bytes.
sub collect_sink {
    my ($ref) = @_;
    $$ref = '';
    return sub { $$ref .= $_[0] if defined $_[0]; return };
}

# text_sink(\$text, $label) decodes as it goes, holding back a character split
# across chunks; a held tail longer than a character can be, or any tail at end
# of stream, is not UTF-8 and dies naming $label.
sub text_sink {
    my ($ref, $label) = @_;
    $$ref = '';
    my $pending = '';
    return sub {
        my ($chunk) = @_;
        unless (defined $chunk) {
            die "$label: not valid UTF-8\n" if length $pending;
            return;
        }
        $pending .= $chunk;
        # No chunked decoder in CWF::IO yet (BACKLOG "Move the sink-based command
        # runner into CWF::IO ..."): FB_QUIET leaves an undecoded tail in $pending.
        $$ref .= Encode::decode('UTF-8', $pending, Encode::FB_QUIET());
        die "$label: not valid UTF-8\n" if length $pending > 3;
        return;
    };
}

# record_sink($sep, \&each, %opt) splits the bytes on $sep ("\n" or "\0", which
# never occurs inside a UTF-8 character) and passes each record, without $sep,
# to each: as text, or as bytes with bytes => 1. A final record with no
# terminator is passed on at end of stream.
sub record_sink {
    my ($sep, $each, %opt) = @_;
    Carp::croak('record_sink: empty separator') unless defined $sep && length $sep;
    my $pending = '';
    my $emit = sub { $each->($opt{bytes} ? $_[0] : CWF::IO::decode_text($_[0], 'record')) };
    return sub {
        my ($chunk) = @_;
        unless (defined $chunk) {
            $emit->($pending) if length $pending;
            $pending = '';
            return;
        }
        $pending .= $chunk;
        while ((my $i = index $pending, $sep) >= 0) {
            $emit->(substr $pending, 0, $i);
            substr($pending, 0, $i + length $sep, '');
        }
        return;
    };
}

# sealed_disposition($wf_path, $kind, %opt)
#
# Writes an HONEST code-review disposition record through the library's own
# writer, so the record carries the digest the reader verifies. A hand-typed
# section cannot: its digest is either absent or a guess, and either reads as a
# verification failure. Tests about tampering or an absent digest hand-write
# their text; every other test uses this.
#
# The path must sit in a parseable task directory (`<num>-<type>-<slug>/`) and
# be a phase-named file, because the record's identity is derived from both.
#
# Options: window => a window record, or undef for none (default: a canned valid
#          window for the file's phase); reason => text (default: a canned
#          reason for the two routes, none for a halt). `reviewed` is written as
#          a halt discharged by clear, which is the only way one comes to exist.
#
# Returns: $wf_path
#
sub sealed_disposition {
    my ($path, $kind, %opt) = @_;
    require CWF::TaskState;
    require CWF::WorkflowFiles;

    # The letter is still derived here, but only to BUILD a default window whose
    # phase field matches the file — the setter reconciles the two and refuses a
    # window naming another phase. It is no longer passed as an argument.
    my $phase = CWF::WorkflowFiles::phase_letter_of(File::Basename::basename($path));
    die "sealed_disposition: $path is not a phase-named file\n" unless defined $phase;

    # A waiver carries the end it accepted unread (Task 302.2).
    my $window = exists $opt{window} ? $opt{window}
               : 'window ' . ('a' x 40) . " phase $phase production 1200 cap 1000 files 9"
               . ($kind eq 'waived' ? ' end ' . ('e' x 40) . ' kind waived' : '');
    my $reason = exists $opt{reason} ? $opt{reason}
               : $kind eq 'halted'   ? undef
               :                       'fixture: sealed disposition';
    CWF::TaskState::code_review_disposition_set($path, kind => $kind,
        (defined $window ? (window => $window) : ()),
        (defined $reason ? (reason => $reason) : ()));
    return $path;
}

# Restore a path's mode when the returned object goes out of scope.
#
# A test that chmods a directory to 0000 and restores inline leaves it
# unrestorable if anything between the two dies — and File::Temp's cleanup
# cannot remove a directory it cannot enter, so the tempdir survives and
# poisons every later run. The guard makes the restore unconditional.
#
# $! and $@ are localised because a destructor runs during stack unwinding: a
# chmod that sets $! there would clobber the error the unwinding is carrying,
# which is the canonical way a real diagnostic gets replaced by a spurious one.
#
# Args: $path, $mode (the mode to restore)
# Returns: a guard object — keep it in a lexical; discarding it restores at once
#
sub mode_guard {
    my ($path, $mode) = @_;
    # The mode is CAPTURED, not guessed. Every caller was passing a literal 0700
    # for a directory it never created, so under a different umask the "restore"
    # silently widened or narrowed it. An explicit $mode is still accepted for
    # the rare case where the caller really does know better.
    $mode //= ((stat $path)[2] // 0700) & 07777;
    return bless { path => $path, mode => $mode }, 'CWFTest::Fixtures::ModeGuard';
}

# True when chmod 0000 on $path actually denies this process.
#
# `$> == 0` is a PROXY for that, and not the same question: under
# CAP_DAC_OVERRIDE, or on a filesystem that does not enforce permission bits,
# a non-root process still reads a 0000 directory and the test fails for an
# environmental reason rather than a defect. This probes the precondition
# itself. The mode is restored before returning either way.
#
# Args: $path - an existing directory
# Returns: 1 if the denial is enforced, 0 otherwise
#
sub permissions_enforced {
    my ($path) = @_;
    return 0 unless -d $path;
    my $guard = mode_guard($path);
    return 0 unless chmod 0000, $path;
    my $denied = opendir(my $dh, $path) ? 0 : 1;
    closedir($dh) if !$denied;
    return $denied;
}

{
    package CWFTest::Fixtures::ModeGuard;
    sub DESTROY {
        my ($self) = @_;
        local ($!, $@);
        # The restore is CHECKED. A failed chmod leaves a 0000 directory
        # File::Temp cannot remove, so the tempdir survives and poisons later
        # runs — the silent-empty-result shape this whole task exists to remove,
        # in the helper written to prevent it. $! is localised, so the warn must
        # read it before this scope ends.
        unless (chmod $self->{mode}, $self->{path}) {
            warn "CWFTest::Fixtures: could not restore mode on $self->{path}: $!\n";
        }
        return;
    }
}

# The per-type file list is DELEGATED to CWF::WorkflowFiles::V21, not mirrored
# here. This module used to hold its own %V21_FILES copy, whose own header
# conceded it "mirrors" that hash — a third encoding of the fact Task 260 exists
# to stop duplicating, and one that would have gone stale the moment `b` became
# universal.

# create_task_dir($base_dir, $task_type, @statuses)
#
# Creates a v2.1 task directory under $base_dir containing workflow files.
# Each file has a ## Status section with the given status (defaults to 'Backlog').
# The directory is named "1-$task_type-test-task".
#
# Returns: full path to the task directory
#
sub create_task_dir {
    my ($base, $type, @statuses) = @_;
    $type //= 'feature';

    my $task_dir = "$base/1-$type-test-task";
    make_path($task_dir);

    # get_workflow_files already falls back to feature for an unknown type.
    my $files = CWF::WorkflowFiles::V21::get_workflow_files($type);

    for my $i (0 .. $#$files) {
        my $file   = "$task_dir/$files->[$i]";
        my $status = $statuses[$i] // 'Backlog';

        write_file($file, "# Test Workflow File\n"
            . "**Task**: 1 (${type})\n\n"
            . "## Task Reference\n"
            . "- **Task ID**: internal-1\n"
            . "- **Branch**: ${type}/1-test-task\n\n"
            . "## Goal\nTest goal.\n\n"
            . "## Status\n"
            . "**Status**: $status\n");
    }

    return $task_dir;
}

# add_phase_set_record($task_dir, $version, @names)
#
# Records @names as the task's phase set in its plan file (a-task-plan.md, else
# a-plan.md), with `- **Template Version**: $version` beside it — the bytes the
# record-phase-sets migration writes, through the same writers. The version is
# an argument so the version-disagreement case is one call; create_task_dir
# writes no Template Version, and without one every record reads malformed.
#
# Returns: the plan file's path
#
sub add_phase_set_record {
    my ($dir, $version, @names) = @_;
    require CWF::TaskState;
    my ($plan) = grep { -f } map { "$dir/$_" } qw(a-task-plan.md a-plan.md);
    die "add_phase_set_record: no plan file in $dir" unless defined $plan;
    CWF::TaskState::_task_reference_set($plan, 'Template Version',
        qr/^- \*\*Template Version\*\*:\s*([0-9.]+)\s*$/,
        qr/^- \*\*Template Version\*\*:/, $version);
    CWF::TaskState::phase_set_record_set($plan, \@names);
    return $plan;
}

# create_task_chain($base_dir, @elements)
#
# Builds nested v2.1 task directories, one per task-path element, each inside
# the one before: ('1-feature-a', '1.1-chore-b') gives $base/1-feature-a/1.1-chore-b.
# An element may be [ $dirname, $status ] to write every file at $status; the
# default is 'In Progress', so no task in the chain has ended.
#
# Returns: the directories, top-level first
#
# $CHAIN_VERSION: when set, every chain file carries that Template Version (Task
# 302.6: a subtask's parent must be at the pool's version, so the copier tests
# set it to the pool's). Unset, files are header-less and read as v2.1.
our $CHAIN_VERSION;

sub create_task_chain {
    my ($base, @elements) = @_;
    my ($dir, @dirs) = ($base);
    for my $el (@elements) {
        my ($name, $status) = ref $el ? @$el : ($el, 'In Progress');
        my ($num, $type) = $name =~ /\A([0-9.]+)-([a-z]+)-/ or die "create_task_chain: bad element $name";
        $dir = "$dir/$name";
        make_path($dir);
        for my $file (@{ CWF::WorkflowFiles::V21::get_workflow_files($type) }) {
            write_file("$dir/$file", "# Test Workflow File\n**Task**: $num ($type)\n\n"
                    . (defined $CHAIN_VERSION
                       ? "## Task Reference\n- **Template Version**: $CHAIN_VERSION\n\n" : '')
                    . "## Status\n**Status**: $status\n");
        }
        push @dirs, $dir;
    }
    return @dirs;
}

# close_planning($dir) - mark a task's planning phases (a- to e-) Skipped, which
# counts as closed, so that creating a subtask of it is in order (Task 344). The
# later phases stay as they are: the task itself has not ended.
sub close_planning {
    my ($dir) = @_;
    for my $f (glob "$dir/[a-e]-*.md") {
        write_file($f, must_read_text($f) =~ s/^\*\*Status\*\*: .*$/**Status**: Skipped/mr);
    }
    return;
}

# create_v20_task($dir, $status)
#
# A task directory in the v2.0 phase-file names, which CwF no longer reads (Task
# 308): enough for detect_format to say '2.0'. Every file is at $status
# (default 'Backlog').
#
# Returns: $dir
sub create_v20_task {
    my ($dir, $status) = @_;
    $status //= 'Backlog';
    make_path($dir);
    write_file("$dir/$_", "# x\n\n## Status\n**Status**: $status\n") for qw(a-plan.md d-implementation.md);
    return $dir;
}

# create_templates_tree($base_dir, $type, %opts)
#
# Builds a templates tree at $base_dir/templates containing a pool/ and one
# type directory. Options:
#
#   entries       => \@names   symlinked to ../pool/<name>, with a real file
#                              behind each (default: none, leaving the type
#                              directory present and empty)
#   regular_files => \@names   created as REGULAR FILES in the type directory,
#                              where a symlink is expected
#
# Every name is used verbatim, so a caller can seed an adversarial one. The
# mode is a named option rather than a prefix on the name itself: this fixture
# exists to seed odd names, so a name beginning "file:" must be expressible.
#
# Exists so no derivation test touches the repo's own .cwf/templates/. Returns
# the templates directory (the PARENT of the type directory — the shape
# template_phase_entries takes).
#
sub create_templates_tree {
    my ($base, $type, %opts) = @_;

    my $templates = "$base/templates";
    my $pool      = "$templates/pool";
    my $type_dir  = "$templates/$type";
    make_path($pool, $type_dir);

    my @entries  = @{ $opts{entries}       // [] };
    my @regulars = @{ $opts{regular_files} // [] };

    for my $name (@entries, @regulars) {
        write_file("$pool/$name", "# template\n");
    }

    for my $name (@entries) {
        symlink("../pool/$name", "$type_dir/$name")
            or die "Cannot symlink $type_dir/$name: $!";
    }
    for my $name (@regulars) {
        write_file("$type_dir/$name", "# regular file, not a symlink\n");
    }

    return $templates;
}

# create_git_repo($base_dir)
#
# Initialises a minimal git repository inside $base_dir/repo with one
# commit. Returns the repo root path, or undef if git is unavailable.
#
# run_quiet, not system("..."): the shell form interpolated $repo into a
# single-quoted word, which is exactly the class of bug Task 271 fixes — and it
# lives in the fixture that has to build repos under whitespace paths to prove
# the fix. run_quiet is list-form (no shell), so the path is an argument.
#
# Each call keeps its failure test, but a failure now says WHICH git subcommand
# failed and with what decoded status. Six identical silent `return undef`s is
# the same indistinguishability defect this task exists to remove, in the
# fixture meant to demonstrate its removal. The status comes from $? via
# POSIX::WEXITSTATUS — never $!, which is meaningless after a child process.
sub _git_or_undef {
    my ($repo, @args) = @_;
    my ($code, $raw) = CWF::IO::run_quiet('git', '-C', $repo, @args);
    my $what = join(' ', 'git', @args);

    if ($code == -1) {
        warn "CWFTest::Fixtures: cannot fork for `$what`: $!\n";
        return 0;
    }

    # WIFEXITED FIRST. `>> 8` is 0 for a signal-killed child, so deciding
    # success on the shifted code alone reports a good fixture for a git that
    # was killed — and 0 carries meaning here. run_quiet's own header states
    # this, which is why it offers the raw status at all.
    if (!POSIX::WIFEXITED($raw)) {
        warn "CWFTest::Fixtures: `$what` did not exit normally"
           . (POSIX::WIFSIGNALED($raw) ? " (signal " . POSIX::WTERMSIG($raw) . ")" : '')
           . " (raw status $raw)\n";
        return 0;
    }
    return 1 if POSIX::WEXITSTATUS($raw) == 0;

    warn "CWFTest::Fixtures: `$what` failed (exit "
       . POSIX::WEXITSTATUS($raw) . ", raw status $raw)\n";
    return 0;
}

# True when git runs. A failed fork or a signal dies: read as "no git", it
# would skip a whole test file and report it passed.
sub have_git {
    my $rc = CWF::IO::run_quiet('git', '--version');
    die "have_git: `git --version` could not run (status $rc)\n" if $rc < 0;
    return $rc == 0;
}

# create_git_repo($base, %o) - $base/repo with a local identity and one commit;
# %o: unborn => 1 makes no commit (an unborn HEAD).
sub create_git_repo {
    my ($base, %o) = @_;

    return undef unless have_git();

    my $repo = "$base/repo";
    make_path($repo);

    # Initialise with local config to avoid polluting global git config
    return undef unless _git_or_undef($repo, 'init', '-q');
    return undef unless _git_or_undef($repo, 'config', 'user.email', 'test@example.com');
    return undef unless _git_or_undef($repo, 'config', 'user.name', 'CWFTest');
    return $repo if $o{unborn};

    # Create an initial commit
    eval { write_file("$repo/README.md", "# Test repo\n"); 1 } or do {
        warn "CWFTest::Fixtures: cannot write $repo/README.md: $@";
        return undef;
    };

    return undef unless _git_or_undef($repo, 'add', 'README.md');
    return undef unless _git_or_undef($repo, 'commit', '-q', '-m', 'Initial commit');

    return $repo;
}

# git_must($repo, @args) - run git in $repo, dying with the failed command.
sub git_must {
    my ($repo, @args) = @_;
    _git_or_undef($repo, @args) or die "git @args failed in $repo\n";
    return;
}

# git_output($repo, @args) - git's stdout, or die naming the command (stderr is
# discarded). git_must for a command whose output the test reads.
sub git_output {
    my ($repo, @args) = @_;
    my ($out, $c) = CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' }, @args);
    die "git @args failed in $repo\n" if $c;
    return $out;
}

# provision_manifest_paths($dst)
#
# A fixture that copies .cwf/ wholesale still lacks the manifest-tracked paths
# OUTSIDE .cwf/ (today .claude/agents/*.md), and cwf-manage validate resolves
# every manifest path against the fixture root. Copies each such path from this
# checkout with cp -p (byte-identical, perms preserved, so existence, sha256 and
# the permission ceiling all hold). Manifest paths are repo-relative and
# integrity-tracked; an absolute or `..` path is refused anyway.
sub provision_manifest_paths {
    my ($dst) = @_;
    require JSON::PP;
    my $root = repo_root();
    my ($data) = CWF::IO::read_json("$root/.cwf/security/script-hashes.json");
    for my $section (sort keys %$data) {
        next unless ref $data->{$section} eq 'HASH';
        for my $name (sort keys %{ $data->{$section} }) {
            my $entry = $data->{$section}{$name};
            next unless ref $entry eq 'HASH' && defined $entry->{path};
            my $rel = $entry->{path};
            next if $rel =~ m{\A\.cwf/};
            die "refusing unsafe manifest path: $rel\n"
                if $rel =~ m{(?:\A/|(?:\A|/)\.\.(?:/|\z))};
            make_path(File::Basename::dirname("$dst/$rel"));
            system('cp', '-p', "$root/$rel", "$dst/$rel") == 0
                or die "cp -p $rel into fixture failed\n";
        }
    }
    return;
}

# repo_with(@subtasks)
#
# A git repo whose task tree holds 5-feature-p with the given subtasks (each a
# create_task_chain element). Returns the repo, or undef when git is unavailable.
sub repo_with {
    my (@subtasks) = @_;
    require File::Temp;
    my $repo = create_git_repo(File::Temp::tempdir(CLEANUP => 1)) or return;
    my $ig = "$repo/implementation-guide";
    write_file("$ig/cwf-project.json", qq({"supported-task-types":["feature","bugfix","hotfix","chore","discovery"],"versioning":{"major_minor":"v0.1"}}\n));
    create_task_chain($ig, '5-feature-p', $_) for @subtasks;
    create_task_chain($ig, '5-feature-p') unless @subtasks;
    return $repo;
}

# run_printed_line($dir, $line) -> ($rc, $stdout)
#
# Runs one command line cwf-manage prints for an owner to paste, without a
# shell (the suite spawns none): words split on spaces, '...' quoting, and the
# one pipe the restore uses, `A | xargs -0 B`, run as B followed by A's
# NUL-separated output. Any other shell syntax dies, so a printed line that
# needs more than this fails its test rather than passing untested (Task 313.3).
sub run_printed_line {
    my ($dir, $line) = @_;
    my @words;
    for my $part (split / \| /, $line) {
        my @w;
        while ($part =~ /\G\s*((?:[^\s'|;&<>`\$\\]+|'[^']*')+)/gc) {
            (my $word = $1) =~ s/'([^']*)'/$1/g;
            push @w, $word;
        }
        die "run_printed_line: unsupported shell syntax in: $line\n"
            if (pos($part) // 0) != length $part && substr($part, pos($part) // 0) =~ /\S/;
        push @words, \@w;
    }
    my ($rc, $out) = run_cmd({ chdir => $dir }, @{ $words[0] });
    return ($rc, $out) if @words == 1 || $rc != 0;
    die "run_printed_line: only `| xargs -0` is supported in: $line\n"
        unless @words == 2 && "@{ $words[1] }[0, 1]" eq 'xargs -0';
    my @args = grep { length } split /\0/, $out;
    my @cmd = @{ $words[1] }[2 .. $#{ $words[1] }];
    return (0, '') unless @args;
    return run_cmd({ chdir => $dir }, @cmd, @args);
}

# strip_runtime_files($dir)
#
# Removes CwF's runtime files (the task stack, the logs, tool-check settings)
# from a copy of this checkout's .cwf/ at $dir/.cwf, so a fixture release built
# from the working tree does not carry a path an update keeps (Task 313.3).
sub strip_runtime_files {
    my ($dir) = @_;
    require CWF::KeptPaths;
    my $m = CWF::KeptPaths::runtime_matchers(read_file(repo_root() . '/.cwf/install-manifest.json'));
    my $p = CWF::KeptPaths::present($dir, $m);
    require File::Path;
    for my $rel (keys %$p) {
        my $path = "$dir/$rel";
        if (-d $path && !-l $path) { File::Path::remove_tree($path) }
        else { unlink $path or die "cannot remove $path: $!" }
    }
    return;
}

# install_cwf($repo)
#
# Copies this checkout's .cwf/ and the manifest paths outside it into $repo, so
# its own cwf-manage validates the fixture. Returns $repo.
sub install_cwf {
    my ($repo) = @_;
    system('cp', '-rp', repo_root() . '/.cwf', "$repo/.cwf") == 0 or die "cp .cwf failed";
    provision_manifest_paths($repo);
    return $repo;
}

# validate_repo(@subtasks) - repo_with, then install_cwf.
sub validate_repo {
    my $repo = repo_with(@_) or return;
    return install_cwf($repo);
}

# commit_all($repo, $msg, $epoch)
#
# Stages everything (deletions included) and commits, with the author and
# committer dates fixed at $epoch (default a constant), so a test can build a
# history whose date order is not its parent order. Call under isolate_git.
# Dies on failure: a history fixture that silently lacks a commit tests nothing.
#
# Returns: the new commit's sha
#
sub commit_all {
    my ($repo, $msg, $epoch) = @_;
    $epoch //= 1_700_000_000;
    local $ENV{GIT_AUTHOR_DATE}    = "\@$epoch +0000";
    local $ENV{GIT_COMMITTER_DATE} = "\@$epoch +0000";
    _git_or_undef($repo, 'add', '-A')
        or die "commit_all: git add failed in $repo\n";
    _git_or_undef($repo, 'commit', '-q', '--allow-empty', '-m', $msg)
        or die "commit_all: git commit failed in $repo\n";
    my ($sha) = CWF::Common::capture_git({ chdir => $repo }, 'rev-parse', 'HEAD');
    chomp $sha;
    return $sha;
}

# The character class this task's enumeration must survive. Each member is a
# byte that csh word-splitting or glob expansion treats as special — the reason
# glob() could not enumerate a task tree under an ordinary Documents folder.
#
# The `*` and `?` cases are DISCRIMINATING, and getting that right took a
# measurement rather than an argument. The base named "a*c" has a sibling "abc"
# that a glob expansion of the base name would also reach — but merely CREATING
# the sibling is not enough. Run against the pre-fix code, "a*c" passed: the
# expansion reached "abc" too, and "abc/implementation-guide" did not exist, so
# the extra branch matched nothing and the result set was identical.
#
# The decoy therefore has to be POPULATED. The caller owns the tree shape, so it
# supplies a planter — but the helper CALLS it, for the bases and the decoys
# alike. An earlier version returned the decoy paths and left the planting to the
# caller, with a comment conceding that "a caller that ignores them gets a case
# that passes before the fix": a helper whose correct use depends on undocumented
# extra work is the wrong side of the boundary. Discrimination is now a property
# of this function.
#
# Args: $parent - directory to create the bases under
#       $plant  - coderef called as $plant->($dir) for every base and decoy;
#                 it must build a task tree under $dir
# Returns: list of hashrefs { label, base } — base is where $plant was called
#          for the case under test.
#
sub whitespace_class_bases {
    my ($parent, $plant) = @_;
    die "whitespace_class_bases: a planter coderef is required\n"
        unless ref $plant eq 'CODE';

    my @spec = (
        { label => 'space',        name => 'my repo'    },
        { label => 'tab',          name => "my\trepo"   },
        { label => 'open bracket', name => 'my[repo'    },
        { label => 'bracket pair', name => 'my[a-z]repo'},
        { label => 'open brace',   name => 'my{repo'    },
        { label => 'brace pair',   name => 'my{a,b}repo'},
        { label => 'backslash',    name => 'my\\repo'   },
        { label => 'star',         name => 'a*c', decoys => ['abc'] },
        { label => 'question',     name => 'a?c', decoys => ['abc'] },
    );

    my @out;
    for my $s (@spec) {
        my $base = "$parent/$s->{label}/$s->{name}";
        make_path($base);
        $plant->($base);
        for my $d (@{ $s->{decoys} || [] }) {
            my $dir = "$parent/$s->{label}/$d";
            make_path($dir);
            $plant->($dir);
        }
        push @out, { label => $s->{label}, base => $base };
    }
    return @out;
}

# create_config($base_dir)
#
# Writes a minimal cwf-project.json under $base_dir/implementation-guide/.
# Returns the path to the config file.
#
sub create_config {
    my ($base) = @_;

    my $dir = "$base/implementation-guide";
    make_path($dir);

    my $path = "$dir/cwf-project.json";
    write_file($path, <<'END_JSON');
{
  "project-name": "Test Project",
  "supported-task-types": ["feature", "bugfix", "hotfix", "chore", "discovery"],
  "task-tracking": { "system": "internal" },
  "versioning": { "major_minor": "v0.1" },
  "workflow": {
    "status-values": {
      "Finished": 100,
      "Testing": 75,
      "In Progress": 25,
      "Blocked": 15,
      "To-Do": 0,
      "Backlog": 0
    }
  }
}
END_JSON
    return $path;
}

# create_fence_fixtures($dir)
#
# Writes the markdown fence corpus into $dir, one file per rule-difference
# category, and returns a hashref of { name => path }.
#
# Every fixture carries a `##` heading INSIDE its fence and another OUTSIDE it.
# That is not decoration: the fence rule is observable to the oracle
# (cwf-markdown-reader) only as which headings it omits, so a fixture with no
# heading inside the fence cannot demonstrate anything the oracle can see.
#
# Bytes are written through a ':raw' handle and every terminator is spelled out,
# because four of the categories - CRLF, lone CR, no-final-newline and BOM - are
# *byte* properties that a committed t/fixtures/ tree could not carry: git
# normalisation and editors both rewrite them. (69 of 86 t/*.t already build
# their inputs in a File::Temp dir for the same reason.)
sub create_fence_fixtures {
    my ($dir) = @_;
    make_path($dir);

    # Bodies are written as LF-terminated line lists; the terminator variants
    # below re-join the same list with different bytes, so a CRLF fixture and
    # its LF twin differ in nothing else.
    my @plain = (
        '# Fixture',
        '',
        '```',
        '## Fenced Heading',
        '```',
        '',
        '## Live Heading',
        'body',
    );

    my %body = (
        # The whole corpus baseline, and the case whose absence let an earlier
        # ':crlf' design measure as correct.
        'plain-lf'  => join("\n", @plain) . "\n",
        'crlf'      => join("\r\n", @plain) . "\r\n",
        'lone-cr'   => join("\r", @plain) . "\r",
        # A final line with no terminator at all: normalisation must not add one.
        'no-final-newline' => join("\n", @plain),
        'empty'     => '',

        # A four-backtick block whose interior contains a three-backtick run.
        # The inner run is NOT a closer - a closer must be at least as long as
        # its opener - so the `## Nested Heading` is fenced.
        'nested' => join("\n",
            '# Fixture',
            '',
            '````',
            '```',
            '## Nested Heading',
            '```',
            '````',
            '',
            '## Live Heading',
        ) . "\n",

        # Tilde fences are invisible to a /^```/ toggle, which is the widening
        # Backlog.pm's private map does not have.
        'tilde' => join("\n",
            '# Fixture',
            '',
            '~~~',
            '## Fenced Heading',
            '~~~',
            '',
            '## Live Heading',
        ) . "\n",

        # Up to three leading spaces still opens a fence...
        'indent3' => join("\n",
            '# Fixture',
            '',
            '   ```',
            '   ## Fenced Heading',
            '   ```',
            '',
            '## Live Heading',
        ) . "\n",

        # ...four is an indented code block, not a fence, so the run of
        # backticks opens nothing and the heading beneath it stays live.
        'indent4' => join("\n",
            '# Fixture',
            '',
            '    ```',
            '',
            '## Live Heading',
        ) . "\n",

        # A backtick fence's info string may not itself contain a backtick.
        'info-string' => join("\n",
            '# Fixture',
            '',
            '```perl',
            '## Fenced Heading',
            '```',
            '',
            '## Live Heading',
        ) . "\n",

        # Opened and never closed: everything after it is fenced to EOF, and
        # fence_map reports $unclosed.
        'unclosed' => join("\n",
            '# Fixture',
            '',
            '```',
            '## Fenced Heading',
            '',
            '## Also Fenced',
        ) . "\n",

        # Leading UTF-8 BOM. Three bytes, not a character: the corpus is written
        # as bytes.
        'bom' => "\xEF\xBB\xBF" . join("\n", @plain) . "\n",

        # A fence-like line inside YAML frontmatter. The oracle classifies
        # nothing above the frontmatter boundary, so this fixture is an
        # EXPECTED DIVERGENCE rather than a conformance case.
        'frontmatter' => join("\n",
            '---',
            'title: x',
            '```',
            '---',
            '',
            '```',
            '## Fenced Heading',
            '```',
            '',
            '## Live Heading',
        ) . "\n",

        # The Task 247 decoy: an example ## Status block inside a NESTED fence,
        # followed by the real one. The inner ``` run is not a closer for a
        # ```` opener, so under the correct rule everything down to the ````
        # is fenced. A /^```/ toggle flips ON at ````markdown and OFF at the
        # inner run, leaves the fence one line early, and reads `Decoy`.
        #
        # The count of inner fence-like lines before the decoy status is ODD on
        # purpose: an even count leaves the toggle's parity accidentally
        # correct, and a fixture the broken rule happens to answer right proves
        # nothing.
        'decoy' => join("\n",
            '# Fixture',
            '**Task**: 247 (feature)',
            '',
            '## Example',
            '````markdown',
            '```',
            '## Status',
            '**Status**: Decoy',
            '````',
            '',
            '## Status',
            '**Status**: Finished',
        ) . "\n",
    );

    my %path;
    for my $name (sort keys %body) {
        my $p = "$dir/$name.md";
        write_file_bytes($p, $body{$name});   # byte properties: see above
        $path{$name} = $p;
    }
    return \%path;
}

1;
