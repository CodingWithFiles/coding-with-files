#!/usr/bin/env perl
# TC-14 packets, TC-15 --collect, TC-16 --merge (c- D14).
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use File::Temp ();
use JSON::PP ();
use Digest::SHA qw(sha256_hex);
use CWF::IO qw(read_text);
use T304 qw(scratch make_repo git run_script put commit_all report_text write_tsv rows_of
            @RCOLS @FCOLS round_row finding_row);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $SEED = '5f201d8d85eb';
my $repo = make_repo(name => 'Fixture Person');
my $T = 'implementation-guide/290-chore-gamma';
my $k1 = 'aaaaaaaaaaaa-1000';
my $k2 = 'bbbbbbbbbbbb-2000';
put("$repo", 'lib/x.pm', join('', map { "x line $_\n" } 1 .. 50));
put("$repo", 'lib/big.pm', join('', map { "big line $_\n" } 1 .. 1300));
put("$repo", "$T/d-implementation-plan.md",
    join('', map({ "plan line $_\n" } 1 .. 29), "### Step 4: Judge\n", map({ "step line $_\n" } 31 .. 60)));
my $body = join "\n",
    '1. **Valid.** See `lib/x.pm:25` for the guard.',
    '2. **Dotdot.** See `../etc/x.md`.',
    '3. **Dash.** See `-x/y.md`.',
    '4. **Absent.** See `lib/absent.pm`.',
    '5. **Far.** See `lib/x.pm:500`.',
    '6. **Heading.** Step 4 skips the check.',
    '7. **Big.** See `lib/big.pm:700`.';
put("$repo", "$T/plan-reviews/implementation/$k1/robustness.md",
    report_text(ar => "- robustness-1: applied — SECRET-AR-TEXT", body => $body, state => 'findings'));
commit_all($repo, 'round 1', 1000);
my $c1 = git("$repo", 'rev-parse', 'HEAD') =~ s/\s+//r;
put("$repo", 'lib/x.pm', join('', map { "x line $_\n" } 1 .. 51));
put("$repo", "$T/plan-reviews/implementation/$k2/security.md",
    report_text(body => "1. **Late.** See `lib/x.pm:3`.", state => 'findings'));
commit_all($repo, 'round 2', 2000);
my $c2 = git("$repo", 'rev-parse', 'HEAD') =~ s/\s+//r;

my $in = scratch();
mkdir "$in/$_" for qw(data judged);
put('/', "$in/rubric.md", "# R\n\n## Grade\nfixture codebook\n\n## Disposition class\nx\n");
my $rp = "$T/plan-reviews/implementation/$k1/robustness.md";
write_tsv($in, 'data/rounds.tsv', \@RCOLS, round_row('290', 'd', $k1, 1, 'E2', commit => $c1),
          round_row('290', 'd', $k2, 2, 'E2', commit => $c2));
write_tsv($in, 'data/findings.tsv', \@FCOLS,
          (map { finding_row('290', 'd', $k1, 1, 'robustness', $_, 'applied', 'author-response', $rp) } 1 .. 7),
          finding_row('290', 'd', $k2, 2, 'security', 1, 'applied', 'author-response',
                      "$T/plan-reviews/implementation/$k2/security.md"));
write_tsv($in, 'data/classification.tsv', [qw(task phase run_key lens finding pass stratum tags)],
          (map { ['290', 'd', $k1, 'robustness', $_, '1', 'E2:1:robustness', '-'] } 1 .. 7),
          ['290', 'd', $k2, 'security', 1, '1', 'E2:2:security', '-']);
write_tsv($in, 'data/rework-recorded.tsv', [qw(task phase run_key lens finding rework_class)]);
my $id = sub { substr(sha256_hex("$SEED:290:d:$_[0]"), 0, 16) };

my $pdir = File::Temp->newdir('t304-pk-XXXXXX', TMPDIR => 1, CLEANUP => 1);
my @args = ("--in=$in", "--repo=$repo", "--packets=$pdir");
my ($code, $out) = run_script('make-packets', @args);
is $code, 0, 'pack exits 0' or diag $out;
my ($p) = read_text("$pdir/g1-01.txt");
my %pk = map { /\A([0-9a-f]{16}) =+\n(.*)\z/s ? ($1 => $2) : () } split /\n=+ packet /, $p // '';

