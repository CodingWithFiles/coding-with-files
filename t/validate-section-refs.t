#!/usr/bin/env perl
#
# validate-section-refs.t - Unit + integration tests for
# CWF::Validate::SectionRefs (section-citation and heading-anchor linter).
#
# Fixtures are real git repos because the module enumerates files via
# 'git ls-files'; staging ('git add') is sufficient (no commit needed for
# ls-files, so no git identity is required).
#
# Because the module resolves the reader at
# "$git_root/.cwf/scripts/command-helpers/cwf-markdown-reader", a fixture can
# simply PLANT a reader at that path - the real one for behavioural cases, a
# stub for failure cases. No test-only injection knob is added to validate(),
# whose signature stays identical to its nine siblings.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use File::Copy qw(copy);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

BEGIN { use_ok('CWF::Validate::SectionRefs', qw(validate skipped_count)) }

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $READER = "$REPO/.cwf/scripts/command-helpers/cwf-markdown-reader";
my $READER_REL = '.cwf/scripts/command-helpers/cwf-markdown-reader';

# Build a fresh git-repo fixture from { relpath => content }, plant a reader,
# stage, and return the root. 'reader' is either the real reader (default) or
# the source of a stub to write in its place; undef plants nothing.
sub git_fixture {
    my (%arg) = @_;
    my $files  = $arg{files};
    my $root   = tempdir(CLEANUP => 1);
    system('git', 'init', '-q', $root) == 0 or die 'git init fixture failed';

    for my $rel (sort keys %$files) {
        _write("$root/$rel", $files->{$rel});
    }

    if (!exists $arg{reader}) {
        make_path("$root/.cwf/scripts/command-helpers");
        copy($READER, "$root/$READER_REL") or die "copy reader: $!";
        chmod 0755, "$root/$READER_REL";
        # The reader loads CWF::MarkdownParser, and it CWF::IO, relative to
        # itself (Task 275.3, 303.1).
        make_path("$root/.cwf/lib/CWF");
        for my $m (qw(MarkdownParser IO)) {
            copy("$REPO/.cwf/lib/CWF/$m.pm", "$root/.cwf/lib/CWF/$m.pm")
                or die "copy CWF::$m: $!";
        }
    }
    elsif (defined $arg{reader}) {
        _write("$root/$READER_REL", $arg{reader});
        chmod 0755, "$root/$READER_REL";
    }

    # { relpath => link target }, for the adopter layout (tracked symlinks).
    for my $rel (sort keys %{ $arg{symlinks} // {} }) {
        my ($dir) = "$root/$rel" =~ m{^(.*)/[^/]+$};
        make_path($dir) unless -d $dir;
        symlink($arg{symlinks}{$rel}, "$root/$rel") or die "symlink $rel: $!";
    }

    system('git', '-C', $root, 'add', '-A') == 0 or die 'git add fixture failed';
    return $root;
}

sub _write {
    my ($abs, $content) = @_;
    my ($dir) = $abs =~ m{^(.*)/[^/]+$};
    make_path($dir) if $dir && !-d $dir;
    CWFTest::Fixtures::write_file($abs, $content);
}

# A stub reader that always exits $code after printing $out.
sub stub {
    my ($code, $out) = @_;
    # Escape BOTH the quote and the backslash: a Perl single-quoted string
    # treats \ as an escape introducer, so escaping only ' would silently
    # change what a payload containing \ prints - and this stub's whole job is
    # to emit reader JSON, where \uXXXX and \\ are exactly what TC-21 is about.
    $out =~ s/([\\'])/\\$1/g;
    return "#!/usr/bin/env perl\nprint '$out';\nexit $code;\n";
}

#==============================================================================
# The section-citation form
#==============================================================================
subtest 'TC-1: exact single match is clean' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Report contract\n\nbody\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Report contract\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'no violations') or diag explain \@v;
};

subtest 'TC-2: leading-phrase match is CLEAN (the house idiom)' => sub {
    # Regression guard. 12 live citations name a heading's leading phrase and
    # omit a trailing parenthetical. An implementer "tightening" the match to
    # exact would break every one of them; this test says so out loud.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Report contract (all reviewer agents)\n\nbody\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Report contract\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'leading phrase resolves by substring') or diag explain \@v;
};

subtest 'TC-3: zero matches is a violation' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Something else\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Report contract\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 1, 'one violation');
    is($v[0]{category}, 'SECTION_REFS', 'category');
    is($v[0]{file},     '.cwf/docs/cite.md', 'citing file');
    is($v[0]{field},    'line 1',       'line number');
    like($v[0]{fix}, qr/No heading of/, 'fix names the failure');
};

