#!/usr/bin/env perl
#
# cwf-markdown-reader.t - behaviour tests for
# .cwf/scripts/command-helpers/cwf-markdown-reader
#
# Every fixture is built in-test in a File::Temp dir; there is no t/fixtures/
# tree in this repo (69 of 86 t/*.t build their inputs the same way).
#
# The fence group is the reason this helper is a fork rather than a mirror:
# each case below fails against the pristine upstream copy, which tracks the
# fence character but not its length, and treats any indent as a fence opener.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures qw(run_cmd run_cmd_bytes tap_utf8);
use Cwd ();
use POSIX ();
use Time::HiRes qw(time);
tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-markdown-reader";

plan skip_all => "helper not found: $HELPER" unless -e $HELPER;

my $TMP = tempdir(CLEANUP => 1);

# ---------------------------------------------------------------------------
# Harness
# ---------------------------------------------------------------------------

# Write $content to $path as UTF-8 bytes ($raw => 1 writes the bytes as given).
sub writef {
    my ($path, $content, %opt) = @_;
    # raw: the bytes are the subject (invalid UTF-8, a truncated character, CRLF).
    $opt{raw} ? CWFTest::Fixtures::write_file_bytes($path, $content)
              : CWFTest::Fixtures::write_file($path, $content);
    return $path;
}

my $fixture_seq = 0;
sub fixture {
    my ($content, %opt) = @_;
    my $name = $opt{name} // sprintf('fx%03d.md', ++$fixture_seq);
    return writef(File::Spec->catfile($TMP, $name), $content, %opt);
}

# Run the helper. Returns ($stdout, $stderr, $exit), both streams decoded.
#
# argv is exec'd as UTF-8 bytes: exec takes bytes, and the child re-decodes
# @ARGV itself (that round trip is exactly what AC6 exercises).
sub run {
    my (%a) = @_;
    local %ENV = %ENV;
    for my $k (keys %{ $a{env} || {} }) {
        my $v = $a{env}{$k};
        if (defined $v) { $ENV{$k} = $v } else { delete $ENV{$k} }
    }
    # raw_args bypasses the encode, so a test can hand the child bytes that
    # are deliberately not valid UTF-8.
    my @cmd = ($a{exe} // $HELPER, $a{raw_args}
        ? @{ $a{raw_args} }
        : map { CWF::IO::encode_text($_) } @{ $a{args} || [] });
    my %opt = (defined $a{cwd} ? (chdir => $a{cwd}) : ());
    my ($exit, $out, $err);
    if (defined $a{stdin_bytes}) {
        # Bytes: raw bytes on stdin, valid UTF-8 or not. Both streams come back
        # as bytes and are decoded here.
        ($exit, $out, $err) = run_cmd_bytes({ %opt, stdin => $a{stdin_bytes} }, @cmd);
        ($out, $err) = map { CWF::IO::decode_text($_, 'reader output') } $out, $err;
    } else {
        ($exit, $out, $err) = run_cmd({ %opt, (defined $a{stdin} ? (stdin => $a{stdin}) : ()) }, @cmd);
    }
    return ($out, $err, $exit);
}

# Every non-zero exit must say something on STDERR. Asserted centrally so no
# individual case can forget it.
my @nonzero_seen;
sub run_checked {
    my (%a) = @_;
    my ($out, $err, $exit) = run(%a);
    push @nonzero_seen,
        [ join(' ', @{ $a{args} || $a{raw_args} || [] }), $err ] if $exit != 0;
    return ($out, $err, $exit);
}

