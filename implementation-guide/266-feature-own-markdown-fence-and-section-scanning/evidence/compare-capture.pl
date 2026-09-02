#!/usr/bin/env perl
#
# compare-capture.pl --lib DIR --scripts DIR --root DIR --out FILE
#
# ONE pass of the Task 266 comparison: load CWF from --lib, invoke helper
# scripts from --scripts, run six axes over a FIXED corpus rooted at --root,
# and write a sorted `axis<TAB>key<TAB>value` capture to --out.
#
# DERIVED VALUES ONLY. Booleans, indices, counts, rule names, paths and sha256
# digests. Never verbatim text extracted from a document: an extracted field's
# value is recorded as its digest, with the one exception of the literal
# sentinel "Unknown", which is not document text and which the blocking rule
# for this axis has to be able to see.
#
# The two passes MUST be separate processes: %INC caches the first
# CWF::MarkdownParser, so running both in one interpreter compares the same
# library with itself and reports zero deltas -- which the gate would read as a
# pass. compare-run.pl asserts against that directly.
use strict;
use warnings;
use utf8;
use Digest::SHA qw(sha256_hex);
use Encode qw(encode);
use File::Temp qw(tempdir);
use Getopt::Long;
use POSIX ();
use Time::HiRes qw(time);

my %o;
GetOptions(\%o, 'lib=s', 'scripts=s', 'root=s', 'source=s', 'out=s')
    or die "bad options\n";
defined $o{$_} or die "--$_ required\n" for qw(lib scripts root source out);

# --lib FIRST, and `.` never on @INC. The live tree's t/lib used to be unshifted
# here too, for a CWFTest::Fixtures require that no longer exists -- which put
# the LIVE tree ahead of the library under measurement and made the comment
# above false in the one file whose whole value is a trustworthy load order.
unshift @INC, $o{lib};

require CWF::MarkdownParser;
require CWF::TaskState;
require CWF::Backlog;
require CWF::Validate::PerlConventions;
require CWF::Validate::TemplateRefs;
require CWF::Validate::SectionRefs;

my $t0 = time;
my @rec;
sub rec { push @rec, join("\t", @_) }

# The negative control: which MarkdownParser was actually loaded, and its
# digest. compare-run.pl DIES if the two passes report the same digest.
my $mp = $INC{'CWF/MarkdownParser.pm'} // '(not loaded)';
rec('control', 'markdownparser_path', $mp);
rec('control', 'markdownparser_sha256',
    -f $mp ? sha256_hex(slurp_raw($mp)) : '(absent)');

sub slurp_raw {
    my ($p) = @_;
    open my $fh, '<:raw', $p or return '';
    local $/;
    my $c = <$fh>;
    close $fh;
    return defined $c ? $c : '';
}

# A document-derived value never lands in the capture verbatim.
sub derived {
    my ($v) = @_;
    return 'Unknown' if !defined $v || $v eq 'Unknown';
    return sha256_hex(encode('UTF-8', $v));
}

# --- Corpus ------------------------------------------------------------------

my @corpus;
{
    open my $ls, '-|', 'git', '-C', $o{root}, 'ls-files', '-z', '--', '*.md'
        or die "git ls-files: $!\n";
    local $/ = "\0";
    @corpus = map { chomp; $_ } <$ls>;
    # CHECK THE CLOSE. `open '-|'` succeeds even when git subsequently fails,
    # so an unchecked close turns a broken or partial enumeration into a short
    # corpus -- and a short corpus is identical in both passes, so it yields
    # zero deltas and reads as a clean gate.
    close $ls
        or die "git ls-files failed (exit " . ($? >> 8) . ", signal " . ($? & 127) . ")\n";
}
# Recorded so an under-enumeration is visible rather than reading as "no delta".
# compare-run.pl enforces a floor on this value; recording it alone did not make
# an empty corpus visible, because 0 == 0 across two passes is not a delta.
rec('corpus', 'count', scalar @corpus);

# --- Axis 1: field extraction ------------------------------------------------

my %FIELD = (
    'Status'    => [ qr/^## (?:Current )?Status\s*$/i,
                     qr/^\*\*Status\*\*:\s*(.+?)\s*$/ ],
    'Task'      => [ qr/^## Task Reference/,
                     qr/^\- \*\*Task\*\*:\s*(.+?)\s*$/ ],
    'Branch'    => [ qr/^## Task Reference/,
                     qr/^\- \*\*Branch\*\*:\s*(.+?)\s*$/ ],
    'Reviewers' => [ qr/^## Task Reference/,
                     qr/^\- \*\*Reviewers launched\*\*:\s*(.+?)\s*$/ ],
);