subtest 'TC-4: two matches is a violation naming the count' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Report contract A\n\n## Report contract B\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Report contract\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 1, 'one violation');
    like($v[0]{fix}, qr/matches 2 headings/, 'count is named');
    like($v[0]{fix}, qr/would return all of them/, 'consequence is stated');
};

#==============================================================================
# The anchor form
#==============================================================================
subtest 'TC-5: anchor matching a heading slug is clean' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Verify Git Branch (before Step 1)\n",
        '.cwf/docs/cite.md'   => "Read `.cwf/docs/target.md#verify-git-branch-before-step-1`.\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'full slug resolves') or diag explain \@v;
};

subtest 'TC-6: anchor matching nothing is a violation' => sub {
    # The partial-anchor case that seeded this task: an anchor is EXACT, so a
    # leading phrase that works for the section form does not work here.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Verify Git Branch (before Step 1)\n",
        '.cwf/docs/cite.md'   => "Read `.cwf/docs/target.md#verify-git-branch`.\n",
    });
    my @v = validate($root);
    is(scalar @v, 1, 'partial anchor does not resolve');
    is($v[0]{actual}, '.cwf/docs/target.md#verify-git-branch', 'citation echoed');
};

subtest 'TC-7: punctuation and backticks slug correctly' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## CHANGELOG.md and BACKLOG.md Update (Step 8)\n",
        '.cwf/docs/cite.md'   => "Read `.cwf/docs/target.md#changelogmd-and-backlogmd-update-step-8`.\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'dots and parens dropped, spaces hyphenated') or diag explain \@v;
};

subtest 'TC-8: duplicate headings take -1 / -2' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Notes\n\n## Notes\n\n## Notes\n",
        '.cwf/docs/cite.md'   => "a `.cwf/docs/target.md#notes` b `.cwf/docs/target.md#notes-1` c `.cwf/docs/target.md#notes-2`\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'all three duplicate slugs resolve') or diag explain \@v;

    my $bad = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Notes\n",
        '.cwf/docs/cite.md'   => "`.cwf/docs/target.md#notes-1`\n",
    });
    is(scalar(validate($bad)), 1, 'a suffix with no duplicate does not resolve');
};

#==============================================================================
# Fenced blocks and line numbering
#==============================================================================
subtest 'TC-9/10: citations inside ``` and ~~~ fences are not matched' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/tick.md'   => "```\n`.cwf/docs/target.md` \x{a7} \"Nope\"\n```\n",
        '.cwf/docs/tilde.md'  => "~~~\n`.cwf/docs/target.md#nope`\n~~~\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'fenced example text is not a live citation') or diag explain \@v;
};

subtest 'TC-11: a violation after a fence reports the REAL line number' => sub {
    # Fenced lines are BLANKED, not deleted. Deleting would shift every
    # subsequent line number, so every violation after the first fence would
    # point at the wrong line - a report that is actively misleading.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/cite.md'   => "intro\n```\n`.cwf/docs/target.md` \x{a7} \"Nope\"\n```\n\n`.cwf/docs/target.md` \x{a7} \"Absent\"\n",
    });
    my @v = validate($root);
    is(scalar @v, 1, 'only the unfenced citation is flagged');
    is($v[0]{field}, 'line 6', 'line number survives fence blanking');
};

