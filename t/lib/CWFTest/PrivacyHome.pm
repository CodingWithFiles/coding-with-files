package CWFTest::PrivacyHome;
#
# Loaded into a child process (`perl -I t/lib -MCWFTest::PrivacyHome <script>`,
# or through PERL5OPT when git runs the child) so a CwF script run by a test
# reads its ~/.cwf from a temp home, never the owner's. CWF::Privacy finds the
# home through the user database, not $HOME, by design, so the test-only
# override lives here rather than in a production environment variable (Task
# 317). It sets CWF::ReportPreserve's hook BEFORE that module loads (the module
# keeps a value already set), so it loads nothing itself: a CwF module loaded
# from here would come from outside the install the privacy check verifies.
#
# The home is CWFTEST_PRIVACY_HOME, or the import argument
# (-MCWFTest::PrivacyHome=/abs/home), which survives a test that scrubs the
# child's environment but keeps PERL5OPT.
#
use strict;
use warnings;
use utf8;

sub import {
    my (undef, $arg) = @_;
    my $home = $ENV{CWFTEST_PRIVACY_HOME} // $arg;
    die "CWFTest::PrivacyHome: no absolute privacy home (CWFTEST_PRIVACY_HOME or an import argument)\n"
        unless defined $home && $home =~ m{\A/};
    no warnings 'once';
    $CWF::ReportPreserve::HOME_OF = sub { $home };
    # Seals read the account's own git config the same way (Task 333).
    $CWF::Seal::HOME = $home;
    return;
}

1;
