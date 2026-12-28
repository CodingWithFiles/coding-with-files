package CWFTest::PrivacyFixtures;
#
# The privacy tests' shared fixtures (Task 317): a repository wired to this
# install's cwf-privgrep, and a preserved report with its round record.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Path qw(make_path);
use FindBin;
use Cwd ();
use CWFTest::Fixtures qw(run_cmd write_file);
use JSON::PP ();
use CWF::Privacy ();
use CWF::ReportPreserve ();
use CWF::TaskState ();

our @EXPORT_OK = qw(link_scanner preserved_report trust_ledger);

my $REPO     = Cwd::realpath("$FindBin::Bin/..");
my $PRIVGREP = "$REPO/.cwf/scripts/command-helpers/cwf-privgrep";

# link_scanner($repo, $cfg, terms => "<line>\n") -> $cfg: a privgrep
# configuration at $cfg (made by its `init`, with the terms file when given,
# 0600), and $repo's scanner, rules and lib linked to this install's. The
# project's privacy block is the caller's.
sub link_scanner {
    my ($repo, $cfg, %o) = @_;
    run_cmd({ chdir => $repo }, $PRIVGREP, '--config', $cfg, 'init');
    write_file("$cfg/terms", $o{terms}, 0600) if defined $o{terms};
    make_path("$repo/.cwf/scripts/command-helpers", "$repo/.cwf/privgrep");
    symlink $PRIVGREP, "$repo/.cwf/scripts/command-helpers/cwf-privgrep" or die "$!\n";
    symlink "$REPO/.cwf/privgrep/rules", "$repo/.cwf/privgrep/rules" or die "$!\n";
    symlink "$REPO/.cwf/lib", "$repo/.cwf/lib" unless -e "$repo/.cwf/lib";
    return $cfg;
}

# trust_ledger($repo): the settings that make $repo's acceptance ledger trusted,
# ignored by git so that they are no change of the test's.
sub trust_ledger {
    my ($repo) = @_;
    write_file("$repo/.claude/settings.json", JSON::PP->new->encode(
        { sandbox => { enabled => JSON::PP::true },
          permissions => { deny => [@CWF::Privacy::ACCEPTANCE_LEDGER_DENIES] } }));
    write_file("$repo/.git/info/exclude", "/.claude/\n");
    return;
}

# preserved_report($repo, key => $key, body => $text, answer => $line) -> $rel:
# task 9's v2.2 phase files, a preserved security report of the f- round $key
# holding $body, and its round record carrying the report's body bound.
# `answer`, when given, is written into the Author Response region after the
# bound is taken, as an author would.
sub preserved_report {
    my ($repo, %o) = @_;
    my $task = 'implementation-guide/9-feature-x';
    my $dir  = "$task/changeset-reviews/implementation-exec/$o{key}";
    write_file("$repo/$task/$_", "# T\n\n## Task Reference\n- **Template Version**: 2.2\n\n"
                               . "## Status\n**Status**: In Progress\n")
        for qw(a-task-plan.md f-implementation-exec.md);
    my $run = { family => 'changeset', phase => 'implementation-exec', task_num => '9',
                rev => 'a' x 40, key => $o{key}, over_cap => 'no' };
    my $report = CWF::ReportPreserve::compose_header($run, 'security', 'findings') . "\n$o{body}";
    my ($record, $why) = CWF::TaskState::compose_round(
        family => 'changeset', task => '9', letter => 'f', version => '2.2',
        start => 'a' x 40, end => 'b' x 40,
        lenses => [['security', 'findings',
                    { count => 1, security => [], body => CWF::ReportPreserve::body_bound($report) }]]);
    die "compose_round: $why\n" unless defined $record;
    $report =~ s/(# Author Response\n)/$1\n$o{answer}/ if defined $o{answer};
    write_file("$repo/$dir/security.md", $report);
    write_file("$repo/$dir/round", $record);
    return "$dir/security.md";
}

1;
