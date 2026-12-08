package CWFTest::ValidateTree;
#
# CWFTest::ValidateTree - the two task-tree validators' fixture trees and what
# they report (Task 289.4), shared by t/validate-walker.t and the one-off capture
# that produced t/data/validate-walker/golden.json from the unchanged
# validators. The literals are never re-captured: a change to a tree here is a
# change to what the guard compares, and shows in review as such.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename ();
use CWFTest::Fixtures qw(write_file run_cmd install_cwf add_phase_set_record);
use CWFTest::StatusTree qw(new_repo mk_task build_valid);
use CWF::Validate::Consistency ();
use CWF::Validate::Workflow ();
require CWF::WorkflowFiles::V21;

our @EXPORT_OK = qw(TREES build_tree observe);

# Both cutovers are set to their shipped defaults: same gates, but no "gate is
# OFF" note (Tasks 293, 318), which would perturb the pre-289.4 literals these
# trees are held to.
require CWF::TaskState;
my $CONFIG = qq({"supported-task-types":["feature","bugfix","hotfix","chore","discovery"],)
           . qq("versioning":{"major_minor":"v0.1"},"workflow":{"closure":{"preserve-cutover-task":)
           . CWF::TaskState::REVIEW_PRESERVE_CUTOVER()
           . qq(,"round-binding-cutover-task":) . CWF::TaskState::REVIEW_ROUND_BINDING_CUTOVER()
           . qq(}}}\n);

# name => sub ($base): what to add to `valid`. No tree carries a Consistency
# violation: its `file` and `fix` change by design (289.4 c- S4).
my %VARIANT = (
    'valid'            => sub {},
    'junk'             => sub {                   # TC-V3's digit-led non-task shape
        my ($b) = @_;
        write_file("$b/9x-junk/a-task-plan.md", "# x\n\n## Status\n**Status**: Backlog\n");
        write_file("$b/9x-junk/9x.1-y/a-task-plan.md", "# x\n\nno status\n");
    },
    'missing-status'   => sub {
        my ($b) = @_;
        write_file("$b/1-chore-a/a-task-plan.md", "# x\n\nno status\n");
        write_file("$b/2-feature-b/2.1-bugfix-c/b-requirements-plan.md", "# x\n\nno status\n");
    },
    'invalid-status'   => sub {
        my ($b) = @_;
        write_file("$b/10-feature-e/a-task-plan.md", "# x\n\n## Status\n**Status**: Done\n");
        write_file("$b/2-feature-b/2.1-bugfix-c/a-task-plan.md", "# x\n\n## Status\n**Status**: Done\n");
    },
    'off-set'          => sub {
        my ($b) = @_;
        write_file("$b/1-chore-a/c-design-plan.md", "# x\n\n## Status\n**Status**: Finished\n");
    },
    'recorded'         => sub {
        my ($b) = @_;
        add_phase_set_record("$b/2-feature-b", '2.1',
            @{ CWF::WorkflowFiles::V21::get_workflow_files('feature') });
    },
);

sub TREES { return sort keys %VARIANT }

# A repo holding tree $name, with this checkout's .cwf/ installed. Returns
# ($repo, $base), or () when git is unavailable.
sub build_tree {
    my ($name) = @_;
    my ($repo, $base) = new_repo() or return;
    write_file("$base/cwf-project.json", $CONFIG);
    build_valid('v2.1', $base);
    $VARIANT{$name}->($base);
    install_cwf($repo);
    return ($repo, $base);
}

# What the validators report for $repo, with $repo replaced by <REPO> and a
# carp's location by <SRC>:
# { lib => { consistency, workflow, off_set_files, off_set_scan, unrecorded,
#            malformed }, cmd => { exit, stdout, stderr } }.
sub observe {
    my ($repo) = @_;
    # A carp's source location moves with every edit to the module that carps.
    my $sub = sub { my ($s) = @_; $s =~ s/\Q$repo\E/<REPO>/g; $s =~ s/ at \S+ line \d+\.$/ at <SRC>./mg; $s };
    my $deep;
    $deep = sub {
        my ($x) = @_;
        return ref $x eq 'HASH'  ? { map { $_ => $deep->($x->{$_}) } keys %$x }
             : ref $x eq 'ARRAY' ? [ map { $deep->($_) } @$x ]
             : defined $x        ? $sub->($x) : undef;
    };
    my %lib;
    {
        local $SIG{__WARN__} = sub {};             # compare carps on undetermined dirs
        $lib{consistency}   = [ CWF::Validate::Consistency::validate($repo) ];
        $lib{workflow}      = [ CWF::Validate::Workflow::validate($repo) ];
        $lib{off_set_files} = [ CWF::Validate::Workflow::off_set_files() ];
        $lib{off_set_scan}  = CWF::Validate::Workflow::off_set_scan();
        $lib{unrecorded}    = CWF::Validate::Workflow::unrecorded_count();
        $lib{malformed}     = CWF::Validate::Workflow::malformed_type_headers();
    }
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($repo);
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/cwf-manage",
                                   'validate', '--verbose');
    return $deep->({ lib => \%lib, cmd => { exit => $rc, stdout => $out, stderr => $err } });
}

1;
