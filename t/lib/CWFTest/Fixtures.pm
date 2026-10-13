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
use Exporter 'import';
use File::Basename ();
use File::Path qw(make_path);
use File::Spec;
use POSIX ();
use lib File::Spec->catdir(
    File::Basename::dirname(__FILE__), '..', '..', '..', '.cwf', 'lib');
use CWF::WorkflowFiles::V21;
use CWF::Common ();

our @EXPORT_OK = qw(create_task_dir create_task_chain create_git_repo create_config
                    create_templates_tree create_fence_fixtures
                    whitespace_class_bases mode_guard permissions_enforced
                    sealed_disposition add_phase_set_record commit_all
                    provision_manifest_paths repo_with validate_repo install_cwf
                    isolate_git write_file read_file file_mode run_cmd repo_root reseal
                    scratch_leaf changeset_artefact $FREE_TEXT_PROBE);

# Free text that the shell would act on if it ever reached one: quotes, a
# command substitution, backticks, a variable, a heredoc word, a leading dash
# and non-ASCII (Task 299). Multi-line; single-line surfaces use its first line.
our $FREE_TEXT_PROBE = "it's `echo A` \$(echo B) \$HOME won't\n"
                     . "say \"hi\" \\ back\\slash\n"
                     . "EOF\n"
                     . "-leading dash \x{2014} em dash\n";

