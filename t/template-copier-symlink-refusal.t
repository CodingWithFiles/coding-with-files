#!/usr/bin/env perl
#
# template-copier-symlink-refusal.t - Integration tests for
# template-copier-v2.1's refusal of non-symlink and mis-targeted entries in
# .cwf/templates/<type>/ (CWF Task 262).
#
# Before this task the copier's discover_templates did `next unless -l $path`,
# so a regular file, a directory or a wrong-target symlink was dropped from the
# phase set in silence — and a type directory whose entries were ALL bad
# produced a silent success with an empty task directory. These tests pin the
# refusal, the single warning line it emits, and the floor that turns a
# fully-refused set into exit 2 with nothing created. Since Task 285 it also
# covers what creation records: the task's Phase Set line is exactly the
# templates copied, after refusals (TC-25).
#
# The harness (make_repo/run_helper/create_task) is the per-file-private shape
# used by t/template-copier-standing-requirements.t:40-129, including its
# --baseline-commit= + ('0' x 40) trick for a synthetic repo with no commit.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use File::Path qw(make_path);
use FindBin;
use Cwd qw(cwd abs_path);
use POSIX ();

my $HELPER = File::Spec->catfile(
    $FindBin::Bin, '..', '.cwf', 'scripts', 'command-helpers', 'template-copier-v2.1'
);
my $REPO = abs_path(File::Spec->catdir($FindBin::Bin, '..'));

plan skip_all => 'helper not executable' unless -x $HELPER;
# List form, not a single string: the string form invokes a shell.
plan skip_all => 'no git' unless run_quiet('git', '--version');

plan tests => 88;

# TC-6 asserts the copier's TRANSLATION of a module die into its own exit 2 —
# not that a real readlink failure can be produced, which would need root or a
# race. The distinction matters: the translation is testable with a stub even
# though its trigger is not. See TC-6 below for the harness cost.

