#!/usr/bin/env perl
#
# gitattributes-entry.t — the `gitattributes-entries` artefact.
#
# Two assertions, and both are shaped to defeat a checkbox that would pass
# unconditionally:
#
#   - the EFFECTIVE attribute, via `git check-attr`, not the surviving text. A
#     check reading "the host's `*.md -text` line is still present" passes
#     against a no-op, a correct entry and a wrong one alike, because
#     apply_line_additive never removes a line;
#   - NO ENTRY on a rejected base-path, not a repaired one. In .gitattributes a
#     leading `/` anchors at the repo root, so an interpolated empty base-path
#     yields `/** text=auto eol=lf` and matches every file in the host repository.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use CWF::IO ();
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-apply-artefacts";
my $SOURCE = "$FindBin::Bin/..";

sub run_in {
    my ($cwd, @cmd) = @_;
    my ($rc, $out) = CWFTest::Fixtures::run_cmd({ chdir => $cwd, stderr => 'merge' }, @cmd);
    return ($rc, $out);
}

sub write_file {
    my ($p, $c) = @_;
    CWFTest::Fixtures::write_file($p, $c);
}

# A throwaway host repo whose .gitattributes ALREADY carries a rule that
# conflicts with ours, so "the entry wins" is a real question.
sub host_repo {
    my ($base_path) = @_;
    my $repo = tempdir(CLEANUP => 1);
    mkdir "$repo/implementation-guide";
    write_file("$repo/implementation-guide/cwf-project.json", <<"JSON");
{
  "project-name": "Test",
  "versioning": { "major_minor": "v1.0" },
  "directory-structure": { "base-path": "$base_path" }
}
JSON
    write_file("$repo/.gitattributes", "*.md -text\n");
    write_file("$repo/README.md", "seed\n");
    for my $args (['init', '-q'], ['add', '-A'],
                  ['-c', 'user.email=t\@example', '-c', 'user.name=T',
                   'commit', '-q', '-m', 'seed']) {
        my ($rc) = run_in($repo, 'git', @$args);
        return undef if $rc != 0;
    }
    return $repo;
}

