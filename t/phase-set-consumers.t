#!/usr/bin/env perl
#
# phase-set-consumers.t - e-testing-plan.md TC-19, TC-20, TC-21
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
use CWFTest::Fixtures qw(write_file must_read_text tap_utf8);
tap_utf8();

my $ROOT = "$FindBin::Bin/..";
my $HELPERS = "$ROOT/.cwf/scripts/command-helpers";

require CWF::WorkflowFiles::V21;

# Run a command without a shell, capturing stdout, stderr and the exit code.
sub run_child {
    my (%arg) = @_;
    local $ENV{PERL5LIB} = join ':', grep { defined && length }
                                     $arg{perl5lib}, $ENV{PERL5LIB};
    # Every child runs git somewhere; stop repository discovery escaping the
    # fixture even if its `git init` was somehow not checked.
    local $ENV{GIT_CEILING_DIRECTORIES} = $arg{cwd};
    # APPEND. Replacing would drop the suite's ambient -CDSLA and make the
    # shimmed run differ from its control by more than the shim.
    local $ENV{PERL5OPT} = join ' ', grep { defined && length }
                                     $ENV{PERL5OPT}, $arg{perl5opt};
    # A child killed by a signal is -2, never 0, so no `is($status, 0, ...)`
    # below passes on a crash.
    my ($status, $out, $err) =
        CWFTest::Fixtures::run_cmd({ chdir => $arg{cwd} }, @{ $arg{argv} });
    return ($status, $out, $err);
}

# Run a command that must succeed, or die naming it.
sub run_ok {
    my (%arg) = @_;
    my ($status, undef, $err) = run_child(%arg);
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
    write_file("$dir/CWFTestShim/Undeterminable.pm", <<"END_PERL");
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
    # write_file dies on a short write: a truncated shim still loads, its INIT
    # override silently does not exist, and the test then runs against the real
    # accessor and passes green having never entered the branch.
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
        write_file("$dir/$name", "# $arg{slug}\n\n## Task Reference\n"
                               . "- **Template Version**: 2.1\n\n"
                               . "## Status\n**Status**: Finished\n");
    }

    # A git repo, because the helpers resolve the base dir from the git root.
    # Identity is set in the repo rather than passed per-command: cwf-checkpoint-commit
    # runs its own `git commit`, and an unidentified committer fails it before the
    # branch under test is reached.
    #
    # run_ok, not run_child. A silently failed `git init` leaves $root a plain
    # directory, and every later git call falls through to upward repository
    # discovery — at which point a `git add -A` or a pathspec-free commit would
    # act on whatever repository that discovery lands on.
    # run_child additionally sets GIT_CEILING_DIRECTORIES in every child, which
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

    my ($status, $out, $err) = run_child(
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

    my (undef, $out) = run_child(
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

    my ($status, $out, $err) = run_child(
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
# below forged a top-level key.
subtest 'TC-19d: a task-directory name cannot inject keys into the status map'
    => sub {
    plan tests => 3;

    my $payload = 'a", "injected": "yes';
    for my $backend (qw(status-aggregator-v2.1)) {
        my $root = tempdir(CLEANUP => 1);
        my $dir  = "$root/implementation-guide/1-feature-$payload";
        make_path($dir);
        write_file("$dir/a-task-plan.md", "# t\n\n## Status\n**Status**: Finished\n");
        run_ok(cwd => $root, argv => ['git', 'init', '-q']);

        my (undef, $out) = run_child(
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
    write_file("$child/a-task-plan.md", "# child\n\n## Status\n**Status**: In Progress\n");

    my $shim = make_shim('CWF::WorkflowFiles::V21::phase_set');

    my ($status, $out, $err) = run_child(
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
    write_file("$child/a-task-plan.md", "# child\n\n## Status\n**Status**: In Progress\n");

    my ($status, $out) = run_child(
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
    write_file("$child/a-task-plan.md", "# child\n\n## Status\n**Status**: In Progress\n");

    # The target is outside the task tree and its headings are the payload.
    my $secret = "$root/not-a-task-file.md";
    write_file($secret, "# INJECTEDSECRETHEADING\n\n## ANOTHERINJECTEDLINE\ncontent\n");

    # Replace a real phase file with a symlink of the same name. The name is in
    # the feature phase set, so the expected-set half is satisfied and only the
    # presence test decides what happens next.
    my $planted = "$parent/c-design-plan.md";
    unlink $planted or die "cannot remove the real phase file: $!";
    symlink($secret, $planted)
        or plan skip_all => 'filesystem does not support symlinks';
    plan tests => 4;

    my ($status, $out) = run_child(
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
    write_file("$child/a-task-plan.md", "# child\n\n## Status\n**Status**: In Progress\n");

    # A heading that closes the title string and opens a key of its own. Also a
    # backslash, because an escaper that handles `"` and forgets `\` leaves the
    # same hole one character further along.
    my $payload = '", "injected": "yes", "x": "back\\slash';
    write_file("$parent/c-design-plan.md", "# $payload\n\n## Status\n**Status**: Finished\n");

    my ($status, $out) = run_child(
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
    my $src = must_read_text("$ROOT/.cwf/lib/CWF/Validate/TemplateRefs.pm");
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
            write_file("$dir/$name", "# x\n\n## Status\n**Status**: In Progress\n");
        }
    }

    my (undef, undef, $err) = run_child(
        cwd  => $root,
        argv => ["$HELPERS/status-aggregator-v2.1", '--depth=-1'],
    );

    my @typed = $err =~ /phase set undeterminable for task type 'spike'/g;
    is(scalar @typed, 1, 'the type-keyed warning fires exactly once for three tasks');
    like($err, qr/'spike'/, 'and it names the type');
    unlike($err, qr/thing-2/, 'not the task directory, whose slug is unfiltered');

    # Non-vacuity: three tasks really were walked, so "once" is a dedup result
    # and not an artefact of the aggregator never reaching them.
    my (undef, $out) = run_child(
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
# A shim can force the gate to block on an undeterminable set by forcing that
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
        write_file("$child/$name", "# child\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
                . "## Status\n**Status**: Finished\n");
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

# Task 306: the v2.0 names alone keep control's allowlist non-empty, so an
# unreadable v2.1 set must be refused as such, not as an invalid --current-phase.
subtest 'Task 306: control refuses an unreadable phase set' => sub {
    my ($root) = make_tree(num => 1, type => 'bugfix', slug => 'thing');
    my ($status, undef, $err) = run_child(
        cwd      => $root,
        argv     => ["$HELPERS/workflow-manager", 'control',
                     '--current-phase=f-implementation-exec', '--task-num=1'],
        perl5lib => make_shim('CWF::WorkflowFiles::V21::phase_set'),
        perl5opt => '-MCWFTestShim::Undeterminable',
    );
    is($status, 1, 'exit 1');
    like($err, qr/cannot list the phases \(the phase set of task type '\w+' cannot be read\)/,
         'naming the unreadable set');
    unlike($err, qr/invalid --current-phase/, 'not reported as a bad flag value');
};

done_testing();
