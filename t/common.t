#!/usr/bin/env perl
#
# common.t - Unit tests for CWF::Common
#
use strict;
use warnings;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

BEGIN { use_ok('CWF::Common', qw(check_perl5opt format_error parse_semver version_cmp generate_slug)) }

#==============================================================================
# check_perl5opt()
#==============================================================================

subtest 'check_perl5opt() - warns when PERL5OPT missing -C' => sub {
    plan tests => 1;

    local $ENV{PERL5OPT} = '';
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, @_ };
    CWF::Common::check_perl5opt();
    ok(@warnings > 0, 'emits warning when PERL5OPT does not contain -C');
};

subtest 'check_perl5opt() - no warning when PERL5OPT contains -C' => sub {
    plan tests => 1;

    local $ENV{PERL5OPT} = '-CDSLA';
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, @_ };
    CWF::Common::check_perl5opt();
    is(scalar @warnings, 0, 'no warning when PERL5OPT contains -C');
};

subtest 'check_perl5opt() - warns when PERL5OPT is undef' => sub {
    plan tests => 1;

    local $ENV{PERL5OPT};
    delete $ENV{PERL5OPT};
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, @_ };
    CWF::Common::check_perl5opt();
    ok(@warnings > 0, 'emits warning when PERL5OPT is unset');
};

#==============================================================================
# format_error()
#==============================================================================

subtest 'format_error() - message only' => sub {
    plan tests => 2;

    my $out = format_error('validation', 'Invalid task path');
    like($out, qr/Invalid task path/, 'contains the error message');
    unlike($out, qr/Usage:/, 'no Usage line when usage omitted');
};

subtest 'format_error() - message with usage' => sub {
    plan tests => 2;

    my $out = format_error('validation', 'Missing argument', 'script <task-path>');
    like($out, qr/Missing argument/, 'contains the error message');
    like($out, qr/Usage:.*script <task-path>/s, 'contains the usage string');
};

subtest 'format_error() - type parameter is not in output' => sub {
    plan tests => 1;

    # $type is accepted but not currently surfaced in the formatted string
    my $out = format_error('security', 'Hash mismatch');
    like($out, qr/Hash mismatch/, 'error message appears in output');
};

#==============================================================================
# parse_semver()
#==============================================================================

subtest 'parse_semver() - valid input returns numeric triple' => sub {
    plan tests => 4;

    my @p = parse_semver('v1.0.113');
    is_deeply(\@p, [1, 0, 113], 'v1.0.113 → (1,0,113)');

    # Verify numeric coercion (regression guard for cwf-manage's filter_releases)
    use Scalar::Util qw(looks_like_number);
    ok(looks_like_number($p[0]), 'major is numeric');
    ok(looks_like_number($p[1]), 'minor is numeric');
    ok(looks_like_number($p[2]), 'patch is numeric');
};

subtest 'parse_semver() - invalid inputs return empty list' => sub {
    plan tests => 6;

    is_deeply([parse_semver('')],          [], 'empty string → ()');
    is_deeply([parse_semver(undef)],       [], 'undef → ()');
    is_deeply([parse_semver('1.0.113')],   [], 'no v-prefix → ()');
    is_deeply([parse_semver('v1.0')],      [], 'missing patch → ()');
    is_deeply([parse_semver('vfoo')],      [], 'non-numeric → ()');
    is_deeply([parse_semver('v1.0.0-rc1')],[], 'pre-release suffix → ()');
};

#==============================================================================
# version_cmp()
#==============================================================================

subtest 'version_cmp() - ordering' => sub {
    plan tests => 5;

    is(version_cmp('v1.0.113', 'v1.0.97'),  1, 'v1.0.113 > v1.0.97 (numeric, not lexical)');
    is(version_cmp('v1.0.113', 'v1.0.113'), 0, 'equal');
    is(version_cmp('v1.0.97',  'v1.0.113'),-1, 'v1.0.97 < v1.0.113');
    is(version_cmp('v1.0.5',   'v1.0.50'), -1, 'v1.0.5 < v1.0.50 (numeric, not lexical)');
    is(version_cmp('v0.2.1',   'v1.0.0'),  -1, 'v0.2.1 < v1.0.0');
};

