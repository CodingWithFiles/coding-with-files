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
    # A bareword handle (`open(STDIN, ...)` in CWF::IO's child setup) arrives as
    # its name, so it is turned back into the glob before CORE::open sees it.
    # Only the modes this test's callers use are forwarded, each as a literal,
    # so the override cannot open a pipe to a shell; any other mode dies.
    *CORE::GLOBAL::open = sub (*;$@) {
        # $_[0] itself, not a copy: `open(my $fh, ...)` fills the caller's
        # variable through the alias.
        my (undef, $mode, @rest) = @_;
        $OPENS++ if defined $WATCH && @rest && defined $rest[0] && $rest[0] eq $WATCH;
        my $h = (defined $_[0] && !ref $_[0])
              ? do { no strict 'refs'; \*{"main::$_[0]"} } : undef;
        $mode //= '';
        if (@rest) {
            return CORE::open($h // $_[0], '<', @rest) if $mode eq '<';
            return CORE::open($h // $_[0], '>', @rest) if $mode eq '>';
        } else {
            return CORE::open($h // $_[0], '-|')       if $mode eq '-|';
            return CORE::open($h // $_[0], '>&', $1)   if $mode =~ /\A>&(\d+)\z/;
        }
        die "status-set-one-read.t: open mode '$mode' is not forwarded\n";
    };
    # Reads go through CWF::IO::read_bytes, which opens with sysopen (Task 303.1).
    *CORE::GLOBAL::sysopen = sub (*$$;$) {
        $OPENS++ if defined $WATCH && defined $_[1] && $_[1] eq $WATCH;
        return @_ > 3 ? CORE::sysopen($_[0], $_[1], $_[2], $_[3])
             :          CORE::sysopen($_[0], $_[1], $_[2]);
    };
}

use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use CWF::TaskState ();
CWFTest::Fixtures::tap_utf8();

my $tmp = tempdir(CLEANUP => 1);

sub write_wf {
    my ($name, $content) = @_;
    my $p = "$tmp/$name";
    CWFTest::Fixtures::write_file($p, $content);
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
    # The write itself goes through write_text, which opens a TEMP file
    # in the same directory and renames — so the target is never opened for
    # writing, and one read is the whole count.
    is($OPENS, 1, 'one read, one rename, no re-read');
};

done_testing();
