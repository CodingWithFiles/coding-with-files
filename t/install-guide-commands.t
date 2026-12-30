#!/usr/bin/env perl
#
# install-guide-commands.t — Task 354: the staging, undo and removal lines of
# INSTALL.md and /cwf-init, read from the text and run in scratch repositories.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Path qw(make_path remove_tree);
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(tap_utf8 read_file write_file create_git_repo git_must git_output run_cmd
                         run_printed_line isolate_git);
use CWF::MarkdownParser qw(fence_map section_bounds);
use CWF::Seal ();
tap_utf8();

my $ROOT  = "$FindBin::Bin/..";
my $GUIDE = "$ROOT/INSTALL.md";
my $SKILL = "$ROOT/.claude/skills/cwf-init/SKILL.md";
my $MOVED = '.githooks/pre-commit.d/50-repo-default';

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

# The lines of the one fenced block, under the first heading matching $heading,
# that holds $text; the indentation of a list item is taken off.
sub block {
    my ($file, $heading, $text) = @_;
    my @lines = split /^/, read_file($file);
    my $fence = scalar fence_map(\@lines);
    my ($from, $to) = section_bounds(\@lines, $heading, $fence) or die "$file: no section $heading";
    my (@blocks, $open);
    for my $i ($from .. $to) {
        if (!$fence->[$i]) { undef $open; next }
        if ($lines[$i] =~ /\A\s*```/) { push @blocks, $open = [] unless $open; next }
        (my $l = $lines[$i]) =~ s/\A {0,3}|\n\z//g;
        push @$open, $l;
    }
    my @hits = grep { grep { index($_, $text) >= 0 } @$_ } @blocks;
    die "$file: " . @hits . " blocks hold '$text'" unless @hits == 1;
    return @{ $hits[0] };
}

my @INIT   = block($SKILL, qr/\A### 8\. Commit Init Output/, 'git add -- .githooks');
my @UPDATE = block($GUIDE, qr/\A## Upgrading an existing install/, 'git add -- .githooks');
my @LINKS  = block($GUIDE, qr/\A### Undoing an uncommitted upgrade/, 'ls-tree --name-only HEAD');
my @REMOVE = block($GUIDE, qr/\A### Remove/, 'git rm');

sub put { my ($repo, %f) = @_; write_file("$repo/$_", $f{$_}) for keys %f; return }

sub link_to {
    my ($repo, $kind, $name) = @_;
    make_path("$repo/.claude/$kind");
    symlink("../../.cwf-$kind/$name", "$repo/.claude/$kind/$name") or die "symlink: $!";
    return;
}

# A laid-down release and its links; nothing is staged. An older release has no
# agents at all; no_agent_links leaves out only the links' directory.
sub lay_down {
    my ($repo, %o) = @_;
    put($repo, '.cwf/version' => "1\n", '.cwf-skills/cwf-a/SKILL.md' => "a\n",
        '.cwf-skills/cwf-b/SKILL.md' => "b\n", '.cwf-rules/cwf-r.md' => "r\n");
    link_to($repo, 'skills', $_) for qw(cwf-a cwf-b);
    link_to($repo, 'rules', 'cwf-r.md');
    return if $o{no_agents};
    put($repo, '.cwf-agents/cwf-g.md' => "g\n");
    link_to($repo, 'agents', 'cwf-g.md') unless $o{no_agent_links};
    return;
}

my %MINE = map { $_ => "mine\n" } qw(.claude/skills/mine/SKILL.md .claude/skills/mine/cwf-notes
                                     .claude/rules/mine.md .claude/agents/mine.md);

# A repository with an install and what /cwf-init writes; %MINE is the user's.
sub project {
    my (%o) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or die 'no git';
    lay_down($repo, %o);
    put($repo, 'implementation-guide/cwf-project.json' => "{}\n", '.gitignore' => "x\n",
        'CLAUDE.md' => "c\n", '.claude/settings.json' => "{}\n",
        '.githooks/pre-commit' => "stub\n", '.githooks/pre-commit.d/15-cwf-privacy' => "p\n");
    put($repo, '.gitattributes' => "a\n", '.cwf/tool-check/bash/settings.json' => "{}\n")
        unless $o{bare};
    put($repo, %MINE) unless $o{no_mine};
    return $repo;
}

# Runs each line alone: the lines that failed, and the last output.
sub run_lines {
    my ($repo, @lines) = @_;
    my (@failed, $out);
    for my $line (@lines) {
        (my $rc, $out) = run_printed_line($repo, $line);
        push @failed, $line if $rc;
    }
    return (\@failed, $out);
}

# Runs a block as it stands, through a shell script.
sub run_block {
    my ($repo, @lines) = @_;
    my $script = write_file(tempdir(CLEANUP => 1) . '/block', join("\n", '#!/usr/bin/env bash', @lines, ''), 0700);
    return run_cmd({ chdir => $repo, stderr => 'merge' }, $script);
}

sub names { my ($repo, @git) = @_; return [sort grep { length } split /\0/, git_output($repo, @git)] }
sub staged    { return names($_[0], 'diff', '--cached', '--name-only', '-z') }
sub untracked { return names($_[0], 'ls-files', '-z', '--others') }

# Every cwf-* link on disk, with what it points to; '!' marks a dangling one.
sub links_on_disk {
    my ($repo) = @_;
    my %l;
    for my $kind (qw(skills rules agents)) {
        opendir my $dh, "$repo/.claude/$kind" or next;
        for my $n (grep { /\Acwf-/ } readdir $dh) {
            my $p = "$repo/.claude/$kind/$n";
            $l{"$kind/$n"} = (readlink($p) // 'not a link') . (-e $p ? '' : '!');
        }
    }
    return \%l;
}

subtest 'init: every CwF path is staged, the user\'s own files are not' => sub {
    my $repo = project();
    my ($failed) = run_lines($repo, @INIT);
    is_deeply($failed, [], 'no line fails');
    is_deeply(untracked($repo), [sort keys %MINE], 'only the user\'s files are left');
};

subtest 'init: a missing path stops only its own line' => sub {
    my $repo = project(bare => 1, no_agent_links => 1, no_mine => 1);
    my ($failed) = run_lines($repo, @INIT);
    is(scalar @$failed, 2, 'two lines fail') or diag explain $failed;
    like($failed->[0], qr/\Agit add -- \.gitattributes\z/, 'the .gitattributes line');
    like($failed->[1], qr/agents/, 'the agent links line');
    is_deeply(untracked($repo), [], 'and all the rest is staged');
    is_deeply([grep { m{\A\.claude/.*/cwf-} } @{ staged($repo) }],
              [qw(.claude/rules/cwf-r.md .claude/skills/cwf-a .claude/skills/cwf-b)], 'the other links too');
};

for my $case (['init', @INIT], ['update', @UPDATE]) {
    my ($what, @lines) = @$case;
    subtest "$what: a moved hook is left out and listed" => sub {
        my $repo = project();
        put($repo, $MOVED => "a private thing\n");
        my ($failed, $out) = run_lines($repo, @lines);
        is_deeply($failed, [], 'no line fails');
        is($out, "?? $MOVED\n", 'the last line names it, and shows nothing of it');
        is_deeply([grep { /githooks/ } @{ untracked($repo) }], [$MOVED], 'it alone is not staged');

        # A code review refuses what this lists, so the text must offer a way out.
        git_must($repo, 'commit', '-q', '-m', 'CwF');
        my $review = sub { (CWF::Seal::changed_since({ root => $repo }, 'HEAD', [':(top).githooks']))[1] };
        is_deeply($review->(), [$MOVED], 'a review refuses it while it is untracked');
        put($repo, '.git/info/exclude' => "/$MOVED\n");
        is_deeply($review->(), [], 'and not once .git/info/exclude names it');
        ($failed, $out) = run_lines($repo, @lines);
        is_deeply($failed, [], 'the lines still run');
        is($out, '', 'and list it no more');
        is_deeply(staged($repo), [], 'nor stage it');
    };
    subtest "$what: the project ignores .claude/" => sub {
        my $repo = project();
        put($repo, '.gitignore' => ".claude/\n");
        my ($failed) = run_lines($repo, @lines);
        is_deeply([grep { !/\.claude/ } @$failed], [], 'only lines that name .claude fail') or diag explain $failed;
        my %in = map { $_ => 1 } @{ staged($repo) };
        ok($in{$_}, "$_ is staged")
            for qw(CLAUDE.md .gitignore .gitattributes .cwf/version .cwf-skills/cwf-a/SKILL.md .githooks/pre-commit);
        is_deeply([grep { m{\A\.claude/} } keys %in], [], 'nothing under .claude is');
    };
}

subtest 'update: added, changed and deleted links are staged' => sub {
    my $repo = project();
    run_lines($repo, @INIT);
    git_must($repo, 'commit', '-q', '-m', 'install');
    remove_tree("$repo/.cwf-skills/cwf-b");
    unlink "$repo/.claude/skills/cwf-b" or die $!;
    put($repo, '.cwf-agents/cwf-new.md' => "n\n", '.cwf/version' => "2\n");
    link_to($repo, 'agents', 'cwf-new.md');
    unlink "$repo/.claude/rules/cwf-r.md" or die $!;
    symlink('../../.cwf-rules/./cwf-r.md', "$repo/.claude/rules/cwf-r.md") or die $!;
    my ($failed) = run_lines($repo, @UPDATE);
    is_deeply($failed, [], 'no line fails');
    is_deeply(staged($repo), [sort qw(.claude/agents/cwf-new.md .claude/rules/cwf-r.md .claude/skills/cwf-b .cwf-agents/cwf-new.md
                                      .cwf-skills/cwf-b/SKILL.md .cwf/version)], 'the whole upgrade');
    is_deeply(untracked($repo), [sort keys %MINE], 'the user\'s files stay out');
};

for my $held (1, 0) {
    for my $agents (1, 0) {
        subtest 'undo: links ' . ($held ? '' : 'not ') . 'in git, a release with'
              . ($agents ? '' : 'out') . ' agents' => sub {
            my $repo = project(no_agents => !$agents, no_mine => 1);
            my $want = links_on_disk($repo);
            git_must($repo, 'add', '--', '.cwf', '.cwf-skills', '.cwf-rules', $agents ? '.cwf-agents' : (),
                     $held ? '.claude' : ());
            git_must($repo, 'commit', '-q', '-m', 'the release before');
            # What an update leaves once the four restore lines have run.
            unlink "$repo/.claude/skills/cwf-b" or die $!;
            link_to($repo, 'agents', 'cwf-new.md');
            git_must($repo, 'add', '--', '.claude/agents');
            my ($rc, $out) = run_block($repo, @LINKS);
            is($rc, 0, 'the block runs') or diag $out;
            is_deeply(links_on_disk($repo), $want, 'exactly the links of the release before');
            is_deeply(staged($repo), [], 'nothing is staged');
        };
    }
}

subtest 'undo: git has removed the link directories' => sub {
    my $repo = project(no_mine => 1);
    my $want = links_on_disk($repo);
    git_must($repo, 'add', '--', '.cwf', '.cwf-skills', '.cwf-rules', '.cwf-agents');
    git_must($repo, 'commit', '-q', '-m', 'the release before');
    remove_tree("$repo/.claude");
    my ($rc, $out) = run_block($repo, @LINKS);
    is($rc, 0, 'the block runs') or diag $out;
    is_deeply(links_on_disk($repo), $want, 'the links are back');
    is_deeply(staged($repo), [], 'nothing is staged');
};

for my $held (1, 0) {
    subtest 'Method 1 remove: links ' . ($held ? '' : 'not ') . 'in git' => sub {
        my $repo = project();
        git_must($repo, 'add', '--', '.cwf', '.cwf-skills', '.cwf-rules', '.cwf-agents', $held ? '.claude' : ());
        git_must($repo, 'commit', '-q', '-m', 'install');
        my ($rc, $out) = run_block($repo, @REMOVE);
        is($rc, 0, 'the block runs') or diag $out;
        is_deeply([grep { m{\A\.cwf|/cwf-[^/]*\z} && !/mine/ } @{ names($repo, 'ls-files', '-z') }], [],
                  'git holds none of it');
        is_deeply(links_on_disk($repo), {}, 'no link is left on disk');
        ok(-f "$repo/$_", "$_ stays") for sort keys %MINE;
    };
}

done_testing();