sub run_quiet {
    my @cmd = @_;
    my $pid = fork;
    return 0 unless defined $pid;
    if ($pid == 0) {
        open(STDOUT, '>', File::Spec->devnull) or POSIX::_exit(127);
        open(STDERR, '>', File::Spec->devnull) or POSIX::_exit(127);
        exec(@cmd) or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    return ($? == 0) ? 1 : 0;
}

# A synthetic repo carrying a copy of the live .cwf tree, so a test can break
# one entry without touching the working repo.
sub make_repo {
    my $dir = tempdir(CLEANUP => 1);
    system('cp', '-a', "$REPO/.cwf", "$dir/.cwf") == 0 or die "cp .cwf: $?";
    # Not this checkout's task stack: creation checks it (Task 283.2).
    unlink "$dir/.cwf/task-stack", "$dir/.cwf/task-stack.lock";
    make_path("$dir/implementation-guide");
    system('cp', "$REPO/implementation-guide/cwf-project.json",
           "$dir/implementation-guide/cwf-project.json") == 0
        or die "cp config: $?";
    # Copies inherit the source's read-only modes; the fixtures rewrite them.
    system('chmod', '-R', 'u+w', "$dir/.cwf") == 0 or die "chmod: $?";
    system('git', 'init', '-q', $dir) == 0 or die "git init: $?";
    return $dir;
}

sub slurp {
    my ($path) = @_;
    open my $fh, '<:encoding(UTF-8)', $path or return undef;
    my $c = do { local $/; <$fh> };
    close $fh;
    return $c;
}

# Run the helper with cwd inside $repo. Returns (stdout, stderr, exit_code).
sub run_helper {
    my ($repo, @args) = @_;
    my $out_f = File::Temp->new(UNLINK => 1)->filename;
    my $err_f = File::Temp->new(UNLINK => 1)->filename;
    my $orig = cwd();
    chdir $repo or die "chdir $repo: $!";
    my $rc;
    {
        my $pid = fork;
        die "fork: $!" unless defined $pid;
        if ($pid == 0) {
            open(STDOUT, '>', $out_f) or POSIX::_exit(127);
            open(STDERR, '>', $err_f) or POSIX::_exit(127);
            exec($HELPER, @args) or POSIX::_exit(127);
        }
        waitpid($pid, 0);
        $rc = $? >> 8;
    }
    chdir $orig;
    return (slurp($out_f) // '', slurp($err_f) // '', $rc);
}

# Create a task in $repo and return (dest, stderr, rc).
sub create_task {
    my ($repo, %opt) = @_;
    my $type = $opt{type} // 'feature';
    # Element-shaped (Task 282): the copier refuses any other basename, which
    # would fail these cases before the refusal each one targets.
    my $dest = "$repo/999-$type-symlink-refusal-fixture";
    my (undef, $err, $rc) = run_helper(
        $repo,
        "--task-type=$type",
        '--task-num=999',
        '--description=symlink refusal fixture',
        "--destination=$dest",
        # The synthetic repo has no commit, so HEAD does not resolve.
        '--baseline-commit=' . ('0' x 40),
    );
    return ($dest, $err, $rc);
}

# Put one entry of .cwf/templates/<type>/ into a given shape, whether or not it
# is already there — the unlink is guarded, so the same arms serve "break this
# existing entry" and "plant a new one". The tree is already a private copy, so
# these are one-liners on it rather than a shared fixture option.
#
# 'valid' is the one arm that is not a breakage: the collision cases need a
# SECOND well-formed entry claiming a letter, which is a damaged set built
# entirely from undamaged entries.
sub plant_entry {
    my ($repo, $type, $name, $how) = @_;
    my $dir  = "$repo/.cwf/templates/$type";
    my $path = "$dir/$name";
    if (-l $path || -e $path) {
        unlink $path or die "unlink $path: $!";
    }
    if ($how eq 'valid') {
        # The pool file has to exist too, or the copier's -f $pool_file check
        # fires before the entry is ever classified.
        open my $fh, '>', "$repo/.cwf/templates/pool/$name"
            or die "open pool/$name: $!";
        print { $fh } "# fixture\n";
        close $fh or die "close pool/$name: $!";
        symlink("../pool/$name", $path) or die "symlink $path: $!";
    } elsif ($how eq 'regular') {
        open my $fh, '>', $path or die "open $path: $!";
        print { $fh } "not a symlink\n";
        close $fh or die "close $path: $!";
    } elsif ($how eq 'directory') {
        mkdir $path or die "mkdir $path: $!";
    } elsif ($how eq 'dangling') {
        # Exact-form link, absent pool file: classify_entry calls this CLEAN,
        # so only the copier's own -f $pool_file check can catch it.
        symlink("../pool/$name", $path) or die "symlink $path: $!";
        unlink "$repo/.cwf/templates/pool/$name"
            or die "unlink pool/$name: $!";
    } elsif ($how eq 'foreign') {
        symlink('../../../outside.md.template', $path)
            or die "symlink $path: $!";
    } elsif ($how eq 'absolute') {
        symlink('/etc/hostname', $path) or die "symlink $path: $!";
    } else {
        die "plant_entry: unknown how '$how'";
    }
    return $path;
}

# The phase files a created task holds, in phase order.
sub phase_files {
    my ($dir) = @_;
    opendir(my $dh, $dir) or die "opendir $dir: $!";
    my @f = sort grep { /\A[a-j]-[a-z-]+\.md\z/ } readdir $dh;
    closedir $dh;
    return @f;
}

sub warn_lines {
    my ($err) = @_;
    return grep { /^\[CWF\] WARNING:/ } split /\n/, $err;
}

sub error_lines {
    my ($err) = @_;
    return grep { /^\[CWF\] ERROR:/ } split /\n/, $err;
}

my $TYPE = 'feature';

# ---------------------------------------------------------------------------
# TC-1  A regular file where a symlink belongs is REFUSED, not skipped.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'c-design-plan.md.template', 'regular');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-1 run succeeds: one bad entry does not abort creation');
    my @w = warn_lines($err);
    is(scalar @w, 1, 'TC-1 exactly one warning line');
    like($w[0], qr/c-design-plan\.md\.template/, 'TC-1 warning names the entry');
    ok(!-e "$dest/c-design-plan.md", 'TC-1 refused entry is not copied');
    ok(-e "$dest/a-task-plan.md", 'TC-1 the other phases are still created');
    # The fix string is omitted from the copier's line by construction, so no
    # copy-pasteable command can carry an untrusted name into this sink.
    unlike($err, qr/ln -sfn/, 'TC-1 no ln -sfn command text on stderr');

    # TC-25a (Task 285): the record is what was copied, after refusals.
    my ($set) = (slurp("$dest/a-task-plan.md") // '') =~ /^- \*\*Phase Set\*\*: (.*)$/m;
    unlike($set // '', qr/c-design-plan\.md/, 'TC-25a the recorded phase set omits the refused c-');
    is($set, join(', ', phase_files($dest)), 'TC-25a and equals the directory\'s phase files');
}

# ---------------------------------------------------------------------------
# TC-2  A directory in the entry's place is refused on the same terms.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'c-design-plan.md.template', 'directory');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-2 run succeeds');
    is(scalar warn_lines($err), 1, 'TC-2 exactly one warning line');
    ok(!-e "$dest/c-design-plan.md", 'TC-2 refused entry is not copied');
}

# ---------------------------------------------------------------------------
# TC-3  PRESERVATION. A dangling exact-form symlink is still a hard exit 2.
# classify_entry classifies it clean (the link IS "../pool/<name>"), so the
# only thing that catches it is the copier's surviving -f $pool_file check.
# This case must be green both before and after the change.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'c-design-plan.md.template', 'dangling');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 2, 'TC-3 dangling exact-form symlink still exits 2');
    like($err, qr/Broken symlink detected/, 'TC-3 keeps the broken-symlink message');
    ok(!-d $dest, 'TC-3 creates no task directory');
}

# ---------------------------------------------------------------------------
# TC-4  A symlink escaping the pool by .. traversal is refused. rel2abs does
# not resolve "..", so before this change the entry was copied and the task
# carried content from outside the pool.
#
# Task 263 settled OD-1 in favour of classifying every entry, so TC-4 and TC-5
# are no longer provisional: the containment widening they pin is a
# requirement, not a free side effect awaiting a decision.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'c-design-plan.md.template', 'foreign');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-4 run succeeds');
    is(scalar warn_lines($err), 1, 'TC-4 exactly one warning line');
    ok(!-e "$dest/c-design-plan.md", 'TC-4 foreign-target entry is not copied');
}