# scratch_leaf($repo [, $num]) - create the CwF scratch leaf for a test repo, as
# the templates prescribe (`mkdir -m 0700 -p <scratch>/task-<num>`), and remove
# its scratch parent at exit. Returns the leaf's path.
my @SCRATCH_PARENTS;
END { File::Path::remove_tree($_) for @SCRATCH_PARENTS }
sub scratch_leaf {
    my ($repo, $num) = @_;
    require Cwd;
    # The parent is removed at exit, so a throwaway repo only: the checkout's own
    # parent holds the live review markers, ledger and capture records.
    die "scratch_leaf: refusing the CwF checkout itself\n"
        if Cwd::abs_path($repo) eq Cwd::abs_path(repo_root());
    my ($parent) = CWF::Common::scratch_parent(Cwd::abs_path($repo));
    push @SCRATCH_PARENTS, $parent;
    my $leaf = "$parent/task-" . ($num // 1);
    make_path($leaf, { mode => 0700 });
    return $leaf;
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

# Write $content raw, creating parents; replaces an existing (possibly
# read-only) file; sets $mode when given.
sub write_file {
    my ($path, $content, $mode) = @_;
    make_path(File::Basename::dirname($path));
    unlink $path;
    open my $fh, '>:raw', $path or die "write_file($path): $!";
    print {$fh} $content or die "write_file($path): $!";
    close $fh or die "close($path): $!";
    if (defined $mode) { chmod $mode, $path or die "chmod($path): $!" }
    return $path;
}

sub read_file {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return undef;
    local $/;
    my $blob = <$fh>;
    close $fh;
    return $blob;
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
    require JSON::PP;
    require CWF::ArtefactHelpers;
    my $mf  = "$root/.cwf/security/script-hashes.json";
    my $doc = JSON::PP->new->decode(read_file($mf) // die "reseal: cannot read $mf\n");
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
    write_file($mf, JSON::PP->new->pretty->canonical->encode($doc));
    return;
}

# run_cmd(\%opt, @cmd) -> ($exit, $stdout, $stderr), no shell. $exit is -1 for
# a child killed by a signal. %opt: stdin => bytes (default: /dev/null),
# cwd => dir.
sub run_cmd {
    my ($opt, @cmd) = @_;
    require File::Temp;
    my ($ifh, $in)  = File::Temp::tempfile(UNLINK => 1);
    my ($ofh, $out) = File::Temp::tempfile(UNLINK => 1);
    my ($efh, $err) = File::Temp::tempfile(UNLINK => 1);
    binmode $ifh, ':raw';
    if (defined $opt->{stdin}) { print {$ifh} $opt->{stdin} or die "run_cmd stdin: $!" }
    # Checked: a failed flush would hand the child a truncated stdin, and the
    # failure would look like the code under test.
    close $ifh or die "run_cmd stdin: $!";
    close $ofh or die "run_cmd stdout: $!";
    close $efh or die "run_cmd stderr: $!";

    my $pid = fork;
    die "fork: $!" unless defined $pid;
    if ($pid == 0) {
        if (defined $opt->{cwd}) { chdir $opt->{cwd} or POSIX::_exit(126) }
        open STDIN,  '<', (defined $opt->{stdin} ? $in : '/dev/null') or POSIX::_exit(126);
        open STDOUT, '>', $out or POSIX::_exit(126);
        open STDERR, '>', $err or POSIX::_exit(126);
        { no warnings 'exec'; exec { $cmd[0] } @cmd; }
        POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $st   = $?;
    my $exit = POSIX::WIFEXITED($st) ? POSIX::WEXITSTATUS($st) : -1;
    return ($exit, read_file($out) // '', read_file($err) // '');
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

    if ($kind eq 'reviewed') {
        CWF::TaskState::code_review_disposition_set($path, kind => 'halted');
        CWF::TaskState::code_review_disposition_clear($path);
        return $path;
    }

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

        open my $fh, '>', $file or die "Cannot create $file: $!";
        print $fh "# Test Workflow File\n";
        print $fh "**Task**: 1 (${type})\n\n";
        print $fh "## Task Reference\n";
        print $fh "- **Task ID**: internal-1\n";
        print $fh "- **Branch**: ${type}/1-test-task\n\n";
        print $fh "## Goal\nTest goal.\n\n";
        print $fh "## Status\n";
        print $fh "**Status**: $status\n";
        close $fh;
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
            open my $fh, '>', "$dir/$file" or die "Cannot create $dir/$file: $!";
            print $fh "# Test Workflow File\n**Task**: $num ($type)\n\n"
                    . (defined $CHAIN_VERSION
                       ? "## Task Reference\n- **Template Version**: $CHAIN_VERSION\n\n" : '')
                    . "## Status\n**Status**: $status\n";
            close $fh;
        }
        push @dirs, $dir;
    }
    return @dirs;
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
        open my $fh, '>', "$pool/$name" or die "Cannot create $pool/$name: $!";
        print $fh "# template\n";
        close $fh;
    }

    for my $name (@entries) {
        symlink("../pool/$name", "$type_dir/$name")
            or die "Cannot symlink $type_dir/$name: $!";
    }
    for my $name (@regulars) {
        open my $fh, '>', "$type_dir/$name"
            or die "Cannot create $type_dir/$name: $!";
        print $fh "# regular file, not a symlink\n";
        close $fh;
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
    my ($code, $raw) = CWF::Common::run_quiet('git', '-C', $repo, @args);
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

sub create_git_repo {
    my ($base) = @_;

    # Verify git is available
    return undef if CWF::Common::run_quiet('git', '--version') != 0;

    my $repo = "$base/repo";
    make_path($repo);

    # Initialise with local config to avoid polluting global git config
    return undef unless _git_or_undef($repo, 'init', '-q');
    return undef unless _git_or_undef($repo, 'config', 'user.email', 'test@example.com');
    return undef unless _git_or_undef($repo, 'config', 'user.name', 'CWFTest');

    # Create an initial commit
    open my $fh, '>', "$repo/README.md" or do {
        warn "CWFTest::Fixtures: cannot write $repo/README.md: $!\n";
        return undef;
    };
    print $fh "# Test repo\n";
    close $fh;

    return undef unless _git_or_undef($repo, 'add', 'README.md');
    return undef unless _git_or_undef($repo, 'commit', '-q', '-m', 'Initial commit');

    return $repo;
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
    my $data = JSON::PP->new->decode(read_file("$root/.cwf/security/script-hashes.json"));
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
    write_file("$ig/cwf-project.json", qq({"supported-task-types":["feature","bugfix","hotfix","chore","discovery"]}\n));
    create_task_chain($ig, '5-feature-p', $_) for @subtasks;
    create_task_chain($ig, '5-feature-p') unless @subtasks;
    return $repo;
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
    open my $fh, '>', $path or die "Cannot create $path: $!";
    print $fh <<'END_JSON';
{
  "project-name": "Test Project",
  "supported-task-types": ["feature", "bugfix", "hotfix", "chore", "discovery"],
  "task-tracking": { "system": "internal" },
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
    close $fh;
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

        # Leading UTF-8 BOM. Three bytes, not a character: the file has no
        # `use utf8`, so this string is already the byte sequence.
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
        open my $fh, '>', $p or die "Cannot create $p: $!";
        binmode $fh, ':raw';
        print $fh $body{$name} or die "Cannot write $p: $!";
        close $fh              or die "Cannot write $p: $!";
        $path{$name} = $p;
    }
    return \%path;
}

1;
