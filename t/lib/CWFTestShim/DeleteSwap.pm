package CWFTestShim::DeleteSwap;
#
# CWFTestShim::DeleteSwap - the test seam for task-workflow delete's final
# re-check (Task 289.2, S6).
#
# Loaded through PERL5OPT -M, ahead of the script. Its INIT block runs after the
# script's `use` lines have compiled, and wraps CWF::TaskPath::delete_blockers.
# On the SECOND call, which is delete's step-E re-check, it changes the target as
# $ENV{CWF_TEST_SWAP} says and then calls through. delete must call the function
# fully qualified for this to take: an imported copy is bound at compile time.
#
# Modes: replace (a clean directory in its place), link (a symlink inside it),
# task (a nested task inside it), dup (two subtasks sharing a number), chmod (mode
# 000), die (a plain error).
#
use strict;
use warnings;
use utf8;

my $calls = 0;

INIT {
    no warnings 'redefine';
    my $real = \&CWF::TaskPath::delete_blockers;
    *CWF::TaskPath::delete_blockers = sub {
        _act($ENV{CWF_TEST_SWAP} // '', $_[0]) if ++$calls == 2;
        return $real->(@_);
    };
}

sub _act {
    my ($mode, $dir) = @_;
    if ($mode eq 'replace') {
        rename $dir, "$dir.aside" or die "shim: rename $dir: $!\n";
        mkdir $dir or die "shim: mkdir $dir: $!\n";
    } elsif ($mode eq 'link') {
        symlink '/nonexistent', "$dir/appeared" or die "shim: symlink: $!\n";
    } elsif ($mode eq 'task') {
        mkdir "$dir/5.1-feature-z" or die "shim: mkdir: $!\n";
    } elsif ($mode eq 'dup') {
        for my $name (qw(5.1-bugfix-a 5.1-feature-b)) {
            mkdir "$dir/$name" or die "shim: mkdir $name: $!\n";
        }
    } elsif ($mode eq 'chmod') {
        chmod 0000, $dir or die "shim: chmod $dir: $!\n";
    } elsif ($mode eq 'die') {
        die "shim: injected failure\n";
    } else {
        die "shim: unknown CWF_TEST_SWAP mode '$mode'\n";
    }
    return;
}

1;
