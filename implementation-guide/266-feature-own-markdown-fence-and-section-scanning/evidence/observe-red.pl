#!/usr/bin/env perl
#
# observe-red.pl <lib-dir>
#
# Run this task's defect-targeting cases against an arbitrary `.cwf/lib`, so the
# RED state can be observed against the v1.1.265 baseline after the fixes have
# already shipped.
#
# `testing-debugging.md` requires a failing test before the fix — it "proves the
# bug exists, proves your fix works". Three cases here target a measured defect:
#
#   TC-1   the nested-fence decoy (observed red in place, during Step 1)
#   TC-14a SectionRefs' CRLF defect
#   TC-47  _task_reference_set's INSERT path
#
# TC-14a and TC-47 both had their fixes land inside the Steps 1-8 commit, so the
# window for observing them in place had closed. This is how the criterion is
# satisfied by OBSERVATION rather than by assertion.
#
# Against the baseline: red. Against the working tree: green. Exit 1 if any
# assertion fails, so "did it go red" is the exit code.
use strict;
use warnings;
use utf8;
use Encode qw(encode);
use File::Temp qw(tempdir);

my $lib = shift or die "usage: observe-red.pl <lib-dir>\n";
unshift @INC, $lib;
require CWF::TaskState;
require CWF::Validate::SectionRefs;
require CWF::MarkdownParser;

my $dir  = tempdir(CLEANUP => 1);
my $fail = 0;

sub check {
    my ($ok, $what) = @_;
    $fail++ unless $ok;
    printf "  %-4s %s\n", $ok ? 'ok' : 'FAIL', $what;
}

sub slurp { open my $fh, '<:raw', $_[0] or die; local $/; my $c = <$fh>; close $fh; $c }

sub wf {
    my ($name, $eol) = @_;
    my @body = (
        '# T', '', '## Task Reference', '- **Task ID**: internal-1', '',
        '## Status', '**Status**: In Progress',
    );
    my $p = "$dir/$name";
    open my $fh, '>:raw', $p or die "$p: $!";
    print $fh encode('UTF-8', join($eol, @body) . $eol) or die;
    close $fh or die;
    return $p;
}

print "lib: $INC[0]\n";
print "  CWF/TaskState.pm   => " . ($INC{'CWF/TaskState.pm'} // '?') . "\n";
print "  CWF/MarkdownParser => " . ($INC{'CWF/MarkdownParser.pm'} // '?') . "\n\n";

# --- TC-1: the nested-fence decoy -------------------------------------------
#
# The inner ``` run is not a closer for a ```` opener, so under the correct rule
# the example ## Status is fenced. A /^```/ toggle flips ON at ````markdown and
# OFF at the inner run, leaves the fence one line early, and reads `Decoy`.
print "TC-1 (the nested-fence decoy)\n";
{
    my $p = "$dir/decoy.md";
    open my $fh, '>:raw', $p or die;
    print $fh encode('UTF-8', join("\n",
        '# Fixture', '', '## Example', '````markdown', '```',
        '## Status', '**Status**: Decoy', '````', '',
        '## Status', '**Status**: Finished') . "\n");
    close $fh;

    my $got = CWF::MarkdownParser::extract_field(
        $p, qr/^## (?:Current )?Status\s*$/i, qr/^\*\*Status\*\*:\s*(.+?)\s*$/);
    check($got eq 'Finished', "reads the live status, not the fenced one (got '$got')");
}

# --- TC-14a: SectionRefs' measured CRLF defect ------------------------------
#
# split /\n/ left a \r that the closer's `[ \t]*\z` could not match, so a CRLF
# source reported unclosed=1 and blanked every line from the opening fence to
# EOF — while its LF twin parsed correctly.
print "\nTC-14a (SectionRefs' CRLF defect)\n";
{
    my $lf = "# T\n\nsee `a.md`\n\n```\nfenced\n```\n\nsee `b.md`\n";
    (my $crlf = $lf) =~ s/\n/\r\n/g;

    my ($lf_lines,   $lf_unclosed)   = CWF::Validate::SectionRefs::_blank_fenced_lines($lf);
    my ($crlf_lines, $crlf_unclosed) = CWF::Validate::SectionRefs::_blank_fenced_lines($crlf);

    check(!$lf_unclosed,   'LF source: the fence closes');
    check(!$crlf_unclosed, 'CRLF source: the fence closes too');

    my @lf_blank   = map { $_ eq '' ? 1 : 0 } @$lf_lines;
    my @crlf_blank = map { $_ eq '' ? 1 : 0 } @$crlf_lines;
    my $same = (@lf_blank == @crlf_blank)
        && !grep { $lf_blank[$_] != $crlf_blank[$_] } 0 .. $#lf_blank;
    check($same, 'and the two produce identical maps');
}

# --- TC-47: _task_reference_set's INSERT path -------------------------------
#
# The field-absent branch is the FIRST-TIME set, i.e. the common path, and the
# baseline re-reads the file, discarding the normalised lines.
print "\nTC-47 (_task_reference_set's insert path)\n";
{
    my $p = wf('crlf.md', "\r\n");
    eval { CWF::TaskState::anchor_set($p, 'a' x 40); 1 }
        or check(0, "CRLF insert: died: $@");
    my $got = slurp($p);
    check($got !~ /\r/, 'CRLF insert: no CR survives anywhere');
    check($got =~ /- \*\*Review Anchor\*\*: a{40}\n/,
          'CRLF insert: the inserted line is LF-terminated');
}
{
    my $p = wf('cr.md', "\r");
    my $err = '';
    eval { CWF::TaskState::anchor_set($p, 'b' x 40); 1 } or $err = "$@";
    check($err !~ /No \#\# Task Reference section/,
          'lone CR: does not croak "No ## Task Reference section"');
    check($err eq '', 'lone CR: does not die at all'
                    . ($err ? ' (got: ' . ($err =~ s/\s+\z//r) . ')' : ''));
}

printf "\n%s\n", $fail ? "$fail assertion(s) FAILED (red)" : 'all assertions pass (green)';
exit($fail ? 1 : 0);
