package CWFTest::NoChild;
#
# Makes `fork` or `pipe` fail for CWF::IO::call_in_child, and for nothing else in the process.
# Load it before CWF::IO is compiled:
#
#   perl -It/lib -MCWFTest::NoChild=fork SCRIPT
#
use strict;
use warnings;
use utf8;
use Errno ();

my %fail;
sub import { my (undef, @names) = @_; $fail{$_} = 1 for @names; return }

sub _refused {
    my ($name) = @_;
    my $from = (caller(2))[3];
    return 0 unless $fail{$name} && defined $from && $from eq 'CWF::IO::call_in_child';
    $! = Errno::EAGAIN();
    return 1;
}

BEGIN {
    no warnings 'once';
    *CORE::GLOBAL::fork = sub () { return _refused('fork') ? undef : CORE::fork() };
    *CORE::GLOBAL::pipe = sub (**) { return _refused('pipe') ? undef : CORE::pipe($_[0], $_[1]) };
}

1;
