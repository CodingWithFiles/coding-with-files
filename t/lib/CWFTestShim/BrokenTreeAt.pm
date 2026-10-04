package CWFTestShim::BrokenTreeAt;
#
# CWFTestShim::BrokenTreeAt - make one named function throw a broken task tree
# (Task 289.2, TC-4.3), so a test can drive a script's own catch-all eval.
#
# Loaded through PERL5OPT -M ahead of the script; its INIT block replaces the
# function named in $ENV{CWF_TEST_BROKEN_AT} after the script has compiled. The
# object is thrown with the trap's rules: as itself when the trap is set,
# otherwise as broken_tree's exit 65. Its entry name carries the unreadable
# prefix text, which is what a text-matching trap would mistake it for.
#
# With CWF_TEST_DIE_MSG set, the function dies with that text instead (Task
# 289.5, TC-1d): a plain error, for a trap that must pass on anything not its own.
#
use strict;
use warnings;
use utf8;

INIT {
    my $target = $ENV{CWF_TEST_BROKEN_AT} // '';
    die "CWFTestShim::BrokenTreeAt: bad target '$target'\n" unless $target =~ /\A[\w:]+\z/;
    my $msg = $ENV{CWF_TEST_DIE_MSG};
    # Load the target's module first: a caller that requires it at run time
    # (cwf-manage's validators, Task 295) would otherwise load it over the patch.
    (my $pkg = $target) =~ s/::\w+\z//;
    if ($pkg ne 'main') {
        (my $file = "$pkg.pm") =~ s{::}{/}g;
        require $file;
    }
    no strict 'refs';
    no warnings 'redefine';
    *{$target} = defined $msg ? sub { die "$msg\n" } : sub {
        CWF::TaskPath::broken_tree([ {
            rule  => 'bad-name',
            entry => '[CWF] TaskPath: unreadable directory: x',
            level => '/fixture',
        } ]);
    };
}

1;