for my $rel (@corpus) {
    my $abs = "$o{root}/$rel";
    for my $f (sort keys %FIELD) {
        my ($sec, $key) = @{ $FIELD{$f} };
        my $v = CWF::MarkdownParser::extract_field($abs, $sec, $key);
        rec('1-field', "$rel|$f", derived($v));
    }
}

# --- Axis 2: section presence ------------------------------------------------

my %SECTION = (
    'index-entry'  => qr/^## Index Entry\s*$/i,
    'plan-review'  => qr/^## Plan Review\b/,
    'status'       => qr/^## (?:Current )?Status\s*$/i,
    'task-ref'     => qr/^## Task Reference\s*$/i,
);
for my $rel (@corpus) {
    my $abs = "$o{root}/$rel";
    for my $s (sort keys %SECTION) {
        rec('2-section', "$rel|$s",
            CWF::MarkdownParser::has_section($abs, $SECTION{$s}));
    }
}

# --- Axis 3: review_complete -------------------------------------------------
#
# THREE arguments. $repo_root is load-bearing: review_complete returns 0 unless
# -f "$repo_root/$rec->{report}", so both passes must pass the same working-tree
# root or every delta is an artefact of a different filesystem.
for my $rel (@corpus) {
    my ($base) = $rel =~ m{([^/]+)\z};
    next unless $base =~ /\A([a-j])-/;
    my $phase = $1;
    my $v = eval { CWF::TaskState::review_complete("$o{root}/$rel", $o{root}, $phase) };
    rec('3-review-complete', $rel, defined $v ? $v : 'DIED');
}

# --- Axis 4: backlog entry enumeration ---------------------------------------

