#!/usr/bin/env perl
#
# common.t - Unit tests for CWF::Common
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();
use File::Temp ();
use Cwd ();
CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::Common', qw(format_error parse_semver version_cmp generate_slug)) }

#==============================================================================
# format_error()
#==============================================================================

subtest 'format_error() - message only' => sub {
    plan tests => 2;

    my $out = format_error('validation', 'Invalid task-num');
    like($out, qr/Invalid task-num/, 'contains the error message');
    unlike($out, qr/Usage:/, 'no Usage line when usage omitted');
};

subtest 'format_error() - message with usage' => sub {
    plan tests => 2;

    my $out = format_error('validation', 'Missing argument', 'script <task-num>');
    like($out, qr/Missing argument/, 'contains the error message');
    like($out, qr/Usage:.*script <task-num>/s, 'contains the usage string');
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
    plan tests => 9;

    is_deeply([parse_semver("v1.0.0\n")],  [], 'trailing newline → ()');
    is_deeply([parse_semver("v1.0.\x{0663}")], [], 'non-ASCII digit → ()');
    is_deeply([parse_semver("x\nv1.0.0")], [], 'a second line → ()');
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
    is(scalar @r, 6, 'six changeset reviewers');
    is_deeply([@r], [qw(best-practice improvements misalignment privacy robustness security)],
              'lexical order, matching security-review-classify output order');
};

subtest 'is_changeset_reviewer() - exact membership, not a pattern' => sub {
    plan tests => 10;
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
    my @lines = split /^/m, CWFTest::Fixtures::must_read_text($log);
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
# "never dies, never warns" contract. Hooks are harness-launched and may not
# call init_script, so nothing in-process guarantees a default layer.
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

    my $got = CWFTest::Fixtures::must_read_text($log);
    is($got, "capture skipped: /tmp/caf\x{e9}/task-1\n",
       'round-trips as UTF-8, so the byte stream is well-formed');
};

# ----- owned_and_private (Task 256) -----------------------------------------
# Net-new coverage: the predicate had NONE in its old home inside
# pretooluse-payload-capture. EVERY mode is set explicitly with chmod — this is
# a mode assertion, and a fixture inheriting the ambient umask would pass or
# fail for the wrong reason.
subtest 'owned_and_private — type, ownership and the group/other bits' => sub {
    plan tests => 10;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $base = "$tmp";

    my $dir = "$base/d";
    mkdir($dir) or die "mkdir $dir: $!";
    chmod(0700, $dir) or die "chmod $dir: $!";
    ok(CWF::Common::owned_and_private($dir, 1), 'owned 0700 dir passes as a dir');
    ok(!CWF::Common::owned_and_private($dir, 0), 'a dir fails the file check');

    my $file = "$base/f";
    CWFTest::Fixtures::write_file($file, '');
    chmod(0600, $file) or die "chmod $file: $!";
    ok(CWF::Common::owned_and_private($file, 0), 'owned 0600 file passes as a file');
    ok(!CWF::Common::owned_and_private($file, 1), 'a file fails the dir check');

    # Each of the six group/other bits fails on its own, not merely w+x together.
    # This strictness is exactly why the predicate must NOT be applied to $HOME
    # (HOME_MODE 0750 is a shipped default) — see resolve_home in tool-check-seed.
    for my $bit (0040, 0020, 0010, 0004, 0002, 0001) {
        chmod(0600 | $bit, $file) or die "chmod $file: $!";
        ok(!CWF::Common::owned_and_private($file, 0),
           sprintf('mode 0%03o fails (any group/other bit at all)', 0600 | $bit));
    }
    chmod(0600, $file) or die "chmod $file: $!";
};

subtest 'owned_and_private — symlink and absent both fail' => sub {
    plan tests => 3;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    ok(!CWF::Common::owned_and_private("$tmp/nope", 0), 'absent path fails');

    my $target = "$tmp/real";
    CWFTest::Fixtures::write_file($target, '');
    chmod(0600, $target) or die "chmod $target: $!";
    my $link = "$tmp/link";
    SKIP: {
        skip 'symlink unsupported here', 2 unless eval { symlink($target, $link); 1 } && -l $link;
        # lstat, so the symlink is judged as a symlink: it is neither S_IFREG
        # nor S_IFDIR, so both branches fail by construction.
        ok(!CWF::Common::owned_and_private($link, 0), 'symlink to a good file fails the file check');
        ok(!CWF::Common::owned_and_private($link, 1), 'symlink fails the dir check too');
    }
};

# ----- standing_requirements_path / md_section (Task 260) --------------------
# md_section is the ONE place the splice (template-copier-v2.1) and the check
# (plan-mechanical-check) obtain "the section". Two implementations differing by
# a trailing newline would produce a finding on every task that nobody wrote, so
# every disposition below is asserted here rather than at either callsite.

sub _write_md {
    my ($path, $text) = @_;
    CWFTest::Fixtures::write_file($path, $text);
    return $path;
}

subtest 'standing_requirements_path() - single resolution point' => sub {
    plan tests => 1;
    is(CWF::Common::standing_requirements_path('/x/.cwf'),
       '/x/.cwf/docs/conventions/standing-requirements.md',
       'resolves the convention beneath the passed .cwf root');
};

