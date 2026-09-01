#!/usr/bin/env perl
#
# phase-set-consumers.t - e-testing-plan.md TC-16, TC-19, TC-20, TC-21
#
# The three consumers that reach a phase set through something other than an
# importable seam, plus the one that is deliberately left alone. Each is an
# executable helper, so each is exercised as a subprocess against a real task
# tree rather than by calling a function.
#
# WHY A LOAD-TIME SHIM. The undeterminable branch cannot be reached through the
# real templates directory. c-design-plan.md D4 refused a settable
# $TEMPLATES_DIR: the phase set is a security-relevant enumeration, and a
# caller-settable directory would let the location it is read from be changed at
# a distance. Beyond that, every supported type has a template directory, and an
# unsupported-but-well-formed type resolves to the feature set rather than to
# nothing. So the only honest options were to leave these three helpers
# untested — which is how they arrived at this task — or to inject the condition
# at the boundary.
#
# The shim is that injection, and it does NOT shadow a module: the helpers do
# `use lib "$FindBin::Bin/../../lib"`, which unshifts ahead of PERL5LIB, so a
# shadowing copy would lose. It is loaded first (PERL5OPT `-M`) and installs an
# INIT block, which runs after every `use` has compiled and before the helper's
# runtime begins — late enough to win, early enough to be in place.
#
# The shim directory goes in PERL5LIB, not in a PERL5OPT `-I`: perl splits
# PERL5OPT on whitespace, so a TMPDIR containing a space would truncate the
# `-I`. And PERL5OPT is APPENDED to rather than replaced, so a shimmed run and
# its negative control differ by the shim alone — replacing it would drop the
# suite's ambient `-CDSLA`, putting the case and its control under two different
# Unicode I/O regimes, which is exactly what a control must not do.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Basename;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";

my $ROOT = "$FindBin::Bin/..";
my $HELPERS = "$ROOT/.cwf/scripts/command-helpers";

require CWF::WorkflowFiles::V21;

# Run a command without a shell, capturing stdout, stderr and the exit code.
sub run_cmd {
    my (%arg) = @_;

    my $out_file = File::Temp->new;
    my $err_file = File::Temp->new;

    require POSIX;

    my $pid = fork();
    die "fork failed: $!" unless defined $pid;
    unless ($pid) {
        # POSIX::_exit, never exit(): an inherited END block would rmtree the
        # parent's File::Temp directories out from under it.
        #
        # A DISTINCT code per failure, not a shared 127. The recipient of these
        # is a test author reading a failure, and "the child died" tells them
        # nothing about which of three quite different things went wrong. 127
        # would also collide with a genuine helper exit code.
        $ENV{PERL5LIB} = join ':', grep { defined && length }
                                   $arg{perl5lib}, $ENV{PERL5LIB};
        # Every child runs git somewhere; stop repository discovery escaping the
        # fixture even if its `git init` was somehow not checked.
        $ENV{GIT_CEILING_DIRECTORIES} = $arg{cwd};
        # APPEND. Replacing would drop the suite's ambient -CDSLA and make the
        # shimmed run differ from its control by more than the shim.
        $ENV{PERL5OPT} = join ' ', grep { defined && length }
                                   $ENV{PERL5OPT}, $arg{perl5opt};
        open STDOUT, '>', $out_file->filename or POSIX::_exit(121);
        open STDERR, '>', $err_file->filename or POSIX::_exit(122);
        chdir $arg{cwd} or POSIX::_exit(123);
        exec { $arg{argv}[0] } @{ $arg{argv} } or POSIX::_exit(124);
    }
    waitpid $pid, 0;
    my $raw = $?;

    # WIFEXITED, not a bare >> 8. $? packs the exit code, the signal number and
    # the core-dump flag together, so a child killed by a signal shifts to 0 —
    # and every `is($status, 0, ...)` below would then pass on a crash.
    my $status = POSIX::WIFEXITED($raw) ? POSIX::WEXITSTATUS($raw)
                                        : -POSIX::WTERMSIG($raw);

    return ($status, slurp($out_file->filename), slurp($err_file->filename));
}

# Dies rather than returning '' on a failed open. An empty string satisfies
# every `unlike` assertion in this file, so an unreadable capture would report
# as a clean diagnostic — the vacuous pass this whole task is about, arriving
# through the test harness instead of the code.
sub slurp {
    my ($path) = @_;
    open my $fh, '<:encoding(UTF-8)', $path or die "cannot read $path: $!";
    local $/;
    my $c = <$fh>;
    close $fh or die "cannot close $path: $!";
    return defined $c ? $c : '';
}