sub titles_of {
    my ($out) = @_;
    return [ map { s/^\s*\d+\s+//r } grep { /\S/ } split /\n/, $out ];
}

# ---------------------------------------------------------------------------
# TC-1..TC-7  Fenced code blocks (the fork's reason to exist)
# ---------------------------------------------------------------------------

subtest 'fences' => sub {
    # TC-1  A four-backtick fence is not closed by a three-backtick run.
    my $nested = fixture(<<'MD');
# Alpha

````
```
# Not A Heading
```
````

# Beta
MD
    my ($out, $err, $exit) = run_checked(args => [ 'sections', $nested ]);
    is($exit, 0, 'TC-1 nested fence: exit 0');
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ],
        'TC-1 three-backtick run does not close a four-backtick fence');

    # TC-2  Tilde fences, and a backtick run inside one is inert.
    my $tilde = fixture(<<'MD');
# Alpha

~~~
# Not A Heading
```
~~~

# Beta
MD
    ($out, $err, $exit) = run_checked(args => [ 'sections', $tilde ]);
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ], 'TC-2 tilde fence');

    # TC-3  An unclosed fence runs to end of file.
    my $unclosed = fixture(<<'MD');
# Alpha

```
# Never A Heading
MD
    ($out, $err, $exit) = run_checked(args => [ 'sections', $unclosed ]);
    is_deeply(titles_of($out), [ '# Alpha' ], 'TC-3 unclosed fence runs to EOF');

    # TC-4  A fence indented four spaces is an indented code block, not a
    # fence opener - so the heading after it is still a heading. This is the
    # case that reclassifies 120 tracked .md files under the old ^\s* rule.
    my $indented = fixture(<<'MD');
# Alpha

    ~~~

# Beta
MD
    ($out, $err, $exit) = run_checked(args => [ 'sections', $indented ]);
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ],
        'TC-4 four-space-indented fence does not open a fence');

    # TC-5  Frontmatter is skipped, so a '#' inside it is not a heading.
    my $fm = fixture(<<'MD');
---
title: x
# not a heading
---

# Alpha
MD
    ($out, $err, $exit) = run_checked(args => [ 'sections', $fm ]);
    is_deeply(titles_of($out), [ '# Alpha' ], 'TC-5 # inside frontmatter ignored');

    # TC-6  A closing run shorter than the opener does not close (the
    # length half of the rule, independent of TC-1's nesting).
    my $short = fixture("# Alpha\n\n`````\n``\n# Hidden\n`````\n\n# Beta\n");
    ($out, $err, $exit) = run_checked(args => [ 'sections', $short ]);
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ],
        'TC-6 shorter run does not close');

    # TC-7  U+00A0 after a fence is not whitespace for this purpose: the /a
    # flag keeps \s ASCII-only, so the line does not close the fence.
    my $nbsp = fixture("# Alpha\n\n```\n```\x{A0}\n# Hidden\n```\n\n# Beta\n");
    ($out, $err, $exit) = run_checked(args => [ 'sections', $nbsp ]);
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ],
        'TC-7 U+00A0 does not terminate a fence line');
};

# ---------------------------------------------------------------------------
# TC-7a..TC-7d  CRLF input
#
# `chomp` strips \n only, so on a CRLF file every anchored pattern meets a
# trailing \r. The fence opener's info-string class absorbs it and the closer's
# [ \t]*\z cannot, so a CRLF fence opens and never closes - and because an
# unclosed fence runs to EOF, every later heading disappears. It disappears as
# exit 1, "nothing matched", which is the one non-zero status callers are told
# they may read as absence. Normalising in read_file fixes fences, frontmatter
# and --exact together.
# ---------------------------------------------------------------------------

subtest 'CRLF input' => sub {
    my $f = fixture("# Alpha\r\n\r\n```\r\ncode\r\n```\r\n\r\n# Beta\r\n", raw => 1);
    my ($out, $err, $exit) = run_checked(args => [ 'sections', $f ]);
    is($exit, 0, 'TC-7a CRLF: exit 0');
    is_deeply(titles_of($out), [ '# Alpha', '# Beta' ],
        'TC-7a CRLF fence closes, so later headings survive');

    ($out, $err, $exit) = run_checked(args => [ 'section', 'Beta', $f ]);
    is($exit, 0, 'TC-7b a heading past a CRLF fence is findable, not exit 1');

    my $fm = fixture("---\r\nk: v\r\n# not a heading\r\n---\r\n\r\n# Alpha\r\n",
        raw => 1);
    ($out, $err, $exit) = run_checked(args => [ 'sections', $fm ]);
    is_deeply(titles_of($out), [ '# Alpha' ], 'TC-7c CRLF frontmatter is skipped');

    ($out, $err, $exit) = run_checked(args => [ 'frontmatter', $fm ]);
    is($exit, 0, 'TC-7c CRLF frontmatter is recognised');
    like($out, qr/k: v/, 'TC-7c CRLF frontmatter body emitted');

    ($out, $err, $exit) = run_checked(args => [ 'section', 'Alpha', $fm, '--exact' ]);
    is($exit, 0, 'TC-7d --exact matches on a CRLF file');
};

