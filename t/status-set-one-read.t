#!/usr/bin/env perl
#
# status-set-one-read.t — TC-10's read-count half.
#
# Its own file because the assertion needs `*CORE::GLOBAL::open` installed
# BEFORE CWF::TaskState is compiled: `open` is resolved at compile time, so an
# override installed inside a subtest intercepts nothing and silently counts
# zero. (Measured — an earlier version of this case sat in t/fence-convergence.t
# and reported 0 opens for that reason.)
#
# WHY COUNT READS AT ALL. status_set no longer calls fence_unclosed: it holds
# the lines already, so class 3 (unclosed fence) comes from fence_map over those
# lines and class 4 (cannot read) from the checked slurp. The whole value of
# that change is the removed second read — and a test that checks only the six
# messages passes IDENTICALLY against the superseded two-read form, so it cannot
# see the thing it exists to verify.
use strict;
use warnings;
use utf8;

our $OPENS = 0;
our $WATCH;

BEGIN {
    *CORE::GLOBAL::open = sub (*;$@) {
        $OPENS++ if defined $WATCH && @_ >= 3 && defined $_[2] && $_[2] eq $WATCH;
        return @_ >= 3 ? CORE::open($_[0], $_[1], @_[2 .. $#_])
             : @_ == 2 ? CORE::open($_[0], $_[1])
             :           CORE::open($_[0]);
    };
}

use Test::More;
use Encode qw(encode);
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::TaskState ();

my $tmp = tempdir(CLEANUP => 1);

sub write_wf {
    my ($name, $content) = @_;
    my $p = "$tmp/$name";
    open my $fh, '>:raw', $p or die "$p: $!";
    print $fh encode('UTF-8', $content) or die;
    close $fh or die;
    return $p;
}

subtest 'the override actually intercepts' => sub {
    plan tests => 1;

    # Without this, a broken override reports 0 opens and the real assertion
    # below reads as a pass. Absence of evidence is not evidence.
    my $probe = write_wf('probe.md', "x\n");
    local $WATCH = $probe;
    local $OPENS = 0;
    open my $fh, '<', $probe or die;
    close $fh;
    is($OPENS, 1, 'a plain three-arg open on the watched path is counted');
};

subtest 'status_set opens the target exactly ONCE on the failure path' => sub {
    plan tests => 2;

    # An unclosed fence swallows the **Status** line, so this is the class-3
    # path: the one that used to take a second read through fence_unclosed.
    my $p = write_wf('unclosed.md',
        "# T\n\n```\n## Status\n**Status**: Backlog\n");

    local $WATCH = $p;
    local $OPENS = 0;
    my $err = '';
    eval { CWF::TaskState::status_set($p, 'Finished'); 1 } or $err = "$@";

    like($err, qr/[Uu]nclosed code fence/, 'class 3 is reported');
    is($OPENS, 1, 'and the target was opened exactly once');
};

subtest 'status_set opens the target exactly ONCE on the success path too' => sub {
    plan tests => 2;

    my $p = write_wf('ok.md', "# T\n\n## Status\n**Status**: Backlog\n");

    local $WATCH = $p;
    local $OPENS = 0;
    is(CWF::TaskState::status_set($p, 'Finished'), 1, 'the write succeeds');
    # The write itself goes through atomic_write_text, which opens a TEMP file
    # in the same directory and renames — so the target is never opened for
    # writing, and one read is the whole count.
    is($OPENS, 1, 'one read, one rename, no re-read');
};

done_testing();