#==============================================================================
# Target resolution and containment
#==============================================================================
subtest 'TC-12: unresolvable target is skipped and counted, not flagged' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/cite.md' => "See `.cwf/docs/nowhere.md` \x{a7} \"Whatever\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'no violation for a target that does not exist');
    is(skipped_count(), 1, 'coverage collapse is counted');
};

subtest 'TC-13: a target escaping the root via .. is skipped, not opened' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/cite.md' => "See `../../../../etc/passwd.md` \x{a7} \"root\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'no violation');
    is(skipped_count(), 1, 'containment failure counts as a skip');
};

SKIP: {
    my $tmp = tempdir(CLEANUP => 1);
    skip 'filesystem does not support symlinks', 1
        unless eval { symlink('.', "$tmp/l") };

    subtest 'TC-14: a symlinked directory component cannot escape the root' => sub {
        # File::Spec->canonpath is purely LEXICAL: it removes neither .. nor
        # symlinks, so a canonpath-only guard would let this through.
        my $outside = tempdir(CLEANUP => 1);
        _write("$outside/secret.md", "# S\n\n## Secret\n");

        my $root = git_fixture(files => {
            '.cwf/docs/cite.md' => "See `.cwf/docs/link/secret.md` \x{a7} \"Secret\".\n",
        });
        symlink($outside, "$root/.cwf/docs/link") or die "symlink: $!";

        my @v = validate($root);
        is(scalar @v, 0, 'no violation');
        is(skipped_count(), 1, 'realpath guard rejects the symlinked component');
    };
}

subtest 'TC-15: a cited string beginning with - never reaches argv as an option' => sub {
    # Only the resolved ABSOLUTE target path is passed to the reader, and it is
    # passed after '--'. The heading text never reaches argv at all.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## -n dashes\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"-n dashes\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'leading-dash heading text is matched, not parsed') or diag explain \@v;
};

#==============================================================================
# Reader failure modes - the fail-closed posture
#==============================================================================
subtest 'TC-16: reader exit 1 ([]) is an EMPTY heading set, not a skip' => sub {
    # Four in-scope files have zero headings. Folding exit 1 into "skip" would
    # silently exempt every citation into them - the coverage hole this
    # checker exists to close.
    my $root = git_fixture(
        files  => { '.cwf/docs/cite.md' => "See `.cwf/docs/target.md` \x{a7} \"Anything\".\n",
                    '.cwf/docs/target.md' => "no headings here\n" },
        reader => stub(1, '[]'),
    );
    my @v = validate($root);
    is(scalar @v, 1, 'citation into a headingless file is a violation');
    unlike($v[0]{field}, qr/checker unavailable/, 'not a hard error');
};

subtest 'TC-17: reader exit 2 is a hard-error RECORD, not a die' => sub {
    # A die would abort cwf-manage's whole aggregation and suppress the other
    # nine reports - including the Security report explaining why the reader
    # is broken.
    my $root = git_fixture(
        files  => { '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Anything\".\n",
                    '.cwf/docs/target.md' => "# T\n" },
        reader => stub(2, ''),
    );
    my @v = eval { validate($root) };
    is($@, '', 'validate returned rather than died');
    is(scalar @v, 1, 'one record');
    like($v[0]{field},  qr/checker unavailable/, 'subject is the checker, not the citation');
    like($v[0]{actual}, qr/exited 2/,            'exit status is reported');
};

subtest 'TC-18: an absent reader is a hard-error record, not a silent pass' => sub {
    my $root = git_fixture(
        files  => { '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Anything\".\n",
                    '.cwf/docs/target.md' => "# T\n" },
        reader => undef,
    );
    my @v = validate($root);
    is(scalar @v, 1, 'one record');
    like($v[0]{actual}, qr/not present or not executable/, 'cause is named');
};

