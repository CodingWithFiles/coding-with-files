#!/usr/bin/env perl
# TC-7 rounds, TC-8 read failures, TC-9 disposition precedence (D6).
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use File::Spec;
use CWF::IO qw(read_text write_bytes);
use CWF::TaskState qw(compose_round compose_resolutions finding_key round_record_read
                      code_review_disposition_set);
use T304 qw(scratch make_repo git run_script put commit_all report_text exec_wf_text);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $repo = make_repo(name => 'Fixture Person');
my $A = 'implementation-guide/280-bugfix-alpha';
my $B = 'implementation-guide/303-feature-beta';
my $k1 = 'aaaaaaaaaaaa-1000';
my $k2 = 'bbbbbbbbbbbb-2000';
my $k3 = 'cccccccccccc-3000';
my $k4 = 'dddddddddddd-4000';
my $findings = "1. **One.** a\n2. **Two.** b\n3. **Three.** c";

# Task A (E2, v2.1, no round records): two rounds, each with its wf block.
put("$repo", "$A/a-task-plan.md", "# A\n- **Template Version**: 2.1\n");
put("$repo", "$A/f-implementation-exec.md", exec_wf_text('2.1', $k1,
    Security => 'findings', Improvements => 'findings', Robustness => 'findings',
    Misalignment => 'no findings'));
my $r1 = "$A/changeset-reviews/implementation-exec/$k1";
put("$repo", "$r1/security.md", report_text(ar => "- 1 first: applied — x\n- 2 second: rejected — y",
                                            body => $findings, state => 'findings'));
put("$repo", "$r1/improvements.md", report_text(ar => 'Both handled.', body => "1. **One.** a",
                                                state => 'findings'));
write_bytes(File::Spec->catfile("$repo", "$r1/robustness.md"), "bad \xff\xfe utf-8\n", mode => 0600);
commit_all($repo, 'round 1', 1000);

put("$repo", "$A/f-implementation-exec.md", exec_wf_text('2.1', $k2,
    Security => 'findings', Misalignment => 'findings', Robustness => 'no findings'));
my $r2 = "$A/changeset-reviews/implementation-exec/$k2";
symlink 'elsewhere.md', File::Spec->catfile("$repo", "$r2/security.md") or do {
    File::Path::make_path(File::Spec->catdir("$repo", $r2));
    symlink 'elsewhere.md', File::Spec->catfile("$repo", "$r2/security.md") or die "symlink: $!";
};
put("$repo", "$r2/misalignment.md", report_text(body => "1. **One.** a", state => 'findings'));
put("$repo", "$r2/improvements.md", 'x' x (4 * 1024 * 1024 + 1));
commit_all($repo, 'round 2', 2000);

# Task B (E4, v2.2): a sealed round with resolutions and an owner waiver.
put("$repo", "$B/a-task-plan.md", "# B\n- **Template Version**: 2.2\n");
put("$repo", "$B/f-implementation-exec.md", exec_wf_text('2.2', undef));
my $r3 = "$B/changeset-reviews/implementation-exec/$k3";
my ($round) = compose_round(family => 'changeset', task => '303', letter => 'f', version => '2.2',
    lenses => [[security => 'findings'], [robustness => 'no findings']],
    start => 'a' x 40, end => 'b' x 40);
die 'compose_round failed' unless defined $round;
put("$repo", "$r3/round", $round);
my ($resol) = compose_resolutions(task => '303', letter => 'f', key => $k3,
    flags => [[security => finding_key('security-1'), 'applied'],
              [security => finding_key('security-9'), 'applied']]);
die 'compose_resolutions failed' unless defined $resol;
put("$repo", "$r3/resolutions", $resol);
put("$repo", "$r3/security.md", report_text(ar => '', body => "1. **One.** a\n2. **Two.** b",
                                            state => 'findings'));
my $r4 = "$B/changeset-reviews/implementation-exec/$k4";
File::Path::make_path(File::Spec->catdir("$repo", $r4));
symlink '../x', File::Spec->catfile("$repo", "$r4/round") or die "symlink: $!";
put("$repo", "$r4/security.md", report_text(body => "1. **One.** a", state => 'findings'));
my ($rec, $why) = round_record_read(File::Spec->catdir("$repo", $B), family => 'changeset',
                                     letter => 'f', key => $k3);
SKIP: {
    skip "fixture round unreadable ($why)", 1 unless $rec;
    code_review_disposition_set(File::Spec->catfile("$repo", "$B/f-implementation-exec.md"),
        kind => 'waived', round => $k3, round_digest => $rec->{digest}, reason => 'fixture waiver');
    pass 'owner waiver written';
}
commit_all($repo, 'task B', 3000);

# Task C: clean rounds, so each planted failure stays under the 10 % threshold.
my $C = 'implementation-guide/290-chore-gamma';
put("$repo", "$C/f-implementation-exec.md", exec_wf_text('2.1', undef, Security => 'findings'));
for my $i (1 .. 12) {
    my $k = sprintf('%012x-%d', $i, 5000 + $i);
    put("$repo", "$C/changeset-reviews/implementation-exec/$k/security.md",
        report_text(ar => '- 1 a: applied', body => "1. **One.** a", state => 'findings'));
}
commit_all($repo, 'task C', 5000);