for my $f (qw(BACKLOG.md CHANGELOG.md)) {
    my $abs = "$o{root}/$f";
    next unless -f $abs;
    my ($tree, $errs) = eval {
        $f eq 'BACKLOG.md' ? CWF::Backlog::parse_backlog_tree($abs)
                           : CWF::Backlog::parse_changelog_tree($abs);
    };
    unless ($tree) { rec('4-backlog', "$f|parse", 'DIED'); next }
    rec('4-backlog', "$f|entries", scalar @{ $tree->{entries} || [] });
    rec('4-backlog', "$f|errors",  scalar @{ $errs || [] });
    my $i = 0;
    for my $e (@{ $tree->{entries} || [] }) {
        rec('4-backlog', sprintf('%s|entry-%04d', $f, $i++),
            join('|', $e->{type} // '', $e->{header_lineno} // '',
                 derived($e->{title} // '')));
    }
    # Round-trip: the fence map feeds the serialiser as well as the parsers.
    rec('4-backlog', "$f|serialise-sha256",
        sha256_hex(encode('UTF-8', CWF::Backlog::serialize_tree($tree))));
}

# --- Axis 5: the line-model conversions --------------------------------------
#
# Axes 1-4 all run through fence_map. PerlConventions, TemplateRefs and
# cwf-apply-artefacts are reached by NONE of them, so a regression in those
# would produce an empty delta on every other axis and read as "no change".

# Run a validator and keep the THREE outcomes apart that the axis must not
# conflate: violations, an empty list ("clean"), and a die ("the scan never
# ran"). Axes 3 and 4 already record 'DIED'; axis 5 recorded `scalar @v`
# straight out of a bare eval, so a die was indistinguishable from a clean
# tree -- and identical across both passes whenever the cause is
# environmental, which yields no delta and reads as a passing gate.
# Returns (\@violations, $died).
#
# The SUCCESS FLAG, not `$@ ? 1 : 0`. Testing `$@` for truth treats a
# false-but-defined error -- a `die 0` or `die ''` -- as no error at all, and
# `$@` can also be clobbered during stack unwinding. In a sub whose entire
# purpose is to keep "died" apart from "clean", that is the worst place to keep
# the weaker idiom. observe-red.pl in this same directory already uses
# `eval { …; 1 } or …`.
#
# Returns (\@violations, $died, $recorded) where $recorded is the value to hand
# straight to rec() -- 'DIED' or the count -- so no caller repeats the ternary.
sub run_validator {
    my ($code) = @_;
    my @v;
    my $ok = eval { @v = $code->(); 1 };
    my $died = $ok ? 0 : 1;
    return (\@v, $died, $died ? 'DIED' : scalar @v);
}

{
    my ($vs, undef, $rv) =
        run_validator(sub { CWF::Validate::PerlConventions::validate($o{root}) });
    rec('5-perlconventions', 'live|violations', $rv);
    for my $v (@$vs) {
        # NOT `line N`: _violation has no `line` key in this module. The
        # compared value is a violation appearing or vanishing, which is what a
        # glued-together $code causes.
        rec('5-perlconventions', join('|', 'live', $v->{file} // '', $v->{field} // ''),
            derived($v->{actual} // ''));
    }
}

# The live scan reports NOTHING on a clean tree, and an axis whose every row is
# empty measures nothing. So the converted sub is also run over a planted tree
# whose files are built to make the conversion's failure visible.
{
    my $fx = tempdir(CLEANUP => 1);
    mkdir "$fx/.cwf"; mkdir "$fx/.cwf/lib"; mkdir "$fx/.cwf/lib/CWF";

    # (a) A comment that CONTAINS the row-1 pattern. Stripping must remove it,
    #     so the only violation here is the row-4 one on the real code line.
    write_raw("$fx/.cwf/lib/CWF/StripA.pm", <<'PL');
package CWF::StripA;
use strict;
use warnings;
use utf8;
# get_workflow_files( -- named in a comment, must not count
my @x = state_done($d);
1;
PL

    # (b) THE GLUE CASE, which is the whole reason the sentinel and the rejoin
    #     are part of the conversion. If a blanked comment loses its terminator
    #     and the rejoin is `join ''`, these two lines fuse into
    #     `...get_workflow_files($x);` and a violation appears that is not in
    #     the source. A half-converted split produces it; a correct one does not.
    write_raw("$fx/.cwf/lib/CWF/StripB.pm", <<'PL');
package CWF::StripB;
use strict;
use warnings;
use utf8;
# a comment whose last word is get_workflow
_files($x);
1;
PL

    my ($vs, undef, $rv) =
        run_validator(sub { CWF::Validate::PerlConventions::validate($fx) });
    rec('5-perlconventions', 'planted|violations', $rv);
    for my $v (@$vs) {
        rec('5-perlconventions',
            join('|', 'planted', $v->{file} // '', $v->{field} // ''),
            derived($v->{actual} // ''));
    }
}

rec_templaterefs('live', $o{root});

# TemplateRefs over a planted git repo, including a LONE-CR file: this is where
# FR6's "the widening renumbers reported line numbers" is measured. It is a
# fixture, not a sixth axis — a reported line number is already a compared value
# here, so lone-CR inputs pin the property without inventing an axis for it.
{
    my $fx = tempdir(CLEANUP => 1);
    # `c-nonexistent-thing.md` is $TOKEN-shaped ([a-j]-...) and is not a known
    # template name, so it IS a violation and its `line N` is the compared
    # value. The three files carry identical content in three terminator
    # families: LF, CRLF and LONE CR.
    my @body = ('# T', '', 'see a-task-plan.md', 'see c-nonexistent-thing.md');
    write_raw("$fx/lf.md",   join("\n",   @body) . "\n");
    write_raw("$fx/crlf.md", join("\r\n", @body) . "\r\n");
    write_raw("$fx/cr.md",   join("\r",   @body) . "\r");
    # Recorded either way, for the same reason as the two fixture loops below:
    # a postfix `if` that drops the axis drops it from BOTH passes, so the
    # planted lone-CR line-number evidence would silently cease to exist and
    # the run would still report no delta.
    if (init_git_repo($fx)) {
        rec_templaterefs('planted', $fx);
    }
    else {
        rec('5-templaterefs', 'planted|skipped', 'git-unavailable');
    }
}

# validate() returns a LIST of violations, or a SINGLE hashref whose file is
# '(scan)' for the fail-closed case. Both are recorded, and distinguished: an
# empty list is "clean", not "the scan never ran", and conflating them is the
# same failure this module's own fail-closed branch exists to prevent.
sub rec_templaterefs {
    my ($label, $root) = @_;
    my ($vs, $died, $rv) = run_validator(sub { CWF::Validate::TemplateRefs::validate($root) });
    my @v = @$vs;
    my $failed = (@v == 1 && ref $v[0] eq 'HASH'
                  && ($v[0]{file} // '') eq '(scan)') ? 1 : 0;
    rec('5-templaterefs', "$label|scan-failed", $died ? 'DIED' : $failed);
    rec('5-templaterefs', "$label|violations",   $rv);
    for my $v (@v) {
        next unless ref $v eq 'HASH';
        # This module genuinely reports a position, so `line N` IS part of the
        # compared value — which is what makes lone-CR inputs on the fixture
        # side pin FR6's reported-line-number requirement without asserting a
        # reach the code does not have.
        rec('5-templaterefs',
            join('|', $label, $v->{file} // '', $v->{field} // ''),
            derived($v->{actual} // ''));
    }
}

{
    my ($vs, undef, $rv) = run_validator(sub { CWF::Validate::SectionRefs::validate($o{root}) });
    rec('5-sectionrefs', 'violations', $rv);
    for my $v (@$vs) {
        rec('5-sectionrefs', join('|', $v->{file} // '', $v->{field} // ''),
            derived($v->{actual} // ''));
    }
    # cwf-manage runs this corpus-wide and reports both counters; a
    # section-ref violation that SHOULD fire and no longer does still reads as
    # "validate clean", so the counters are the measurement, not the exit code.
    #
    # Both counters go through run_validator for the same reason the validators
    # do. `scalar @un` after a bare eval records 0 for a died call, which is
    # exactly "no unscanned files" -- the conflation this helper exists to stop,
    # three lines below where it was introduced.
    my ($skipped, $skipped_died) =
        run_validator(sub { CWF::Validate::SectionRefs::skipped_count() });
    rec('5-sectionrefs', 'skipped_count',
        $skipped_died ? 'DIED' : ($skipped->[0] // 'n/a'));
    my ($un, undef, $un_rv) =
        run_validator(sub { CWF::Validate::SectionRefs::unscanned_files() });
    rec('5-sectionrefs', 'unscanned_count', $un_rv);
    rec('5-sectionrefs', 'unscanned', join(',', sort @$un));
}

# Write positions: the one converged path that REWRITES a committed file is
# otherwise the one path with no measurement. Indices are already a permitted
# capture value, so this costs nothing at the evidence boundary.
{
    my $loose = qr/^\s*-\s*\*\*Review Anchor\*\*:/;
    for my $rel (@corpus) {
        my ($base) = $rel =~ m{([^/]+)\z};
        next unless $base =~ /\A[a-j]-/;
        open my $fh, '<', "$o{root}/$rel" or next;
        my @lines = <$fh>;
        close $fh;
        my ($in, $out) = eval {
            CWF::TaskState::_task_reference_key_scan(\@lines, $loose) };
        my $ins = eval { CWF::TaskState::_task_reference_insert_point(\@lines) };
        rec('5-write-positions', $rel,
            join('|', map { defined $_ ? $_ : '-' } $in, $out, $ins));
    }
}

# cwf-apply-artefacts --dry-run, compared BYTE FOR BYTE: a doubled newline is
# invisible to a line-count check and obvious to a byte compare.
{
    my $dir = tempdir(CLEANUP => 1);
    write_raw("$dir/legacy.md", <<'MD');
# Project

> CWF is installed in this repository.
> See .cwf/ for details.

Other content.
MD
    write_raw("$dir/wrapped.md", <<'MD');
# Project

<!-- CWF:BEGIN claude-md-preamble -->
> CWF is installed in this repository.
<!-- CWF:END claude-md-preamble -->

Other content.
MD
    write_raw("$dir/no-final-newline.md",
        "# Project\n\n> CWF is installed here.\n> Trailing line with no newline");

    # _wrap_legacy_block is a private sub of the script, so it is exercised
    # through a REAL run against a throwaway git root -- not reached into, and
    # not approximated by a --dry-run that writes nothing. The compared value is
    # the resulting CLAUDE.md, byte for byte.
    for my $case (qw(legacy wrapped no-final-newline)) {
        my $repo = tempdir(CLEANUP => 1);
        # A skipped fixture is RECORDED, not silently dropped. `next` alone
        # deletes the axis from BOTH passes, so the two captures agree and the
        # driver reports no delta -- a fixture that never ran and a fixture
        # that ran clean become the same result.
        unless (init_git_repo($repo)) {
            rec('5-apply-artefacts', "$case|skipped", 'git-unavailable');
            next;
        }
        rename "$dir/$case.md", "$repo/CLAUDE.md" or die "rename: $!\n";

        # Non-interactive resolution, or the run aborts at the CLAUDE.md
        # conflict prompt with no tty — and then the sha256 below would be the
        # digest of a file NOTHING WROTE, equal across both passes for the worst
        # possible reason. (Measured: without this the helper exits 1 and the
        # axis is a placebo.)
        # --source is each pass's OWN artefact tree, not the live one: the
        # baseline helper does not have `.gitattributes` in its dest allowlist,
        # so handing it the live manifest makes it exit 3 (path rejection)
        # without writing CLAUDE.md at all — and the digest below would then be
        # of an unwritten fixture, compared against a written one. Each pass
        # runs its own code against its own manifest, which is the pairing that
        # answers "did the line-model conversion change the bytes written".
        local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
        my ($rc, $out) = run_capture_in(
            $repo, $o{scripts} . '/cwf-apply-artefacts', $repo, $o{source});
        rec('5-apply-artefacts', "$case|rc", $rc);
        rec('5-apply-artefacts', "$case|claude-md-sha256",
            sha256_hex(slurp_raw("$repo/CLAUDE.md")));
        # Present-or-absent, not content: the .gitattributes entry is NEW in
        # this changeset, so its arrival is an expected delta to adjudicate
        # rather than a regression to detect.
        rec('5-apply-artefacts', "$case|gitattributes-present",
            -f "$repo/.gitattributes" ? 1 : 0);
    }
}

# backlog-manager add, with and without a final newline in the body: the
# trailing-terminator property the deleted `map { "$_\n" }` used to supply.
{
    for my $case ('with-final-newline', 'without-final-newline') {
        my $repo = tempdir(CLEANUP => 1);
        my $body = $case eq 'with-final-newline' ? "line one\nline two\n"
                                                 : "line one\nline two";
        unless (init_backlog_repo($repo)) {
            rec('5-backlog-add', "$case|skipped", 'git-unavailable');
            next;
        }
        write_raw("$repo/body.txt", $body);
        my ($rc, $out) = run_capture_in(
            $repo, $o{scripts} . '/backlog-manager', 'add',
            '--title=Comparison fixture', '--task-type=chore',
            '--priority=Low', "--body-file=$repo/body.txt");
        rec('5-backlog-add', "$case|rc", $rc);
        rec('5-backlog-add', "$case|backlog-sha256",
            sha256_hex(slurp_raw("$repo/BACKLOG.md")));
    }
}

rec('timing', 'elapsed_seconds', sprintf('%.3f', time - $t0));

open my $out, '>:raw', $o{out} or die "$o{out}: $!\n";
print $out map { encode('UTF-8', "$_\n") } sort @rec or die "$o{out}: $!\n";
close $out or die "$o{out}: $!\n";

# --- helpers -----------------------------------------------------------------

sub write_raw {
    my ($p, $c) = @_;
    open my $fh, '>:raw', $p or die "$p: $!\n";
    print $fh encode('UTF-8', $c) or die "$p: $!\n";
    close $fh or die "$p: $!\n";
}

sub run_capture_in {
    my ($cwd, @cmd) = @_;
    pipe(my $r, my $w) or die "pipe: $!\n";
    my $pid = fork();
    die "fork: $!\n" unless defined $pid;
    unless ($pid) {
        close $r;
        open STDOUT, '>&', $w  or POSIX::_exit(127);
        open STDERR, '>&', $w  or POSIX::_exit(127);
        if (defined $cwd) { chdir $cwd or POSIX::_exit(127) }
        # _exit, not exit: an exec failure must not run inherited END blocks.
        exec { $cmd[0] } @cmd or POSIX::_exit(127);
    }
    close $w;
    my $out = do { local $/; <$r> };
    close $r;
    waitpid $pid, 0;
    return ($? >> 8, defined $out ? $out : '');
}

sub init_git_repo {
    my ($repo, @add) = @_;
    write_raw("$repo/README.md", "seed\n");
    for my $args (['init', '-q'], ['add', '-A'],
                  ['-c', 'user.email=t@example', '-c', 'user.name=T',
                   'commit', '-q', '-m', 'seed']) {
        my ($rc) = run_capture_in($repo, 'git', @$args);
        return 0 if $rc != 0;
    }
    return 1;
}

sub init_backlog_repo {
    my ($repo) = @_;
    write_raw("$repo/BACKLOG.md", "# Backlog\n\nIntro.\n");
    return init_git_repo($repo);
}