subtest 'md_section() - a matching section returns text and a correct range' => sub {
    plan tests => 4;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/a.md", <<'MD');
# Title

## Alpha

alpha body

## Target

target line one
target line two

## Omega

omega body
MD
    my ($err, $text, $first, $last) = CWF::Common::md_section($f, 'Target');
    is($err, undef, 'no error kind');
    is($text, "## Target\n\ntarget line one\ntarget line two\n", 'heading plus body, one trailing newline');
    is($first, 7, 'first line is the heading itself');
    # 10, not 11: the reader trims trailing blank lines from the section, so the
    # blank separating it from the next heading stays OUTSIDE the splice range.
    is($last, 10, 'last line is the last non-blank line of the section');
};

subtest 'md_section() - the --level 2 and --exact bounds' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);

    my $lvl3 = _write_md("$tmp/l3.md", "# T\n\n### Target\n\nbody\n");
    my ($err) = CWF::Common::md_section($lvl3, 'Target');
    is($err, 'nomatch', 'a level-3 heading of the same title does not match');

    # Without --exact the reader matches a case-insensitive SUBSTRING, so this
    # heading would match and a doubled block would be extracted at exit 0.
    my $sub = _write_md("$tmp/sub.md", "# T\n\n## Target Extended\n\nbody\n");
    ($err) = CWF::Common::md_section($sub, 'Target');
    is($err, 'nomatch', 'a heading merely containing the needle does not match');
};

# Which side of --exact is untrimmed matters, because the copier turns a
# 'nomatch' into an abort of ALL task creation. The FILE side is safe:
# the reader's heading grammar strips trailing whitespace from every captured
# title (CWF::MarkdownParser::heading_of), so reflowing the convention cannot
# break task creation. The NEEDLE side is not: --exact sets $needle = $title
# verbatim and compares eq (cwf-markdown-reader cmd_section). Both callsites pass a literal, so the hazard is
# bounded — but it is bounded by a fact worth pinning.
subtest 'md_section() - --exact trims the heading, not the needle' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/sp.md", "# T\n\n## Target \n\nbody\n");

    my ($err, $text) = CWF::Common::md_section($f, 'Target');
    is($err, undef, 'a trailing space after the heading in the FILE still matches');
    like($text, qr/\A\#\# Target\n/, 'and the emitted heading carries no trailing space');
};

# -n 1 CANNOT see a duplicate: the reader notes only indices that do not exist,
# so two matching headings give exit 0, the FIRST body and no note. The -n 2
# probe is the whole detection mechanism.
subtest 'md_section() - two duplicate level-2 headings return multiple' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/dup.md", "# T\n\n## Target\n\nfirst\n\n## Target\n\nsecond\n");
    my ($err) = CWF::Common::md_section($f, 'Target');
    is($err, 'multiple', 'a duplicate heading is detected, not silently resolved');
};

subtest 'md_section() - empty body is empty, not success' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/e.md", "# T\n\n## Target\n\n## Omega\n\nbody\n");
    my ($err) = CWF::Common::md_section($f, 'Target');
    is($err, 'empty', 'a heading with a gutted body is reported, not returned as text');
};

subtest 'md_section() - readfail on an unreadable file' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my ($err) = CWF::Common::md_section("$tmp/does-not-exist.md", 'Target');
    is($err, 'readfail', 'an absent file is a read failure, never an empty section');
};

# The case the overridable package variable exists for. $MARKDOWN_READER is
# derived from __FILE__ rather than $FindBin::Bin precisely so that it is
# fixed-path AND local-able; if it were caller-relative this test could not
# exist and every case above would resolve to t/cwf-markdown-reader.
# The disposition e-testing-plan.md named as the worst outcome, and the reason
# md_section decodes $? with POSIX::WIFEXITED rather than a bare `>> 8`: for a
# signal-killed child `>> 8` is 0, so a reader dying mid-write would present a
# TRUNCATED section as "exit 0, non-empty body" — spliced with no abort firing,
# and the deviation check comparing two differently-truncated captures.
# Produced portably by pointing the overridable reader at a script that emits a
# plausible partial section and then kills itself.
subtest 'md_section() - a signal-killed reader is readfail, not a short section' => sub {
    plan tests => 3;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/ok.md", "# T\n\n## Target\n\nbody line\n");

    my $fake = "$tmp/dying-reader";
    CWFTest::Fixtures::write_file($fake, "#!/usr/bin/env perl\n"
                  . "print \"    3  ## Target\\n\";\n"
                  . "\$| = 1;\n"
                  . "kill 'TERM', \$\$;\n"
                  . "sleep 5;\n", 0700);

    local $CWF::Common::MARKDOWN_READER = $fake;
    my ($err, $text) = CWF::Common::md_section($f, 'Target');
    is($err, 'readfail', 'signal death is a read failure');
    is($text, undef, 'and no partial section is returned');

    # Prove the fixture really died by signal rather than merely exiting
    # non-zero — otherwise this case would pass for the wrong reason, and the
    # bare `>> 8` it exists to reject would have handled it correctly.
    my (undef, $raw) = CWF::IO::run_quiet($fake);
    ok(($raw & 127) != 0 && ($raw >> 8) == 0,
       'the fixture dies on a signal, and `$? >> 8` really is 0 for it');
};