# ---------------------------------------------------------------------------
# TC-8..TC-11  Heading recognition
# ---------------------------------------------------------------------------

subtest 'headings' => sub {
    my $f = fixture(<<'MD');
# Title ###

#nospace

   ### Indent3

    #### Indent4

###### Six

####### Seven
MD
    my ($out, $err, $exit) = run_checked(args => [ 'sections', '--json', $f ]);
    is($exit, 0, 'TC-8 exit 0');
    like($out, qr/"title":"Title"/, 'TC-8 trailing # run stripped');
    unlike($out, qr/nospace/,  'TC-9 "#foo" without a space is not a heading');
    like($out,   qr/Indent3/,  'TC-10 three-space indent is a heading');
    unlike($out, qr/Indent4/,  'TC-10 four-space indent is not a heading');
    like($out,   qr/"level":6[,}].*?Six/s, 'TC-11 six hashes is level 6');
    unlike($out, qr/Seven/,    'TC-11 seven hashes is not a heading');
};

# ---------------------------------------------------------------------------
# TC-12..TC-18  Degenerate inputs and the "failure is not emptiness" rule
# ---------------------------------------------------------------------------

subtest 'degenerate inputs' => sub {
    my $empty = fixture('');
    my ($out, $err, $exit) = run_checked(args => [ 'sections', $empty ]);
    is($exit, 1, 'TC-12 empty file: nothing matched is exit 1, not 0');
    is($out, '', 'TC-12 no stdout');
    like($err, qr/\S/, 'TC-12 diagnostic on stderr');

    my $prose = fixture("just prose\nno headings here\n");
    ($out, $err, $exit) = run_checked(args => [ 'sections', $prose ]);
    is($exit, 1, 'TC-13 no headings: exit 1');

    my $dup = fixture("## Dup\n\nfirst\n\n## Dup\n\nsecond\n");
    ($out, $err, $exit) = run_checked(args => [ 'section', 'Dup', $dup ]);
    is($exit, 0, 'TC-14 duplicate heading names: exit 0');
    like($out, qr/first/,  'TC-14 first occurrence emitted');
    like($out, qr/second/, 'TC-14 second occurrence emitted');

    # TC-15  A directory opens cleanly and reads zero lines. Upstream turned
    # that into silent empty output; a read error must be exit 2 with a
    # diagnostic, never "nothing matched".
    ($out, $err, $exit) = run_checked(args => [ 'sections', $TMP ]);
    is($exit, 2, 'TC-15 directory path: exit 2');
    is($out, '', 'TC-15 no stdout');
    like($err, qr/\S/, 'TC-15 diagnostic on stderr');

    SKIP: {
        skip 'running as root: mode 0000 is still readable', 3 if $> == 0;
        my $locked = fixture("# X\n");
        chmod 0000, $locked;
        ($out, $err, $exit) = run_checked(args => [ 'sections', $locked ]);
        is($exit, 2, 'TC-16 unreadable file: exit 2');
        is($out, '', 'TC-16 no stdout');
        like($err, qr/cannot open/, 'TC-16 open diagnostic');
        chmod 0600, $locked;
    }

    # TC-17  Invalid UTF-8 from a file: exactly one stderr line, exit 2.
    my $bad = fixture("# Alpha\n\xff\xfe bad bytes\n", raw => 1);
    ($out, $err, $exit) = run_checked(args => [ 'sections', $bad ]);
    is($exit, 2, 'TC-17 invalid UTF-8 file: exit 2');
    is($out, '', 'TC-17 no stdout');
    is(scalar(grep { /\S/ } split /\n/, $err), 1,
        'TC-17 exactly one stderr line, not one per bad byte');

    # TC-17a  A file ending mid-character. If PerlIO::encoding reports the
    # incomplete trailing sequence at close rather than at the final read, the
    # warning would escape the counter and print raw decode noise at exit 0 -
    # exactly the outcome the trap exists to prevent.
    my $truncated = fixture("# Alpha\nca\xc3", raw => 1);
    ($out, $err, $exit) = run_checked(args => [ 'sections', $truncated ]);
    is($exit, 2, 'TC-17a truncated trailing multibyte: exit 2');
    is($out, '', 'TC-17a no stdout');
    is(scalar(grep { /\S/ } split /\n/, $err), 1,
        'TC-17a one diagnostic, no raw decode noise');

    # TC-18  ... and identically via STDIN, which the file path does not cover.
    ($out, $err, $exit) = run_checked(
        args        => [ 'sections', '-' ],
        stdin_bytes => "# Alpha\n\xff\xfe bad bytes\n",
    );
    is($exit, 2, 'TC-18 invalid UTF-8 on stdin: exit 2');
    is($out, '', 'TC-18 no stdout');
    is(scalar(grep { /\S/ } split /\n/, $err), 1, 'TC-18 exactly one stderr line');

    # TC-18b  Valid UTF-8 bytes on stdin come back as text: the decode of the
    # reader's output is what turns them into a character.
    ($out, $err, $exit) = run_checked(
        args        => [ 'sections', '-' ],
        stdin_bytes => "# Caf\xc3\xa9\n",
    );
    is($exit, 0, 'TC-18b valid UTF-8 on stdin: exit 0');
    like($out, qr/Café/, 'TC-18b the heading comes back as text');
};