my $out = scratch();
my ($code, $text) = run_script('extract-rounds', "--repo=$repo", "--out=$out");
is $code, 0, 'extract-rounds exits 0' or diag $text;

sub tsv {
    my ($name) = @_;
    my ($t) = read_text("$out/$name");
    my ($head, @rows) = split /\n/, $t // '';
    my @cols = split /\t/, $head // '';
    return [ map { my %h; @h{@cols} = split /\t/, $_, -1; \%h } @rows ];
}
my $rounds = tsv('rounds.tsv');
my $finds = tsv('findings.tsv');
my %err = map { my ($s, $c) = split /\t/; ($s => $c) } split /\n/, (read_text("$out/extract-rounds.errors.tsv"))[0];

subtest 'TC-7 rounds' => sub {
    is scalar(@$rounds), 16, 'every round: two in A, two in B, twelve in C';
    my %by = map { ($_->{run_key} => $_) } @$rounds;
    is_deeply [ @{ $by{$k1} }{qw(round_idx era lens_source round_limit)} ], [1, 'E2', 'wf-file', 'none'],
        'recordless round: index, era, wf-file states, no limit';
    is $by{$k1}{lens_states},
        'improvements=findings,misalignment=no_findings,robustness=findings,security=findings',
        'states from the wf file at the round commit';
    is $by{$k2}{round_idx}, 2, 'second round by epoch';
    is_deeply [ @{ $by{$k3} }{qw(lens_source round_limit format_version owner_record)} ],
        ['round-record', 3, '2.2', 'waived'], 'sealed round, v2.2 limit, owner record';
    is $err{"$r4/round"}, 'record-unreadable', 'unreadable record is an error';
    ok $by{$k4}, '... and its round is still emitted';
    ok !grep({ /absent/ } values %err), 'absent optional records are not errors';
};

subtest 'TC-8 read failures' => sub {
    is $err{"$r1/robustness.md"}, 'invalid-utf8';
    is $err{"$r2/security.md"}, 'symlink';
    is $err{"$r2/improvements.md"}, 'oversize';
};

subtest 'TC-9 disposition precedence' => sub {
    my %d = map { ("$_->{run_key}/$_->{lens}-$_->{finding}" => "$_->{disposition} $_->{disposition_source}") } @$finds;
    is $d{"$k3/security-1"}, 'applied resolutions', 'resolutions flag first';
    is $d{"$k1/security-1"}, 'applied author-response', 'surveyed line';
    is $d{"$k1/security-2"}, 'declined author-response', 'verdict word mapped';
    is $d{"$k1/security-3"}, 'pending author-response-judged', 'list without this finding is judged';
    is $d{"$k1/improvements-1"}, 'pending author-response-judged', 'prose-only response is judged';
    is $d{"$k3/security-2"}, 'waived owner-record', 'owner Waived record';
    is $d{"$k2/misalignment-1"}, 'unrecorded none', 'nothing recorded';
    is $err{"$r3/resolutions:security " . finding_key('security-9')}, 'orphan-flag', 'orphan flag';
};

subtest 'TC-12 report_commit' => sub {
    my %sha = map { my ($s, $m) = split / /, $_, 2; ($m => $s) } split /\n/, git("$repo", 'log', '--format=%H %s');
    my %by = map { ($_->{run_key} => $_) } @$rounds;
    is $by{$k1}{report_commit}, $sha{'round 1'}, 'first commit holding the run directory';
    is $by{$k2}{report_commit}, $sha{'round 2'};
    is $by{$k3}{report_commit}, $sha{'task B'};
    my ($head) = split /\n/, (read_text("$out/rounds.tsv"))[0];
    like $head, qr/\thas_round_record\treport_commit\z/, 'appended last, so earlier columns keep their place';
};

subtest 'TC-12 recorded rework classes' => sub {
    my $rrepo = make_repo(name => 'Fixture Person');
    my $k = 'eeeeeeeeeeee-6000';
    put("$rrepo", "implementation-guide/290-chore-gamma/changeset-reviews/implementation-exec/$k/security.md",
        report_text(ar => "Rework class: all new-code.\n\n- security-1: applied — x", body => "1. **One.** a",
                    state => 'findings'));
    for my $i (1 .. 12) {
        put("$rrepo", "implementation-guide/290-chore-gamma/changeset-reviews/implementation-exec/"
            . sprintf('%012x-%d', $i, 7000 + $i) . '/security.md',
            report_text(ar => '- 1 a: applied', body => "1. **One.** a", state => 'findings'));
    }
    commit_all($rrepo, 'rework', 6000);
    my $o = scratch();
    my ($c, $t) = run_script('survey-responses', "--repo=$rrepo", "--out=$o");
    is $c, 0, 'survey exits 0' or diag $t;
    my ($rw) = read_text("$o/rework-recorded.tsv");
    is $rw, "task\tphase\trun_key\tlens\tfinding\trework_class\n",
        'no surveyed shape in scope, so no pattern and no row';
    my ($e) = read_text("$o/survey-responses.errors.tsv");
    like $e, qr{^implementation-guide/290-chore-gamma/changeset-reviews/implementation-exec/$k/security\.md\trework-unparsed$}m,
        'a Rework class line no pattern parses goes to the errors file';
};

done_testing;