# ---------------------------------------------------------------------------
# TC-5  An absolute target is refused. classify_entry's violation branch does
# `-e "$dir/$link"` on this untrusted value to choose a label; this task moves
# that stat onto the task-creation path, so the case pins that the exposure
# stays existence-only — the run's only consequence is the warning.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'c-design-plan.md.template', 'absolute');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-5 run succeeds');
    is(scalar warn_lines($err), 1, 'TC-5 exactly one warning line');
    ok(!-e "$dest/c-design-plan.md", 'TC-5 absolute-target entry is not copied');
}

# ---------------------------------------------------------------------------
# TC-6  A throw out of classify_entry becomes the COPIER's exit 2 with the
# copier's message — never a bare module die reaching the user as exit 255.
#
# The trigger (readlink failing on an entry lstat has confirmed is a symlink)
# needs root or a race, so the module is stubbed instead. That forces running
# the helper FROM THE COPIED TREE: `use lib "$FindBin::Bin/../../lib"` makes the
# tree the script sits in authoritative, and PERL5LIB cannot outrank it. This is
# the one new error path with no other coverage — a dead `//` expression already
# survived inside it once, caught by review rather than by a test.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my $stub = "$repo/.cwf/lib/CWF/Validate/Templates.pm";
    open my $fh, '>', $stub or die "open stub: $!";
    print { $fh } <<'STUB';
package CWF::Validate::Templates;
use strict;
use warnings;
use utf8;
use Exporter 'import';
our @EXPORT_OK = qw(validate classify_entry);
sub validate { return (); }
sub classify_entry { die "[CWF] Validate::Templates: readlink stub failed: simulated\n"; }
1;
STUB
    close $fh or die "close stub: $!";

    my $copied = "$repo/.cwf/scripts/command-helpers/template-copier-v2.1";
    my $dest   = "$repo/999-feature-classify-throw-fixture";
    my $err_f  = File::Temp->new(UNLINK => 1)->filename;
    my $orig   = cwd();
    chdir $repo or die "chdir $repo: $!";
    my $rc;
    {
        my $pid = fork;
        die "fork: $!" unless defined $pid;
        if ($pid == 0) {
            open(STDOUT, '>', File::Spec->devnull) or POSIX::_exit(127);
            open(STDERR, '>', $err_f) or POSIX::_exit(127);
            exec($copied, "--task-type=$TYPE", '--task-num=999',
                 '--description=classify throw fixture', "--destination=$dest",
                 '--baseline-commit=' . ('0' x 40)) or POSIX::_exit(127);
        }
        waitpid($pid, 0);
        $rc = $? >> 8;
    }
    chdir $orig;
    my $err = slurp($err_f) // '';
    is($rc, 2, 'TC-6 a classify_entry throw becomes exit 2, not a bare die (255)');
    like($err, qr/Cannot classify template entry/,
         "TC-6 the copier's own message, not the module's");
    like($err, qr/Reason: .*simulated/,
         'TC-6 the thrown reason is rendered, not an empty string');
    ok(!-d $dest, 'TC-6 creates no task directory');
}

