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
use Encode qw(encode);
use File::Temp qw(tempdir);
use FindBin;
use POSIX ();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-apply-artefacts";
my $SOURCE = "$FindBin::Bin/..";

sub run_in {
    my ($cwd, @cmd) = @_;
    pipe(my $r, my $w) or die "pipe: $!";
    my $pid = fork();
    die "fork: $!" unless defined $pid;
    unless ($pid) {
        close $r;
        open STDOUT, '>&', $w or POSIX::_exit(127);
        open STDERR, '>&', $w or POSIX::_exit(127);
        chdir $cwd or POSIX::_exit(127);
        exec { $cmd[0] } @cmd or POSIX::_exit(127);
    }
    close $w;
    my $out = do { local $/; <$r> };
    close $r;
    waitpid $pid, 0;
    return ($? >> 8, defined $out ? $out : '');
}

sub write_file {
    my ($p, $c) = @_;
    open my $fh, '>:raw', $p or die "$p: $!";
    print $fh encode('UTF-8', $c) or die "$p: $!";
    close $fh or die "$p: $!";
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

    open my $fh, '<:raw', "$repo/.gitattributes" or die $!;
    my $ga = do { local $/; <$fh> };
    close $fh;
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

        open my $fh, '<:raw', "$repo/.gitattributes" or die $!;
        my $ga = do { local $/; <$fh> };
        close $fh;

        # No entry beats a wrong entry in a file git reads as control.
        unlike($ga, qr{text=auto eol=lf}, 'no CwF entry was written');
        # Specifically NOT the repo-root-anchored form.
        unlike($ga, qr{^/\*\* }m, 'and certainly not a repo-root /** rule');
    };
}

done_testing();
