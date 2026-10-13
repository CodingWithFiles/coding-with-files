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
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(sealed_disposition);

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
    plan tests => 7;

    my ($root) = make_tree(num => 1, type => 'bugfix', slug => 'thing');
    my $shim = make_shim('CWF::WorkflowFiles::V21::phase_set');

    my ($status, $out, $err) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/status-aggregator-v2.1", '1'],
        perl5lib => $shim,
        perl5opt => '-MCWFTestShim::Undeterminable',
    );

    is($status, 0, 'exit status is unchanged — 0, not a degradation path');
    # The tree line reports that there is no number, NOT why. Pass 2 of Task
    # 265 split these: $progress is undef for three reasons and only this one
    # is the phase set, so a tree line naming the phase set is right here and
    # wrong for the other two — while the stderr advisory, which is emitted at
    # the point the cause is actually known, can name it. Asserting the cause
    # is absent from the line is the half that stops the conflation returning.
    like($out, qr/not measurable/, 'the tree line says there is no number');
    unlike($out, qr/phase set undeterminable/,
        'and does NOT diagnose from a column one cell wide');
    unlike($out, qr/\b0%/, 'nor print a confident 0%');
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

# TC-19d: the third consumer of the injection class, found by the Pass 3
# security reviewer and demonstrated by execution rather than inferred. `task`
# is a task-directory BASENAME carried unfiltered into the status map an agent
# reads, and the emitter put it between literal quotes — so the directory name
# below forged a top-level key. Both aggregator backends are asserted: the
# defect is in the emitter, which they share line for line.
subtest 'TC-19d: a task-directory name cannot inject keys into the status map'
    => sub {
    plan tests => 6;

    my $payload = 'a", "injected": "yes';
    for my $backend (qw(status-aggregator-v2.1 status-aggregator-v2.0)) {
        my $root = tempdir(CLEANUP => 1);
        my $dir  = "$root/implementation-guide/1-feature-$payload";
        make_path($dir);
        open my $fh, '>:encoding(UTF-8)', "$dir/a-task-plan.md" or die $!;
        print $fh "# t\n\n## Status\n**Status**: Finished\n";
        close $fh or die $!;
        run_ok(cwd => $root, argv => ['git', 'init', '-q']);

        my (undef, $out) = run_cmd(
            cwd  => $root,
            argv => ["$HELPERS/$backend", '1', '--format=json'],
        );

        require JSON::PP;
        my $doc = eval { JSON::PP->new->decode($out) };
        ok(defined $doc, "$backend: the document is parseable JSON")
            or diag("decode failed: $@\noutput was:\n$out");
        ok(!(grep { exists $_->{injected} } @{ $doc->{tasks} || [] }),
           "$backend: no forged key");
        # Since Task 289.3 a name that fails clamp_name is withheld (null),
        # never repaired; the task is still listed, by number.
        ok((grep { !defined $_->{task} && $_->{num} eq '1' } @{ $doc->{tasks} || [] }),
           "$backend: and the task is listed with its name withheld");
    }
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

# TC-20c is the reason Pass 2 of Task 265 exists. Pass 1 migrated this helper to
# the owner for the SET but left it testing presence with its own -f loop, and
# then recorded in CWF::Validate::PerlConventions that the comparison-scan route
# was "closed by construction". It was not: -f follows symlinks, and this
# consumer is the worst place in the tree for that, because extract_headers()
# copies every heading line of whatever it opens VERBATIM into the structural
# map handed to a model. A percentage leak is a wrong number; this is a
# file-content read chosen by whoever planted the link. Git carries symlinks, so
# it does not need local write access — a cloned CwF-using repo can ship one.
subtest 'TC-20c: a symlinked phase name is classified, never followed' => sub {
    # Plan after the symlink probe: `plan tests` before `plan skip_all` croaks
    # "You tried to plan twice", so the intended skip would fail the suite.
    my ($root, $base, $parent) = make_tree(num => 1, type => 'feature', slug => 'parent');
    my $child = "$parent/1.1-chore-child";
    make_path($child);
    open my $cfh, '>:encoding(UTF-8)', "$child/a-task-plan.md"
        or die "cannot write the child: $!";
    print $cfh "# child\n\n## Status\n**Status**: In Progress\n";
    close $cfh or die "cannot close the fixture file: $!";

    # The target is outside the task tree and its headings are the payload.
    my $secret = "$root/not-a-task-file.md";
    open my $sfh, '>:encoding(UTF-8)', $secret or die "cannot write the target: $!";
    print $sfh "# INJECTEDSECRETHEADING\n\n## ANOTHERINJECTEDLINE\ncontent\n";
    close $sfh or die "cannot close the target: $!";

    # Replace a real phase file with a symlink of the same name. The name is in
    # the feature phase set, so the expected-set half is satisfied and only the
    # presence test decides what happens next.
    my $planted = "$parent/c-design-plan.md";
    unlink $planted or die "cannot remove the real phase file: $!";
    symlink($secret, $planted)
        or plan skip_all => 'filesystem does not support symlinks';
    plan tests => 4;

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/context-inheritance-v2.1", '1.1'],
    );

    is($status, 0, 'exit status unchanged — this is a classification, not an error');
    unlike($out, qr/INJECTEDSECRETHEADING/,
        'the target\'s headings do NOT reach the structural map');
    unlike($out, qr/ANOTHERINJECTEDLINE/, 'nor any of its other headings');

    # NON-VACUITY. Without this the subtest would pass just as well if the
    # helper had produced nothing at all, or died before reading anything.
    like($out, qr/\*\*a-task-plan\.md\*\*/,
        'while the real phase files are still mapped — the map was produced');
};

