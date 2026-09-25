#!/usr/bin/env perl
#
# template-copier-standing-requirements.t - Integration tests for the
# standing-requirements pre-flight and splice in template-copier-v2.1
# (CWF Task 260), and the hours-based estimate blocks a new task gets from the
# pool (Task 280, TC-N).
#
# Runs the helper as a subprocess (fork + exec, per
# t/template-copier-baseline-default.t) against a SYNTHETIC git repo built in a
# tempdir, so the convention and the b-template can both be mutated. The helper
# resolves both from find_git_root(), so the synthetic repo controls both sides.
#
# They drive the live copier, template-copier-v2.1, which carries its own
# discover_templates/substitute_variables/copy_templates: that is where the
# splice lives. (The dead CWF::TemplateCopier::Core copy and its test were
# removed in Task 282.)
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
# List form, not a single string: the string form invokes a shell. Harmless with
# a literal constant, but the shape is the one to keep out of the tree.
plan skip_all => 'no git' unless run_quiet('git', '--version');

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

my $CONVENTION = '.cwf/docs/conventions/standing-requirements.md';
my $B_TEMPLATE = '.cwf/templates/pool/b-requirements-plan.md.template';

# A synthetic repo carrying a copy of the live .cwf tree, so a test can break
# one file without touching the working repo.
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

sub spew {
    my ($path, $text) = @_;
    open my $fh, '>:encoding(UTF-8)', $path or die "open $path: $!";
    print { $fh } $text;
    close $fh or die "close $path: $!";
    return;
}

# Set by TC-M to run the copier without the ambient -CDSLA layers.
our $NO_PERL5OPT = 0;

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
            delete $ENV{PERL5OPT} if $NO_PERL5OPT;
            exec($HELPER, @args) or POSIX::_exit(127);
        }
        waitpid($pid, 0);
        $rc = $? >> 8;
    }
    chdir $orig;
    return (slurp($out_f) // '', slurp($err_f) // '', $rc);
}

# Create a bugfix task in $repo and return (dest, stderr, rc).
sub create_task {
    my ($repo, %opt) = @_;
    my $type = $opt{type} // 'feature';
    # Element-shaped (Task 282): the copier refuses any other basename.
    my $dest = "$repo/999-$type-standing-requirements-fixture";
    my ($out, $err, $rc) = run_helper(
        $repo,
        "--task-type=$type",
        '--task-num=999',
        '--description=standing requirements fixture',
        "--destination=$dest",
        # The synthetic repo has no commit, so HEAD does not resolve. The
        # baseline is irrelevant to the splice; supply one so the run reaches it.
        '--baseline-commit=' . ('0' x 40),
    );
    return ($dest, $err, $rc);
}

# The section, extracted the same way the helper extracts it. Title and level
# default to the standing-requirements section; TC-N reads others.
sub section_of {
    my ($path, $title, $level) = @_;
    $title //= 'Standing Requirements';
    $level //= 2;
    my $reader = File::Spec->catfile(
        $REPO, '.cwf', 'scripts', 'command-helpers', 'cwf-markdown-reader');
    open my $fh, '-|', $reader, 'section', '--exact', '--level', $level,
        '-n', '1', '--no-line-numbers', '--', $title, $path
        or return undef;
    binmode $fh, ':encoding(UTF-8)';
    my $t = do { local $/; <$fh> };
    close $fh;
    return $t;
}

plan tests => 14;