subtest 'TC-19: malformed JSON is a hard-error record, not a skip' => sub {
    my $root = git_fixture(
        files  => { '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Anything\".\n",
                    '.cwf/docs/target.md' => "# T\n" },
        reader => stub(0, '{not json'),
    );
    my @v = validate($root);
    is(scalar @v, 1, 'one record');
    like($v[0]{actual}, qr/unparseable JSON/, 'cause is named');
};

#==============================================================================
# Encoding
#==============================================================================
subtest 'TC-20: a non-ASCII heading case-folds and slugs correctly' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Naïve Größe\n",
        '.cwf/docs/sec.md'    => "See `.cwf/docs/target.md` \x{a7} \"na\x{ef}ve gr\x{f6}\x{df}e\".\n",
        '.cwf/docs/anc.md'    => "Read `.cwf/docs/target.md#na\x{ef}ve-gr\x{f6}\x{df}e`.\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'Unicode-aware fold and slug') or diag explain \@v;
};

subtest 'TC-21: headings containing " or \\ are JSON-decoded, not scraped' => sub {
    # Guards against regex-scraping the reader's output. The reader escapes \\,
    # \" and \uXXXX; a scrape would mis-parse the escaped heading and corrupt
    # the heading LIST, breaking citations of the file's OTHER headings. So the
    # assertion is made on a neighbouring heading, which is what a scraping bug
    # would actually damage.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## The \"quoted\" one\n\n## Back\\slash\n\n## Plain neighbour\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Plain neighbour\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'neighbouring heading still resolves') or diag explain \@v;

    # A backslash IS citable; a literal double quote is NOT, because the
    # citation grammar delimits the heading with quotes and has no escape. That
    # is a property of the form, recorded here rather than worked around.
    my $bs = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Back\\slash\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Back\\slash\".\n",
    });
    is(scalar(validate($bs)), 0, 'a backslash in a heading is citable') ;
};

#==============================================================================
# Fail-open guards. Every case here previously returned "clean" from a scan
# that did not happen - the failure shape this whole module exists to refuse.
#==============================================================================
subtest 'TC-26: a failed git ls-files is a hard error, not an empty scan' => sub {
    # A list-form open '-|' returns a pid once the FORK succeeds; an execvp
    # failure lands in the child afterwards. So the enumeration can "succeed",
    # read nothing, and report a clean tree over a scan that never ran.
    my $root = tempdir(CLEANUP => 1);        # deliberately NOT a git repo
    my @v = validate($root);
    is(scalar @v, 1, 'one record');
    like($v[0]{field},  qr/checker unavailable/, 'subject is the checker');
    like($v[0]{actual}, qr/git ls-files/,        'cause names the enumeration');
};

subtest 'TC-27: an unreadable in-scope file is counted, not silently dropped' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7} \"Real\".\n",
    });
    chmod 0000, "$root/.cwf/docs/cite.md";
    SKIP: {
        skip 'running as root: mode 0000 is still readable', 2 if -r "$root/.cwf/docs/cite.md";
        my @v = validate($root);
        is(scalar @v, 0, 'no violation invented');
        is(skipped_count(), 0, 'NOT counted as an unresolvable target');
        is_deeply([CWF::Validate::SectionRefs::unscanned_files()],
            ['.cwf/docs/cite.md'],
            'reported as an unscanned FILE, by name');
    }
    chmod 0644, "$root/.cwf/docs/cite.md";
};

subtest 'TC-28: an unclosed fence blanks to EOF and is counted' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/cite.md'   => "```\nopened and never closed\n\n`.cwf/docs/target.md` \x{a7} \"Absent\"\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'citations after the stray fence are not checked');
    is(skipped_count(), 0, 'NOT counted as an unresolvable target');
    is_deeply([CWF::Validate::SectionRefs::unscanned_files()],
        ['.cwf/docs/cite.md'],
        'the file is NAMED, so an operator has somewhere to look');
};

