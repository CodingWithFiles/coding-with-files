#!/usr/bin/env perl
#
# owner-question-rule.t - every owner-question ask site carries the short form
# of the "unanswered question means stop" rule (CWF Task 303.2, b- FR4).
#
# The short form is read from the rule file's `## Short form` section, never
# copied here, so editing the rule cannot leave this test checking stale text.
# check_tree runs once on the repo and once per failure mode on a fixture copy.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Spec;
use File::Path qw(make_path);
use File::Basename qw(dirname);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures qw(read_file);
use Cwd qw(abs_path);

CWFTest::Fixtures::tap_utf8();

my $REPO = abs_path(File::Spec->catdir($FindBin::Bin, '..'));
my $RULE = '.claude/rules/cwf-owner-questions.md';
my $MAX_RULE_LINES = 15;

# File -> number of ask sites in it (d- Step 3). An ask site names a recommended
# or default option, a waiver, or an owner-choice route.
my %SITES = (
    '.claude/skills/cwf-implementation-exec/SKILL.md' => 5,
    '.claude/skills/cwf-testing-exec/SKILL.md'        => 5,
    '.claude/skills/cwf-requirements-plan/SKILL.md'   => 1,
    '.claude/skills/cwf-design-plan/SKILL.md'         => 1,
    '.claude/skills/cwf-implementation-plan/SKILL.md' => 1,
    '.cwf/docs/skills/plan-review.md'                 => 1,
    '.cwf/docs/skills/checkpoint-commit.md'           => 2,
    '.cwf/docs/skills/security-review.md'             => 1,
);

sub squash { my ($s) = @_; $s =~ s/\s+/ /g; $s =~ s/\A | \z//g; return $s }

# The section body, or (undef, reason). The reader's -n probe tells a
# duplicated heading apart from a single one, and it skips fenced headings.
sub short_form {
    my ($path) = @_;
    my $reader = File::Spec->catfile(
        $REPO, '.cwf', 'scripts', 'command-helpers', 'cwf-markdown-reader');
    my @args = ('section', '--exact', '--level', '2', '--no-line-numbers');
    my ($rc2) = CWFTest::Fixtures::run_cmd({}, $reader, @args, '-n', '2', '--', 'Short form', $path);
    return (undef, 'duplicated') if $rc2 == 0;
    my ($rc, $t) = CWFTest::Fixtures::run_cmd({}, $reader, @args, '-n', '1', '--', 'Short form', $path);
    return (undef, 'missing') if $rc != 0;
    $t =~ s/\A[^\n]*\n//;    # the heading line
    my $body = squash($t);
    return (undef, 'empty') if $body eq '';
    return ($body);
}

# Returns the list of failures, each naming its file.
sub check_tree {
    my ($root, $sites) = @_;
    my @fail;
    my $rule = "$root/$RULE";
    my $text = -r $rule ? read_file($rule) : undef;
    return ("$RULE: missing or unreadable") unless defined $text;
    my $lines = () = $text =~ /\n/g;
    push @fail, "$RULE: $lines lines, over $MAX_RULE_LINES" if $lines > $MAX_RULE_LINES;
    my ($short, $why) = short_form($rule);
    return (@fail, "$RULE: short-form section $why") unless defined $short;
    return (@fail, 'site list is empty') unless %$sites;
    for my $file (sort keys %$sites) {
        my $body = -r "$root/$file" ? read_file("$root/$file") : undef;
        if (!defined $body) { push @fail, "$file: unreadable"; next }
        my $flat = squash($body);
        my $n = () = $flat =~ /\Q$short\E/g;
        push @fail, "$file: $n short form(s), expected $sites->{$file}"
            if $n < $sites->{$file};
    }
    return @fail;
}

# A copy of the rule file and every site file, so a case can break one.
sub fixture {
    my $dir = tempdir(CLEANUP => 1);
    for my $f ($RULE, keys %SITES) {
        make_path(dirname("$dir/$f"));
        CWFTest::Fixtures::write_file("$dir/$f", read_file("$REPO/$f"));
    }
    return $dir;
}

sub edit_rule {
    my ($dir, $code) = @_;
    my $t = read_file("$dir/$RULE");
    local $_ = $t;
    $code->();
    CWFTest::Fixtures::write_file("$dir/$RULE", $_);
    return;
}

sub fails_naming {
    my ($dir, $sites, $re, $name) = @_;
    my @f = check_tree($dir, $sites);
    ok((grep { /$re/ } @f), $name) or diag explain \@f;
    return;
}

my $RE_RULE = qr/\Q$RULE\E/;

is_deeply([check_tree($REPO, \%SITES)], [], 'TC-1: the repo passes');

{
    my $d = fixture();
    unlink "$d/$RULE" or die "unlink: $!";
    fails_naming($d, \%SITES, $RE_RULE, 'TC-2: rule file missing');
}

{
    my $d = fixture();
    edit_rule($d, sub { s/^## Short form$/## Renamed/m or die 'fixture' });
    fails_naming($d, \%SITES, qr/\Q$RULE\E.*missing/, 'TC-3: short-form section missing');

    $d = fixture();
    edit_rule($d, sub { s/^## Short form\n.*\z/## Short form\n/ms or die 'fixture' });
    fails_naming($d, \%SITES, qr/\Q$RULE\E.*empty/, 'TC-3: short-form section empty');

    $d = fixture();
    edit_rule($d, sub { $_ = s/\n## Short form\n\n[^\n]+\n\z/\n/r . "\n## Short form\n\nx\n\n## Short form\n\ny\n" });
    fails_naming($d, \%SITES, qr/\Q$RULE\E.*duplicated/, 'TC-3: short-form section duplicated');
}

my ($short) = short_form("$REPO/$RULE");
my ($site) = '.claude/skills/cwf-implementation-exec/SKILL.md';

{
    my $d = fixture();
    my $t = read_file("$d/$site");
    my @lines = split /\n/, $t, -1;
    my ($i) = grep { squash($lines[$_]) eq $short } 0 .. $#lines;
    die 'fixture: no short-form line' unless defined $i;
    splice @lines, $i, 1;
    CWFTest::Fixtures::write_file("$d/$site", join("\n", @lines));
    fails_naming($d, \%SITES, qr/\Q$site\E/, 'TC-4: a site losing its copy fails naming the file');
}

{
    my $d = fixture();
    my $t = read_file("$d/$site");
    my @w = split / /, $short;
    my $wrapped = join(' ', @w[0 .. 5]) . "\n      " . join('   ', @w[6 .. $#w]);
    my $n = ($t =~ s/^[ ]*\Q$short\E$/$wrapped/m) or die 'fixture: no short-form line';
    CWFTest::Fixtures::write_file("$d/$site", $t);
    is_deeply([check_tree($d, \%SITES)], [], 'TC-5: a wrapped copy still matches');
}

fails_naming(fixture(), {}, qr/empty/, 'TC-6: an empty site list fails');

SKIP: {
    skip 'root reads mode-0000 files', 1 if $> == 0;
    my $d = fixture();
    chmod 0000, "$d/$site" or die "chmod: $!";
    fails_naming($d, \%SITES, qr/\Q$site\E.*unreadable/, 'TC-7: an unreadable site file fails naming it');
    chmod 0600, "$d/$site";
}

{
    my $d = fixture();
    edit_rule($d, sub { $_ = "\n" x ($MAX_RULE_LINES + 1 - (() = /\n/g)) . $_ });
    fails_naming($d, \%SITES, qr/\Q$RULE\E.*over/, 'TC-8: a 16-line rule file fails');
}

done_testing();