# Task 280 (TC-1, FR1/FR2). This file already copies the real pool through the
# production copier, which is what a new task's a- and j- files come from.
subtest 'TC-N: a new task estimates and reports in active hours, not days' => sub {
    plan tests => 9;
    my $repo = make_repo();
    my ($dest, $err, $rc) = create_task($repo, type => 'feature');
    is($rc, 0, 'task created') or diag $err;

    my $est = section_of("$dest/a-task-plan.md", 'Original Estimate') // '';
    like($est, qr/active hours/, 'a-: names active hours');
    like($est, qr/a Planning: X h .*j Retrospective: X h/s, 'a-: per-phase hours list a to j');
    like($est, qr/\*\*Total\*\*: X h/, 'a-: a total');
    unlike($est, qr/\bdays?\b/, 'a-: no days');

    my $j = "$dest/j-retrospective.md";
    my $te = section_of($j, 'Time and Effort', 3) // '';
    like($te, qr/^Measured by: `cwf-active-hours <num>`/m, 'j-: Measured by line');
    like($te, qr/^\| Phase \| Estimated \(h\) \| Actual \(h\) \| Variance \|$/m, 'j-: the hours table');
    like($te, qr/^\| Unattributed \|.*^\| Total \|/ms, 'j-: Unattributed and Total rows');
    unlike((section_of($j, 'Executive Summary') // '') . $te, qr/\bdays?\b/,
           'j-: no days in the Executive Summary or Time and Effort');
};

# The half of the encoding finding that TC-L alone does not answer. TC-L passes
# under the session's PERL5OPT=-CDSLA, which supplies default layers and hides a
# missing declaration. This runs the copier with PERL5OPT deleted from the child's
# environment — the plain-shell / installed-project case — where an undeclared
# handle reads and writes raw bytes and the em-dash corrupts silently. If it
# corrupted, plan-mechanical-check (which decodes both sides) would report a
# standing-requirements deviation on that task forever.
subtest 'TC-M: the splice survives with PERL5OPT unset' => sub {
    plan tests => 3;
    my $repo = make_repo();

    local $NO_PERL5OPT = 1;
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0 without PERL5OPT');
    unlike($err, qr/Wide character/, 'and emits no wide-character warning');

    open my $fh, '<:encoding(UTF-8)', "$dest/b-requirements-plan.md" or die $!;
    my $decoded = do { local $/; <$fh> };
    close $fh;
    like($decoded, qr/\*\*R1 \x{2014} Correct\*\*/,
         'the em-dash is still one character, so the declared layers did the work');
};

# The spliced block is non-ASCII by construction (`**R1 — Correct**`, U+2014), and
# md_section returns a decoded CHARACTER string while the copier reads and writes
# the template. TC-A's byte comparison would pass on a mojibake round trip if both
# sides were mangled identically, so pin the codepoint itself.
subtest 'TC-L: the em-dash round-trips as one character, not mojibake' => sub {
    plan tests => 3;
    my $repo = make_repo();
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0');

    open my $fh, '<:encoding(UTF-8)', "$dest/b-requirements-plan.md" or die $!;
    my $decoded = do { local $/; <$fh> };
    close $fh;
    like($decoded, qr/\*\*R1 \x{2014} Correct\*\*/,
         'R1 carries a real U+2014, decoded from the file');
    unlike($decoded, qr/\x{c3}\x{a2}|\x{e2}\x{80}\x{94}/,
           'and no latin-1-upgraded double encoding survived the splice');
};

# Regression, found by the exec-phase security review. The pre-flight tolerates
# 'empty' on the TEMPLATE side by design — the anchor's placeholder body is about
# to be discarded — but md_section used to return undef line numbers with it. The
# undef range then reached splice_standing_requirements, which dies INSIDE the
# copy loop: by then the destination directory exists and a-task-plan.md (which
# sorts first) has been written. That is exactly the half-created task the
# pre-flight ordering exists to prevent. Reachable by an ordinary doc edit: the
# anchor comment says "do not delete this section" and says nothing about not
# trimming its placeholder body.
subtest 'TC-K: a gutted anchor body still splices, and never half-creates a task'
    => sub {
    plan tests => 3;
    my $repo = make_repo();
    my $tpl = slurp("$repo/$B_TEMPLATE");
    # Heading kept, placeholder comment removed: the 'empty' template case.
    $tpl =~ s/^## Standing Requirements\n<!--.*?-->\n/## Standing Requirements\n/ms
        or die 'fixture: anchor body not found';
    spew("$repo/$B_TEMPLATE", $tpl);

    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'creation succeeds — a gutted anchor body is not an abort');
    is(section_of("$dest/b-requirements-plan.md"), section_of("$repo/$CONVENTION"),
       'and the convention section is spliced over the bare heading');
    unlike($err, qr/uninitialized/i, 'no uninitialized-value warning from the range');
};

subtest 'TC-A: anchor present -> spliced text is byte-identical to the convention'
    => sub {
    plan tests => 4;
    my $repo = make_repo();
    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0');

    my $b = "$dest/b-requirements-plan.md";
    ok(-f $b, 'b-requirements-plan.md was written');

    is(section_of($b), section_of("$repo/$CONVENTION"),
       'the spliced section is byte-identical to the convention section');

    my $content = slurp($b) // '';
    unlike($content, qr/ANCHOR/,
           'the anchor placeholder body is gone, replaced wholesale');
};

subtest 'TC-B: anchor absent from the template -> aborts, and no task exists'
    => sub {
    plan tests => 3;
    my $repo = make_repo();
    my $tpl = slurp("$repo/$B_TEMPLATE");
    $tpl =~ s/^## Standing Requirements\n/## Something Else\n/m
        or die 'fixture: anchor heading not found';
    spew("$repo/$B_TEMPLATE", $tpl);

    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'helper fails');
    like($err, qr/\Qb-requirements-plan.md.template\E/,
         'the error names the file to fix');
    # The whole point of the pre-flight ordering: b- sorts after a-, so an abort
    # raised inside the copy loop would leave a partial task directory behind.
    ok(!-d $dest, 'no task directory was created');
};

subtest 'TC-C: convention missing its section -> aborts, and no task exists' => sub {
    plan tests => 3;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    $conv =~ s/^## Standing Requirements\n/## Renamed\n/m
        or die 'fixture: convention heading not found';
    spew("$repo/$CONVENTION", $conv);

    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'helper fails');
    like($err, qr/\Qstanding-requirements.md\E/, 'the error names the convention');
    ok(!-d $dest, 'no task directory was created');
};