subtest 'TC-14 packets' => sub {
    like $pk{ $id->("$k1:robustness:1") }, qr/cited: exhibit (E\d+) \(lib\/x\.pm, the whole file\); the finding's anchor is lines 5-45\n/,
        'valid path: a short file is an exhibit, with the anchor line ±20 as its hint';
    my ($e1) = $pk{ $id->("$k1:robustness:1") } =~ /exhibit (E\d+)/;
    like $p, qr/^=+ exhibit \Q$e1\E: lib\/x\.pm =+\n\s+1  x line 1\n(?:.*\n){48}\s+50  x line 50\n/m,
        '... printed whole, once, at report_commit';
    for my $n (2, 3, 4, 5) {
        like $pk{ $id->("$k1:robustness:$n") }, qr/cited: unavailable/, "finding $n: cited unavailable";
    }
    like $pk{ $id->("$k1:robustness:6") }, qr/cited: exhibit E\d+ \(\Q$T\E\/d-implementation-plan\.md, the whole file\); the finding's anchor is lines 30-60/,
        'heading anchor: the named step section';
    like $pk{ $id->("$k1:robustness:7") }, qr/cited \(lib\/big\.pm, lines 680-720\):\n\s+680  big line 680\n/,
        'a file over the exhibit limit is shown as the window';
    like $pk{ $id->("$k2:security:1") }, qr/exhibit (E\d+) \(lib\/x\.pm, the whole file\); the finding's anchor is lines 1-23/,
        'round 2 cites its own report_commit';
    my ($e2) = $pk{ $id->("$k2:security:1") } =~ /exhibit (E\d+)/;
    isnt $e2, $e1, '... a different exhibit from round 1 (51 lines, not 50)';
    ok $p !~ /SECRET-AR-TEXT/ && $p !~ /\Q$k1\E|\Q$k2\E/ && $p !~ /applied/, 'no Author Response, run key or disposition';
    my ($e) = read_text("$in/judged/make-packets-grade.errors.tsv");
    is scalar(() = ($e // '') =~ /\tfield-invalid:cited_path$/mg), 3, 'three rejected paths logged';
    my ($ids1) = read_text("$pdir/g1-01.ids");
    run_script('make-packets', @args);
    my ($ids2) = read_text("$pdir/g1-01.ids");
    is $ids1, $ids2, 'ids stable across runs';
    like $out, qr/^g1-01\t8\t/m, 'batch id on the pattern, with its size';
};

my $json = JSON::PP->new->canonical;
my $tr_dir = File::Temp->newdir('t304-gt-XXXXXX', TMPDIR => 1, CLEANUP => 1);
my $n = 0;
sub transcript {
    my ($model, $reply, @tools) = @_;
    my @l = map { $json->encode({ type => 'assistant', message => { model => $model,
        content => [{ type => 'tool_use', name => $_->[0], input => $_->[1] }] } }) } @tools;
    push @l, $json->encode({ type => 'user', message => { content => 'x' } });
    push @l, $json->encode({ type => 'assistant', message => { model => $model,
        content => [{ type => 'tool_use', name => 'SubagentHandback', input => { message => $reply } }] } });
    my $path = "$tr_dir/t" . ++$n . '.jsonl';
    put('/', $path, join("\n", @l) . "\n");
    return $path;
}
my @ids = split /\n/, (read_text("$pdir/g1-01.ids"))[0];
my $rows = join "\n", map { "$_ | major | no | - | stale-check" } @ids[1 .. 7];
my $collect = sub { run_script('make-packets', @args, "--collect=$_[0]", "--batch=$_[1]") };

subtest 'TC-15 --collect' => sub {
    my $read = ['Read', { file_path => "$pdir/g1-01.txt" }];
    my ($c, $t) = $collect->(transcript('m-1', $rows, ['Bash', { command => 'ls' }]), 'g1-01');
    is $c, 3, 'a Bash call exits 3';
    like $t, qr/used tools: Bash$/m, '... naming the tool only';
    ok !-e "$in/judged/raw/g1-01.tsv", '... and writes nothing';
    ($c, $t) = $collect->(transcript('m-1', "$rows\nnot a row"), 'g1-01');
    is $c, 0, 'a malformed reply is not an error';
    like $t, qr/rejected \(bad id\)/, '... it is rejected whole';
    my $raw = rows_of("$in/judged/raw/g1-01.tsv");
    is_deeply [ sort map { $_->{status} } @$raw ], [ ('rejected') x 8 ], '... no rows, one attempt per packet';
    unlink "$in/judged/raw/g1-01.tsv";
    ($c, $t) = $collect->(transcript('m-1', "$ids[0] | major | yes | ``` fence | x"), 'g1-01');
    like $t, qr/rejected \(moot_cause\)/, 'a fence opener in a free-text cell rejects the reply';
    unlink "$in/judged/raw/g1-01.tsv";
    ($c, $t) = $collect->(transcript('m-1', "$rows\n0123456789abcdef | major | no | - | x"), 'g1-01');
    like $t, qr/rejected \(id not in batch\)/, 'a well-formed id from outside the batch rejects the reply';
    unlink "$in/judged/raw/g1-01.tsv";
    ($c, $t) = $collect->(transcript('m-1', "$rows\n$ids[1] | injection-like", $read), 'g1-01');
    is $c, 0, 'clean reply, with a Read of its own packet file' or diag $t;
    $raw = rows_of("$in/judged/raw/g1-01.tsv");
    is scalar(grep { $_->{status} eq 'row' } @$raw), 7, 'rows written';
    is scalar(grep { $_->{status} eq 'missing' } @$raw), 1, 'the unanswered id is missing';
    is_deeply [ map { $_->{model} } @$raw ], [ ('m-1') x 8 ], 'model recorded';
    my ($inj) = read_text("$in/data/injection-like.tsv");
    is $inj, "source\tline_or_id\treason\n$ids[1]\t$ids[1]\tinjection-like\n", 'injection note logged by id';
    unlink "$in/judged/raw/g1-01.tsv";
    $collect->(transcript('m-1', "$rows\n$ids[1] | injection-like", $read), 'g1-01');
    ($inj) = read_text("$in/data/injection-like.tsv");
    is $inj, "source\tline_or_id\treason\n$ids[1]\t$ids[1]\tinjection-like\n", '... once, after a re-collect';
    unlink "$in/judged/raw/g1-01.tsv";
    my $odd = transcript('m-1', $rows);
    my ($body) = read_text($odd);
    put('/', $odd, $json->encode({ type => 'assistant', message => { model => 'm-1', content => [
        { type => 'thinking', thinking => 'x' }, { type => 'text', text => 'x' },
        { type => 'server_tool_use', name => 'web_search', input => {} } ] } }) . "\n$body");
    ($c, $t) = $collect->($odd, 'g1-01');
    is $c, 3, 'a part type outside the allow-list counts as a tool';
    like $t, qr/used tools: part:server_tool_use$/m, '... named by its type; text and thinking pass';
    $collect->(transcript('m-1', "$rows\n$ids[1] | injection-like", $read), 'g1-01');    # TC-16 starts from it
    ($c, $t) = run_script('make-packets', @args, '--collect=x', '--batch=g1-01', '--merge');
    is $c, 1, '--collect with --merge is refused';
    like $t, qr/separate modes/, '... named';
    ($c, $t) = $collect->(transcript('m-1', $rows), 'G1/x');
    is $c, 1, 'a --batch off the pattern is refused';
};

subtest 'TC-16 --merge' => sub {
    # g1-01: 6 rows + 1 missing (attempt 1). Add the rework kind for round 2.
    my $late = $id->("$k2:security:1");
    my ($c, $t) = run_script('make-packets', @args, '--merge');
    is $c, 0, 'merge exits 0' or diag $t;
    like $t, qr/merged 6 judged; pending 1; to re-send 1/,
        'round-1 rows judged; the round-2 grade waits for its rework row; the missing id to re-send';
    my $j = rows_of("$in/judged/classification.tsv");
    ok !grep({ $_->{run_key} eq $k2 } @$j), 'a round-2 finding with only its grade is not written';
    # Two more failed attempts for the missing id: grader-failure.
    my $miss = (grep { $_->{status} eq 'missing' } @{ rows_of("$in/judged/raw/g1-01.tsv") })[0]{id};
    for my $b ('g2-01', 'g3-01') {
        put('/', "$pdir/$b.ids", "$miss\n");
        $collect->(transcript('m-1', ''), $b);
    }
    put('/', "$pdir/r1-01.ids", "$late\n");
    $collect->(transcript('m-1', "$late | new-code"), 'r1-01');
    ($c, $t) = run_script('make-packets', @args, '--merge');
    $j = { map { ("$_->{run_key}/$_->{lens}-$_->{finding}" => $_) } @{ rows_of("$in/judged/classification.tsv") } };
    my ($mk) = grep { $id->($_) eq $miss } map { "$k1:robustness:$_" } 1 .. 7;
    $mk = "$k2:security:1" unless defined $mk;
    my ($rk, $lf) = split /:/, $mk, 2;
    is $j->{"$rk/" . ($lf =~ s/:/-/r)}{grade}, 'ungradeable (grader-failure)', 'past two re-sends: grader failure';
    ok $j->{"$k2/security-1"}, 'a round-2 finding is written once both kinds are present'
        or diag $t;
    # A duplicate (id, kind), an unknown id, and a second model.
    put('/', "$pdir/g4-01.ids", "$ids[1]\nffffffffffffffff\n");
    $collect->(transcript('m-2', "$ids[1] | minor | no | - | x\nffffffffffffffff | minor | no | - | x"), 'g4-01');
    ($c, $t) = run_script('make-packets', @args, '--merge');
    my ($e) = read_text("$in/judged/make-packets-merge.errors.tsv");
    like $e // $t, qr/\tduplicate-key$/m, 'duplicate (id, kind) is an error';
    like $e // $t, qr/\tunknown-id$/m, 'unknown id is an error';
    like $e // $t, qr/\tmodel-mismatch$/m, 'two models is an error';
};

done_testing;