subtest 'TC-29: fence semantics match cwf-markdown-reader' => sub {
    # A 4-space indent is an indented code block, not a fence; and a closing
    # line carrying an info string does not close. Disagreeing with the repo's
    # own parser would mask or manufacture violations, and R6's remediation
    # made fence semantics load-bearing.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/cite.md'   => "    ```\n`.cwf/docs/target.md` \x{a7} \"Absent\"\n",
    });
    my @v = validate($root);
    is(scalar @v, 1, 'a 4-space-indented ``` does not open a fence');
    is($v[0]{field}, 'line 2', 'line number is right');
};

#==============================================================================
# Scope
#==============================================================================
subtest 'TC-22: files outside .cwf/ .claude/ docs/ are not scanned' => sub {
    # `path.md#anchor` is ordinary Markdown. Unscoped, an installed CwF would
    # fail validate on a user's own documentation with no suppression path.
    my $root = git_fixture(files => {
        '.cwf/docs/target.md'        => "# T\n\n## Real\n",
        'README.md'                  => "Read `.cwf/docs/target.md#nope`.\n",
        'src/notes.md'               => "See `.cwf/docs/target.md` \x{a7} \"Nope\".\n",
        # docs/ is maintainer-tier in the CwF source repo and is NOT installed,
        # so downstream it is entirely the adopter's prose. Same for a skill or
        # agent the adopter wrote themselves, which sit beside the cwf- ones.
        'docs/adopter.md'            => "Read `.cwf/docs/target.md#nope`.\n",
        '.claude/agents/theirs.md'   => "Read `.cwf/docs/target.md#nope`.\n",
        '.claude/skills/theirs/SKILL.md' => "See `.cwf/docs/target.md` \x{a7} \"Nope\".\n",
    });
    my @v = validate($root);
    is(scalar @v, 0, 'user-owned prose is out of scope') or diag explain \@v;
};

#==============================================================================
# Task 293 FR1: an adopter's skills (tracked .cwf-skills/ + symlinks)
#==============================================================================
my %TARGET = ('.cwf/docs/t.md' => "# T\n\n## Real\n");
my $BROKEN = "See `.cwf/docs/t.md` \x{a7} \"Missing\".\n";
sub unscanned { [ sort(CWF::Validate::SectionRefs::unscanned_files()) ] }

subtest 'TC-1.1: a broken citation in an adopter skill body is reported' => sub {
    my $root = git_fixture(
        files    => { %TARGET, '.cwf-skills/cwf-x/SKILL.md' => $BROKEN },
        symlinks => { '.claude/skills/cwf-x' => '../../.cwf-skills/cwf-x' },
    );
    my @v = validate($root);
    is(scalar @v, 1, 'one violation') or diag explain \@v;
    is($v[0]{file}, '.cwf-skills/cwf-x/SKILL.md', 'named by its staging path');
    is_deeply(unscanned(), [], 'the link is covered');
};

subtest 'TC-1.2: one file reachable by two tracked paths is reported once' => sub {
    my $root = git_fixture(
        files    => { %TARGET, '.cwf/a.md' => $BROKEN },
        symlinks => { '.cwf/b.md' => 'a.md' },
    );
    my @v = validate($root);
    is(scalar @v, 1, 'exactly one violation') or diag explain \@v;
};

subtest 'TC-1.3: a citing file resolving outside the repo is not read' => sub {
    my $out = tempdir(CLEANUP => 1);
    _write("$out/elsewhere.md", $BROKEN);
    my $root = git_fixture(
        files    => \%TARGET,
        symlinks => { '.cwf/out.md' => "$out/elsewhere.md" },
    );
    my @v = validate($root);
    is(scalar @v, 0, 'nothing reported from outside') or diag explain \@v;
    is_deeply(unscanned(), ['.cwf/out.md'], 'listed as unscanned');
};