# ---------------------------------------------------------------------------
# TC-7  THE FLOOR. Every entry refused must be exit 2 with nothing on disk —
# not the silent success with an empty task directory that shipped before.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my $dir = "$repo/.cwf/templates/$TYPE";
    opendir(my $dh, $dir) or die "opendir $dir: $!";
    my @names = grep { /\.template$/ } readdir($dh);
    closedir $dh;
    plant_entry($repo, $TYPE, $_, 'regular') for @names;
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 2, 'TC-7 a fully refused set exits 2');
    ok(!-d $dest, 'TC-7 creates no task directory');
    like($err, qr/\[CWF\] ERROR: No phase templates to copy/,
         'TC-7 reports the floor as an error');
    ok(scalar(warn_lines($err)) >= 1,
       'TC-7 the refusals are named before the floor fires');
}

# ---------------------------------------------------------------------------
# TC-7b The floor also catches an EMPTY type directory — a different cause
# reaching the same state, with no warning before it. The message must not
# assert a cause it has not established: it would otherwise send this caller to
# a 'cwf-manage validate' that reports OK.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my $dir = "$repo/.cwf/templates/$TYPE";
    opendir(my $dh, $dir) or die "opendir $dir: $!";
    my @names = grep { /\.template$/ } readdir($dh);
    closedir $dh;
    unlink "$dir/$_" or die "unlink $_: $!" for @names;
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 2, 'TC-7b an empty type directory exits 2');
    ok(!-d $dest, 'TC-7b creates no task directory');
    is(scalar warn_lines($err), 0, 'TC-7b nothing was refused, so nothing warns');
    like($err, qr/holds no <a-j>-<slug>\.md\.template entries, or every one/,
         'TC-7b the floor names both causes rather than asserting one');
}

# ---------------------------------------------------------------------------
# TC-8  Refusing b- costs the standing-requirements injection, so it carries a
# second, distinct consequence line.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'b-requirements-plan.md.template', 'regular');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-8 run succeeds');
    my @w = warn_lines($err);
    is(scalar @w, 2, 'TC-8 refusing b- emits a second line');
    # The COUNT is not the point: a second line duplicating the first would
    # satisfy it. What must hold is that the second line names the consequence,
    # which is not inferable from the first.
    like($w[1], qr/Standing requirements will not be injected/,
         'TC-8 the second line names the lost injection');
    ok(!-e "$dest/b-requirements-plan.md", 'TC-8 b- is not copied');
}

# ---------------------------------------------------------------------------
# TC-9  INVERTED by Task 263 (OD-1). The copier used to prefilter on
# /\.template$/, so an entry outside it was dropped without a word — the same
# silent skip Task 262 removed one layer down, surviving one layer up. There is
# no prefilter now: every entry goes to classify_entry, so the copier and
# 'cwf-manage validate' agree on this entry instead of disagreeing.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    open my $fh, '>', "$repo/.cwf/templates/$TYPE/README" or die "open README: $!";
    print { $fh } "notes\n";
    close $fh or die "close README: $!";
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-9 run succeeds');
    my @w = warn_lines($err);
    is(scalar @w, 1, 'TC-9 a non-candidate entry is now refused, not skipped');
    like($w[0], qr/README/, 'TC-9 the warning names the entry');
    ok(!-e "$dest/README", 'TC-9 the entry is not copied into the task');
}