# Run a command that must succeed, or die naming it.
sub run_ok {
    my (%arg) = @_;
    my ($status, undef, $err) = run_cmd(%arg);
    die "fixture setup failed (@{ $arg{argv} }) status=$status: $err"
        unless $status == 0;
    return;
}

# A shim directory whose module forces $PACKAGE::phase_set to report
# undeterminable, installed from INIT so it survives the helper's own `use`.
sub make_shim {
    my ($target) = @_;

    # $target is interpolated into generated Perl source, inside a single-quoted
    # string. Every caller passes a compile-time literal today, so nothing can
    # close that quote — this guard is what keeps that true if the callers ever
    # become data-driven (a consumer table, a task type, a filename).
    die "refusing to generate a shim for a non-symbol target: $target"
        unless $target =~ /\A[\w:]+\z/;

    my $dir = tempdir(CLEANUP => 1);
    make_path("$dir/CWFTestShim");
    open my $fh, '>:encoding(UTF-8)', "$dir/CWFTestShim/Undeterminable.pm"
        or die "cannot write the shim: $!";
    print $fh <<"END_PERL";
package CWFTestShim::Undeterminable;
use strict;
use warnings;
use utf8;

INIT {
    no warnings 'redefine';
    no strict 'refs';
    *{'$target'} = sub { return { determined => 0, files => undef } };
}

1;
END_PERL
    # Checked: a truncated shim still loads, its INIT override silently does not
    # exist, and the test then runs against the real accessor and passes green
    # having never entered the branch.
    close $fh or die "cannot close the shim: $!";
    return $dir;
}

# A real v2.1 task tree: one task, every file Finished.
sub make_tree {
    my (%arg) = @_;

    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/implementation-guide";
    my $dir  = "$base/$arg{num}-$arg{type}-$arg{slug}";
    make_path($dir);

    my $files = CWF::WorkflowFiles::V21::get_workflow_files($arg{type});
    for my $name (@$files) {
        open my $fh, '>:encoding(UTF-8)', "$dir/$name"
            or die "cannot write $dir/$name: $!";
        # The Task Reference section is not decoration: anchor_set writes the
        # **Review Anchor** into it, and without it the anchor has nowhere to go
        # — which would make TC-16's control assert against a file that could
        # never have carried the evidence.
        print $fh "# $arg{slug}\n\n## Task Reference\n"
                . "- **Template Version**: 2.1\n\n"
                . "## Status\n**Status**: Finished\n";
        close $fh or die "cannot close $dir/$name: $!";
    }

    # A git repo, because the helpers resolve the base dir from the git root.
    # Identity is set in the repo rather than passed per-command: cwf-checkpoint-commit
    # runs its own `git commit`, and an unidentified committer fails it before the
    # branch under test is reached.
    #
    # run_ok, not run_cmd. A silently failed `git init` leaves $root a plain
    # directory, and every later git call falls through to upward repository
    # discovery — at which point TC-16's `git add -A` and cwf-checkpoint-commit's
    # pathspec-free commit act on whatever repository that discovery lands on.
    # run_cmd additionally sets GIT_CEILING_DIRECTORIES in every child, which
    # bounds the blast radius even if a die is somehow bypassed.
    run_ok(cwd => $root, argv => ['git', 'init', '-q']);
    run_ok(cwd => $root, argv => ['git', 'config', 'user.name', 'cwf-test']);
    run_ok(cwd => $root, argv => ['git', 'config', 'user.email', 't@example.invalid']);

    return ($root, $base, $dir);
}

#==============================================================================
# TC-19: status-aggregator-v2.1 reports unassessable, not a confident 0%
#==============================================================================

subtest 'TC-19: status-aggregator reports unassessable rather than 0%' => sub {
    plan tests => 6;

    my ($root) = make_tree(num => 1, type => 'bugfix', slug => 'thing');
    my $shim = make_shim('CWF::WorkflowFiles::V21::phase_set');

    my ($status, $out, $err) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/status-aggregator-v2.1", '1'],
        perl5lib => $shim,
        perl5opt => '-MCWFTestShim::Undeterminable',
    );

    is($status, 0, 'exit status is unchanged — 0, not a degradation path');
    like($out, qr/phase set undeterminable/,
        'the tree line says the set could not be determined');
    unlike($out, qr/\b0%/, 'and does NOT print a confident 0%');
    like($out, qr/\?/, 'the indicator is the unassessable one');
    like($err, qr/phase set undeterminable for task type 'bugfix'/,
        'the advisory names the TYPE — the template directory is the fault');
    unlike($err, qr{/}, 'and carries no filesystem path');
};