subtest 'TC-1.4: a dangling citing symlink is unscanned, not a die' => sub {
    my $root = git_fixture(files => \%TARGET,
                           symlinks => { '.cwf/gone.md' => 'nowhere.md' });
    my @v = eval { validate($root) };
    is($@, '', 'no die');
    is_deeply(unscanned(), ['.cwf/gone.md'], 'listed as unscanned');
};

subtest 'TC-1.5: a citing symlink to a FIFO is unscanned, not a hang' => sub {
    require POSIX;
    my $root = git_fixture(files => \%TARGET,
                           symlinks => { '.cwf/pipe.md' => 'fifo' });
    POSIX::mkfifo("$root/.cwf/fifo", 0600) or die "mkfifo: $!";
    my @v;
    my $ok = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 10;
        @v = validate($root);
        alarm 0;
        1;
    };
    ok($ok, 'returns without blocking') or diag $@;
    is_deeply(unscanned(), ['.cwf/pipe.md'], 'listed as unscanned');
};

subtest 'TC-1.6: a skill link with no tracked body is reported' => sub {
    my $root = git_fixture(files => \%TARGET,
                           symlinks => { '.claude/skills/cwf-y' => '../../.cwf-skills/cwf-y' });
    validate($root);
    is_deeply(unscanned(), ['.claude/skills/cwf-y'], 'the link is named');
};

subtest 'TC-1.7: losing one skill body of two is reported' => sub {
    my $root = git_fixture(
        files    => { %TARGET, '.cwf-skills/cwf-x/SKILL.md' => "# x\n" },
        symlinks => { '.claude/skills/cwf-x' => '../../.cwf-skills/cwf-x',
                      '.claude/skills/cwf-y' => '../../.cwf-skills/cwf-y' },
    );
    validate($root);
    is_deeply(unscanned(), ['.claude/skills/cwf-y'], 'only the uncovered link');

    # A same-named body elsewhere under .cwf/ is not the link's staging body.
    $root = git_fixture(
        files    => { %TARGET, '.cwf/stray/cwf-y/SKILL.md' => "# y\n" },
        symlinks => { '.claude/skills/cwf-y' => '../../.cwf-skills/cwf-y' },
    );
    validate($root);
    is_deeply(unscanned(), ['.claude/skills/cwf-y'], 'a stray cwf-y/SKILL.md does not cover it');
};

subtest 'TC-1.8: core.symlinks=false still classifies and checks links' => sub {
    my $src = git_fixture(
        files    => { %TARGET, '.cwf-skills/cwf-x/SKILL.md' => $BROKEN },
        symlinks => { '.claude/skills/cwf-x' => '../../.cwf-skills/cwf-x',
                      '.claude/skills/cwf-y' => '../../.cwf-skills/cwf-y' },
    );
    system('git', '-C', $src, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid',
           'commit', '-qm', 'fixture') == 0 or die 'commit fixture failed';
    my $clone = tempdir(CLEANUP => 1);
    system('git', '-c', 'core.symlinks=false', 'clone', '-q', $src, "$clone/r") == 0
        or die 'clone failed';
    my $root = "$clone/r";
    ok(!-l "$root/.claude/skills/cwf-x", 'the link is a plain file here');
    my @v = validate($root);
    is(scalar @v, 1, 'the body is still scanned') or diag explain \@v;
    is_deeply(unscanned(), ['.claude/skills/cwf-y'], 'coverage still checked');
};