subtest 'md_section() - a missing reader is readfail, via the local override' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/ok.md", "# T\n\n## Target\n\nbody\n");

    ok(-x $CWF::Common::MARKDOWN_READER, 'the default reader resolves to an executable');

    local $CWF::Common::MARKDOWN_READER = "$tmp/no-such-reader";
    my ($err) = CWF::Common::md_section($f, 'Target');
    is($err, 'readfail', 'an unreachable reader is a read failure, not a nomatch');
};

# Normalisation is trailing whitespace per line and the final newline, and
# NOTHING else — leading indentation, blank lines and internal spacing all
# survive, because the splice and the check must agree on the same bytes.
subtest 'md_section() - normalisation is trailing whitespace and the final newline only' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $f = _write_md("$tmp/n.md", "# T\n\n## Target\n\n    indented   \n\nkept\t\n\n\n## Omega\n\nx\n");
    my (undef, $text) = CWF::Common::md_section($f, 'Target');
    is($text, "## Target\n\n    indented\n\nkept\n",
       'trailing whitespace stripped, indentation and blank lines kept, one final newline');
};

#==============================================================================
# capture_git()
#==============================================================================

# A stub `git` placed earlier on PATH. capture_git execs 'git' through execvp, so
# PATH decides which binary runs — which is the only reason signal death, the
# environment scrub and the stdin disposition are observable from a test at all.
sub _stub_git {
    my ($dir, $body) = @_;
    unless (-d $dir) {
        mkdir($dir) or die "mkdir $dir: $!";
    }
    CWFTest::Fixtures::write_file("$dir/git", "#!/usr/bin/env perl\n" . $body, 0700);
    return $dir;
}

# A repository carrying one distinctive config value, so a capture can be
# attributed to a specific repo without needing any commits.
sub _marked_repo {
    my ($dir, $marker) = @_;
    unless (-d $dir) {
        mkdir($dir) or die "mkdir $dir: $!";
    }
    CWF::IO::run_quiet('git', 'init', '-q', $dir) == 0 or die "git init $dir failed";
    CWF::IO::run_quiet('git', '-C', $dir, 'config', 'cwf.marker', $marker) == 0
        or die "git config in $dir failed";
    return $dir;
}

subtest 'capture_git() - a successful capture returns output, 0 and no detail' => sub {
    plan tests => 3;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $repo = _marked_repo("$tmp/r", 'alpha');
    my ($out, $code, $detail) =
        CWF::Common::capture_git({ chdir => $repo }, 'config', '--get', 'cwf.marker');
    is($out, "alpha\n", 'stdout is returned verbatim, newline and all');
    is($code, 0, 'exit 0');
    is($detail, undef, 'no detail on success');
};

subtest 'capture_git() - a non-zero exit is reported, not masked' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $repo = _marked_repo("$tmp/r", 'alpha');
    my ($out, $code) = CWF::Common::capture_git(
        { chdir => $repo, stderr => 'discard' }, 'rev-parse', '--verify', 'no/such/ref');
    isnt($code, 0, 'a failed rev-parse is a non-zero code');
    is($out, '', 'and stdout is empty rather than undef');
};

subtest 'capture_git() - a signalled child is -2 with the signal number, never 0' => sub {
    plan tests => 3;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin", "\$| = 1;\nprint \"partial\";\nkill 'TERM', \$\$;\nsleep 5;\n");

    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($out, $code, $detail) = CWF::Common::capture_git({}, 'whatever');
    is($code, -2, 'signal death is -2, not the 0 that `$? >> 8` would have given');
    is($detail, 15, 'and the detail carries the signal number');
    is($out, 'partial', 'the bytes written before the signal are still returned, possibly partial');
};

# A setting that hides a submodule must not reach a diff (Task 335).
subtest 'capture_git() - the submodule option goes right after a diff command, and nowhere else' => sub {
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin", "print join('|', \@ARGV);\n");
    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my $opt = '--ignore-submodules=untracked';
    my $run = sub { return scalar CWF::Common::capture_git({}, @_) };
    for my $cmd (qw(diff diff-tree diff-index diff-files log show)) {
        for my $pre ([], ['-c', 'x=y'], ['-C', 'dir'], ['--git-dir=x'], ['--git-dir', 'log'], ['--work-tree', 'x'],
                     ['--namespace', 'x'], ['--config-env', 'a=B'], ['--attr-source', 'x'],
                     ['--no-replace-objects', '-c', 'log', '--literal-pathspecs']) {
            is($run->(@$pre, $cmd, 'HEAD', '--', 'p'), join('|', @$pre, $cmd, $opt, 'HEAD', '--', 'p'), "@$pre $cmd");
        }
    }
    is($run->(@$_), join('|', @$_), "untouched: @$_")
        for ['status', 'log'], ['rev-parse', 'diff'], ['for-each-ref', '--format=log'], ['-c', 'log'], ['-c'],
            ['difftool'], [];
    is($run->('diff', '--ignore-submodules=none'), "diff|$opt|--ignore-submodules=none",
       "a caller's own value comes later, so it wins");
    my @args = ('diff', 'x');
    $run->(@args);
    is_deeply(\@args, ['diff', 'x'], "the caller's array is unchanged");
};

subtest 'capture_git() - scalar context returns stdout, not the code' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $repo = _marked_repo("$tmp/r", 'beta');
    my $out = CWF::Common::capture_git({ chdir => $repo }, 'config', '--get', 'cwf.marker');
    is($out, "beta\n", 'a scalar assignment binds the output');
};