subtest 'TC-19b: JSON reports null, not 0' => sub {
    plan tests => 2;

    my ($root) = make_tree(num => 1, type => 'chore', slug => 'thing');
    my $shim = make_shim('CWF::WorkflowFiles::V21::phase_set');

    my (undef, $out) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/status-aggregator-v2.1", '1', '--format=json'],
        perl5lib => $shim,
        perl5opt => '-MCWFTestShim::Undeterminable',
    );

    like($out, qr/"progress"\s*:\s*null/,
        'a machine consumer can tell unassessable from zero');
    unlike($out, qr/"progress"\s*:\s*0\b/, 'it is not reported as 0');
};

subtest 'TC-19c: the healthy path is unchanged' => sub {
    plan tests => 3;

    my ($root) = make_tree(num => 1, type => 'bugfix', slug => 'thing');

    my ($status, $out, $err) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '1'],
    );

    is($status, 0, 'exit 0');
    like($out, qr/100%/, 'an all-Finished task still reports 100%');
    unlike($err, qr/undeterminable/, 'and says nothing about determinability');
};

#==============================================================================
# TC-20: context-inheritance-v2.1 says the parent could not be read
#==============================================================================

subtest 'TC-20: context-inheritance reports unreadable, not an empty map' => sub {
    plan tests => 5;

    my ($root, $base, $parent) = make_tree(num => 1, type => 'feature', slug => 'parent');
    my $child = "$parent/1.1-chore-child";
    make_path($child);
    open my $fh, '>:encoding(UTF-8)', "$child/a-task-plan.md"
        or die "cannot write the child: $!";
    print $fh "# child\n\n## Status\n**Status**: In Progress\n";
    close $fh or die "cannot close the fixture file: $!";

    my $shim = make_shim('CWF::WorkflowFiles::V21::phase_set');

    my ($status, $out, $err) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/context-inheritance-v2.1", '1.1'],
        perl5lib => $shim,
        perl5opt => '-MCWFTestShim::Undeterminable',
    );

    is($status, 0, 'exit status unchanged');
    like($out, qr/could not be read/,
        'the map SAYS the parent could not be read');
    unlike($out, qr/\*\*[a-j]-/, 'rather than listing zero files in silence');
    like($err, qr/phase set undeterminable for task type 'feature'/,
        'the advisory names the type');
    unlike($err, qr{/}, 'and carries no filesystem path');
};

subtest 'TC-20b: the healthy path is unchanged' => sub {
    plan tests => 2;

    my ($root, $base, $parent) = make_tree(num => 1, type => 'feature', slug => 'parent');
    my $child = "$parent/1.1-chore-child";
    make_path($child);
    open my $fh, '>:encoding(UTF-8)', "$child/a-task-plan.md"
        or die "cannot write the child: $!";
    print $fh "# child\n\n## Status\n**Status**: In Progress\n";
    close $fh or die "cannot close the fixture file: $!";

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/context-inheritance-v2.1", '1.1'],
    );

    is($status, 0, 'exit 0');
    like($out, qr/\*\*a-task-plan\.md\*\*/,
        'the parent structural map is still produced');
};

#==============================================================================
# TC-16: cwf-checkpoint-commit records no anchor, and says so
#
# This consumer imports phase_set at compile time, so the shim targets the
# importing package's glob (main::) rather than CWF::TaskState's — the same
# distinction t/subtask-gate.t's stub rests on. Its warning has had no test at
# all until now.
#==============================================================================

# Build the fixture TC-16 needs: a committed task whose a- file is NON-terminal.
#
# cwf-checkpoint-commit updates the status, stages, then commits — and bails at
# "git commit failed" when there is nothing to commit, which is what happens if
# the status write produces no diff against HEAD. That exit is BEFORE the
# phase-set branch, so an already-Finished fixture makes the case pass over the
# wrong code. Both the shimmed run and its control use this, so the control is
# not the weaker fixture the case was corrected away from.
sub make_committed_tree {
    my ($root, undef, $dir) = make_tree(num => 1, type => 'bugfix', slug => 'thing');

    # a- non-terminal so the status write produces a diff and the commit
    # succeeds; b- non-terminal so the anchor is actually MOVED into it rather
    # than refused with "already a terminal phase". The second is what gives the
    # control a positive artefact to assert on.
    for my $pair (['a-task-plan.md', 'In Progress'], ['b-requirements-plan.md', 'Backlog']) {
        my ($name, $status) = @$pair;
        open my $fh, '>:encoding(UTF-8)', "$dir/$name"
            or die "cannot rewrite $name: $!";
        print $fh "# thing\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
                . "## Status\n**Status**: $status\n";
        close $fh or die "cannot close the fixture file: $!";
    }

    run_ok(cwd => $root, argv => ['git', 'add', '-A']);
    run_ok(cwd => $root, argv => ['git', 'commit', '-q', '-m', 'seed']);

    return ($root, $dir);
}

