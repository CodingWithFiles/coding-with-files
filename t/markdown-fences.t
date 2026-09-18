#!/usr/bin/env perl
#
# markdown-fences.t — no tracked markdown file ends inside a fence.
#
# A CI gate, not a one-off. Task 266 converged the fence rule and, in doing so,
# found twelve historical documents whose fences were malformed: an outer block
# quoting a document that itself contained a ```lang block, so under CommonMark
# the inner closer closed the outer fence. Each was repaired by hand.
#
# The repair without this check is a fix with no detector. The same changeset
# gave BOTH of its new Perl rules a permanent `CWF::Validate::PerlConventions`
# row, and `docs/conventions/documentation.md` is explicit that a document's
# correctness belongs in the test suite rather than in a habit: putting the
# check in t/ makes it a gate rather than a hope.
#
# WHAT THIS CAN AND CANNOT SEE, stated rather than implied. It detects the
# malformation only when the mis-pairing leaves an ODD number of delimiters and
# therefore an unclosed fence at EOF — which is how all twelve surfaced. A
# mis-pairing with an even count reads as well-formed to any parser and is
# distinguishable only by knowing what the author meant. This is the strongest
# check that does not require intent.
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::MarkdownParser qw(fence_map);

my $ROOT = "$FindBin::Bin/..";

my @files;
{
    # -z: a POSIX filename may contain a newline.
    # t/fixtures/ is excluded: a parser fixture is malformed on purpose, and
    # it is data under test rather than a document.
    open my $ls, '-|', 'git', '-C', $ROOT, 'ls-files', '-z', '--', '*.md',
            ':(exclude)t/fixtures/'
        or plan skip_all => 'git unavailable';
    local $/ = "\0";
    @files = map { chomp; $_ } <$ls>;
    close $ls;
}
plan skip_all => 'no tracked markdown' unless @files;

my @unclosed;
my $checked = 0;
for my $rel (@files) {
    open my $fh, '<', "$ROOT/$rel" or next;
    my @lines = <$fh>;
    close $fh;
    $checked++;
    push @unclosed, $rel if (fence_map(\@lines))[1];
}

cmp_ok($checked, '>', 100, 'the corpus was enumerated, not silently empty');
is_deeply(\@unclosed, [],
          'no tracked markdown file ends inside a fence')
    or diag "unclosed in:\n  " . join("\n  ", @unclosed);

done_testing();
