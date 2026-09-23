#!/usr/bin/env perl
#
# atomic-write-fchmod.t — atomic_write_text sets the mode on the OPEN HANDLE
# (fchmod), never by the temp file's name (Task 281 round 3/4).
#
# The name sits in a directory another same-uid process may write; a by-name
# chmod follows a symlink swapped in there to any file that uid owns, and the
# unsandboxed hooks reach this code. The final mode is the same either way, so
# a mode assertion cannot tell the two apart — and there is no seam to swap the
# name between the write and the chmod. So chmod is overridden before
# CWF::ArtefactHelpers compiles, and every call's target is recorded: a handle
# passes, a string fails.
#
# Isolation: writes only under a throwaway tempdir.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";

our @CHMOD_TARGETS;
BEGIN {
    *CORE::GLOBAL::chmod = sub {
        my ($mode, @targets) = @_;
        push @CHMOD_TARGETS, @targets;
        return CORE::chmod($mode, @targets);
    };
}
use CWF::ArtefactHelpers qw(atomic_write_text);

my $t = tempdir(CLEANUP => 1);
atomic_write_text("$t/out", "data\n", mode => 0640);

is(scalar @CHMOD_TARGETS, 1, 'one chmod');
ok(ref $CHMOD_TARGETS[0], 'on the open handle, not on the temp file\'s name');
is((stat "$t/out")[2] & 07777, 0640, 'and the file has the requested mode');

done_testing();