subtest 'a valid base-path: the entry is written and it WINS' => sub {
    # The capability probe runs BEFORE the plan: Test::Builder croaks "You tried
    # to plan twice" once a plan is set, so `plan tests` then `plan skip_all`
    # makes the git-unavailable fallback a hard failure instead of a skip.
    my $repo = host_repo('implementation-guide') or plan skip_all => 'git unavailable';
    plan tests => 6;

    # Before: the host's rule governs, so markdown is -text.
    my ($rc0, $before) = run_in($repo, 'git', 'check-attr', 'text', 'eol',
                                '--', 'implementation-guide/x.md');
    is($rc0, 0, 'check-attr ran');
    like($before, qr/text: unset/, 'the host rule governs beforehand');

    local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
    my ($rc, $out) = run_in($repo, $HELPER, $repo, $SOURCE);
    is($rc, 0, 'apply succeeded') or diag $out;

    my $ga = CWFTest::Fixtures::must_read_text("$repo/.gitattributes");
    like($ga, qr{^\Qimplementation-guide/** text=auto eol=lf\E$}m,
         'the entry names <base-path>/** and nothing else');

    # The EFFECTIVE attribute. .gitattributes is last-match-wins and our line is
    # both more specific and appended later, so it beats the host's `*.md`.
    my (undef, $after) = run_in($repo, 'git', 'check-attr', 'text', 'eol',
                                '--', 'implementation-guide/x.md');
    # `text=auto`, so check-attr reports the VALUE `auto`, not `set`. `eol: lf`
    # is the guarantee FR4a actually asks for, and it is asserted separately —
    # a check on `text` alone would pass against an entry that normalised the
    # index but left the working tree to core.autocrlf.
    like($after, qr/text: auto/, 'the CwF entry wins over the conflicting host rule');
    like($after, qr/eol: lf/,    'and pins the working-tree line ending to LF');
};

subtest 'a valid base-path leaves the host rule governing everything else' => sub {
    my $repo = host_repo('implementation-guide') or plan skip_all => 'git unavailable';
    plan tests => 1;

    local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
    run_in($repo, $HELPER, $repo, $SOURCE);

    # Not inserting a repo-root `*` rule costs nothing precisely because the two
    # coexist rather than compete: ours is more specific, so outside the
    # task-doc tree the host's rule still governs.
    my (undef, $out) = run_in($repo, 'git', 'check-attr', 'text', '--', 'docs/other.md');
    like($out, qr/text: unset/, 'outside <base-path>, the host rule still governs');
};

for my $bad ('..', '/abs/path', '.cwf', 'has space', 'trailing/') {
    subtest "a rejected base-path ('$bad') writes NO entry" => sub {
        my $repo = host_repo($bad) or plan skip_all => 'git unavailable';
        plan tests => 3;

        local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
        my ($rc, $out) = run_in($repo, $HELPER, $repo, $SOURCE);

        # The exit code is the first assertion, not an afterthought. Both
        # `unlike`s below are satisfied by an ABSENT entry -- which is equally
        # what an exec failure, a rejected git root, or a crash before the
        # artefact loop produces. Without this, "declined the base-path" and
        # "never got there" are the same passing test.
        #
        # 0, specifically: rejecting the base-path DROPS the gitattributes row
        # and the rest of the apply still succeeds. A non-zero exit here would
        # mean the helper had failed outright, which is a different bug.
        is($rc, 0, 'the apply ran to completion and merely dropped the row')
            or diag $out;

        my $ga = CWFTest::Fixtures::must_read_text("$repo/.gitattributes");

        # No entry beats a wrong entry in a file git reads as control.
        unlike($ga, qr{text=auto eol=lf}, 'no CwF entry was written');
        # Specifically NOT the repo-root-anchored form.
        unlike($ga, qr{^/\*\* }m, 'and certainly not a repo-root /** rule');
    };
}

# --- Task 310: base-path absent or unusable gets the default entry ---------

# A host repo whose cwf-project.json is $config (a hashref written as JSON, or a
# string written as raw bytes), or has none when $config is undef.
sub host_repo_raw {
    my ($config) = @_;
    my $repo = tempdir(CLEANUP => 1);
    mkdir "$repo/implementation-guide";
    my $path = "$repo/implementation-guide/cwf-project.json";
    if (ref $config) { CWF::IO::write_json($path, $config, mode => 0600) }
    elsif (defined $config) { CWFTest::Fixtures::write_file_bytes($path, $config) }
    write_file("$repo/.gitattributes", "*.md -text\n");
    my ($rc) = run_in($repo, 'git', 'init', '-q');
    return $rc == 0 ? $repo : undef;
}

sub template_with {
    my (%extra) = @_;
    my $cfg = CWFTest::Fixtures::must_read_json("$SOURCE/.cwf/templates/cwf-project.json.template");
    $cfg->{$_} = $extra{$_} for keys %extra;
    return $cfg;
}

my $DEFAULT_LINE = 'implementation-guide/** text=auto eol=lf';
my $WARN_RE = qr/cannot use cwf-project\.json/;

# Runs the helper on $repo (from $cwd, default the repo) and returns
# ($rc, $stderr+stdout, $gitattributes).
sub apply_in {
    my ($repo, $cwd) = @_;
    local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
    my ($rc, $out) = run_in($cwd // $repo, $HELPER, $repo, $SOURCE);
    return ($rc, $out, CWFTest::Fixtures::must_read_text("$repo/.gitattributes"));
}

subtest 'TC-G1: the template config gets the default entry, silently' => sub {
    my $repo = host_repo_raw(template_with()) or plan skip_all => 'git unavailable';
    my ($rc, $out, $ga) = apply_in($repo);
    is($rc, 0, 'exit 0') or diag $out;
    my @hits = grep { $_ eq $DEFAULT_LINE } split /\n/, $ga;
    is(scalar @hits, 1, 'exactly one default entry');
    unlike($out, $WARN_RE, 'no warning');
};

subtest 'TC-G2: a custom base-path is used, not the default' => sub {
    my $repo = host_repo_raw(template_with('directory-structure' => { 'base-path' => 'tasks' }))
        or plan skip_all => 'git unavailable';
    my ($rc, $out, $ga) = apply_in($repo);
    is($rc, 0, 'exit 0') or diag $out;
    like($ga, qr{^\Qtasks/** text=auto eol=lf\E$}m, 'tasks entry written');
    unlike($ga, qr{^\Q$DEFAULT_LINE\E$}m, 'no default entry');
};

subtest 'TC-G3: no cwf-project.json gets the default entry, silently' => sub {
    my $repo = host_repo_raw(undef) or plan skip_all => 'git unavailable';
    my ($rc, $out, $ga) = apply_in($repo);
    is($rc, 0, 'exit 0') or diag $out;
    like($ga, qr{^\Q$DEFAULT_LINE\E$}m, 'default entry written');
    unlike($out, $WARN_RE, 'no warning for an absent config');
};

my @shape_cases = (
    [ template_with('directory-structure' => { 'base-path' => ['x'] }), 'base-path is not a string' ],
    [ template_with('directory-structure' => 'x'), 'directory-structure is not an object' ],
    [ '[]',   'not an object' ],
    [ 'null', 'not an object' ],
    [ "{\"a\": \"\e[31m\x07\"", 'invalid-json' ],
);
for my $c (@shape_cases) {
    my ($config, $token) = @$c;
    subtest "TC-G4: an unusable config warns '$token' and writes the default" => sub {
        my $repo = host_repo_raw($config) or plan skip_all => 'git unavailable';
        my ($rc, $out, $ga) = apply_in($repo);
        is($rc, 0, 'exit 0') or diag $out;
        like($ga, qr{^\Q$DEFAULT_LINE\E$}m, 'default entry written');
        like($out, qr/cannot use cwf-project\.json \(\Q$token\E\); writing the implementation-guide entry/,
             'warning carries the fixed token');
        unlike($out, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches the output');
    };
}

subtest 'TC-G5: a rejected value with a newline writes no entry, one clean line' => sub {
    my $repo = host_repo_raw(template_with('directory-structure' => { 'base-path' => "a\nb" }))
        or plan skip_all => 'git unavailable';
    my ($rc, $out, $ga) = apply_in($repo);
    is($rc, 0, 'exit 0') or diag $out;
    unlike($ga, qr{text=auto eol=lf}, 'no entry written');
    my @warn = grep { /directory-structure\.base-path/ } split /\n/, $out;
    is(scalar @warn, 1, 'exactly one warning line');
    like($warn[0] // '', qr/'a\\x\{a\}b' contains disallowed characters/, 'value shown sanitised on one line');
    unlike($out, qr/^b'/m, 'no line starts with the value after its newline');
};

subtest 'TC-G6: the config is read from git_root, not the cwd' => sub {
    my $repo = host_repo_raw(template_with('directory-structure' => { 'base-path' => 'tasks' }))
        or plan skip_all => 'git unavailable';
    my $elsewhere = tempdir(CLEANUP => 1);
    my ($rc, $out, $ga) = apply_in($repo, $elsewhere);
    is($rc, 0, 'exit 0') or diag $out;
    like($ga, qr{^\Qtasks/** text=auto eol=lf\E$}m, "the host's base-path is used");
};

subtest 'TC-G7: the default matches CWF::ReportPreserve::_task_tree_name' => sub {
    my $repo = host_repo('') or plan skip_all => 'git unavailable';
    my ($rc, $out, $ga) = apply_in($repo);
    is($rc, 0, 'exit 0') or diag $out;
    my ($prefix) = $ga =~ m{^(\S+)/\*\* text=auto eol=lf$}m;
    require Cwd;
    require CWF::ReportPreserve;
    my $was = Cwd::getcwd();
    chdir $repo or die $!;
    my $tree = CWF::ReportPreserve::_task_tree_name('t');
    chdir $was or die $!;
    is($prefix, $tree, 'both defaults name the same tree');
};

done_testing();
