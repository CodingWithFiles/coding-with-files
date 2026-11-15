#!/usr/bin/env perl
#
# contextinheritance.t - Unit tests for CWF::ContextInheritance::Core
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path ();
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
CWFTest::Fixtures::tap_utf8();

use_ok('CWF::ContextInheritance::Core');

my $tmp = tempdir(CLEANUP => 1);

sub write_md {
    my ($name, $content) = @_;
    my $path = "$tmp/$name";
    CWFTest::Fixtures::write_file($path, $content);
    return $path;
}

my $sample_md = write_md('sample.md', <<'MD');
# Top Heading

## Section One
Content here.

### Subsection 1.1
More content.

## Section Two
Other content.
MD

#==============================================================================
# count_lines()
#==============================================================================

subtest 'count_lines() - counts lines correctly' => sub {
    plan tests => 2;

    my $count = CWF::ContextInheritance::Core::count_lines($sample_md);
    is($count, 10, 'counts all 10 lines in sample.md');

    is(CWF::ContextInheritance::Core::count_lines('/nonexistent'), 0, 'missing file returns 0');
};

#==============================================================================
# extract_headers()
#==============================================================================

subtest 'extract_headers() - extracts all headers with levels and lines' => sub {
    plan tests => 4;

    my @headers = CWF::ContextInheritance::Core::extract_headers($sample_md);
    is(scalar @headers, 4, 'finds 4 headers');
    is($headers[0]{level}, 1, 'first header level = 1');
    is($headers[0]{title}, 'Top Heading', 'first header title correct');
    ok($headers[0]{line} >= 1, 'first header has a line number');
};

subtest 'extract_headers() - missing file returns empty list' => sub {
    plan tests => 1;

    my @headers = CWF::ContextInheritance::Core::extract_headers('/nonexistent');
    is(scalar @headers, 0, 'missing file returns empty list');
};

subtest 'extract_headers() - detects h2 and h3 correctly' => sub {
    plan tests => 2;

    my @headers = CWF::ContextInheritance::Core::extract_headers($sample_md);
    my @h2 = grep { $_->{level} == 2 } @headers;
    my @h3 = grep { $_->{level} == 3 } @headers;
    is(scalar @h2, 2, 'finds 2 h2 headers');
    is(scalar @h3, 1, 'finds 1 h3 header');
};

#==============================================================================
# calculate_boundaries()
#==============================================================================

subtest 'calculate_boundaries() - sections have start and end' => sub {
    plan tests => 3;

    my @headers = CWF::ContextInheritance::Core::extract_headers($sample_md);
    my $total   = CWF::ContextInheritance::Core::count_lines($sample_md);
    my @sections = CWF::ContextInheritance::Core::calculate_boundaries(\@headers, $total);

    is(scalar @sections, scalar @headers, 'one section per header');
    ok(defined $sections[0]{start}, 'first section has start');
    ok(defined $sections[0]{end},   'first section has end');
};

subtest 'calculate_boundaries() - last section ends at total_lines' => sub {
    plan tests => 1;

    my @headers  = CWF::ContextInheritance::Core::extract_headers($sample_md);
    my $total    = CWF::ContextInheritance::Core::count_lines($sample_md);
    my @sections = CWF::ContextInheritance::Core::calculate_boundaries(\@headers, $total);
    is($sections[-1]{end}, $total, 'last section ends at total line count');
};

# Task 275.3. The only class of structural-map change measured over the baseline
# task tree (1159 headers in 2114 workflow files): a '#' line inside a fence is
# not a header, and the section around it no longer ends at it.
subtest 'fenced header lines are not headers; extent is same-or-higher level' => sub {
    plan tests => 2;

    my $md = write_md('fenced.md', <<'MD');
# Top

## One
```bash
# a shell comment
## not a heading either
```
### One.1
body
#### One.1.1
## Two
MD
    my @headers  = CWF::ContextInheritance::Core::extract_headers($md);
    my $total    = CWF::ContextInheritance::Core::count_lines($md);
    my @sections = CWF::ContextInheritance::Core::calculate_boundaries(\@headers, $total);
    is_deeply([ map { "$_->{level} $_->{title}" } @headers ],
              [ '1 Top', '2 One', '3 One.1', '4 One.1.1', '2 Two' ],
              'the fenced lines are not in the header list');
    is_deeply([ map { "$_->{start}-$_->{end}" } @sections ],
              [ '1-11', '3-10', '8-10', '10-10', '11-11' ],
              'each section runs to the line before the next same-or-higher header');
};