subtest 'capture_git() - an unrecognised option croaks; a typo is never ignored' => sub {
    plan tests => 3;
    my $r = eval { CWF::Common::capture_git({ scrub => 1 }, 'version'); 1 };
    ok(!$r, 'an unknown key is fatal');
    like($@, qr/unrecognised option 'scrub'/, 'and names the key');

    eval { CWF::Common::capture_git({ stderr => 'tee' }, 'version'); 1 };
    like($@, qr/stderr must be/, 'an unimplemented stderr disposition is caller error too');
};

subtest 'capture_git() - stderr => merge captures stderr with stdout' => sub {
    plan tests => 2;
    my ($out, $code) = CWF::Common::capture_git({ stderr => 'merge' }, 'rev-parse', '--verify', 'no-such-ref-291');
    isnt($code, 0, 'git failed');
    like($out, qr/no-such-ref-291|fatal/, 'its stderr is in the captured output');
};

# The falsey spellings are the ones a lookup on a missing key or an uninitialised
# variable produces, so `||` would have substituted the default for exactly the
# values the croak exists to catch.
subtest 'capture_git() - a falsey stderr value croaks, it does not become the default' => sub {
    plan tests => 3;
    for my $bad ('', 0, '0') {
        eval { CWF::Common::capture_git({ stderr => $bad }, 'version'); 1 };
        like($@, qr/stderr must be/, "stderr => '$bad' is caller error");
    }
};

subtest 'capture_git() - stdout is raw bytes, never decoded' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin", "binmode STDOUT, ':raw';\nprint \"\\xc3\\xa9\\n\";\n");

    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($out) = CWF::Common::capture_git({}, 'whatever');
    is(length($out), 3, 'two UTF-8 bytes plus the newline, not one decoded character');
    is($out, "\xc3\xa9\n", 'and the bytes are the ones the child wrote');
};

subtest 'capture_git() - the child gets /dev/null on stdin, not the parent stream' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin", "my \@all = <STDIN>;\nprint scalar(\@all), \"\\n\";\n");

    my $feed = "$tmp/feed";
    CWFTest::Fixtures::write_file($feed, "one\ntwo\n");

    open my $oldin, '<&', \*STDIN or die "dup stdin: $!";
    open STDIN, '<', $feed or die "reopen stdin: $!";
    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($out) = CWF::Common::capture_git({}, 'whatever');
    open STDIN, '<&', $oldin or die "restore stdin: $!";

    is($out, "0\n", 'the child reads nothing, so it cannot eat a hook\'s harness JSON');
};

subtest 'capture_git() - the environment scrub is unconditional' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin",
        "for my \$n (qw(GIT_EXTERNAL_DIFF GIT_PAGER GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 GIT_CONFIG_PARAMETERS)) {\n"
      . "    print \"\$n=\", (defined \$ENV{\$n} ? \$ENV{\$n} : '<unset>'), \"\\n\";\n}\n");

    local $ENV{PATH}                  = "$bin:$ENV{PATH}";
    local $ENV{GIT_CONFIG_PARAMETERS} = "'diff.external=/bin/echo'";
    local $ENV{GIT_EXTERNAL_DIFF} = '/bin/sh';
    local $ENV{GIT_PAGER}         = 'cat';
    local $ENV{GIT_CONFIG_COUNT}  = '1';
    local $ENV{GIT_CONFIG_KEY_0}  = 'core.pager';
    local $ENV{GIT_CONFIG_VALUE_0}= 'sh -c evil';

    my ($out) = CWF::Common::capture_git({}, 'whatever');
    is($out, "GIT_EXTERNAL_DIFF=<unset>\nGIT_PAGER=<unset>\nGIT_CONFIG_COUNT=<unset>\n"
           . "GIT_CONFIG_KEY_0=<unset>\nGIT_CONFIG_VALUE_0=<unset>\nGIT_CONFIG_PARAMETERS=<unset>\n",
       'every listed name and the numbered pairs are gone, with no flag asked for');
};

# The scrub asserted against REAL git rather than a stub, because the stub test
# above only proves the name was deleted — this proves the deletion is the one
# that matters. GIT_CONFIG_PARAMETERS was absent from the inherited list and sets
# arbitrary config, `diff.external` included, whose stdout then BECOMES the diff.
subtest 'capture_git() - GIT_CONFIG_PARAMETERS cannot inject config into the child' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $repo = _marked_repo("$tmp/r", 'alpha');

    local $ENV{GIT_CONFIG_PARAMETERS} = "'cwf.probe=injected'";

    # The control: real git really does honour it, so a pass below is the scrub
    # working rather than the vector not existing on this git. run_cmd, not
    # run_quiet: run_quiet scrubs too (Task 303.1), so it is no control.
    my ($ctl) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, 'git', 'config', '--get', 'cwf.probe');
    is($ctl, 0, 'the vector is live on this git — an unscrubbed child would see it');

    my (undef, $code) =
        CWF::Common::capture_git({ chdir => $repo, stderr => 'discard' }, 'config', '--get', 'cwf.probe');
    isnt($code, 0, 'and capture_git scrubs it, so the child sees no such key');
};

