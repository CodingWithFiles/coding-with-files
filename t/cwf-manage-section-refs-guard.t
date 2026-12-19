#!/usr/bin/env perl
#
# cwf-manage-section-refs-guard.t - the integrity gate must not EXECUTE the
# artefact it gates.
#
# CWF::Validate::SectionRefs is the only validator that runs a tracked artefact
# (cwf-markdown-reader) to do its work. cmd_validate therefore runs it only
# when the reader is affirmatively verified: recorded in script-hashes.json AND
# not named by any SECURITY violation. This test pins that cross-module
# contract, which is otherwise silent by construction - if the guard stops
# matching, SectionRefs runs against a tampered reader and nothing in the
# output says the gate changed behaviour.
#
# The reader planted in each fixture TOUCHES A MARKER FILE when spawned, so
# "was it executed?" is observed directly rather than inferred.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();
use Cwd ();
use POSIX ();
use Digest::SHA qw(sha256_hex);   # core, and the idiom six sibling tests use
CWFTest::Fixtures::tap_utf8();

my $REPO    = File::Spec->rel2abs("$FindBin::Bin/..");
my $MANAGE  = "$REPO/.cwf/scripts/cwf-manage";
my $READER  = '.cwf/scripts/command-helpers/cwf-markdown-reader';

plan skip_all => "cwf-manage not executable at $MANAGE" unless -x $MANAGE;

sub _write {
    my ($abs, $content, $mode) = @_;
    my ($dir) = $abs =~ m{^(.*)/[^/]+$};
    make_path($dir) if $dir && !-d $dir;
    CWFTest::Fixtures::write_file($abs, $content);
    chmod $mode, $abs if defined $mode;
}

# A fixture repo whose reader announces every spawn by creating $marker.
# $manifest is the literal script-hashes.json body, or undef to omit the file.
sub fixture {
    my ($manifest) = @_;
    my $root = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $root) == 0 or die 'git init failed';

    my $marker = "$root/reader-was-spawned";
    _write("$root/$READER",
        # The marker's path arrives by FindBin (the stub sits four levels under
        # $root), never in the stub's text.
        "#!/usr/bin/env perl\nuse FindBin;\n"
      . "open my \$m, '>', \"\$FindBin::Bin/../../../reader-was-spawned\"; close \$m;\n"
      . "print '[]';\nexit 1;\n",
        0755);
    _write("$root/.cwf/docs/target.md", "# T\n\n## Real\n");
    _write("$root/.cwf/docs/cite.md",   "See `.cwf/docs/target.md` \x{a7} \"Real\".\n");
    _write("$root/.cwf/security/script-hashes.json", $manifest) if defined $manifest;

    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';
    return ($root, $marker);
}

# Run `cwf-manage validate` with the fixture as cwd (find_git_root shells out
# to git rev-parse, which honours cwd).
#
# List form, never a shell string: paths here come from File::Temp
# and FindBin, and single-quoting a path into a shell command survives every
# metacharacter except a literal ' - which a CI workspace named from a branch
# or a ticket title can easily contain. This is also a test whose whole subject
# is a module that refuses bare command names for exactly this class of reason.
#
# Returns (output, exit code), stderr merged into the output. A minimal fixture legitimately fails the other
# nine validators, so callers assert on the parts they own.
sub run_validate {
    my ($root) = @_;
    my ($status, $out) = CWFTest::Fixtures::run_cmd(
        { chdir => $root, stderr => 'merge' }, $MANAGE, 'validate');
    return ($out, $status);
}

# Bytes: the manifest records a sha256 over the file's octets.
sub sha_of { return sha256_hex(CWFTest::Fixtures::must_read_bytes($_[0])) }

sub manifest_with {
    my ($sha) = @_;
    return qq({\n  "files" : {\n    "cwf-markdown-reader" : {\n      "path" : "$READER",\n      "sha256" : "$sha"\n    }\n  }\n});
}

