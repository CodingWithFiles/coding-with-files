#!/usr/bin/env perl
# NFR4: no script spawns through a shell or opens a file for writing itself;
# every child goes through capture_git / capture_cmd in list form, and every
# write through CWF::IO::write_text.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use CWF::IO qw(read_text);

my $root = "$FindBin::Bin/..";
opendir my $dh, "$root/scripts" or die;
my @files = ((map { "scripts/$_" } sort grep { !/\A\./ } readdir $dh), map { "lib/$_" } qw(Analysis.pm Report.pm Corpus.pm));
for my $f (@files) {
    my ($t) = read_text("$root/$f");
    my $code = join "\n", grep { !/\A\s*#/ } split /\n/, $t;
    # Backticks are not searched for: these files use them inside regexes for
    # markdown code spans. qx and readpipe are the spawn forms.
    unlike $code, qr/\b(?:system|exec|readpipe)\s*[({]|\bqx\s*[^\w\s]/, "$f: no shell spawn";
    unlike $code, qr/\bopen\s*\(?\s*(?:my\s+)?\$\w+\s*,\s*['"](?:>|\+<|>>)/, "$f: no write open";
}
done_testing;