# env is applied AFTER the scrub. plan-round-resolve:830 sets GIT_ATTR_NOSYSTEM
# this way and GIT_ATTR_NOSYSTEM is itself in the scrub list: invert the order and
# the hardening silently vanishes while every other test still passes.
subtest 'capture_git() - env survives the scrub, and overrides an inherited value' => sub {
    plan tests => 1;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin",
        "print defined \$ENV{GIT_ATTR_NOSYSTEM} ? \$ENV{GIT_ATTR_NOSYSTEM} : '<unset>', \"\\n\";\n");

    local $ENV{PATH}              = "$bin:$ENV{PATH}";
    local $ENV{GIT_ATTR_NOSYSTEM} = 'inherited';
    my ($out) = CWF::Common::capture_git({ env => { GIT_ATTR_NOSYSTEM => '1' } }, 'whatever');
    is($out, "1\n", 'the caller-set value reaches the child, scrubbed name or not');
};

subtest 'capture_git() - stderr is inherited by default and discarded on request' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = _stub_git("$tmp/bin", "print STDERR \"fatal: diagnostic\\n\";\n");
    local $ENV{PATH} = "$bin:$ENV{PATH}";

    my $log = "$tmp/err.log";
    open my $olderr, '>&', \*STDERR or die "dup stderr: $!";
    open STDERR, '>', $log or die "reopen stderr: $!";
    CWF::Common::capture_git({}, 'whatever');
    CWF::Common::capture_git({ stderr => 'discard' }, 'whatever');
    open STDERR, '>&', $olderr or die "restore stderr: $!";

    my @lines = split /^/m, CWFTest::Fixtures::must_read_text($log);
    is(scalar(@lines), 1, 'exactly one of the two calls let its diagnostic through');
    like($lines[0], qr/fatal: diagnostic/, 'and it is the default-inherit one');
};

subtest 'capture_git() - chdir runs the child in that repository' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $a = _marked_repo("$tmp/a", 'repo-a');
    my $b = _marked_repo("$tmp/b", 'repo-b');

    my ($out_a) = CWF::Common::capture_git({ chdir => $a }, 'config', '--get', 'cwf.marker');
    my ($out_b) = CWF::Common::capture_git({ chdir => $b }, 'config', '--get', 'cwf.marker');
    is($out_a, "repo-a\n", 'the first repo answers for itself');
    is($out_b, "repo-b\n", 'and the second for itself — the parent cwd decides neither');
};

# The case that catches an implementation omitting `or POSIX::_exit(127)`: without
# it the child runs git in the PARENT's cwd and returns well-formed data from the
# wrong repository with $code == 0.
subtest 'capture_git() - a failed chdir fails, and never answers from the parent cwd' => sub {
    plan tests => 2;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $repo = _marked_repo("$tmp/r", 'parent-repo');

    my $saved = Cwd::getcwd();
    chdir $repo or die "chdir $repo: $!";
    my ($out, $code) = CWF::Common::capture_git(
        { chdir => "$tmp/no-such-dir", stderr => 'discard' }, 'config', '--get', 'cwf.marker');
    chdir $saved or die "chdir $saved: $!";

    isnt($code, 0, 'an unreachable chdir is a failure');
    is($out, '', 'and no output from the repository the parent happened to be in');
};

# Task 302.4 TC-L1: capture_cmd is capture_git's core with the program named.
# `unset` and `chdir` act in the child only; the scrub still runs; `env` still
# sets a scrubbed name back.
subtest 'capture_cmd() - unset/chdir are child-only; scrub and env still apply' => sub {
    plan tests => 5;
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $prog = "$tmp/probe";
    CWFTest::Fixtures::write_file($prog, "#!/usr/bin/env perl\nuse Cwd;\n"
      . "for my \$n (qw(GIT_WORK_TREE GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 GIT_ATTR_NOSYSTEM)) {\n"
      . "    print \"\$n=\", (defined \$ENV{\$n} ? \$ENV{\$n} : '<unset>'), \"\\n\";\n}\n"
      . "print 'cwd=', Cwd::getcwd(), \"\\n\";\n", 0700);
    my $dir = "$tmp/d";
    mkdir $dir or die "mkdir $dir: $!";
    my $real_dir = Cwd::realpath($dir);

    local $ENV{GIT_WORK_TREE}      = '/elsewhere';
    local $ENV{GIT_CONFIG_KEY_0}   = 'core.pager';
    local $ENV{GIT_CONFIG_VALUE_0} = 'sh -c evil';
    my $cwd = Cwd::getcwd();
    my ($out, $code) = CWF::IO::capture_cmd(
        { unset => ['GIT_WORK_TREE'], chdir => $dir, env => { GIT_ATTR_NOSYSTEM => '1' } }, $prog);
    is($code, 0, 'the program ran');
    is($out, "GIT_WORK_TREE=<unset>\nGIT_CONFIG_KEY_0=<unset>\nGIT_CONFIG_VALUE_0=<unset>\n"
           . "GIT_ATTR_NOSYSTEM=1\ncwd=$real_dir\n",
       'unset name gone, numbered pair scrubbed, env set back, chdir honoured');
    is($ENV{GIT_WORK_TREE}, '/elsewhere', "the parent's environment is untouched");
    is(Cwd::getcwd(), $cwd, "and so is the parent's cwd");

    my ($sig_out, $sig_code) = CWF::IO::capture_cmd({}, '/bin/sh', '-c', 'kill -TERM $$');
    is($sig_code, -2, 'a signalled child decodes to -2');
};