#==============================================================================
# TC-1: recorded and unflagged -> the checker runs
#==============================================================================
subtest 'TC-1: a verified reader IS spawned' => sub {
    my ($root, $marker) = fixture(undef);
    # Record the fixture's own reader so no SECURITY violation names it.
    _write("$root/.cwf/security/script-hashes.json",
        manifest_with(sha_of("$root/$READER")));
    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';

    my ($out, $status) = run_validate($root);
    ok(-e $marker, 'reader was spawned when verified');
    unlike($out, qr/SECTION_REFS SKIPPED/, 'no skip announced');
};

#==============================================================================
# TC-2: sha mismatch -> reported, skipped, and NEVER spawned
#==============================================================================
subtest 'TC-2: a tampered reader is not spawned' => sub {
    my ($root, $marker) = fixture(manifest_with('0' x 64));
    my ($out, $status) = run_validate($root);
    ok(!-e $marker, 'the gate did not execute the artefact it gates');
    like($out, qr/SECTION_REFS SKIPPED/, 'the skip is stated, not silent');
    like($out, qr/UNCHECKED/,            'and says citations are unchecked');
};

#==============================================================================
# TC-3: no manifest ENTRY for the reader -> fail closed
#
# The fail-open the robustness review found: under a "no violation names the
# reader" test this passes, because an unrecorded file produces no violation at
# all. An attacker replacing the reader has every reason to also drop its
# manifest entry, and that must tighten the guard, not disable it.
#==============================================================================
subtest 'TC-3: an unrecorded reader is not spawned' => sub {
    my ($root, $marker) = fixture(qq({\n  "files" : {}\n}));
    my ($out, $status) = run_validate($root);
    ok(!-e $marker, 'absence of a recorded hash is not permission to execute');
    like($out, qr/SECTION_REFS SKIPPED/, 'the skip is stated');
    like($out, qr/no verified entry/,    'and names the real cause');

    # An unrecorded file is invisible to the allowlist-based Security check, so
    # this is the ONE skip shape that produces no SECURITY violation of its own.
    # Without the skip being pushed as a violation, this run would print both
    # "SECTION_REFS SKIPPED" and "validate: OK", and every machine consumer -
    # hook, CI, wrapper - would see green over a check that did not run.
    isnt($status, 0, 'the skip reaches the EXIT CODE, not just the log');
    unlike($out, qr/validate: OK/, 'and never reports OK alongside a skip');
};

#==============================================================================
# TC-6: an entry nested deeper than Security iterates is NOT "recorded"
#
# The guard asks _manifest_records whether the reader was hash-checked. If that
# answer came from a private walk of the JSON, it could disagree with
# CWF::Validate::Security about manifest shape - and the disagreement is
# exploitable one way round: an entry Security never reaches is never checked,
# so nothing reports it, while a deeper walk would call it "recorded" and
# authorise executing an unverified artefact.
#==============================================================================
subtest 'TC-6: a too-deeply-nested entry does not count as verified' => sub {
    my ($root, $marker) = fixture(undef);
    my $sha = sha_of("$root/$READER");
    # Correct sha, correct path - but one level deeper than Security's walk.
    _write("$root/.cwf/security/script-hashes.json",
        qq({\n  "files" : {\n    "group" : {\n      "cwf-markdown-reader" : {\n)
      . qq(        "path" : "$READER",\n        "sha256" : "$sha"\n)
      . qq(      }\n    }\n  }\n}\n));
    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';

    my ($out, $status) = run_validate($root);
    ok(!-e $marker, 'unreachable-to-Security is not verified, so not spawned');
    like($out, qr/SECTION_REFS SKIPPED/, 'the skip is stated');
};

#==============================================================================
# TC-4: manifest missing entirely -> fail closed
#
# Security returns a single violation naming the MANIFEST, never the reader.
#==============================================================================
subtest 'TC-4: a missing manifest is not permission to execute' => sub {
    my ($root, $marker) = fixture(undef);
    my ($out, $status) = run_validate($root);
    ok(!-e $marker, 'reader not spawned when integrity cannot be established');
    like($out, qr/SECTION_REFS SKIPPED/, 'the skip is stated');
};

