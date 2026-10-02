package CWFTestShim::HideDuringWalk;
#
# CWFTestShim::HideDuringWalk - the status view's "named task yields no row"
# race (Task 289.3, S2): a task directory that the walk does not see but
# resolution, which runs after it, does.
#
# Loaded through PERL5OPT -M ahead of the script; its INIT block replaces the
# enumerate_tasks that CWF::StatusAggregator::Core::view_scope imports and
# calls with a wrapper that renames the
# directory named in $ENV{CWF_TEST_HIDE_DIR} away for the walk and back after it.
#
use strict;
use warnings;
use utf8;

INIT {
    my $dir = $ENV{CWF_TEST_HIDE_DIR} // '';
    die "CWFTestShim::HideDuringWalk: CWF_TEST_HIDE_DIR is not a directory\n" unless -d $dir;
    # A dot-name: the walker never lists one, where `<dir>.hidden` would still
    # parse as the same task.
    (my $away = $dir) =~ s{([^/]+)\z}{.hidden-$1};
    my $orig = \&CWF::StatusAggregator::Core::enumerate_tasks;
    no warnings 'redefine';
    *CWF::StatusAggregator::Core::enumerate_tasks = sub {
        rename $dir, $away or die "hide $dir: $!\n";
        my @r;
        my $ok = eval { @r = $orig->(@_); 1 };
        my $err = $@;
        rename $away, $dir or die "unhide $dir: $!\n";
        die $err unless $ok;
        return @r;
    };
}

1;