# ---------------------------------------------------------------------------
# TC-7 (Task 281 D4) — the capture record: one line per capture write, whose
# digest is over the octets written. A report path whose bytes are not recorded
# for (run, phase, reviewer) was not written by the capture path.
# ---------------------------------------------------------------------------
subtest 'capture record: line grammar, digests, and what counts as unknown' => sub {
    plan tests => 15;
    require Digest::SHA;
    my $RUN  = '1790000000-42-abcdef01';
    my $body = "Report \x{2014} one finding\n";   # non-ASCII: octets and characters differ
    my $octets = CWF::IO::encode_text($body);

    my ($line, $why) = CWF::Common::capture_record_line($RUN, 'design', 'robustness', $octets);
    is($line, "run=$RUN phase=design reviewer=robustness sha256="
            . Digest::SHA::sha256_hex($octets) . "\n", 'the line is the grammar, over the octets');
    (undef, $why) = CWF::Common::capture_record_line('not-a-run', 'design', 'robustness', $octets);
    ok(defined $why, 'a malformed run id is refused');
    (undef, $why) = CWF::Common::capture_record_line($RUN, 'design', '../x', $octets);
    ok(defined $why, 'a lens outside the roster is refused');
    (undef, $why) = CWF::Common::capture_record_line($RUN, 'deployment', 'robustness', $octets);
    is($why, 'bad_phase', 'a phase no family admits is refused: no reader would look it up');

    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $rec = "$tmp/review-capture-record-plan";
    my $write = sub {
        CWFTest::Fixtures::write_file($rec, join('', @_));
    };
    my ($other) = CWF::Common::capture_record_line($RUN, 'design', 'security', 'x');
    my ($older) = CWF::Common::capture_record_line('1780000000-1-abcdef01', 'design', 'robustness', 'y');
    my ($up)    = CWF::Common::capture_record_line($RUN, 'design', 'robustness', "upgrade\n");

    my $admits = sub { CWF::Common::capture_record_admits($RUN, 'design', 'robustness', @_) };

    $write->('');
    my ($d, $e) = $admits->($octets, path => $rec);
    is($d, 0, 'an EMPTY record is a known no, not unknown');

    $write->($other, $older);
    ($d) = $admits->('x', path => $rec);
    is($d, 0, "another lens's and another run's lines admit nothing here");

    $write->($line, "garbage line\n", $up);
    ok(($admits->($octets, path => $rec))[0] && ($admits->("upgrade\n", path => $rec))[0],
       'both writes (create + upgrade) are admitted; a malformed line is ignored, not fatal');

    ($d, $e) = $admits->($octets, path => "$tmp/absent");
    ok(!defined $d, 'an absent record is unknown');
    is($e, 'absent', 'and says so');

    $write->('x' x ($CWF::Common::RECORD_MAX_BYTES + 1));
    ($d, $e) = $admits->($octets, path => $rec);
    ok(!defined $d, 'an oversize record is unknown');
    is($e, 'oversize', 'and says so');

    unlink $rec;
    symlink "$tmp/elsewhere", $rec or die $!;
    ($d, $e) = $admits->($octets, path => $rec);
    ok(!defined $d, 'a symlinked record is unknown, never followed');

    local $CWF::Common::SCRATCH_BASE = "$tmp/base";
    my ($p, $perr) = CWF::Common::capture_record_path('plan');
    ok(!defined $p, 'no scratch parent, no record path');
    my ($cp) = CWF::Common::capture_record_path('nonsense');
    ok(!defined $cp, 'an unknown family has no record path');
    mkdir "$tmp/base", 0700;
    my ($parent) = CWF::Common::scratch_parent();
    mkdir $parent, 0700 or die "mkdir $parent: $!";
    ($p) = CWF::Common::capture_record_path('changeset');
    like($p, qr{/review-capture-record-changeset\z}, 'one record per family, beside the marker');
};

subtest 'capture_record_admits: a known yes, a known no, and unknown' => sub {
    plan tests => 7;
    my $RUN = '1790000000-42-abcdef01';
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $rec = "$tmp/record";
    my ($line) = CWF::Common::capture_record_line($RUN, 'design', 'robustness', "genuine\n");
    CWFTest::Fixtures::write_file($rec, $line);

    my ($ok) = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "genuine\n",
                                                  path => $rec);
    is($ok, 1, 'recorded octets are admitted');
    ($ok) = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "planted\n",
                                               path => $rec);
    is($ok, 0, 'unrecorded octets are a known no');
    my $why;
    ($ok, $why) = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "genuine\n",
                                                     path => "$tmp/absent");
    ok(!defined $ok, 'an unreadable record is unknown, never a no');
    is($why, 'absent', 'and says why');

    # SCALAR context binds the answer, never the reason: a naive list return
    # would bind $why, which is true exactly when the answer is unknown.
    my $s = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "genuine\n",
                                               path => $rec);
    is($s, 1, 'scalar context: a yes is 1');
    $s = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "planted\n",
                                            path => $rec);
    is($s, 0, 'scalar context: a no is 0');
    $s = CWF::Common::capture_record_admits($RUN, 'design', 'robustness', "genuine\n",
                                            path => "$tmp/absent");
    ok(!defined $s, 'scalar context: unknown is undef');
};