# NOT TESTED, deliberately, and recorded here rather than left as a gap someone
# else has to rediscover: the second determined => 0 branch this helper gained in
# Pass 2 — the one for an unreadable task directory — cannot be reached through
# the helper's own front door. Resolving `1.1` means reading `1-feature-parent`
# to find the child in it, so a parent this process cannot read is a parent whose
# child never resolves, and the run ends before any phase set is asked for. The
# branch remains because compare() genuinely answers determined => 0 for a
# directory that vanished or changed type between resolution and the comparison,
# and because the alternative is reporting that fault as a broken
# .cwf/templates/<type>/ — a message that would send the operator to a directory
# with nothing wrong with it. It is asserted by inspection, not by this file.

# TC-20d: the same sink as TC-20c, reached without a symlink. TC-20c stops a
# planted link putting a chosen FILE's headings into the structural map; this
# stops a heading in a legitimate parent file putting chosen KEYS into it. The
# emitter interpolated titles between literal quotes, so a `"` in a heading
# closed the string and everything after it was parsed as map structure by the
# agent reading it. Anyone who can write a heading in a parent wf file could
# forge the map its child's agent works from.
subtest 'TC-20d: a heading cannot inject structure into the JSON map' => sub {
    plan tests => 4;

    my ($root, $base, $parent) = make_tree(num => 1, type => 'feature', slug => 'parent');
    my $child = "$parent/1.1-chore-child";
    make_path($child);
    open my $cfh, '>:encoding(UTF-8)', "$child/a-task-plan.md"
        or die "cannot write the child: $!";
    print $cfh "# child\n\n## Status\n**Status**: In Progress\n";
    close $cfh or die "cannot close the fixture file: $!";

    # A heading that closes the title string and opens a key of its own. Also a
    # backslash, because an escaper that handles `"` and forgets `\` leaves the
    # same hole one character further along.
    my $payload = '", "injected": "yes", "x": "back\\slash';
    open my $pfh, '>:encoding(UTF-8)', "$parent/c-design-plan.md"
        or die "cannot rewrite the parent phase file: $!";
    print $pfh "# $payload\n\n## Status\n**Status**: Finished\n";
    close $pfh or die "cannot close the parent phase file: $!";

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/context-inheritance-v2.1", '1.1', '--format=json'],
    );
    is($status, 0, 'exit status unchanged');

    require JSON::PP;
    my $doc = eval { JSON::PP->new->decode($out) };
    ok(defined $doc, 'the emitted document is parseable JSON at all')
        or diag("decode failed: $@\noutput was:\n$out");

    # The heading must arrive as a VALUE, byte for byte. An escaper that mangles
    # the title still closes the hole, and would still pass an "injected key is
    # absent" assertion on its own — so the round-trip is asserted too.
    my @titles = map  { $_->{title} }
                 map  { @{ $_->{sections} } }
                 @{ $doc->{parent_tasks}[0]{files} };
    ok((grep { $_ eq $payload } @titles),
       'the heading round-trips as a title value, unmangled');

    ok(!(grep { exists $_->{injected} }
         map { @{ $_->{sections} } }
         @{ $doc->{parent_tasks}[0]{files} }),
       'and injected no key of its own into any section');
};

