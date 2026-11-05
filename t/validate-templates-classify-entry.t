#!/usr/bin/env perl
#
# validate-templates-classify-entry.t - The one property of
# CWF::Validate::Templates::classify_entry that cannot be observed through
# validate (CWF Task 262).
#
# validate is a push-if-truthy over classify_entry, so TC-V2..TC-V5 in
# t/validate-templates.t already pin the violation record's shape and every
# field value one frame up. What they cannot see is what a CLEAN entry returns:
# validate discards it either way. A bare `return;` yields the empty list, while
# `return undef` yields a one-element (undef) list — indistinguishable in scalar
# context, and the difference is what any future list-context caller rests on.
#
# This lives in its own file rather than in t/validate-templates.t: that file's
# `use CWF::Validate::Templates qw(validate);` would have to gain the new name,
# and against the unmodified module Exporter dies at IMPORT time, bailing the
# whole file. That would take the extraction's own control down with it.
#
use strict;
use warnings;
use utf8;
use Test::More tests => 2;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::Validate::Templates qw(classify_entry);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

my $root = tempdir(CLEANUP => 1);
my $type = 'feature';
my $dir  = "$root/.cwf/templates/$type";
make_path($dir, "$root/.cwf/templates/pool");

my $name = 'a-task-plan.md.template';
CWFTest::Fixtures::write_file("$root/.cwf/templates/pool/$name", "pool\n");
symlink("../pool/$name", "$dir/$name") or die "symlink: $!";

my @clean = classify_entry($dir, $type, $name);
is(scalar @clean, 0, 'a clean entry returns the empty list, not (undef)');

# The list-context counterpart of the case above, NOT record-shape coverage:
# t/validate-templates.t TC-V2..TC-V5 already pin the record's fields one frame
# up. What is asserted here is arity — one element, so the two branches differ
# in list context exactly as they do in scalar context.
my @bad = classify_entry($dir, $type, 'not-a-phase.template');
is(scalar @bad, 1, 'a violation returns a one-element list');