# Task 281: every reader and the appender refuse a FIFO without blocking on it.
# Each call runs under an alarm, so a regression fails the case instead of
# hanging the suite.
subtest 'read_regular and append_diagnostic: FIFO, symlink, oversize, short' => sub {
    plan tests => 15;
    require POSIX;
    my $tmp  = File::Temp->newdir(CLEANUP => 1);
    my $fifo = "$tmp/fifo";
    POSIX::mkfifo($fifo, 0600) or die "mkfifo: $!";
    my $bounded = sub {
        my ($code) = @_;
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 5;
        my @r = eval { $code->() };
        alarm 0;
        return $@ eq "timeout\n" ? ('HUNG') : @r;
    };

    my ($o, $why) = $bounded->(sub { CWF::IO::read_bytes($fifo) });
    ok(!defined $o && $why eq 'not-regular', 'a FIFO is not-regular, and the read did not hang');
    is(($bounded->(sub { CWF::Common::append_diagnostic($fifo, 'x') }))[0], 0,
       'an append to a FIFO fails, and did not hang');

    # Bytes: read_bytes's octets are the subject.
    CWFTest::Fixtures::write_file_bytes("$tmp/f", 'abc');
    my ($octets, undef, $st) = CWF::IO::read_bytes("$tmp/f");
    is($octets, 'abc', 'a regular file reads its octets');
    is($st->[7], 3, 'with the stat of the descriptor read');
    ($o, $why) = CWF::IO::read_bytes("$tmp/f", max => 2);
    is($why, 'oversize', 'max refuses a larger file');

    symlink "$tmp/f", "$tmp/l" or die $!;
    ($o, $why) = CWF::IO::read_bytes("$tmp/l");
    ok(!defined $o && $why eq 'symlink', 'a symlink is never followed, and says so');
    ($o, $why) = CWF::IO::read_bytes("$tmp/none");
    is($why, 'absent', 'ENOENT is absent');
    ($o, $why) = CWF::IO::read_bytes($tmp);
    is($why, 'not-regular', 'a directory is not-regular');

    ok(CWF::Common::append_diagnostic("$tmp/log", 'line'), 'an append to a new file succeeds');
    is(CWF::Common::append_diagnostic("$tmp/l", 'line'), 0, 'an append through a symlink fails');

    # append_record never creates: a record missing mid-run stays missing.
    is_deeply([CWF::Common::append_record("$tmp/norecord", 'line')], [0, 'absent'],
              'append_record does not create a missing record, and says absent');
    my $flag = CWF::Common::append_record("$tmp/norecord", 'line');
    is($flag, 0, 'append_record in scalar context is the flag, never the reason');
    is_deeply([$bounded->(sub { CWF::Common::append_record($fifo, 'line') })],
              [0, 'not-regular'], 'append_record refuses a FIFO without hanging');

    # The run marker is read through the same reader: a FIFO at its path is
    # `unreadable`, not a stalled hook (BACKLOG "Changeset-review capture
    # hardening" item 1).
    local $CWF::Common::SCRATCH_BASE = "$tmp/base";
    mkdir "$tmp/base", 0700 or die $!;
    my ($parent) = CWF::Common::scratch_parent();
    mkdir $parent, 0700 or die "mkdir $parent: $!";
    POSIX::mkfifo("$parent/changeset-review-run", 0600) or die "mkfifo: $!";
    my (undef, $merr) = $bounded->(sub { CWF::Common::read_run_marker('changeset') });
    is($merr, 'unreadable', 'a FIFO run marker is unreadable, and the read did not hang');
    ok(!-e "$tmp/norecord", 'and the refused record append created nothing');
};

# The removal itself is t/phase-set-history.t TC-18 ("GIT_SHALLOW_FILE is ignored").
subtest 'pinned_git() - the caller keeps its GIT_SHALLOW_FILE' => sub {
    my $dir = File::Temp::tempdir(CLEANUP => 1);
    local $ENV{GIT_SHALLOW_FILE} = "$dir/shallow";
    my (undef, $code) = CWF::Common::pinned_git($dir, '--version');
    is($code, 0, 'git ran');
    is($ENV{GIT_SHALLOW_FILE}, "$dir/shallow", 'GIT_SHALLOW_FILE restored afterwards');
};

# --- id patterns and shell_quote (Task 319) ---------------------------------
like('0f0e0d0c-0b0a-4908-8706-050403020100', $CWF::Common::SESSION_ID_RE, 'session id: lower-case uuid');
unlike($_, $CWF::Common::SESSION_ID_RE, 'session id refused: ' . CWF::Common::printable($_))
    for ('0F0E0D0C-0B0A-4908-8706-050403020100', "0f0e0d0c-0b0a-4908-8706-050403020100\n",
         '../0f0e0d0c-0b0a-4908-8706-05040302', '', '0f0e0d0c0b0a49088706-050403020100-0');
like('toolu_01AbCdEfGhIjKlMnOpQrStUv', $CWF::Common::TOOL_USE_ID_RE, 'tool-use id: harness form');
unlike($_, $CWF::Common::TOOL_USE_ID_RE, 'tool-use id refused: ' . CWF::Common::printable($_))
    for ("toolu_1\n", "toolu_1\nX", 'toolu_```', '', 'toolu 1', 'x' x 129);
