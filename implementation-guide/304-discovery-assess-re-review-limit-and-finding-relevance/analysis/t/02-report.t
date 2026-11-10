#!/usr/bin/env perl
# Report parsing: Author Response shapes and finding enumeration (c- D6),
# the shapes survey-responses counts and extract-rounds matches.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use Report qw(parse_report entry_shape);
use CWF::IO ();

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $verdict = sub { "```cwf-review\nstate: $_[0]\nsummary: s\n```\n" };

subtest 'entry shapes' => sub {
    my @cases = (
        ['- robustness-2: applied — moved', 'lens-label', 'robustness-2', 'applied'],
        ['- security-3 applied: no reason', 'lens-label', 'security-3', 'applied'],
        ['- 1 fixture builders: applied — moved', 'num-label', '1', 'applied'],
        ['- F-I2 stub leftover: rejected - kept', 'num-label', '2', 'rejected'],
        ['- 3 (a summary: with a colon): **declined.**', 'num-label', '3', 'declined'],
        ['- **4** the cap: raised', 'num-bold', '4', 'raised'],
        ['- applied: best-practice-1: row reads', 'verdict-first', 'best-practice-1', 'applied'],
        ['2. Shared mapping: applied.', 'num-item', '2', 'applied'],
        ['- the link-text rule: applied', 'list-other', undef, undef],
        ['Rework class: old-code.', 'rework-class', undef, undef],
        ['Both applied.', 'prose', undef, undef],
    );
    for my $c (@cases) {
        my ($shape, $label, $v) = entry_shape($c->[0]);
        is $shape, $c->[1], "shape of: $c->[0]";
        is $label, $c->[2], '... label' if defined $c->[2];
        is Report::verdict_head($v), $c->[3], '... verdict' if defined $c->[3];
    }
};

subtest 'list response, plain numbered findings' => sub {
    my $r = parse_report("<!-- header -->\n\n# Author Response\n\nRework class: new-code.\n\n"
        . "- 1 first: applied — x\n- 2 second (a long\n  summary): declined — y\n\n"
        . "Robustness review of the plan.\n\n1. **One.** a\n2. **Two.** b\n\n" . $verdict->('findings'));
    is $r->{ar}, 'list';
    is $r->{rework}, 1, 'rework class recorded';
    is_deeply [ map { [$_->{label}, $_->{verdict}] } grep { $_->{shape} eq 'num-label' } @{ $r->{entries} } ],
        [['1', 'applied'], ['2', 'declined']], 'labels and verdicts, continuation colon';
    is_deeply $r->{findings}, [1, 2], 'findings enumerated after the response block';
};

subtest 'the last finding runs to the last verdict block' => sub {
    my $text = "Review.\n\n1. **One.** a\n2. **Two.** it quotes a verdict:\n\n````\n"
        . $verdict->('no findings') . "````\n\nmore of two\n\n" . $verdict->('findings');
    my $r = parse_report($text);
    my @lines = split /\n/, $text, -1;
    my $s = $r->{spans}{2};
    ok $s, 'finding 2 has a span';
    is $lines[ $s->[1] - 1 ] // '', 'more of two', '... past the quoted block, up to the real verdict';
};

subtest 'prose response introducing a list' => sub {
    my $r = parse_report("# Author Response\n\nAll fixed in this round.\n\n- 1 a: applied\n\n"
        . "## Findings\n\n### F1 — one\n\ntext\n\n1. a sub-step\n\n### F2 — two\n\n" . $verdict->('findings'));
    is $r->{ar}, 'list';
    is_deeply $r->{findings}, [1, 2], 'headed findings win over a nested numbered list';
};

subtest 'prose-only response and report opener' => sub {
    my $r = parse_report("# Author Response\n\nOwner chose re-review.\n\nMore body text.\n\n**1. One.** x\n\n" . $verdict->('findings'));
    is $r->{ar}, 'prose';
    is_deeply $r->{findings}, [1], 'bold numbered finding';
    my $e = parse_report("# Author Response\n\nRobustness review of `x`.\n\n1. a\n\n" . $verdict->('findings'));
    is $e->{ar}, 'empty', 'a report opener is the body, not a response';
};

subtest 'uncounted' => sub {
    my $amb = parse_report("Intro\n\n1. a\n2. b\n\nMore\n\n1. c\n\n" . $verdict->('findings'));
    is $amb->{uncounted}, 'ambiguous-numbering', 'two runs, no findings heading';
    my $none = parse_report("Only prose here.\n\n" . $verdict->('findings'));
    is $none->{uncounted}, 'no-numbered-items';
    my $nv = parse_report("No block.\n");
    is_deeply [$nv->{state}, $nv->{uncounted}], ['unparsed', 'no-verdict'];
    my $nf = parse_report($verdict->('no findings'));
    is_deeply $nf->{findings}, [], 'no findings enumerates none';
    my $not = parse_report("## Findings\n\n**F1 (main) — x.**\n\n## Not findings\n\n- a\n\n" . $verdict->('findings'));
    is_deeply $not->{findings}, [1], 'a Not findings heading is not the list';
};

subtest 'verdict mapping matches rubric.md' => sub {
    my ($text) = CWF::IO::read_text("$FindBin::Bin/../rubric.md");
    my %doc;
    my ($table) = $text =~ /## Verdict-word mapping.*?\n(\|.*?)\n\n/s;
    for my $row (split /\n/, $table) {
        my ($canon, $words) = $row =~ /\A\| `([a-z]+)` \| (.*?) \|\z/ or next;
        $doc{$_} = $canon for split /, /, $words;
    }
    is_deeply \%doc, \%Report::VERDICT, 'one mapping in the rubric and the code';
};

done_testing;