subtest 'TC-16: cwf-checkpoint-commit warns and records no anchor' => sub {
    plan tests => 5;

    my ($root) = make_committed_tree();
    my $shim = make_shim('main::phase_set');

    my ($status, undef, $err) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/cwf-checkpoint-commit", '1', 'a', 'why'],
        perl5lib => $shim,
        perl5opt => '-MCWFTestShim::Undeterminable',
    );

    like($err, qr/could not determine the phase set/,
        'the existing warning fires');
    like($err, qr/no anchor recorded/, 'and states the consequence');

    # NEGATIVE CONTROL, on the SAME fixture and reaching the SAME point.
    #
    # Asserting only the absence of the warning would be satisfied by any early
    # exit — no HEAD, nothing to commit, a status write producing no diff — which
    # is the exact hazard the positive fixture was corrected for. So the control
    # also asserts what the run positively DID: it recorded an anchor, which only
    # happens past the branch under test, and it exited the same way.
    my ($root2, $dir2) = make_committed_tree();
    my ($clean_status, $clean_out, $clean) = run_cmd(
        cwd  => $root2,
        argv => ["$HELPERS/cwf-checkpoint-commit", '1', 'a', 'why'],
    );
    diag("control stderr: $clean") if $ENV{CWF_TEST_DIAG};
    diag("control stdout: $clean_out") if $ENV{CWF_TEST_DIAG};

    unlike($clean, qr/could not determine the phase set/,
        'the healthy path does NOT warn — the shim is what reached the branch');
    is($clean_status, $status,
        'and both runs exited the same way, so they differ by the shim alone');
    # The successor filename is the evidence. next_wf_file computes
    # b-requirements-plan.md from the phase set and only then decides what to do
    # with the anchor; naming it at all proves the set was determined and the
    # successor found, which is precisely the branch the shimmed run diverts.
    # (Which anchor decision follows depends on review-completeness and is not
    # this case's subject.)
    like($clean, qr/b-requirements-plan\.md/,
        'the control named the successor from the phase set — it ran PAST the '
      . 'branch, not short of it');
};

#==============================================================================
# TC-21: CWF::Validate::TemplateRefs is deliberately NOT converted
#==============================================================================

subtest 'TC-21: TemplateRefs keeps its own fail-closed die' => sub {
    plan tests => 3;

    # Non-vacuity first. "No violation for this file" is a clean result only if
    # the walker looked at it; if the file sat outside every scan root the same
    # empty answer would come back for the wrong reason.
    ok((grep { '.cwf/lib/CWF/Validate/TemplateRefs.pm' =~ m{\A\Q$_\E/} }
             @CWF::Validate::PerlConventions::SCAN_ROOTS),
        'the file is inside a scan root, so an empty result means "looked, found nothing"');

    # A validator must fail CLOSED on an unreadable template tree, so the
    # contract's "never dies" is the wrong behaviour there. TemplateRefs is
    # therefore the one consumer deliberately left on get_workflow_files.
    #
    # The source read is unavoidable and is the point: "still calls it" is a
    # claim about this file's text, and nothing observable distinguishes a
    # deliberate exemption from a consumer that quietly stopped calling it.
    my $src = do {
        open my $fh, '<:encoding(UTF-8)',
            "$ROOT/.cwf/lib/CWF/Validate/TemplateRefs.pm"
            or die "cannot read TemplateRefs.pm: $!";
        local $/;
        <$fh>;
    };
    like($src, qr/get_workflow_files\s*\(/,
        'it still calls get_workflow_files directly');

    # The second half goes through the public API rather than reading
    # %PHASE_SET_EXEMPT across a module boundary — which would make that hash
    # part of the interface, and would keep passing after a rename that broke the
    # exemption. What matters is the OBSERVABLE fact: the belt rule does not fire
    # for this file on the real tree, even though the assertion above proves it
    # is doing the very thing the rule forbids.
    my @violations = grep { $_->{field} eq 'phase_set_contract'
                            && $_->{file} =~ /TemplateRefs\.pm\z/ }
                     CWF::Validate::PerlConventions::validate($ROOT);
    is(scalar @violations, 0,
        'and the belt rule does not fire for it — exempt by intent, not accident');
};

BEGIN { require CWF::Validate::PerlConventions }

done_testing();