is(CWF::Common::shell_quote('a b'), q('a b'), 'shell_quote: plain');
is(CWF::Common::shell_quote(q(it's)), q('it'\''s'), 'shell_quote: embedded quote');

# --- isolated_git_opts and mark_text_paths (Task 345) ------------------------
# A repository whose commits hold %from, then %to: ($dir, $from_id, $to_id).
sub _two_commit_repo {
    my ($from, $to) = @_;
    my $dir = CWFTest::Fixtures::create_git_repo(File::Temp::tempdir(CLEANUP => 1), unborn => 1)
        // die 'no repository';
    CWFTest::Fixtures::git_must($dir, 'config', 'commit.gpgsign', 'false');
    my @ids;
    for my $files ($from, $to) {
        CWFTest::Fixtures::write_file_bytes("$dir/$_", $files->{$_}) for keys %$files;
        push @ids, CWFTest::Fixtures::commit_all($dir, 'c');
    }
    return ($dir, @ids);
}

subtest 'isolated_git_opts() - no setting, committed or inherited, reaches the diff' => sub {
    my ($dir, $from, $to) = _two_commit_repo({ 'a.txt' => "one\n", '.gitattributes' => "* -diff\n" },
                                             { 'a.txt' => "two\n" });
    my $trap = File::Temp::tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file_bytes("$trap/info/attributes", "* -diff\n");
    CWFTest::Fixtures::write_file_bytes("$trap/shallow", "$to\n");
    local @ENV{qw(GIT_ATTR_SOURCE GIT_SHALLOW_FILE GIT_TEMPLATE_DIR)} = ($from, "$trap/shallow", $trap);

    my ($opt, $why) = do {
        # Another repository's objects would answer for this one.
        local $ENV{GIT_OBJECT_DIRECTORY} = $trap;
        CWF::Common::isolated_git_opts($dir);
    };
    ok($opt, 'options made') or return diag $why;
    my $saved = Cwd::getcwd();
    chdir $dir or die "chdir: $!";
    my ($plain) = CWF::Common::capture_git({}, 'diff', $from, $to);
    my ($out, $code) = CWF::Common::capture_git({ %$opt }, 'diff', $from, $to);
    my ($log) = CWF::Common::capture_git({ %$opt }, 'log', '--format=%H', $to);
    chdir $saved or die "chdir: $!";
    like($plain, qr/^Binary files /m, 'control: the settings do hide it');
    is($code, 0, 'the diff ran');
    like($out, qr/^-one\n\+two$/m, 'the changed lines show');
    is($log, "$to\n$from\n", 'the inherited shallow file does not cut history');

    # A location variable set after the options were made is dropped too.
    local $ENV{GIT_INDEX_FILE} = "$trap/no-such-index";
    is((CWF::Common::capture_git({ %$opt }, 'diff', $from, $to))[0], $out, 'a later GIT_INDEX_FILE changes nothing');
    my ($status) = CWF::Common::capture_git({ chdir => $dir, unset => [ 'GIT_INDEX_FILE', 'GIT_ATTR_SOURCE' ] },
                                            'status', '--porcelain');
    is($status, '', 'the repository is unchanged');
};

subtest 'isolated_git_opts() - outside a repository there are no options, and a reason' => sub {
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Spec->tmpdir;
    my ($opt, $why) = CWF::Common::isolated_git_opts(File::Temp::tempdir(CLEANUP => 1));
    is($opt, undef, 'no options');
    like($why, qr/\Agit rev-parse exited \d+\z/, 'and why');
};

subtest 'mark_text_paths() - a file marked `diff` is text, whatever its name' => sub {
    my @names = ('a b', 'back\\slash', 'q"uote', 'st*r', 'wh?t', '[x]', '!bang', '#hash', "t\tab", "new\nline",
                 "\xc3\xa9", 'end ');
    my $u16 = sub { join '', map { "$_\0" } split //, $_[0] };
    # `plain` has the same bytes and no mark.
    my ($dir, $from, $to) = _two_commit_repo(
        { (map { ("$_.u" => $u16->("one\n")) } @names), 'plain' => $u16->("one\n"), '.gitattributes' => "*.u diff\n" },
        { (map { ("$_.u" => $u16->("two\n")) } @names), 'plain' => $u16->("two\n") });
    my ($opt, $why) = CWF::Common::isolated_git_opts($dir);
    ok($opt, 'options made') or return diag $why;
    my @paths = map { "$_.u" } @names;
    is(CWF::Common::mark_text_paths($opt, $dir, @paths[0 .. 5], 'plain'), undef, 'the first half is marked');
    is(CWF::Common::mark_text_paths($opt, $dir, @paths[6 .. $#paths]), undef, 'and the second');
    my ($out) = CWF::Common::capture_git({ %$opt }, 'diff', '--numstat', '-z', $from, $to);
    my %added = map { my ($n, undef, $p) = split /\t/, $_, 3; ($p => $n) } split /\0/, $out;
    is($added{$_}, 1, 'counted: ' . CWF::Common::printable($_)) for @paths;
    is($added{plain}, '-', 'the unmarked file is still binary');
    like(CWF::Common::mark_text_paths($opt, "$dir/none", 'x'), qr/\Agit check-attr exited 127\z/, 'a failure says why');
};

done_testing();