# TC-20e: BOTH of TC-20c's and TC-20d's holes, in the v2.0 backend.
#
# It is here because "the v2.1 backend is safe" is not the property that
# matters: v2.0 is still routed to for a v2.0 project, it feeds the SAME
# extract_headers sink, and it reaches it through a `-f` loop of its own —
# v2.1's was removed by delegating to the owner, v2.0 resolves from
# workflow_file_mappings and so kept a loop. A fix that holds in one backend and
# not its sibling is not a fix; that is the finding that produced Pass 2.
subtest 'TC-20e: the v2.0 backend classifies symlinks and encodes its JSON'
    => sub {
    # Plan after the symlink probe -- see TC-20c above.
    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/implementation-guide";
    my $parent = "$base/1-feature-parent";
    my $child  = "$parent/1.1-chore-child";
    make_path($child);

    # A v2.0 tree, built from the same mapping table the backend reads so the
    # fixture cannot drift from what the code looks for. `{new}` is the v2.0
    # column of that table — `{old}` is v1.0 (`plan.md`), one format older
    # still. Named explicitly because "v2.0" and "new" read as opposites.
    require CWF::WorkflowFiles;
    my @v20 = map { $_->{new} } @{ CWF::WorkflowFiles::workflow_file_mappings() };
    my $payload = '", "injected": "yes", "x": "back\\slash';
    for my $name (@v20) {
        open my $fh, '>:encoding(UTF-8)', "$parent/$name" or die $!;
        print $fh "# $name\n\n## Status\n**Status**: Finished\n";
        close $fh or die $!;
    }
    open my $cfh, '>:encoding(UTF-8)', "$child/a-plan.md" or die $!;
    print $cfh "# child\n\n## Status\n**Status**: In Progress\n";
    close $cfh or die $!;

    # The injection heading goes in a real parent file...
    open my $pfh, '>:encoding(UTF-8)', "$parent/c-design.md" or die $!;
    print $pfh "# $payload\n\n## Status\n**Status**: Finished\n";
    close $pfh or die $!;

    # ...and a planted symlink replaces another.
    my $secret = "$root/not-a-task-file.md";
    open my $sfh, '>:encoding(UTF-8)', $secret or die $!;
    print $sfh "# INJECTEDSECRETHEADING\n\ncontent\n";
    close $sfh or die $!;
    unlink "$parent/b-requirements.md" or die $!;
    symlink($secret, "$parent/b-requirements.md")
        or plan skip_all => 'filesystem does not support symlinks';
    plan tests => 5;

    run_ok(cwd => $root, argv => ['git', 'init', '-q']);

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/context-inheritance-v2.0", '1.1', '--format=json'],
    );
    is($status, 0, 'exit status unchanged');

    require JSON::PP;
    my $doc = eval { JSON::PP->new->decode($out) };
    ok(defined $doc, 'the emitted document is parseable JSON at all')
        or diag("decode failed: $@\noutput was:\n$out");

    my @sections = map { @{ $_->{sections} } } @{ $doc->{parent_tasks}[0]{files} };
    ok((grep { $_->{title} eq $payload } @sections),
       'the heading round-trips as a title value, unmangled');
    ok(!(grep { exists $_->{injected} } @sections),
       'and injected no key of its own');
    unlike($out, qr/INJECTEDSECRETHEADING/,
       'while the symlinked phase name was classified, not followed');
};