# ---------------------------------------------------------------------------
# TC-19..TC-20  Unicode argv (AC6 - the Task 137 trap)
# ---------------------------------------------------------------------------

subtest 'unicode argv' => sub {
    my $f = fixture("# Intro\n\n## Café\n\nespresso\n\n## Fin\n");
    my ($out, $err, $exit) = run_checked(args => [ 'section', 'Café', $f ]);
    is($exit, 0, 'TC-19 non-ASCII title from @ARGV matches');
    like($out, qr/espresso/, 'TC-19 section body emitted');

    ($out, $err, $exit) = run_checked(args => [ 'sections', $f ]);
    like($out, qr/Café/, 'TC-20 non-ASCII heading round-trips to stdout');
};

# ---------------------------------------------------------------------------
# TC-21..TC-24d  CLI contract. These are regression guards on a rewrite: the
# hand-rolled loops are gone, so each behaviour upstream got right has to be
# re-earned from Getopt::Long rather than inherited.
# ---------------------------------------------------------------------------

subtest 'cli contract' => sub {
    my $f = fixture("# One\n\nbody one\n\n## Two\n\nbody two\n");

    my ($out, $err, $exit) = run_checked(args => [ 'sections', '--nope', $f ]);
    is($exit, 2, 'TC-21 unknown option: exit 2');
    like($err, qr/\S/, 'TC-21 diagnostic on stderr');

    ($out, $err, $exit) = run_checked(args => [ 'frobnicate', $f ]);
    is($exit, 2, 'TC-21 unknown command: exit 2');

    # TC-22  A file literally named '-n', reachable only after '--'.
    my $dashn = writef(File::Spec->catfile($TMP, '-n'), "# Dashn\n");
    ($out, $err, $exit) = run_checked(args => [ 'sections', '--', $dashn ]);
    is($exit, 0, 'TC-22 "--" terminates options');
    like($out, qr/Dashn/, 'TC-22 file named -n is read as a file');

    # TC-23  A bare '-' is stdin, not an option.
    ($out, $err, $exit) = run_checked(
        args => [ 'sections', '-' ], stdin => "# FromStdin\n");
    is($exit, 0, 'TC-23 bare - reads stdin');
    like($out, qr/FromStdin/, 'TC-23 stdin content parsed');

    # TC-24  Malformed -n spec is a usage error.
    ($out, $err, $exit) = run_checked(args => [ 'section', '', $f, '-n', '3-1' ]);
    is($exit, 2, 'TC-24 malformed -n spec: exit 2');

    # TC-24a  The GNU equals form, which the hand-rolled loop rejected.
    ($out, $err, $exit) = run_checked(args => [ 'section', '', $f, '--level=2' ]);
    is($exit, 0, 'TC-24a --level=2 is accepted');
    like($out, qr/body two/, 'TC-24a --level=2 selects level 2');
    unlike($out, qr/body one/, 'TC-24a level 1 excluded');

    ($out, $err, $exit) = run_checked(args => [ 'section', '', $f, '--level', '2' ]);
    is($exit, 0, 'TC-24a --level 2 still accepted');

    # TC-24b  no_auto_abbrev: an abbreviation must stay an error.
    ($out, $err, $exit) = run_checked(args => [ 'section', 'One', $f, '--exac' ]);
    is($exit, 2, 'TC-24b --exac is rejected (no_auto_abbrev)');

    # TC-24c  no_ignore_case: options stay case-sensitive.
    ($out, $err, $exit) = run_checked(args => [ 'section', 'One', $f, '--Exact' ]);
    is($exit, 2, 'TC-24c --Exact is rejected (no_ignore_case)');

    # TC-24d  POSIXLY_CORRECT must not reach the parser. Unpinned, it flips
    # Getopt::Long to require_order, and every option after the first file
    # would be silently demoted to a filename.
    for my $env (undef, '1') {
        my ($o, $e, $x) = run_checked(
            args => [ 'section', '', $f, '--level', '2' ],
            env  => { POSIXLY_CORRECT => $env },
        );
        is($x, 0, 'TC-24d exit 0 with POSIXLY_CORRECT=' . ($env // 'unset'));
        like($o, qr/body two/,
            'TC-24d same selection with POSIXLY_CORRECT=' . ($env // 'unset'));
    }
};

# ---------------------------------------------------------------------------
# TC-25..TC-28  Multi-file grouping and the partial-failure contract
# ---------------------------------------------------------------------------

subtest 'multiple files' => sub {
    my $a = fixture("# Aye\n\nbody a\n");
    my $b = fixture("# Bee\n\nbody b\n");

    my ($out, $err, $exit) = run_checked(args => [ 'sections', $a, $b ]);
    is($exit, 0, 'TC-25 two files: exit 0');
    like($out, qr/\Q$a\E/, 'TC-25 grouped under first filename');
    like($out, qr/\Q$b\E/, 'TC-25 grouped under second filename');

    ($out, $err, $exit) = run_checked(args => [ 'sections', $a ]);
    unlike($out, qr/\Q$a\E/, 'TC-26 single file prints bare, no filename header');

    # TC-27  Partial failure suppresses stdout entirely: a caller that checks
    # only the output cannot mistake a partial read for a complete one.
    my $missing = File::Spec->catfile($TMP, 'no-such-file.md');
    ($out, $err, $exit) = run_checked(args => [ 'sections', $a, $missing ]);
    is($exit, 2, 'TC-27 one unreadable file: exit 2');
    is($out, '', 'TC-27 stdout suppressed, not partially emitted');
    like($err, qr/\S/, 'TC-27 diagnostic on stderr');

    # TC-28  frontmatter across files
    my $fm = fixture("---\nk: v\n---\n\n# H\n");
    ($out, $err, $exit) = run_checked(args => [ 'frontmatter', $fm ]);
    is($exit, 0, 'TC-28 frontmatter: exit 0');
    like($out, qr/k: v/, 'TC-28 frontmatter body emitted');
    unlike($out, qr/^---/m, 'TC-28 fences omitted');

    ($out, $err, $exit) = run_checked(args => [ 'frontmatter', $a ]);
    is($exit, 1, 'TC-28 no frontmatter: exit 1');
};

# ---------------------------------------------------------------------------
# TC-29..TC-31  Help, version, POD
# ---------------------------------------------------------------------------

subtest 'help and version' => sub {
    my ($out, $err, $exit) = run_checked(args => [ '--help' ]);
    is($exit, 0, 'TC-29 --help: exit 0');
    like($out, qr/\bcwf-markdown-reader\b/, 'TC-29 help names the CwF program');
    like($out, qr/--title-pcre/, 'TC-29 help documents options');
    is($err, '', 'TC-29 help goes to stdout, not stderr');

    ($out, $err, $exit) = run_checked(args => [ '--version' ]);
    is($exit, 0, 'TC-30 --version: exit 0');
    like($out, qr/cwf-markdown-reader/, 'TC-30 version names the program');
    like($out, qr{\.cwf/docs/reference/cwf-markdown-reader\.md},
        'TC-30 version points at the provenance record');

    ($out, $err, $exit) = run_checked(args => [ '--usage' ]);
    is($exit, 0, 'TC-29 --usage: exit 0');
    like($out, qr/\bcwf-markdown-reader\b/, 'TC-29 --usage renders the help');

    ($out, $err, $exit) = run_checked(args => [ '--man' ]);
    is($exit, 2, 'TC-29 --man is deliberately absent');

    # TC-30a  A closed stdout must not be reported as success. An implicit
    # close at exit discards its status, handing the caller a truncated
    # section at exit 0.
    my $f = fixture("# One\n\nbody\n");
    my $pid = fork;
    die "fork: $!" unless defined $pid;
    if (!$pid) {
        open STDERR, '>', File::Spec->devnull or POSIX::_exit(127);
        close STDOUT;
        { exec { $HELPER } $HELPER, 'sections', $f }
        POSIX::_exit(127);
    }
    waitpid $pid, 0;
    my $closed_exit = $? >> 8;
    isnt($closed_exit, 0, 'TC-30a a failed stdout write does not exit 0');
    isnt($closed_exit, 127, 'TC-30a the helper actually ran');

    # TC-31  The POD drives --help, so broken markup silently mangles
    # functional output. Gate it rather than hope.
    require Pod::Checker;
    my $checker = Pod::Checker->new(-warnings => 0);
    $checker->parse_from_file($HELPER, File::Spec->devnull);
    is($checker->num_errors, 0, 'TC-31 podchecker reports no errors');

    # TC-31a  Rendering --help from POD makes the help *text* structurally
    # unable to drift. It does not do the same for the option *set*: the POD's
    # =item list and the GetOptions spec are two hand-maintained lists. Assert
    # they agree in both directions, or the "cannot drift" claim is a promise
    # about the half that was never the risk.
    my @src = split /^/, CWFTest::Fixtures::must_read_text($HELPER);

    # Each =item is attributed to the command whose "Options for 'x':" group
    # it sits under, so the acceptance check below invokes it the way the POD
    # says it is spelled. 'General' options are tried against 'section'.
    my (%documented, $group);
    for my $line (@src) {
        $group = $1 if $line =~ /^Options for '(\w+)':/;
        $group = 'section' if $line =~ /^General:/;
        next unless $line =~ /^=item\s+(.+)$/;
        my $item = $1;
        $documented{$1} = $group // 'section' while $item =~ /B<(--?[a-zA-Z][\w-]*)>/g;
    }
    my %declared = (
        # the dispatcher's pre-command forms, which never reach GetOptions
        '-h' => 1, '--help' => 1, '--usage' => 1, '--version' => 1,
    );
    for my $line (@src) {
        next unless $line =~ /^\s*'([a-zA-Z][\w|-]*)(?:=[si])?'\s*=>/;
        $declared{ length($_) == 1 ? "-$_" : "--$_" } = 1 for split /\|/, $1;
    }

    my @undocumented = sort grep { !$documented{$_} } keys %declared;
    my @unimplemented = sort grep { !$declared{$_} } keys %documented;
    is_deeply(\@undocumented,  [], 'TC-31a every accepted option is documented');
    is_deeply(\@unimplemented, [], 'TC-31a every documented option is accepted');

    # ... and the documented ones really are accepted, not merely declared.
    for my $opt (sort keys %documented) {
        next if $opt =~ /^(--help|-h|--usage|--version)$/;
        my $cmd = $documented{$opt};
        my @args = $cmd eq 'section' ? ('section', '', $f) : ($cmd, $f);
        push @args, $opt;
        push @args, '1' if $opt =~ /^(-n|--offset|--limit|--level)$/;
        my (undef, undef, $x) = run_checked(args => \@args);
        isnt($x, 2, "TC-31a $opt is accepted by '$cmd'");
    }
};

# ---------------------------------------------------------------------------
# TC-40..TC-42  Found by the manual security review of the deferred code half
# ---------------------------------------------------------------------------

subtest 'json is valid json' => sub {
    # TC-40  RFC 8259 requires every character below U+0020 to be escaped, not
    # just the five with short forms. Heading text is content from the file
    # being read, so a raw ESC both breaks strict parsers and pushes terminal
    # escape sequences through a channel that claims to emit data.
    my $f = fixture("# Plain\n\n# Esc\x1b[31mRed\n\n# Bell\x07Ring\n\n# Back\x08sp\n");
    my ($out, $err, $exit) = run_checked(args => [ 'sections', '--json', $f ]);
    is($exit, 0, 'TC-40 exit 0');
    unlike($out, qr/\x1b|\x07|\x08/, 'TC-40 no raw control bytes in the output');

    require JSON::PP;
    my $decoded = eval { JSON::PP->new->decode($out) };
    ok($decoded, 'TC-40 a strict JSON parser accepts the output')
        or diag("decode failed: $@");
    is_deeply([ map { $_->{title} } @$decoded ],
        [ "Plain", "Esc\x1b[31mRed", "Bell\x07Ring", "Back\x08sp" ],
        'TC-40 titles round-trip through the escaping unchanged');

    # TC-41  ... including a filename with a control byte, which is escaped by
    # the same routine in multi-file mode.
    my $odd = fixture("# A\n", name => "we\tird.md");
    my $b   = fixture("# B\n");
    ($out, $err, $exit) = run_checked(args => [ 'sections', '--json', $odd, $b ]);
    ok(eval { JSON::PP->new->decode($out) },
        'TC-41 a tab in a filename does not break the JSON');
};

subtest 'non-UTF-8 argv is an error, not an empty result' => sub {
    # TC-42  decode_utf8 without a CHECK substitutes U+FFFD silently, so a
    # non-UTF-8 title became a different string that matched nothing and was
    # reported as exit 1, "nothing matched" - failure disguised as absence.
    # Only reachable when perl has not already decoded argv itself, so the
    # PERL5OPT the suite runs under has to be cleared.
    my $f = fixture("# Cafe\n\nbody\n");

    # Control: the same shape with a decodable title really does reach the
    # "nothing matched" path, so the assertion below is about the bytes and
    # not about some other usage error.
    my (undef, undef, $ctl) = run_checked(
        args => [ 'section', 'Cafe-no-such-heading', $f ],
        env  => { PERL5OPT => undef, LC_ALL => 'C.UTF-8' },
    );
    is($ctl, 1, 'TC-42 control: a decodable non-matching title is exit 1');

    my ($out, $err, $exit) = run_checked(
        raw_args => [ 'section', "Caf\xe9", $f ],   # lone \xe9: not valid UTF-8
        env      => { PERL5OPT => undef, LC_ALL => 'C.UTF-8' },
    );
    is($exit, 2, 'TC-42 undecodable argument is exit 2, not exit 1');
    like($err, qr/not valid UTF-8/, 'TC-42 diagnosed as a decoding failure');
};

# ---------------------------------------------------------------------------
# TC-32  No process execution reachable through --help
#
# Pod::Usage will spawn perldoc (and interpolate $ENV{PAGER} into a
# shell-parsed system()) at -verbose >= 2. -noperldoc is the mitigation, and
# this proves it holds rather than asserting it in prose: a PATH poisoned with
# a perldoc that leaves a marker must leave no marker.
# ---------------------------------------------------------------------------

subtest 'no exec via help' => sub {
    my $bin    = File::Spec->catdir($TMP, 'poison');
    mkdir $bin;
    my $marker = File::Spec->catfile($TMP, 'spawned');
    for my $name (qw(perldoc pod2text more less cat)) {
        my $p = File::Spec->catfile($bin, $name);
        # The marker's path arrives by environment, never in the stub's text.
        CWFTest::Fixtures::write_file($p, "#!/bin/sh\ntouch \"\$CWF_TEST_MARKER\"\nexit 0\n", 0755);
    }
    for my $args ([ '--help' ], [ 'help' ], [ 'nosuchcommand' ]) {
        run_checked(
            args => $args,
            env  => { PATH => "$bin:" . ($ENV{PATH} // ''), PAGER => 'perldoc',
                      CWF_TEST_MARKER => $marker },
        );
    }
    ok(!-e $marker, 'TC-32 no external process spawned by help paths');
};

# ---------------------------------------------------------------------------
# TC-33  Backtracking. An audit that only looks for code execution passes a
# tool that hangs.
# ---------------------------------------------------------------------------

subtest 'pathological input completes' => sub {
    my $pad  = ' ' x 60_000;
    my $ticks = '`' x 5_000;
    my $f = fixture(
          "# Real\n"
        . "#$pad\n"
        . "# heading$pad\n"
        . "$ticks$pad\n"
        . "   $ticks\n"
        . "# After\n"
    );
    my $t0 = time;
    my ($out, $err, $exit) = run_checked(args => [ 'sections', $f ]);
    my $elapsed = time - $t0;
    cmp_ok($elapsed, '<', 10, 'TC-33 pathological fixture completes promptly');
    isnt($exit, 127, 'TC-33 helper ran');
};

# ---------------------------------------------------------------------------
# The one CwF dependency (Task 275.3). The reader finds CWF::MarkdownParser
# relative to its own file; a PERL5LIB or cwd copy must never be the one loaded,
# and nothing else from .cwf/lib may creep in.
# ---------------------------------------------------------------------------

subtest 'a planted CWF::MarkdownParser is never loaded' => sub {
    my $decoy = File::Spec->catdir($TMP, 'decoy');
    mkdir $decoy;
    mkdir File::Spec->catdir($decoy, 'CWF');
    writef(File::Spec->catfile($decoy, 'CWF', 'MarkdownParser.pm'),
           "die 'decoy CWF::MarkdownParser loaded';\n");
    my $f = fixture("# One\n\n## Two\n");
    my ($out, $err, $exit) = run_checked(
        args => [ 'sections', $f ],
        cwd  => $decoy,
        env  => { PERL5LIB => $decoy },
    );
    is($exit, 0, 'exit 0 with the decoy on PERL5LIB and as cwd');
    unlike($err, qr/decoy/, 'the decoy was not loaded');
    is_deeply(titles_of($out), [ '# One', '## Two' ], 'normal output');
};

subtest 'the loaded module set is pinned' => sub {
    my $probe = Cwd::abs_path("$FindBin::Bin/lib/reader-inc-probe");
    my $lib   = Cwd::abs_path("$FindBin::Bin/../.cwf/lib");
    my $f = fixture("# One\n");
    my ($out, $err, $exit) = run(exe => $probe, args => [ 'sections', $f ], cwd => $TMP);
    is($exit, 0, 'the probe ran the reader');

    my %inc  = map { $_ => 1 } $err =~ /^INC (\S+)$/mg;
    my ($from) = $err =~ /^FROM (.*)$/m;
    is_deeply([ sort grep { m{\ACWF/} } keys %inc ], [ 'CWF/IO.pm', 'CWF/MarkdownParser.pm' ],
              'CWF/* is exactly CWF::MarkdownParser and the CWF::IO it reads through');
    ok(!$inc{'CWF/Common.pm'}, 'CWF::Common is not loaded');

    # Measured on the reference build, all core. A module outside it is a new
    # transitive dependency to audit in .cwf/docs/reference/cwf-markdown-reader.md.
    my %core = map { $_ => 1 } qw(
        Carp.pm Config.pm Cwd.pm Encode.pm Encode/Alias.pm Encode/Config.pm
        Encode/Encoding.pm Encode/MIME/Name.pm Errno.pm Exporter.pm Exporter/Heavy.pm
        Fcntl.pm File/Spec.pm File/Spec/Unix.pm Getopt/Long.pm List/Util.pm
        Pod/Escapes.pm Pod/Simple.pm Pod/Simple/BlackBox.pm
        Pod/Simple/LinkSection.pm Pod/Simple/TiedOutFH.pm Pod/Text.pm
        Pod/Usage.pm Scalar/Util.pm Storable.pm Symbol.pm XSLoader.pm bytes.pm
        constant.pm if.pm integer.pm lib.pm overload.pm overloading.pm
        PerlIO.pm PerlIO/encoding.pm parent.pm strict.pm utf8.pm vars.pm warnings.pm
        warnings/register.pm
    );
    # The test-only privacy home every child gets through PERL5OPT (Task 317).
    is_deeply([ sort grep { !m{\ACWF/} && !$core{$_} && $_ ne 'CWFTest/PrivacyHome.pm' } keys %inc ], [],
              'every other module is within the audited core set')
        or diag join ' ', sort grep { !m{\ACWF/} && !$core{$_} } keys %inc;
    ok(!$inc{'FindBin.pm'}, 'FindBin is not loaded (its Cwd fallback spawns /bin/pwd)');
    is(defined $from ? Cwd::abs_path($from) : undef, "$lib/CWF/MarkdownParser.pm",
       "CWF::MarkdownParser comes from this checkout's .cwf/lib");
};

# ---------------------------------------------------------------------------
# TC-34  Central assertion: every non-zero exit observed above said something.
# ---------------------------------------------------------------------------

subtest 'every non-zero exit is diagnosed' => sub {
    ok(scalar @nonzero_seen, 'TC-34 non-zero exits were exercised');
    my @silent = grep { $_->[1] !~ /\S/ } @nonzero_seen;
    is_deeply([ map { $_->[0] } @silent ], [],
        'TC-34 no non-zero exit was silent on stderr');
};

done_testing;
