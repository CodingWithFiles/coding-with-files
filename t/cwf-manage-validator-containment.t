#!/usr/bin/env perl
#
# cwf-manage-validator-containment.t - one validator's failure costs only that
# validator (Task 295, FR2/FR3/NFR4).
#
# Each case installs this checkout's .cwf/ into a fixture repo, breaks ONE
# validator module in the fixture's copy, and runs the fixture's own
# cwf-manage validate. A broken module also draws its own SECURITY sha256 row,
# so the exit code alone proves nothing: each case asserts the internal-error
# row for the broken validator and that an untouched validator still reported.

use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git validate_repo commit_all run_cmd read_file write_file reseal
                         tap_utf8);
tap_utf8();

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $READER = '.cwf/scripts/command-helpers/cwf-markdown-reader';

sub fixture {
    my $repo = validate_repo() or plan skip_all => 'git unavailable';
    commit_all($repo, 'fixture base');
    return $repo;
}

# Insert $code as the first statement of `sub $sub` in the fixture's module.
sub break_sub {
    my ($repo, $module, $sub, $code) = @_;
    my $path = "$repo/.cwf/lib/CWF/Validate/$module.pm";
    my $text = read_file($path);
    $text =~ s/^(sub \Q$sub\E\s*\{)/$1 $code;/m or die "no sub $sub in $module.pm";
    chmod 0600, $path;
    write_file($path, $text);
}

sub append_to {
    my ($repo, $module, $code) = @_;
    my $path = "$repo/.cwf/lib/CWF/Validate/$module.pm";
    chmod 0600, $path;
    write_file($path, read_file($path) . $code);
}

# Replace the reader with a stub that announces every spawn, and record the
# stub's hash in the fixture manifest, so the reader is "verified" exactly
# when the Security validators say nothing against it.
sub stub_reader {
    my ($repo) = @_;
    my $marker = "$repo/reader-was-spawned";
    my $body = "#!/usr/bin/env perl\nopen my \$m, '>', '$marker'; close \$m;\nprint '[]';\nexit 1;\n";
    chmod 0700, "$repo/$READER";
    write_file("$repo/$READER", $body);
    chmod 0500, "$repo/$READER";
    chmod 0600, "$repo/.cwf/security/script-hashes.json";
    reseal($repo, $READER);
    return $marker;
}

sub validate {
    my ($repo) = @_;
    my ($exit, $out, $err) = run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/cwf-manage", 'validate');
    return ($exit, $out, $err);
}

# The block of the internal-error row for $category, or undef.
sub internal_error_row {
    my ($out, $category) = @_;
    # A row is its `[CATEGORY] file` line plus the indented lines under it; log
    # lines can precede it with no blank line between.
    while ($out =~ /^(\[\Q$category\E\] [^\n]*\n(?:  [^\n]*\n)*)/mg) {
        my $row = $1;
        return $row if $row =~ /^  Actual:\s+internal-error/m;
    }
    return undef;
}

subtest 'TC-B1: a die whose value is false and empty is reported as unknown' => sub {
    my $repo = fixture();
    break_sub($repo, 'Templates', 'validate', q{die bless({}, 'T295::Empty')});
    append_to($repo, 'Templates',
        qq{\npackage T295::Empty;\nuse overload '""' => sub { '' }, 'bool' => sub { 0 }, fallback => 1;\n1;\n});
    my ($exit, $out) = validate($repo);
    isnt($exit, 0, 'validate exits non-zero');
    my $row = internal_error_row($out, 'TEMPLATES');
    ok($row, 'a TEMPLATES internal-error row is reported') or diag $out;
    like($row // '', qr/^  Actual:\s+internal-error: unknown$/m, 'its detail is "unknown"');
    like($out, qr/^\[SECURITY\] /m, 'the Security report is still printed');
};

subtest 'TC-B2: a die with a reference is one line' => sub {
    my $repo = fixture();
    break_sub($repo, 'Agents', 'validate', q{die { ref => 1 }});
    my ($exit, $out) = validate($repo);
    isnt($exit, 0, 'validate exits non-zero');
    my $row = internal_error_row($out, 'AGENTS');
    ok($row, 'an AGENTS internal-error row is reported') or diag $out;
    like($row // '', qr/^  Actual:\s+internal-error: HASH\(0x[0-9a-f]+\)$/m, 'the reference is stringified on one line');
};

subtest 'TC-B3: a module that will not compile costs only its validator' => sub {
    my $repo = fixture();
    append_to($repo, 'Hooks', "\nsub {{{ broken\n");
    my ($exit, $out) = validate($repo);
    isnt($exit, 0, 'validate exits non-zero');
    ok(internal_error_row($out, 'HOOKS'), 'a HOOKS internal-error row is reported') or diag $out;
    like($out, qr/^\[SECURITY\] /m, 'the Security report is still printed');
};

subtest 'TC-B4: a die message is reported as one line, control bytes replaced' => sub {
    my $repo = fixture();
    break_sub($repo, 'TemplateRefs', 'validate', q{die "a\x1b[31mb\nsecond line\n"});
    my ($exit, $out) = validate($repo);
    my $row = internal_error_row($out, 'TEMPLATE_REFS');
    ok($row, 'a TEMPLATE_REFS internal-error row is reported') or diag $out;
    like($row // '', qr/^  Actual:\s+internal-error: a\?\[31mb$/m, 'first line only, ESC replaced');
    unlike($out, qr/second line/, 'the second line is not printed');
    unlike($out, qr/\x1b/, 'no raw ESC byte reaches stdout');
};

for my $case (
    [ 'e0', undef,                        0 ],
    [ 'e1', ['validate'],                 1 ],
    [ 'e2', ['validate_install_manifest'], 1 ],
    [ 'e3', ['validate', 'validate_install_manifest'], 1 ],
) {
    my ($id, $subs, $broken) = @$case;
    subtest "TC-B5$id: the reader gate with " . ($subs ? join('+', @$subs) . ' dying' : 'no Security failure') => sub {
        my $repo = fixture();
        my $marker = stub_reader($repo);
        break_sub($repo, 'Security', $_, q{die "boom\n"}) for @{ $subs // [] };
        my ($exit, $out) = validate($repo);
        if (!$broken) {
            ok(-e $marker, 'control: a verified reader is spawned') or diag $out;
            return;
        }
        ok(!-e $marker, 'the reader is never spawned');
        like($out, qr/^\[SECTION_REFS\] .*\n  Field:\s+checker skipped$/m,
             'SectionRefs is reported as skipped') or diag $out;
        ok(internal_error_row($out, 'SECURITY'), 'a SECURITY internal-error row is reported');
        isnt($exit, 0, 'validate exits non-zero');
    };
}

subtest 'TC-B6: a broken tree raised inside a contained validator still exits 65' => sub {
    my $repo = fixture();
    break_sub($repo, 'Workflow', 'validate',
        q{CWF::TaskPath::broken_tree([{ rule => 'duplicate', entry => '5-x-a', level => 'implementation-guide' }])});
    my ($exit, $out, $err) = validate($repo);
    is($exit, 65, 'exit 65');
    like($out, qr/^\[SECURITY\] /m, 'the Security report is printed');
    ok(!internal_error_row($out, 'WORKFLOW'), 'the broken tree was not contained as an internal error');
};

subtest 'TC-B7: a contained Security failure is part of the exit-65 report' => sub {
    my $repo = fixture();
    break_sub($repo, 'Security', 'validate', q{die "boom\n"});
    break_sub($repo, 'Workflow', 'validate',
        q{CWF::TaskPath::broken_tree([{ rule => 'duplicate', entry => '5-x-a', level => 'implementation-guide' }])});
    my ($exit, $out) = validate($repo);
    is($exit, 65, 'exit 65');
    ok(internal_error_row($out, 'SECURITY'), 'the SECURITY internal-error row is printed') or diag $out;
};

# Task 307 D5 replaced "Workflow failed, so no baseline" with per-source loss:
# the Workflow source is dropped (no record, no stale entry), the rest apply.
subtest 'TC-B8: a failed Workflow validator costs only its own baseline kinds' => sub {
    my $repo = fixture();
    break_sub($repo, 'Workflow', 'validate', q{die "boom\n"});
    my ($exit, $out) = validate($repo);
    ok(internal_error_row($out, 'WORKFLOW'), 'a WORKFLOW internal-error row is reported') or diag $out;
    unlike($out, qr/phase baseline not applied/, 'the baseline is not reported as failed');
    unlike($out, qr/is stale/, 'and no entry is called stale');
};

subtest 'TC-B9: the drift note needs only the hash check, not the install-manifest check' => sub {
    my $repo = fixture();
    my $script = "$repo/.cwf/scripts/command-helpers/task-workflow.d/next-num";   # recorded 0500
    chmod 0400, $script or die "chmod: $!";
    break_sub($repo, 'Security', 'validate_install_manifest', q{die "boom\n"});
    my ($exit, $out) = validate($repo);
    ok(internal_error_row($out, 'SECURITY'), 'the install-manifest failure is reported') or diag $out;
    like($out, qr/sit BELOW their recorded permissions.*next-num/,
         'the under-permissive note still prints');
};

done_testing();