subtest 'version_cmp() - mixed lengths default missing components to 0' => sub {
    plan tests => 3;

    is(version_cmp('v1.0.0', 'v1.0'),   0, 'v1.0.0 == v1.0');
    is(version_cmp('v1.0',   'v1.0.0'), 0, 'v1.0 == v1.0.0');
    is(version_cmp('v1.0.1', 'v1.0'),   1, 'v1.0.1 > v1.0');
};

subtest 'version_cmp() - works without v-prefix' => sub {
    plan tests => 2;

    is(version_cmp('1.0.113', '1.0.97'), 1, 'works on bare semver');
    is(version_cmp('v1.0.0',  '1.0.0'),  0, 'mixed prefix and bare');
};

#==============================================================================
# generate_slug()
#==============================================================================

subtest 'generate_slug() - basic ASCII transformation' => sub {
    plan tests => 4;
    is(generate_slug('Hello World'),       'hello-world',     'lowercase + space-to-hyphen');
    is(generate_slug('FooBarBaz'),         'foobarbaz',       'no spaces, just lowercase');
    is(generate_slug('Add a Feature'),     'add-a-feature',   'multi-word');
    is(generate_slug(''),                  '',                'empty input → empty output');
};

subtest 'generate_slug() - punctuation and special characters' => sub {
    plan tests => 4;
    is(generate_slug('Add Settings.json Merge'), 'add-settingsjson-merge',
        'punctuation dropped (period inside settings.json)');
    is(generate_slug('Foo! Bar? Baz.'),   'foo-bar-baz',     'trailing punctuation dropped');
    is(generate_slug('Test (parens)'),    'test-parens',     'parens dropped');
    is(generate_slug('A/B/C'),            'abc',             'slashes dropped, no separator added');
};

subtest 'generate_slug() - whitespace collapsing' => sub {
    plan tests => 3;
    is(generate_slug('Foo    Bar'),       'foo-bar',         'multiple spaces → single hyphen');
    is(generate_slug('  Leading'),        'leading',         'leading whitespace stripped');
    is(generate_slug('Trailing  '),       'trailing',        'trailing whitespace stripped');
};

subtest 'generate_slug() - hyphen handling' => sub {
    plan tests => 4;
    is(generate_slug('---foo---'),        'foo',             'leading/trailing hyphens stripped');
    is(generate_slug('foo--bar'),         'foo-bar',         'consecutive hyphens collapsed');
    is(generate_slug('foo - bar'),        'foo-bar',         'hyphen with surrounding spaces');
    is(generate_slug('-'),                '',                'lone hyphen → empty');
};

subtest 'generate_slug() - non-ASCII characters dropped' => sub {
    plan tests => 2;
    is(generate_slug('Café Latte'),       'caf-latte',       'é dropped (not in [a-z0-9])');
    is(generate_slug('foo — bar'),        'foo-bar',         'em-dash dropped, surrounding hyphens collapsed');
};

#==============================================================================
# Changeset-review roster, validator, path formula, diagnostics (Task 239)
#==============================================================================

subtest 'changeset_reviewers() - the roster' => sub {
    plan tests => 2;
    my @r = CWF::Common::changeset_reviewers();
    is(scalar @r, 5, 'five changeset reviewers');
    is_deeply([@r], [qw(best-practice improvements misalignment robustness security)],
              'lexical order, matching security-review-classify output order');
};

subtest 'is_changeset_reviewer() - exact membership, not a pattern' => sub {
    plan tests => 9;
    ok(CWF::Common::is_changeset_reviewer($_), "$_ validates")
        for CWF::Common::changeset_reviewers();
    ok(!CWF::Common::is_changeset_reviewer(''),        'empty name rejected');
    ok(!CWF::Common::is_changeset_reviewer(undef),     'undef rejected');
    ok(!CWF::Common::is_changeset_reviewer('../etc'),  'traversal rejected');
    ok(!CWF::Common::is_changeset_reviewer('sec/urity'), 'slash rejected');
};

