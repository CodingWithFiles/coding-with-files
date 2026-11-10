#!/usr/bin/env perl
# TC-11 escapes: candidates listed, attribution columns absent.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use CWF::IO qw(read_text);
use T304 qw(scratch make_repo run_script put commit_all report_text);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

my $repo = make_repo(name => 'Fixture Person');
put("$repo", 'implementation-guide/280-bugfix-alpha/changeset-reviews/implementation-exec/aaaaaaaaaaaa-1/security.md',
    report_text(body => '1. a', state => 'findings'));
put("$repo", 'implementation-guide/281-feature-beta/a-task-plan.md', "x\n");
put("$repo", 'implementation-guide/290-bugfix-gamma/a-task-plan.md', "x\n");
put("$repo", 'BACKLOG.md', "# Backlog\n\n## Task: Fix the alpha gate\n\n### UID: abc_DEF-1\n"
    . "### Identified in: Task 290 retrospective\n\nThe gate Task 280 added misses a case; Task 281 too.\n");
put("$repo", 'CHANGELOG.md', "# Changelog\n\n## Task 290: Fix alpha\n\nFixes the gate from Task 280.\n");
commit_all($repo, 'fixture', 1000);

my $out = scratch();
my ($code, $text) = run_script('list-escapes', "--repo=$repo", "--out=$out");
is $code, 0, 'exits 0' or diag $text;
my ($t) = read_text("$out/escapes.tsv");
is $t, "backlog_uid_or_task\tkind\tidentified_in\tcandidate_task\n"
     . "backlog:abc_DEF-1\ttask\t290\t280\n"
     . "changelog:290\tbugfix\t290\t280\n",
    'reviewed tasks named by an entry; unreviewed ones dropped; no attribution columns';

done_testing;