#==============================================================================
# generate_context()
#==============================================================================

subtest 'generate_context() - returns parent data with files' => sub {
    plan tests => 3;

    my $task_dir = "$tmp/1-feature-parent";
    CWFTest::Fixtures::write_file("$task_dir/a-plan.md",
        "# Plan\n\n## Status\n**Status**: Finished\n");

    my $mappings = CWF::WorkflowFiles::workflow_file_mappings()
        if eval { require CWF::WorkflowFiles; CWF::WorkflowFiles->import('workflow_file_mappings'); 1 };
    $mappings //= [{ old => 'a-plan.md', new => 'a-task-plan.md' }];

    my @parent_tasks = ({ num => '1', dir => $task_dir });
    my @ctx = CWF::ContextInheritance::Core::generate_context(\@parent_tasks, $mappings);

    ok(@ctx == 1, 'returns one parent data entry');
    ok(defined $ctx[0]{files}, 'parent data has files key');
    ok(@{$ctx[0]{files}} >= 0, 'files is an arrayref');
};

#==============================================================================
# Task 308: mixed hierarchies through context-inheritance-v2.1
#==============================================================================

subtest 'Task 308: a v2.0 parent is omitted with a notice and a marker' => sub {
    my $repo = CWFTest::Fixtures::create_git_repo(tempdir(CLEANUP => 1))
        or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    my $v20 = sub { CWFTest::Fixtures::create_v20_task($_[0], 'In Progress') };
    # v2.0 parent over a v2.1 child; and v2.1 > v2.0 > v2.1; and a hostile name.
    $v20->("$ig/1-feature-old");
    CWFTest::Fixtures::create_task_chain("$ig/1-feature-old", '1.1-chore-new');
    CWFTest::Fixtures::create_task_chain($ig, '2-feature-top');
    $v20->("$ig/2-feature-top/2.1-feature-mid");
    CWFTest::Fixtures::create_task_chain("$ig/2-feature-top/2.1-feature-mid", '2.1.1-chore-leaf');
    $v20->("$ig/3-feature-\x{e9}vil");
    CWFTest::Fixtures::create_task_chain("$ig/3-feature-\x{e9}vil", '3.1-chore-c');

    my $H = "$FindBin::Bin/../.cwf/scripts/command-helpers/context-inheritance-v2.1";
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $H, '1.1');
    is($rc, 0, 'v2.0 parent: exit 0') or diag $err;
    like($err, qr/parent 1-feature-old uses the old v2\.0 phase-file names/, 'the notice');
    like($out, qr/Parent omitted: it uses the old v2\.0 phase-file names/, 'the text marker');
    ($rc, $out) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $H, '1.1', '--format=json');
    my $doc = eval { JSON::PP->new->decode($out) } || {};
    ok($doc->{parent_tasks}[0]{unsupported}, 'the JSON marker');

    ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $H, '2.1.1', '--format=json');
    is($rc, 0, 'v2.1 > v2.0 > v2.1: exit 0') or diag $err;
    $doc = eval { JSON::PP->new->decode($out) } || {};
    my %by = map { ($_->{task_num} => $_) } @{ $doc->{parent_tasks} || [] };
    ok($by{2} && !$by{2}{unsupported} && @{ $by{2}{files} }, 'the v2.1 grandparent is read');
    ok($by{'2.1'} && $by{'2.1'}{unsupported}, 'the v2.0 parent is marked');

    ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, $H, '3.1', '--format=json');
    is($rc, 0, 'hostile name: exit 0') or diag $err;
    unlike($out . $err, qr/\x{e9}vil/, 'the hostile name is never printed');
    like($err, qr/parent \(withheld\)/, 'it is withheld');
};

done_testing();