#==============================================================================
# TC-16: cwf-checkpoint-commit records no anchor, and says so
#
# Since Task 265 this consumer calls the owner fully qualified, so the shim
# targets CWF::TaskLayout::resolve directly. (Before that it imported phase_set
# at compile time and the shim had to target the IMPORTING package's glob —
# main:: — rather than the defining module's, the same distinction
# t/subtask-gate.t's stub rested on. A fully-qualified call removes that trap.)
# Its warning has had no test at all until Task 264.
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
    my $shim = make_shim('CWF::TaskLayout::resolve');

    my ($status, undef, $err) = run_cmd(
        cwd      => $root,
        argv     => ["$HELPERS/cwf-checkpoint-commit", '1', 'a', 'why',
                     '--co-developed-by=Test Model test-model'],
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
        argv => ["$HELPERS/cwf-checkpoint-commit", '1', 'a', 'why',
                 '--co-developed-by=Test Model test-model'],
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
# TC-21: CWF::Validate::TemplateRefs is CONVERTED, and its exemption is gone
#
# INVERTED at Task 265, deliberately. Until then TemplateRefs was the one
# consumer left on get_workflow_files — it asks the UNION question rather than
# the per-directory one, and no wrapper answered that — so it sat in
# %PHASE_SET_EXEMPT and this subtest asserted the exemption was intentional.
# Task 265 gave the owner phase_names_union, so the reason expired and the
# exemption came out in the same commit as the calls.
#
# The subtest is inverted rather than deleted because the thing worth pinning
# never was the exemption: it is that this file's state and the exemption list
# AGREE. An exemption protecting nothing is a claim about the code that stops
# being true quietly, which is what the enforcing module's own comment says.
#==============================================================================

subtest 'TC-21: TemplateRefs is converted, unexempt, and still fails closed' => sub {
    plan tests => 4;

    # Non-vacuity first. "No violation for this file" is a clean result only if
    # the walker looked at it; if the file sat outside every scan root the same
    # empty answer would come back for the wrong reason.
    ok((grep { '.cwf/lib/CWF/Validate/TemplateRefs.pm' =~ m{\A\Q$_\E/} }
             @CWF::Validate::PerlConventions::SCAN_ROOTS),
        'the file is inside a scan root, so an empty result means "looked, found nothing"');

    # The source read is the point, as it was before the inversion: "no longer
    # calls it" is a claim about this file's text, and nothing observable
    # distinguishes a converted consumer from an exempt one that still calls it.
    my $src = do {
        open my $fh, '<:encoding(UTF-8)',
            "$ROOT/.cwf/lib/CWF/Validate/TemplateRefs.pm"
            or die "cannot read TemplateRefs.pm: $!";
        local $/;
        <$fh>;
    };
    unlike($src, qr/get_workflow_files\s*\(/,
        'it no longer calls get_workflow_files directly');

    ok(!$CWF::Validate::PerlConventions::PHASE_SET_EXEMPT{
           '.cwf/lib/CWF/Validate/TemplateRefs.pm' },
        'and it carries no exemption it would not use');

    # The belt rule still does not fire — but now because there is nothing to
    # fire on, not because the file was excused. Same observable, opposite
    # reason, which is why the two assertions above are both needed.
    my @violations = grep { $_->{field} eq 'phase_set_contract'
                            && $_->{file} =~ /TemplateRefs\.pm\z/ }
                     CWF::Validate::PerlConventions::validate($ROOT);
    is(scalar @violations, 0, 'the belt rule does not fire for it');
};

# The fail-closed die is unaffected by the conversion and is asserted on its
# own: it was the ORIGINAL reason for the exemption, so a reader arriving at the
# inverted subtest above must not conclude the guarantee left with it.
subtest 'TC-21a: TemplateRefs still refuses to run on an under-populated set' => sub {
    plan tests => 2;

    # The KNOWN set has THREE sources — the template pool listing, the union,
    # and the v1.0/v2.0 name mappings — and the assertion guards their SUM. So
    # emptying the union alone does not trip it, which is a property worth
    # knowing and not a reason to weaken the test: the fixture removes the pool
    # as well, leaving only the mappings, which carry no v2.1 name at all.
    my $bare = tempdir(CLEANUP => 1);       # no .cwf/templates/pool
    my $died = 0;
    my $msg  = '';
    {
        no warnings 'redefine';
        local *CWF::TaskLayout::phase_names_union = sub { return [] };
        eval { CWF::Validate::TemplateRefs::validate($bare); 1 }
            or do { $died = 1; $msg = $@ };
    }

    ok($died, 'an under-populated KNOWN set is fatal, not silently permissive');
    like($msg, qr/refusing to run/, 'and it says why');
};

#==============================================================================
# TC-21 (Task 265): deleting v2.1's list_v21 pre-check must not delete its
# diagnostic. The warning names the TYPE and not the task directory — the
# damaged thing is .cwf/templates/<type>/, and the type is the only constrained
# string available, where a directory name carries an unfiltered slug — and it
# fires ONCE for N tasks of that type, because a per-task line is how a real
# signal gets learned as noise.
#==============================================================================

subtest 'TC-21: the type-keyed diagnostic survives, and fires once for N tasks' => sub {
    plan tests => 4;

    my $root = tempdir(CLEANUP => 1);
    my $base = "$root/implementation-guide";

    # THREE tasks of the same unsupported type. One warning is the assertion.
    for my $n (1 .. 3) {
        my $dir = "$base/$n-spike-thing-$n";
        make_path($dir);
        for my $name (qw(a-task-plan.md f-implementation-exec.md)) {
            open my $fh, '>:encoding(UTF-8)', "$dir/$name" or die $!;
            print $fh "# x\n\n## Status\n**Status**: In Progress\n";
            close $fh;
        }
    }

    my (undef, undef, $err) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '--depth=-1'],
    );

    my @typed = $err =~ /phase set undeterminable for task type 'spike'/g;
    is(scalar @typed, 1, 'the type-keyed warning fires exactly once for three tasks');
    like($err, qr/'spike'/, 'and it names the type');
    unlike($err, qr/thing-2/, 'not the task directory, whose slug is unfiltered');

    # Non-vacuity: three tasks really were walked, so "once" is a dedup result
    # and not an artefact of the aggregator never reaching them.
    my (undef, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '--depth=-1'],
    );
    my @seen = $out =~ /spike/g;
    ok(scalar @seen >= 3, 'all three tasks were walked');
};