# ---------------------------------------------------------------------------
# TC-10 A crafted entry name cannot forge extra report lines: control bytes
# arrive escaped, so one bad entry yields exactly one warning line.
# TC-11 and a shell metacharacter reaches no command position.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my $crafted = "a-x\n[CWF] WARNING: forged.md.template";
    open my $fh, '>', "$repo/.cwf/templates/$TYPE/$crafted" or die "open crafted: $!";
    print { $fh } "x\n";
    close $fh or die "close crafted: $!";
    my (undef, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-10 run succeeds');
    is(scalar warn_lines($err), 1, 'TC-10 a newline in the name forges no second line');
    like($err, qr/\\x0a/, 'TC-10 the control byte is reported escaped');
}
{
    my $repo = make_repo();
    my $meta = 'a-x;touch pwned.md.template';
    open my $fh, '>', "$repo/.cwf/templates/$TYPE/$meta" or die "open meta: $!";
    print { $fh } "x\n";
    close $fh or die "close meta: $!";
    my (undef, $err, $rc) = create_task($repo);
    is(scalar warn_lines($err), 1, 'TC-11 exactly one warning line');
    unlike($err, qr/ln -sfn/, 'TC-11 no copy-pasteable command carries the name');
}

# ---------------------------------------------------------------------------
# TC-12 A refused entry and an absent one reach the same exit status: refusal
# changes what is reported, not whether creation succeeds.
# ---------------------------------------------------------------------------
{
    my $refused = make_repo();
    plant_entry($refused, $TYPE, 'c-design-plan.md.template', 'regular');
    my (undef, undef, $rc_refused) = create_task($refused);

    my $absent = make_repo();
    unlink "$absent/.cwf/templates/$TYPE/c-design-plan.md.template"
        or die "unlink: $!";
    my (undef, undef, $rc_absent) = create_task($absent);

    is($rc_refused, $rc_absent, 'TC-12 refused and absent share an exit status');
}

# ---------------------------------------------------------------------------
# TC-13 Two entries claiming phase letter 'd' is a damaged SET, not a damaged
# entry: both are individually valid, so no per-entry check can see it. The run
# aborts before anything is written.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'd-alternate-plan.md.template', 'valid');
    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'TC-13 a duplicated phase letter aborts the run');
    my @e = grep { /Phase letter/ } error_lines($err);
    is(scalar @e, 1, 'TC-13 one error line for the one colliding letter');
    like($e[0], qr/'d'/, 'TC-13 the line names the letter');
    like($e[0], qr/d-alternate-plan\.md\.template/, 'TC-13 names the added entry');
    like($e[0], qr/d-implementation-plan\.md\.template/, 'TC-13 names the existing entry');
    ok(!-d $dest, 'TC-13 creates no task directory');
    unlike($err, qr/ln -sfn/, 'TC-13 no copy-pasteable command text');
}

# ---------------------------------------------------------------------------
# TC-14 Two letters colliding produce one line each. The formatting decision is
# made at the emit site, so it is invisible to the predicate's own unit tests.
# Asserted against the predicate's sorted order, never readdir order.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'd-alternate-plan.md.template', 'valid');
    plant_entry($repo, $TYPE, 'b-alternate-plan.md.template', 'valid');
    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'TC-14 two colliding letters abort the run');
    my @e = grep { /Phase letter/ } error_lines($err);
    is(scalar @e, 2, 'TC-14 one line per colliding letter');
    like($e[0], qr/'b'/, 'TC-14 letters are reported in sorted order: b first');
    like($e[1], qr/'d'/, 'TC-14 letters are reported in sorted order: d second');
    ok(!-d $dest, 'TC-14 creates no task directory');
}

# ---------------------------------------------------------------------------
# TC-15 The mixed case, and the reason the collision check runs BEFORE the
# classification loop rather than after it. A regular file named
# d-alternate-plan.md.template would be refused as an entry — but its name
# still reaches the phase set through CWF::WorkflowFiles::template_phase_entries,
# which does not test symlink-ness, so the task could never be judged complete.
# The input set is "names passing phase_entry_name", independent of validity.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'd-alternate-plan.md.template', 'regular');
    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'TC-15 a collision where one entry is invalid still aborts');
    like($err, qr/Phase letter/, 'TC-15 it is reported as a collision');
    ok(!-d $dest, 'TC-15 creates no task directory');
}