subtest 'TC-1.9: this repository - scanned set is a superset, no new gaps' => sub {
    my ($files, $links) = CWF::Validate::SectionRefs::_scoped_files($REPO);
    my %now = map { $_ => 1 } @$files;
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $REPO }, 'git', 'ls-files', '-z', '--',
        '.cwf/*.md', '.cwf/*.md.template',
        '.claude/agents/cwf-*.md', '.claude/rules/cwf-*.md',
        '.claude/skills/cwf-*/*.md', '.claude/skills/cwf-*.md');
    $rc == 0 or die "baseline ls-files failed: $err";
    my @base = grep { length } split /\0/, $out;
    ok(scalar @base > 100, 'baseline enumeration is real');
    is_deeply([ grep { !$now{$_} } @base ], [], 'every baseline path still scanned');
    is_deeply($links, [], 'real skill directories yield no link entries');
    validate($REPO);
    is_deeply(unscanned(), [], 'no unscanned files');
};

#==============================================================================
# Task 307: each gap carries its item and why
#==============================================================================
sub detail { [ sort { $a->{file} cmp $b->{file} } CWF::Validate::SectionRefs::unscanned_detail() ] }
sub unres  { [ CWF::Validate::SectionRefs::unresolved_citations() ] }

subtest 'TC-11: _resolve returns a pair and refuses scalar context' => sub {
    my $root = git_fixture(files => \%TARGET);
    my @ok = CWF::Validate::SectionRefs::_resolve($root, '.cwf/x.md', '.cwf/docs/t.md');
    is(scalar @ok, 2, 'a pair');
    ok(defined $ok[0] && !defined $ok[1], 'found: (real, undef)');
    is_deeply([ CWF::Validate::SectionRefs::_resolve($root, '.cwf/x.md', 'nope.md') ], [ undef, 'absent' ],
              'missing: (undef, absent)');
    my $s = eval { my $x = CWF::Validate::SectionRefs::_resolve($root, '.cwf/x.md', 'nope.md'); 1 };
    ok(!$s, 'scalar context dies');
    like($@, qr/list context only/, 'saying so');
};

subtest 'unresolved citations: why is absent or outside; the count is unchanged' => sub {
    my $out = tempdir(CLEANUP => 1);
    _write("$out/real.md", "# R\n\n## Real\n");
    my $root = git_fixture(
        files => { %TARGET, '.cwf/docs/cite.md' =>
            "`.cwf/docs/none.md` \x{a7} \"A\"\n`.cwf/docs/lnk.md` \x{a7} \"Real\"\n"
          . "`.cwf/docs/dang.md` \x{a7} \"A\"\n`.cwf/docs/dir.md` \x{a7} \"A\"\n" },
        symlinks => { '.cwf/docs/lnk.md' => "$out/real.md", '.cwf/docs/dang.md' => "$out/gone.md",
                      '.cwf/docs/dir.md' => $out });
    validate($root);
    is(skipped_count(), 4, 'every unresolved citation is counted');
    is_deeply(unres(), [
        { file => '.cwf/docs/cite.md', target => '.cwf/docs/none.md', why => 'absent' },
        { file => '.cwf/docs/cite.md', target => '.cwf/docs/lnk.md',  why => 'outside' },
        { file => '.cwf/docs/cite.md', target => '.cwf/docs/dang.md', why => 'outside' },
        { file => '.cwf/docs/cite.md', target => '.cwf/docs/dir.md',  why => 'outside' } ],
        'a link out of the repository, dangling or to a directory, is outside; a missing file is absent');

    # A missing target that would lie outside: a lexical ../ escape, or a
    # missing leaf under a directory symlink that leaves the repository.
    my $esc = git_fixture(
        files => { %TARGET, '.cwf/docs/cite.md' =>
            "`../../../../../nowhere-307.md` \x{a7} \"A\"\n`.cwf/docs/outdir/missing.md` \x{a7} \"A\"\n" },
        symlinks => { '.cwf/docs/outdir' => $out });
    validate($esc);
    is_deeply([ map { $_->{why} } @{ unres() } ], [ 'outside', 'outside' ],
              'a ../ escape and a missing leaf under an outward directory link are outside');

    # `..` past a missing directory, a dangling directory link, and a nested
    # doc's ../ citation of a missing in-repository file.
    my $more = git_fixture(
        files => { %TARGET, '.cwf/docs/skills/cite.md' =>
            "`nodir/../../../../../../x.md` \x{a7} \"A\"\n`.cwf/docs/danglink/x.md` \x{a7} \"A\"\n"
          . "`../conventions/missing.md` \x{a7} \"A\"\n" },
        symlinks => { '.cwf/docs/danglink' => "$out/no-such-dir" });
    validate($more);
    is_deeply([ map { $_->{why} } @{ unres() } ], [ 'outside', 'outside', 'absent' ],
              '.. through a missing dir and a dangling dir link are outside; an in-repo ../ miss is absent');

    # `..` after an in-repository link to a shallower directory: lexically
    # `.cwf/x.md`, but the kernel climbs from the link's target, out of the repository.
    my $up = git_fixture(
        files => { %TARGET, '.cwf/docs/cite.md' =>
            "`.cwf/docs/up/../../x.md` \x{a7} \"A\"\n`.cwf/docs/up/../x.md` \x{a7} \"A\"\n" },
        symlinks => { '.cwf/docs/up' => '..' });
    validate($up);
    # The second resolves inside the repository: distrust, not resolution, decides.
    is_deeply([ map { $_->{why} } @{ unres() } ], [ 'outside', 'outside' ],
              '.. after an in-repository directory link is not trusted: outside, even when it stays inside');
};