#==============================================================================
# TC-25 (Task 265): C4's availability change at the subtask gate, through the
# REAL path rather than a shim.
#
# TC-16 above proves the gate blocks on an undeterminable set by forcing that
# answer. This proves the answer actually arises: a child whose task type is
# outside @SUPPORTED_TYPES now resolves undeterminable, so the parent cannot
# enter a gated phase. Fail-closed is the right direction and the wrong thing to
# discover after upgrading, which is why it is a stated outcome with a test and
# a rollout note rather than a surprise.
#==============================================================================

subtest 'TC-25: a child with an unsupported type blocks its parent' => sub {
    plan tests => 3;

    my ($root, $base, $parent) = make_tree(num => 1, type => 'bugfix', slug => 'parent');

    # A child with a well-formed but unsupported type, every file Finished — so
    # nothing but the type can be what blocks.
    my $child = "$parent/1.1-spike-child";
    make_path($child);
    for my $name (qw(a-task-plan.md f-implementation-exec.md)) {
        open my $fh, '>:encoding(UTF-8)', "$child/$name" or die $!;
        print $fh "# child\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
                . "## Status\n**Status**: Finished\n";
        close $fh;
    }

    my @blocked;
    {
        local $SIG{__WARN__} = sub { };
        my $cwd = Cwd::getcwd();
        chdir $root or die "cannot chdir: $!";
        @blocked = CWF::SubtaskGate::nonterminal_children('1', $base);
        chdir $cwd or die "cannot chdir back: $!";
    }

    is(scalar @blocked, 1, 'the child blocks despite every file being Finished');
    ok($blocked[0]{undeterminable},
       'and it blocks because the phase set is undeterminable, not for some other reason');

    my $msg = CWF::SubtaskGate::format_blocked('1', 'f', \@blocked);
    like($msg, qr/phase set undeterminable/,
         'the operator is told why, rather than being shown a missing-file list');
};

BEGIN {
    require CWF::Validate::PerlConventions;
    require CWF::Validate::TemplateRefs;
    require CWF::TaskLayout;
    require CWF::SubtaskGate;
    require Cwd;
}

#==============================================================================
# TC-26: the aggregator surfaces the code-review disposition (Task 275)
#==============================================================================