#==============================================================================
# TC-5: unparseable manifest -> fail closed
#==============================================================================
subtest 'TC-5: an unparseable manifest is not permission to execute' => sub {
    my ($root, $marker) = fixture("{ this is not json\n");
    my ($out, $status) = run_validate($root);
    ok(!-e $marker, 'reader not spawned when the manifest cannot be parsed');
    like($out, qr/SECTION_REFS SKIPPED/, 'the skip is stated');
};

#==============================================================================
# TC-30b (Task 285): the FR15 line, verbatim, and not a violation. Hosted here
# because this is the file with a temp-repo `cwf-manage validate` harness.
#==============================================================================
subtest 'TC-30b: validate reports tasks with no recorded phase set' => sub {
    my ($root) = fixture(undef);
    _write("$root/.cwf/security/script-hashes.json", manifest_with(sha_of("$root/$READER")));
    my @chore = qw(a-task-plan.md b-requirements-plan.md d-implementation-plan.md
                   e-testing-plan.md f-implementation-exec.md g-testing-exec.md
                   j-retrospective.md);
    for my $n (1, 2) {
        for my $f (@chore) {
            _write("$root/implementation-guide/$n-chore-t$n/$f",
                   "# x\n\n## Task Reference\n- **Template Version**: 2.1\n\n"
                 . "## Status\n**Status**: Finished\n");
        }
    }
    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';

    my ($out, $status) = run_validate($root);
    my $line = '[CWF] validate: WORKFLOW - 2 task(s) have no recorded phase set '
             . '(reported, not a violation); run .cwf/scripts/migrations/record-phase-sets '
             . "if you wish to backfill each task's recorded phase set";
    my @hits = grep { $_ eq $line } split /\n/, $out;
    is(scalar @hits, 1, 'the owner\'s line, verbatim, once');

    for my $n (1, 2) {
        my $p = "$root/implementation-guide/$n-chore-t$n/a-task-plan.md";
        # Both halves of the record (Task 286): the type header and the Phase Set.
        _write($p, "# x\n**Task**: $n (chore)\n\n## Task Reference\n- **Template Version**: 2.1\n"
                 . '- **Phase Set**: ' . join(', ', @chore) . "\n\n"
                 . "## Status\n**Status**: Finished\n");
    }
    my ($out2, $status2) = run_validate($root);
    unlike($out2, qr/no recorded phase set/, 'all recorded: no line');
    is($status2, $status, 'the exit status does not depend on it (not a violation)');
    is(($out2 =~ /validate: OK/ ? 1 : 0), ($out =~ /validate: OK/ ? 1 : 0),
       'nor does the OK verdict');
};

#==============================================================================
# FR4c (Task 327): the cutover keys are dead; a config still setting them
# validates, and no gate note is printed.
#==============================================================================
subtest 'FR4c: retired cutover keys still validate' => sub {
    my ($root) = fixture(undef);
    _write("$root/.cwf/security/script-hashes.json", manifest_with(sha_of("$root/$READER")));
    _write("$root/implementation-guide/cwf-project.json",
           q({"workflow":{"closure":{"preserve-cutover-task":30,"round-binding-cutover-task":30}}}));
    _write("$root/implementation-guide/40-chore-t40/a-task-plan.md", "# x\n\n## Status\n**Status**: Finished\n");
    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';
    my ($out) = run_validate($root);
    like($out, qr/validate: OK|\d+ violation\(s\) found/, 'validate completes') or diag $out;
    unlike($out, qr/gate is OFF|cutover/, 'no gate note');
    like($out, qr/sets 'workflow\.closure', which CwF no longer reads \(reported, not a violation\)/,
         'the block is reported as retired (Task 328)') or diag $out;
    my ($verdict) = $out =~ /(validate: OK|\d+ violation\(s\) found)/;
    _write("$root/implementation-guide/cwf-project.json", q({"workflow":{}}));
    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add failed';
    my ($out2) = run_validate($root);
    my ($verdict2) = $out2 =~ /(validate: OK|\d+ violation\(s\) found)/;
    is($verdict, $verdict2, 'the verdict is the same as without the block (Task 328)');
};

done_testing();