# ---------------------------------------------------------------------------
# TC-16 A crafted name that does NOT end in .template. Before Task 263 the
# prefilter dropped this in silence, so nothing exercised the escaped reporting
# path for it; it now reaches that path for the first time.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my $crafted = "a-x\n[CWF] ERROR: forged";
    open my $fh, '>', "$repo/.cwf/templates/$TYPE/$crafted" or die "open crafted: $!";
    print { $fh } "x\n";
    close $fh or die "close crafted: $!";
    my (undef, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-16 run succeeds: a stray entry is refused, not fatal');
    is(scalar warn_lines($err), 1, 'TC-16 exactly one warning line');
    like($err, qr/\\x0a/, 'TC-16 the control byte is reported escaped');
    is(scalar error_lines($err), 0, 'TC-16 the name forges no [CWF] ERROR: line');
}

# ---------------------------------------------------------------------------
# TC-17 A dotfile and a subdirectory each earn one refusal, and creation still
# SUCCEEDS. The stray-entry path stays a warning; only a damaged set aborts.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, '.DS_Store', 'regular');
    plant_entry($repo, $TYPE, 'sub', 'directory');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-17 stray entries do not abort creation');
    is(scalar warn_lines($err), 2, 'TC-17 one refusal line each');
    ok(-e "$dest/a-task-plan.md", 'TC-17 the real phases are still created');
}

# ---------------------------------------------------------------------------
# TC-19 A DERIVED workflow filename arriving through readdir. 'a-task-plan.md'
# is the exact shape CwF generates into a task directory, so a stray copy in a
# template directory is plausible — and it is the one input shape that would be
# silently dropped by the collision predicate. It must be refused like any
# other stray entry, and must NOT be fatal: an exec-phase review found that a
# croak here would let one planted file abort cwf-manage's entire violation
# report, sha256 results included.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, 'a-task-plan.md', 'regular');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-19 a derived .md name is refused, not fatal');
    my @w = warn_lines($err);
    is(scalar @w, 1, 'TC-19 exactly one warning line');
    like($w[0], qr/a-task-plan\.md(?!\.template)/, 'TC-19 the warning names it');
    ok(-e "$dest/a-task-plan.md", 'TC-19 the real a- phase is still created');
}

# ---------------------------------------------------------------------------
# TC-20 A wide character in an entry name. phase_entry_name's [a-z-] class
# rejects it, so it lands on the escaped refusal path this task widened —
# under PERL5OPT=-CDSLA, where encoding is load-bearing. What is asserted is
# that the refusal renders it legibly rather than as mojibake or a wide-char
# warning, and that creation still succeeds.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    plant_entry($repo, $TYPE, "a-t\x{c3}\x{a4}sk-plan.md.template", 'regular');
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-20 a wide-character entry name does not abort creation');
    is(scalar warn_lines($err), 1, 'TC-20 exactly one warning line');
    unlike($err, qr/Wide character/, 'TC-20 no wide-character warning is emitted');
    ok(-e "$dest/a-task-plan.md", 'TC-20 the real phases are still created');
}

# ---------------------------------------------------------------------------
# TC-18 nextAction is a SKILL name. Nothing pinned this before, which is why
# deriving it from a value that still carries '.md' would have shipped silent.
# ---------------------------------------------------------------------------
{
    my $repo = make_repo();
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'TC-18 run succeeds');
    my $a = slurp("$dest/a-task-plan.md") // '';
    like($a, qr/^\*\*Next Action\*\*: \/cwf-requirements-plan$/m,
         'TC-18 nextAction names the skill, with no .md suffix');
}

# ---------------------------------------------------------------------------
# TC-25b (Task 285) Creation records the phase set for every supported type,
# and resolve() returns that record as the task's phase set.
# ---------------------------------------------------------------------------
{
    use lib "$FindBin::Bin/../.cwf/lib";
    require CWF::TaskLayout;
    require CWF::WorkflowFiles;
    for my $type (CWF::WorkflowFiles::supported_types()) {
        my $repo = make_repo();
        my ($dest, undef, $rc) = create_task($repo, type => $type);
        my ($set) = (slurp("$dest/a-task-plan.md") // '') =~ /^- \*\*Phase Set\*\*: (.*)$/m;
        is($set, join(', ', phase_files($dest)), "TC-25b $type: the record equals its phase files");
        is_deeply(CWF::TaskLayout::resolve($dest)->{files}, [ phase_files($dest) ],
                  "TC-25b $type: resolve returns the record");
    }
}