subtest 'TC-D: convention unreadable -> readfail aborts, and no task exists' => sub {
    plan tests => 3;
    my $repo = make_repo();
    unlink "$repo/$CONVENTION" or die "unlink: $!";

    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'helper fails');
    like($err, qr/\Qstanding-requirements.md\E/, 'the error names the convention');
    ok(!-d $dest, 'no task directory was created');
};

subtest 'TC-E: convention section empty -> aborts, and no task exists' => sub {
    plan tests => 3;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    # Heading present, body gutted: the section is followed immediately by the
    # end of file, so there is nothing to splice.
    $conv =~ s/^## Standing Requirements\n.*\z/## Standing Requirements\n/ms
        or die 'fixture: convention heading not found';
    spew("$repo/$CONVENTION", $conv);

    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'helper fails');
    like($err, qr/empty/i, 'the error says the section is empty');
    ok(!-d $dest, 'no task directory was created');
};

subtest 'TC-F: two duplicate level-2 headings in the convention -> multiple' => sub {
    plan tests => 3;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    spew("$repo/$CONVENTION",
         $conv . "\n## Standing Requirements\n\nA second, contradictory copy.\n");

    my ($dest, $err, $rc) = create_task($repo);
    isnt($rc, 0, 'helper fails');
    like($err, qr/more than one/i,
         'the error says the section has no well-defined value');
    ok(!-d $dest, 'no task directory was created');
};

# Distinct from TC-F: this exercises the --exact --level 2 bound, not the -n 2
# probe. Without either bound the reader's default substring/any-level match
# would extract a doubled block at exit 0, with no abort at all.
subtest 'TC-G: near-miss headings do not match -> --exact and --level 2 hold' => sub {
    plan tests => 2;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    spew("$repo/$CONVENTION",
         $conv . "\n## Standing Requirements Appendix\n\nnot the section\n"
               . "\n### Standing Requirements\n\nnor this one\n");

    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper still exits 0 — neither heading is a candidate');
    is(section_of("$dest/b-requirements-plan.md"), section_of("$repo/$CONVENTION"),
       'and the spliced section is still the real one');
};

# The splice runs AFTER substitute_variables, so {{-shaped text in the
# convention must reach the b-file unsubstituted. If it did not, the check in
# plan-mechanical-check — a comparison of exactly these two — would report a
# finding on every task, forever.
subtest 'TC-H: {{-shaped text in the convention survives unsubstituted' => sub {
    plan tests => 2;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    $conv =~ s/^(\*\*R4 — Efficient\*\*)/Literal: {{taskNum}} and {{description}}.\n$1/m
        or die 'fixture: R4 line not found';
    spew("$repo/$CONVENTION", $conv);

    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0');
    my $spliced = section_of("$dest/b-requirements-plan.md") // '';
    like($spliced, qr/\QLiteral: {{taskNum}} and {{description}}.\E/,
         'the braces reach the b-file verbatim, not substituted');
};

# The set comes from the per-type symlink directory, so a project that removed
# a symlink, or a user-defined type, must not have ALL task creation aborted by
# a check about a file it does not use.
subtest 'TC-I: a template set with no b-template -> the pre-flight is a no-op' => sub {
    plan tests => 3;
    my $repo = make_repo();
    # Break the convention beyond repair AND remove the type's b- symlink: if
    # the pre-flight were unconditional, the first would abort creation.
    unlink "$repo/$CONVENTION" or die "unlink: $!";
    my $link = "$repo/.cwf/templates/feature/b-requirements-plan.md.template";
    unlink $link or die "unlink $link: $!";

    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0 despite an unreadable convention');
    ok(-f "$dest/a-task-plan.md", 'the task was created');
    ok(!-f "$dest/b-requirements-plan.md", 'and it has no b- file');
};

# The splice range comes from the reader, which is fence-aware
# (cwf-markdown-reader lists headings through CWF::MarkdownParser). A '## '-looking line
# inside a fenced block in a NEIGHBOURING section must not be read as a heading
# and truncate or extend the range — the boundary case that motivated using the
# reader rather than scanning /^## /.
subtest 'TC-J: a fenced ## line in a sibling section does not move the range' => sub {
    plan tests => 2;
    my $repo = make_repo();
    my $conv = slurp("$repo/$CONVENTION");
    spew("$repo/$CONVENTION",
         $conv . "\n## Sibling\n\n```\n## Standing Requirements\nnot a heading\n```\n");

    my ($dest, $err, $rc) = create_task($repo);
    is($rc, 0, 'helper exits 0 — the fenced line is not a second candidate');
    my $spliced = section_of("$dest/b-requirements-plan.md") // '';
    unlike($spliced, qr/not a heading/,
           'and the fenced sibling content is not swept into the spliced range');
};
