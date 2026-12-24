#!/usr/bin/env perl
# The security impact of a backlog entry (Task 340, c- D1 and D2; e- TC-1 to
# TC-6): its readers in CWF::Backlog, its validator rules, and what
# backlog-manager writes and refuses.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib", "$FindBin::Bin/lib";
use CWF::Backlog qw(security_issues retired_issues parse_tree_string validate_backlog_tree validate_changelog_tree);
use CWF::IO ();
use CWFTest::Fixtures qw(run_cmd write_file must_read_text isolate_git);
CWFTest::Fixtures::tap_utf8();
isolate_git(tempdir(CLEANUP => 1));

my $U  = 'A' x 22;
my $U2 = 'B' x 22;
my $BASE = "### Task-Type: chore\n### Priority: Low\n";
sub entry { my ($title, $uid, $fields, $body) = @_;
    return "\n## Task: $title\n\n" . (defined $uid ? "### UID: $uid\n" : '') . ($fields // '') . $BASE
         . "\n" . ($body // "Text.\n") }
sub backlog { return "# Backlog\n" . join '', @_ }
sub octets { return CWF::IO::encode_text($_[0]) }
sub faults { my ($t) = parse_tree_string(octets($_[0]), 'backlog', 'BACKLOG.md');
    return map { $_->{line} } grep { $_->{rule} eq 'BACKLOG-012' } @{ validate_backlog_tree($t, 'BACKLOG.md') } }
sub line_of { my ($text, $re) = @_; my @l = split /^/, $text; return (grep { $l[$_ - 1] =~ $re } 1 .. @l)[0] }

subtest 'TC-1: what records an impact, and what cannot be read' => sub {
    for my $r (['none', backlog(entry('One', $U))],
               ['another format', "TODO\n====\n* fix the Security-Impact page\n\x01\n"],
               ['a fenced example', backlog(entry('One', $U, '', "```\n### Security-Impact: High\n```\n"))],
               ['an empty file', '']) {
        is_deeply([security_issues(octets($r->[1]))], [{}], "$r->[0]: no issue, and readable");
    }
    for my $v ('Low', 'Medium', 'High') {
        is_deeply([security_issues(octets(backlog(entry('One', $U, "### Security-Impact: $v\n"))))],
                  [{ $U => { impact => $v, title => 'One' } }], $v);
    }
    for my $v ('low', 'Critical', '') {
        my $text = backlog(entry('One', $U, "### Security-Impact: $v\n"));
        is(security_issues(octets($text))->{$U}{impact}, 'High', "'$v' counts as High");
        is_deeply([faults($text)], [line_of($text, qr/Security-Impact/)], '...and BACKLOG-012 names its line');
    }
    my $good = "### Security-Impact: Low\n";
    my %bad = (
        'after the body'      => entry('One', $U, '', "Text.\n\n$good"),
        'two on one entry'    => entry('One', $U, $good . $good),
        'another key case'    => entry('One', $U, "### Security-impact: Low\n"),
        'an underscore'       => entry('One', $U, "### Security_Impact: Low\n"),
        'blanks, in the body' => entry('One', $U, '', "Text.\n\n   $good"),
        'bold, in the body'   => entry('One', $U, '', "**Security-Impact**: High\n"),
        'no UID'              => entry('One', undef, $good),
        'a malformed UID'     => entry('One', 'short', $good),
    );
    for my $name (sort keys %bad) {
        my ($got, $why) = security_issues(octets(backlog($bad{$name})));
        ok(!defined $got && length $why, "$name: cannot be read") or diag explain $got;
        ok(scalar(faults(backlog($bad{$name}))), '...and BACKLOG-012 reports it');
    }
    is(security_issues(octets(backlog(entry('One', $U, "$_$good"))))->{$U}{impact}, 'Low',
       'the parser reads the field after ' . length($_) . ' blanks, and so does this') for ' ', '   ';
    my ($got, $why) = security_issues(octets(backlog(entry('One', $U, '', "```\nopen\n"), entry('Two', $U2, $good))));
    ok(!defined $got, 'below an unclosed fence: cannot be read') or diag explain $got;
    is(security_issues(octets(backlog(entry('One', $U, $good), entry('Two', $U, "### Security-Impact: High\n"))))->{$U}{impact},
       'High', 'one UID on two entries: the higher');
};

subtest 'TC-2: every line the parser reads as the field is an impact line' => sub {
    my ($read, @missed) = (0);
    for my $lead ('', ' ', '  ', "\t") {
        for my $mark ('#', '##', '###', '####', '#####', '**') {
            for my $gap ('', ' ', "\t", '  ') {
                for my $key ('Security-Impact', 'security-impact', 'SECURITY IMPACT', 'Security_Impact', 'Security -Impact') {
                    for my $sep (': ', ':', ' : ', $mark eq '**' ? '**: ' : ()) {
                        my $line = "$lead$mark$gap$key${sep}High\n";
                        my $text = octets(backlog(entry('One', $U, $line)));
                        my ($tree) = parse_tree_string($text, 'backlog', 'BACKLOG.md');
                        next unless $tree && grep { CWF::Backlog::_impact_nodes($_) } @{ $tree->{entries} };
                        $read++;
                        my ($got) = security_issues($text);
                        push @missed, $line if $got && !%$got;
                    }
                }
            }
        }
    }
    cmp_ok($read, '>', 5, "$read spellings are read as the field");
    is_deeply(\@missed, [], 'none of them reads as "no impact"');
};

# ---- backlog-manager

my $BM = "$FindBin::Bin/../.cwf/scripts/command-helpers/backlog-manager";
my $dir;
sub setup {
    my ($bl, $cl) = @_;
    $dir = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $dir) == 0 or die 'git init';
    write_file("$dir/BACKLOG.md", $bl);
    write_file("$dir/CHANGELOG.md", $cl // "# Changelog\n\n## Task 5: Five\n\n### Status: Complete\n### Impact: x\n\n"
                                         . "### Changes\n- x\n");
}
sub bm { return run_cmd({ chdir => $dir }, $BM, @_) }
sub files { return must_read_text("$dir/BACKLOG.md") . "\0" . must_read_text("$dir/CHANGELOG.md") }
sub refused {
    my ($name, $re, @args) = @_;
    my $was = files();
    my ($rc, undef, $err) = bm(@args);
    isnt($rc, 0, "$name: refused");
    like($err, $re, '...saying why');
    is(files(), $was, '...and neither file changed');
}
sub works { my ($name, @args) = @_; my ($rc, $o, $e) = bm(@args); is($rc, 0, $name) or diag "$o$e"; return $o . $e }
my $RATED = backlog(entry('One', $U, "### Security-Impact: High\n"));
my $retired = sub { return retired_issues(octets(must_read_text("$dir/CHANGELOG.md"))) };

subtest 'TC-3: retire says whether it was fixed' => sub {
    for my $r (['fixed', '--fixed'], ['not fixed', '--not-fixed', '--note=a duplicate']) {
        my ($outcome, @opt) = @$r;
        setup($RATED);
        works($outcome, 'retire', "--uid=$U", '--task=5', @opt);
        like(must_read_text("$dir/CHANGELOG.md"),
             qr/^<!-- UID: $U -->\n<!-- Security-Impact: High; $outcome -->\n/m, '...directly under the UID');
        my $got = $retired->()->{$U};
        is_deeply([@$got{qw(impact outcome title task_num)}], ['High', $outcome, 'One', '5'], '...and reads back');
        is($got->{note}, $outcome eq 'fixed' ? undef : 'a duplicate', '...with its reason');
        works('...and both files validate', 'validate', '--all');
    }
    setup($RATED);
    my @retire = ('retire', "--uid=$U", '--task=5');
    refused('neither option', qr/give --fixed, or --not-fixed/, @retire);
    refused('both', qr/not both/, @retire, '--fixed', '--not-fixed', '--note=x');
    refused('--not-fixed with no note', qr/needs --note/, @retire, '--not-fixed');
    refused('a note that holds the comment', qr/must not contain a Security-Impact/, @retire, '--fixed',
            '--note=<!-- Security-Impact: Low');
    setup(backlog(entry('One', $U)));
    refused("$_ on an entry with no impact", qr/this one has none/, @retire, $_, '--note=x') for '--fixed', '--not-fixed';
    works('no option there', @retire);
    unlike(must_read_text("$dir/CHANGELOG.md"), qr/Security-Impact/, '...writes no line');
    setup(backlog(entry('One', undef, "### Security-Impact: High\n")));
    refused('an impact and no UID', qr/normalise/, 'retire', '--id=one', '--task=5', '--fixed');
};

subtest 'TC-4: a retire that stopped after the changelog' => sub {
    setup($RATED);
    works('retired', 'retire', "--uid=$U", '--task=5', '--fixed');
    my @retire = ('retire', "--uid=$U", '--task=5');
    refused('another outcome, the entry gone', qr/as fixed, which stands/, @retire, '--not-fixed', '--note=x');
    works('the same outcome', @retire, '--fixed');
    my $cl = must_read_text("$dir/CHANGELOG.md");
    write_file("$dir/BACKLOG.md", $RATED);
    refused('another outcome, the entry still there', qr/as fixed, which stands/, @retire, '--not-fixed', '--note=x');
    works('finished with no option', @retire);
    unlike(must_read_text("$dir/BACKLOG.md"), qr/One/, '...the entry is gone');
    is(must_read_text("$dir/CHANGELOG.md"), $cl, '...the changelog is as it was');

    setup($RATED, $cl =~ s/^<!-- Security-Impact.*\n//mr);
    my $was = files();
    my ($rc, undef, $err) = bm(@retire, '--fixed');
    isnt($rc, 0, 'a block with no line for a rated entry: refused');
    my ($line, $at) = $err =~ /add `(<!-- .*? -->)` directly under the UID line at CHANGELOG\.md:(\d+)/;
    is($line, '<!-- Security-Impact: High; fixed -->', '...giving the line');
    is(files(), $was, '...nothing changed');
    my @l = split /^/, must_read_text("$dir/CHANGELOG.md");
    like($l[$at - 1] // '', qr/<!-- UID: $U -->/, '...and the place');
    splice @l, $at, 0, "$line\n";
    write_file("$dir/CHANGELOG.md", join '', @l);
    works('once added', @retire);
};

subtest 'TC-5: CHANGELOG-011' => sub {
    my $rules = sub {
        my ($t) = parse_tree_string(octets($_[0]), 'changelog', 'CHANGELOG.md');
        return grep { $_->{rule} eq 'CHANGELOG-011' } @{ validate_changelog_tree($t, 'CHANGELOG.md') };
    };
    my $cl = sub { return "# Changelog\n\n## Task 5: Five\n\n### Status: Complete\n### Impact: x\n\n"
        . "### Retired Backlog Items\n\n#### One\n<!-- UID: $U -->\n$_[0]" };
    my $ok = '<!-- Security-Impact: Low; fixed -->';
    is(scalar $rules->($cl->("$ok\n\nText.\n")), 0, 'a good line: no report');
    for my $line ('<!-- Security-Impact: low; fixed -->', '<!-- Security-Impact: Low -->',
                  '<!--security impact: Low; fixed-->') {
        my $text = $cl->("$line\n\nText.\n");
        my @r = $rules->($text);
        is_deeply([map { $_->{line} } @r], [line_of($text, qr/impact: \w+[; -]/i)], "$line: reported at its line");
        is_deeply([@{ retired_issues(octets($text))->{$U} }{qw(impact outcome)}], ['High', 'not fixed'],
                  '...and reads as High, not fixed');
    }
    my $stray = $cl->("\nText.\n\n$ok\n");
    is(scalar $rules->($stray), 1, 'one in the body: reported');
    is_deeply(retired_issues(octets($stray)), {}, '...and not read');
    my $fenced = $cl->("\n```\n$ok\n```\n");
    is(scalar $rules->($fenced), 0, 'a fenced one: not reported');
    is_deeply(retired_issues(octets($fenced)), {}, '...nor read');
};

subtest 'TC-6: add and modify' => sub {
    setup(backlog(entry('One', $U)));
    my @add = ('add', '--title=Two', '--task-type=chore', '--priority=Low', '--body=Text.');
    refused('add, a value that is no level', qr/Low.*Medium.*High/, @add, '--security-impact=low');
    refused('modify, the same', qr/Low.*Medium.*High/, 'modify', "--uid=$U", '--security-impact=Severe');
    works('add', @add, '--security-impact=Medium');
    works('modify', 'modify', "--uid=$U", '--security-impact=Low');
    is_deeply([sort map { "$_->{title} $_->{impact}" } values %{ security_issues(octets(must_read_text("$dir/BACKLOG.md"))) }],
              ['One Low', 'Two Medium'], '...both read back');
    works('...and validate', 'validate', '--all');
    write_file("$dir/BACKLOG.md", must_read_text("$dir/BACKLOG.md") =~ s/Impact: Low/Impact: low/r);
    works('modify repairs a bad value', 'modify', "--uid=$U", '--security-impact=High');
    is(security_issues(octets(must_read_text("$dir/BACKLOG.md")))->{$U}{impact}, 'High', '...in place');
    setup(backlog(entry('One', undef)));
    refused('modify on an entry with no UID', qr/normalise/, 'modify', '--id=one', '--security-impact=Low');
};

done_testing;