subtest 'unscanned detail: each reason recorded' => sub {
    my $out = tempdir(CLEANUP => 1);
    _write("$out/e.md", "# e\n");
    my $root = git_fixture(
        files => { %TARGET, '.cwf/fence.md' => "```\nopen\n", '.cwf/bad.md' => '',
                   '.cwf/ok.md' => "# ok\n" },
        symlinks => { '.cwf/out.md' => "$out/e.md",
                      '.claude/skills/cwf-in'  => '../../.cwf-skills/cwf-in',
                      '.claude/skills/cwf-out' => $out,
                      '.claude/skills/cwf-dng' => "$out/gone" });
    make_path("$root/.cwf-skills/cwf-in");
    CWFTest::Fixtures::write_file_bytes("$root/.cwf/bad.md", "\xff\xfe");
    validate($root);
    is_deeply(detail(), [
        { file => '.claude/skills/cwf-dng', why => 'outside' },
        { file => '.claude/skills/cwf-in',  why => 'skill-link' },
        { file => '.claude/skills/cwf-out', why => 'outside' },
        { file => '.cwf/bad.md',   why => 'undecodable' },
        { file => '.cwf/fence.md', why => 'unclosed-fence' },
        { file => '.cwf/out.md',   why => 'outside' } ], 'reasons');
    is_deeply(unscanned(), [ sort map { $_->{file} } @{ detail() } ], 'unscanned_files maps to files');
    ok((grep { $_ eq '.cwf/ok.md' } CWF::Validate::SectionRefs::scanned_files()), 'scanned_files lists a scanned file');
};

#==============================================================================
# Recorded gaps - deliberately uncovered, asserted so they are not mistaken
# for accidental passes
#==============================================================================
subtest 'TC-23/24: numeric §N and intra-file [text](#anchor) are out of scope' => sub {
    my $root = git_fixture(files => {
        '.cwf/docs/target.md' => "# T\n\n## Real\n",
        '.cwf/docs/cite.md'   => "See `.cwf/docs/target.md` \x{a7}1 and [text](#nope).\n",
    });
    my @v = eval { validate($root) };
    is($@, '', 'no crash');
    is(scalar @v, 0, 'neither form is checked - recorded gap, not a clean bill');
};

#==============================================================================
# TC-25: the real repository is clean at HEAD
#==============================================================================
subtest 'TC-25: real repo has no unresolvable section citations' => sub {
    my @v = validate($REPO);
    is(scalar @v, 0, 'repo is clean') or diag explain \@v;
    is(skipped_count(), 0, 'every citation names a resolvable target');
};

done_testing();