subtest 'TC-26: a waiver reaches the retrospective, and so does an unparsable one'
    => sub {
    plan tests => 5;

    # AC10's surfacing costed at one sentence of skill prose would put it back to
    # the "free property" the design refused: skill text binds nobody, and a
    # waiver nobody sees has not, in any practical sense, been recorded. This is
    # the walk the retrospective SKILL already mandates running first.
    my ($root, $base, $dir) = make_tree(num => 1, type => 'bugfix', slug => 'thing');

    my $sha = 'a' x 40;
    my $win = "window $sha phase f production 1200 cap 1000 files 9 end "
            . ('e' x 40) . ' kind waived';
    sealed_disposition("$dir/f-implementation-exec.md", 'waived',
                       window => $win, reason => 'accepted: generated fixtures');

    # An unparsable one on a DIFFERENT phase, so the two cannot mask each other.
    open my $g, '>>:encoding(UTF-8)', "$dir/g-testing-exec.md" or die $!;
    print $g "\n## Changeset Review — Code (Deferred)\n\n**State**: deferred\n";
    close $g;

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '1', '--workflow'],
    );
    is($status, 0, 'the aggregator still exits 0');
    like($out, qr/code review: WAIVED/, 'the waiver is surfaced');
    like($out, qr/\Q$win\E/, 'with the window that makes it auditable');
    like($out, qr/code review: DEFERRED \(<no digest>\)/,
         'and a section it cannot verify is surfaced AS such, never skipped');
    unlike($out, qr/code review:.*a-task-plan/,
           'phases with no disposition say nothing');
};

#==============================================================================
# Task 275.1 TC-30/TC-31: the disposition in JSON, and the text wording
#==============================================================================

subtest '275.1 TC-30: JSON carries the disposition, and never the reason' => sub {
    plan tests => 7;

    my ($root, $base, $dir) = make_tree(num => 1, type => 'bugfix', slug => 'thing');
    my $sentinel = 'QQ-json-reason-sentinel-QQ';
    sealed_disposition("$dir/f-implementation-exec.md", 'waived', reason => $sentinel);
    sealed_disposition("$dir/e-testing-plan.md", 'reviewed');

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '1', '--workflow', '--format=json'],
    );
    is($status, 0, 'the aggregator exits 0');
    require JSON::PP;
    my $doc = eval { JSON::PP->new->decode($out) };
    my %wf = map { $_->{name} => $_ } @{ $doc->{tasks}[0]{workflow_files} || [] };

    is(ref $wf{'f-implementation-exec.md'}{code_review}, 'HASH',
       'a waived phase carries a code_review object');
    is($wf{'f-implementation-exec.md'}{code_review}{kind}, 'waived', '...naming its kind');
    is($wf{'e-testing-plan.md'}{code_review}{kind}, 'reviewed',
       'a discharged phase carries one too');
    ok(exists $wf{'a-task-plan.md'}{code_review}
       && !defined $wf{'a-task-plan.md'}{code_review},
       'a phase with no record carries null, not an absent key');
    ok(JSON::PP::is_bool($wf{'f-implementation-exec.md'}{code_review}{verified}),
       'verified is a JSON boolean');
    unlike($out, qr/\Q$sentinel\E/, 'and no value anywhere carries the reason text');
};

subtest '275.1 TC-31: the text projection wording' => sub {
    plan tests => 4;

    my ($root, $base, $dir) = make_tree(num => 1, type => 'bugfix', slug => 'thing');
    sealed_disposition("$dir/e-testing-plan.md", 'reviewed');
    sealed_disposition("$dir/g-testing-exec.md", 'halted', window => undef);

    # A waiver edited after it was written, then superseded by a fresh halt.
    require CWF::TaskState;
    my $c = "$dir/c-design-plan.md";
    sealed_disposition($c, 'waived');
    open my $in, '<:encoding(UTF-8)', $c or die $!;
    my $text = do { local $/; <$in> };
    close $in;
    $text =~ s/fixture: sealed disposition/fixture: edited/ or die 'fixture';
    open my $o, '>:encoding(UTF-8)', $c or die $!;
    print $o $text;
    close $o;
    CWF::TaskState::code_review_disposition_set($c, kind => 'halted');

    my ($status, $out) = run_cmd(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '1', '--workflow'],
    );
    like($out, qr/code review: DISCHARGED/, '(Reviewed) prints as DISCHARGED');
    unlike($out, qr/code review: REVIEWED/, '...never as REVIEWED');
    like($out, qr/code review: HALTED \(<no window>\) phase g/,
         'a windowless halt names its phase');
    like($out, qr/code review: HALTED.*superseded: waived unverified/,
         'and a superseded entry prints with its unverified tag');
};

done_testing();
