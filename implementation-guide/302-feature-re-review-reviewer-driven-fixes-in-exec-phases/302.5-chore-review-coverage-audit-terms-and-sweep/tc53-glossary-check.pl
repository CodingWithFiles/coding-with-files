#!/usr/bin/env perl
# TC-5.3 one-off: in-file glossary anchors resolve (SectionRefs::_slugs), the
# notice is gone, the Index names the new entries, no built claim for the
# attestation or the manual kind.
#
# Committed as evidence (302.5 g-), not a t/ test. It calls the private,
# unexported CWF::Validate::SectionRefs::_slugs so its slugs are the validator's
# own; a change to that sub can break or change this check.
use strict;
use warnings;
use utf8;
use FindBin ();
# The repository root, from this file's place in the task tree, never the cwd.
my $ROOT;
BEGIN { $ROOT = "$FindBin::RealBin/../../.." }
use lib "$ROOT/.cwf/lib";
use CWF::Validate::SectionRefs ();
my $p = "$ROOT/.cwf/docs/glossary.md";
open my $in, '<:encoding(UTF-8)', $p or die "cannot read '$p': $!\n";
my $s = do { local $/; <$in> };
close $in;
(my $prose = $s) =~ s/^```.*?^```//msg;
my %slug = map { $_ => 1 } CWF::Validate::SectionRefs::_slugs($prose =~ /^#+ +(.+?) *$/mg);
my @bad = grep { !$slug{$_} } $s =~ /\]\(#([^)]+)\)/g;
print "in-file anchors: ", (@bad ? "BROKEN @bad" : 'all resolve'), "\n";
print "notice: ", ($s =~ /not yet built|notice above/ ? 'PRESENT' : 'gone'), "\n";
for my $e ('[cwfref](#cwfref)', '[round record](#round-record)', 'keepalive ref → [cwfref](#cwfref)') {
    print "index '$e': ", (index($s, $e) >= 0 ? 'yes' : 'NO'), "\n";
}
my @built = grep { /attestation|`manual`/ && !/not built|were it built/ } split /\n\n/, $s;
print "paragraphs naming attestation/manual without 'not built': ", scalar(@built), "\n";
print "  $_\n---\n" for @built;
print "unkeyed stated: ", ($s =~ /unkeyed: detection, not authentication/ ? 'yes' : 'NO'), "\n";
print "sweep local stated: ", ($s =~ /The sweep is local/ ? 'yes' : 'NO'), "\n";