subtest 'reviewer_from_agent_type() - the lazy-quantifier hole is closed' => sub {
    plan tests => 7;
    is(CWF::Common::reviewer_from_agent_type('cwf-security-reviewer-changeset'),
       'security', 'security agent_type maps to bare name');
    is(CWF::Common::reviewer_from_agent_type('cwf-best-practice-reviewer-changeset'),
       'best-practice', 'a hyphenated reviewer name round-trips');
    # The defect this replaces: `\Acwf-([a-z-]+?)-reviewer-changeset\z` matched
    # this string, capturing `a` — a name that is not a reviewer at all.
    is(CWF::Common::reviewer_from_agent_type('cwf-a-reviewer-changeset-reviewer-changeset'),
       undef, 'doubled infix rejected (was accepted by the lazy-quantifier pattern)');
    is(CWF::Common::reviewer_from_agent_type('cwf-../etc-reviewer-changeset'),
       undef, 'traversal in the name rejected');
    is(CWF::Common::reviewer_from_agent_type('cwf-explore-reviewer-changeset'),
       undef, 'well-formed shape but not on the roster');
    is(CWF::Common::reviewer_from_agent_type('general-purpose'), undef, 'non-reviewer type');
    is(CWF::Common::reviewer_from_agent_type(undef), undef, 'undef rejected');
};

subtest 'review_report_path() - one spelling of the report filename' => sub {
    plan tests => 5;
    is(CWF::Common::review_report_path('/s', 'security', 'implementation-exec'),
       '/s/security-review-output-implementation-exec.out', 'formula');
    # Must match what security-review-classify's discovery regex parses back out.
    # The classifier applies its regex to a readdir BASENAME, so compare on that.
    my $p = CWF::Common::review_report_path('/s', 'best-practice', 'testing-exec');
    (my $base = $p) =~ s{\A.*/}{};
    my ($back) = $base =~ /^(.+)-review-output-testing-exec\.out$/;
    is($back, 'best-practice', 'round-trips through the classifier discovery regex');
    is(CWF::Common::review_report_path('/s', 'bogus', 'implementation-exec'),
       undef, 'unvalidated reviewer forms no path');
    is(CWF::Common::review_report_path('/s', 'security', '../..'),
       undef, 'traversal in phase forms no path');
    is(CWF::Common::review_report_path('', 'security', 'implementation-exec'),
       undef, 'empty dir forms no path');
};

subtest 'append_diagnostic() - 0600, no symlink, fail-open' => sub {
    plan tests => 6;
    require File::Temp;
    my $dir = File::Temp->newdir();
    my $log = "$dir/diag.log";

    ok(CWF::Common::append_diagnostic($log, 'first'),  'writes a line');
    ok(CWF::Common::append_diagnostic($log, "second\n"), 'appends, trailing newline tolerated');
    open my $fh, '<', $log or die $!;
    my @lines = <$fh>;
    close $fh;
    is_deeply([@lines], ["first\n", "second\n"], 'one line each, appended in order');
    is(sprintf('%04o', (stat $log)[2] & 07777), '0600', 'created 0600');

    my $link = "$dir/link.log";
    symlink "$dir/target", $link or die $!;
    is(CWF::Common::append_diagnostic($link, 'nope'), 0, 'refuses to follow a symlink');
    ok(!-e "$dir/target", 'symlink target not created');
};

# The appender declares :encoding(UTF-8) rather than inheriting an ambient
# layer: callers interpolate repo-derived paths, so a non-ASCII path would put
# wide characters on a raw handle and warn — breaching the sub's documented
# "never dies, never warns" contract. Hooks are harness-launched and do not call
# check_perl5opt, so nothing in-process guarantees a default layer.
subtest 'append_diagnostic() - wide characters are encoded, not warned about' => sub {
    plan tests => 3;
    require File::Temp;
    my $dir = File::Temp->newdir();
    my $log = "$dir/diag.log";

    my @warnings;
    my $ok = do {
        local $SIG{__WARN__} = sub { push @warnings, $_[0] };
        CWF::Common::append_diagnostic($log, "capture skipped: /tmp/caf\x{e9}/task-1");
    };

    ok($ok, 'writes a line containing wide characters');
    is_deeply(\@warnings, [], 'no "Wide character in print" warning');

    open my $fh, '<:encoding(UTF-8)', $log or die $!;
    my $got = do { local $/; <$fh> };
    close $fh;
    is($got, "capture skipped: /tmp/caf\x{e9}/task-1\n",
       'round-trips as UTF-8, so the byte stream is well-formed');
};

done_testing();
