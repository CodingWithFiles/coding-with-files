#!/usr/bin/env perl
#
# install-bash-reinstall.t — Task 158. Two install.bash defects + one doc drift.
#
#   item 1: (removed, Task 185) covered install_subtree's CWF_FORCE
#           force-reinstall *remove commit*. install_subtree was deleted when
#           the subtree method was deprecated; read-tree stages its trees and
#           creates no commit, so the remove-commit defect class no longer
#           exists. Reinstall determinism now lives in
#           t/install-bash-read-tree.t.
#   item 2: post_install never merged .claude/settings.json, so a raw
#           `CWF_FORCE=1 bash install.bash` migration (no /cwf-init or
#           `cwf-manage update` caller) never landed the allowlist. The fix
#           invokes cwf-claude-settings-merge (`-x` guarded, before the version
#           write), mirroring cwf-manage's run_settings_merge.
#   item 3: (historical) security-review.md §Pathspec coverage omitted
#           .claude/agents/, which the helper's @CWF_INTERNAL_PREFIXES then
#           included. The TC-7 sync-check for this was removed by Task 174,
#           which deleted the prefix classifier (the review now covers every
#           changed file — no prefix list, nothing to keep in sync).
#
# E2E cases reuse the Task-155 fixture-server pattern (t/cwf-manage-update-end-to-end.t).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir tempfile);
use File::Find ();
use Cwd qw(getcwd);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(reseal run_cmd read_file tap_utf8);
use CWF::IO ();
tap_utf8();

my $REPO_ROOT = File::Spec->rel2abs(File::Spec->catdir($FindBin::Bin, '..'));
my $INSTALL   = "$REPO_ROOT/scripts/install.bash";

# Deterministic git identity for the commits install.bash makes.
local $ENV{GIT_AUTHOR_NAME}     = 'CWF Test';
local $ENV{GIT_AUTHOR_EMAIL}    = 'test@example.invalid';
local $ENV{GIT_COMMITTER_NAME}  = 'CWF Test';
local $ENV{GIT_COMMITTER_EMAIL} = 'test@example.invalid';

my (undef, $bash_ok) = run_cmd({}, 'bash', '-c', 'echo "$BASH_VERSINFO"');
chomp $bash_ok;
plan skip_all => 'bash 4+ required for install.bash' unless defined $bash_ok && $bash_ok >= 4;

# install.bash reads the user's own list of commands for CwF's reviewers, and an older
# release writes one, so no run here may see the real $HOME.
local $ENV{HOME} = tempdir(CLEANUP => 1);

my (undef, $REAL_GIT) = run_cmd({}, 'sh', '-c', 'command -v git');
chomp $REAL_GIT;
plan skip_all => 'git not found' unless length $REAL_GIT && -x $REAL_GIT;

# --- harness (mirrors t/cwf-manage-update-end-to-end.t) -----------------------

sub run {
    my (%a) = @_;            # cmd => [...], dir => path (optional)
    my ($rc, $out) = run_cmd({ ($a{dir} ? (chdir => $a{dir}) : ()), stderr => 'merge' },
                             @{$a{cmd}});
    return ($rc, $out);
}

sub cp_rp { system('cp', '-rp', $_[0], $_[1]) == 0 or die "cp -rp $_[0] $_[1]: $?"; }

sub write_file {
    my ($path, $content) = @_;
    # Tracked scripts ship read-only (0500); overwriting a copied fixture script
    # would die "Permission denied". Make it writable first.
    chmod((stat($path))[2] & 07777 | 0200, $path) if -e $path;
    CWFTest::Fixtures::write_file($path, $content);
}


sub git_ok {
    my ($dir, @args) = @_;
    my ($rc, $out) = run(cmd => ['git', '-C', $dir, @args]);
    die "git @args failed (rc=$rc): $out" if $rc != 0;
    return $out;
}

# Build a CWF-shaped upstream source repo with a single v0.0.1 tag.
sub build_upstream {
    my ($dir) = @_;
    system('mkdir', '-p', $dir) == 0 or die "mkdir $dir";
    git_ok($dir, 'init', '-q');
    cp_rp("$REPO_ROOT/scripts",        "$dir/scripts");
    cp_rp("$REPO_ROOT/.cwf",           "$dir/.cwf");
    CWFTest::Fixtures::strip_runtime_files($dir);
    system('mkdir', '-p', "$dir/.claude");
    cp_rp("$REPO_ROOT/.claude/skills", "$dir/.claude/skills");
    cp_rp("$REPO_ROOT/.claude/rules",  "$dir/.claude/rules");
    cp_rp("$REPO_ROOT/.claude/agents", "$dir/.claude/agents");
    git_ok($dir, 'add', '-A');
    git_ok($dir, 'commit', '-q', '-m', 'release v0.0.1');
    git_ok($dir, 'tag', 'v0.0.1');
    return $dir;
}


# Fresh consumer git repo with one initial commit.
sub fresh_consumer {
    my ($consumer) = @_;
    system('mkdir', '-p', $consumer) == 0 or die "mkdir $consumer";
    git_ok($consumer, 'init', '-q');
    write_file("$consumer/README.md", "consumer\n");
    git_ok($consumer, 'add', 'README.md');
    git_ok($consumer, 'commit', '-q', '-m', 'initial');
    return $consumer;
}

# Run install.bash in $consumer against $upstream. %opt: force, method, ref,
# path_prepend (a dir prepended to PATH for the run only).
sub do_install {
    my ($consumer, $upstream, %opt) = @_;
    local $ENV{CWF_METHOD} = $opt{method} // 'read-tree';
    local $ENV{CWF_SOURCE} = "file://$upstream";
    local $ENV{CWF_REF}    = $opt{ref}    // 'v0.0.1';
    local $ENV{CWF_FORCE}  = $opt{force} ? '1' : '0';
    local $ENV{PATH}       = "$opt{path_prepend}:$ENV{PATH}" if $opt{path_prepend};
    return run(cmd => ['bash', $INSTALL], dir => $consumer);
}

# Build a consumer whose tracked pre-state contains the named CWF dirs (each
# with one tracked file), committed. Mimics an older copy install.
sub seed_tracked_dirs {
    my ($consumer, @dirs) = @_;
    for my $d (@dirs) {
        write_file("$consumer/$d/placeholder.txt", "old install\n");
    }
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'pre-existing CWF install');
}

#==============================================================================

# Item-1 subtests removed in Task 185. They exercised install_subtree's
# force-reinstall *remove commit* (the hard-coded pathspec / "git rm failed for
# tracked" die). install_subtree was deleted when subtree was deprecated; the
# read-tree laydown stages its trees and creates no commit, so there is no
# remove-commit to guard. Reinstall determinism for read-tree is covered by
# t/install-bash-read-tree.t (TC-4 / TC-11).

subtest 'TC-4 (item 2): settings-merge applied on a fresh install (no /cwf-init)' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree');
    is($rc, 0, 'fresh read-tree install succeeds') or diag $out;

    my $settings = read_file("$consumer/.claude/settings.json");
    ok(defined $settings, '.claude/settings.json written by install.bash');
    unlike($settings // '', qr/PERL5OPT/, 'no PERL5OPT merged: CwF no longer sets it');
    like($settings // '', qr/Bash\(\.cwf\/scripts\/cwf-manage/,
        'Bash allowlist entries merged');

    # Task 293 TC-5.1: the restart notice is the last line read.
    my ($last) = grep { length } reverse split /\n/, $out;
    like($last // '', qr/\Q[CWF] Next: restart Claude Code\E.*then run \/cwf-init\z/,
         'TC-5.1: the last line says restart, then /cwf-init');

    # TC-5.2: under cwf-manage update (CWF_UPDATE) the installer stays quiet.
    local $ENV{CWF_UPDATE} = '1';
    my ($rc2, $out2) = do_install($consumer, $upstream, method => 'read-tree', force => 1);
    is($rc2, 0, 'forced re-install with CWF_UPDATE succeeds') or diag $out2;
    unlike($out2, qr/restart Claude Code|\/cwf-init/i, 'TC-5.2: no restart or /cwf-init line');
};

# --- Task 353: the limit on CwF's reviewers needs no file, and install.bash writes none

# A list with one shipped permit missing and one changed.
sub write_list {
    my ($home, %o) = @_;
    my $dir = "$home/.cwf/tool-check/agent-scope";
    system('mkdir', '-p', '-m', '0700', $dir) == 0 or die 'mkdir';
    CWFTest::Fixtures::write_file("$dir/settings.json",
        $o{text} // '{"rules":[{"id":"wc-lines","regex":"wc x","guidance":"g"},{"id":"mdr-sections","enabled":false},'
                  . '{"id":"mdr-section-sq","enabled":false},{"id":"mdr-section-dq","enabled":false}]}', 0600);
    return "$dir/settings.json";
}

subtest 'TC-19 (353): an install on an empty home directory limits the reviewers and writes nothing there' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    local $ENV{HOME} = tempdir(CLEANUP => 1);
    for my $force (0, 1) {
        my ($rc, $out) = do_install($consumer, $upstream, force => $force);
        is($rc, 0, $force ? 'a second install' : 'an install') or diag $out;
        is(tree_list($ENV{HOME}), '', '... nothing in the home directory');
        unlike($out, qr/reviewers|agent-scope/, '... and nothing printed on the limit');
    }
    my $hook = "$consumer/.cwf/scripts/hooks/pretooluse-bash-tool-check";
    for my $c (['touch x', qr/"permissionDecision":"deny"/], ['wc -l README.md', qr/\A\z/]) {
        my $call = qq({"tool_name":"Bash","agent_type":"cwf-plan-reviewer-security","session_id":"s","tool_input":{"command":"$c->[0]"}});
        my (undef, $o) = run_cmd({ chdir => $consumer, stdin => $call }, $hook);
        like($o, $c->[1], "the installed hook judges `$c->[0]`");
    }

    # TC-20: the user's own list is compared, and stays as it is.
    my $file = write_list($ENV{HOME});
    my $was  = read_file($file);
    my ($rc, $out) = do_install($consumer, $upstream, force => 1);
    is($rc, 0, 'with a list of the user\'s own') or diag $out;
    like($out, qr/that CwF v0\.0\.1, in this project, ships/, '... the version');
    like($out, qr/not usable there: mdr-frontmatter\n.*different pattern: wc-lines\n/, '... the permits');
    like($out, qr/tool-check-seed merge-agent-scope\n.*"enabled": false/s, '... the command, and how to decline');
    is(read_file($file), $was, '... and the file is unchanged');

    write_list($ENV{HOME}, text => '{ nope');
    ($rc, $out) = do_install($consumer, $upstream, force => 1);
    is($rc, 0, 'with a list that cannot be used');
    like($out, qr/refused until you repair it/, '... it says so');
    local $ENV{SUDO_USER} = 'someone';
    ($rc, $out) = do_install($consumer, $upstream, force => 1);
    is($rc, 0, 'under sudo');
    like($out, qr/not compared.*sudo/, '... it says so');
};

subtest 'TC-21 (353): a release that cannot compare is said to be one, and is installed' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    local $ENV{HOME} = tempdir(CLEANUP => 1);
    my $rel  = '.cwf/scripts/command-helpers/tool-check-seed';
    my $old  = qr/WARNING: this release does not limit its reviewers' Bash commands by itself.*seed-agent-scope/;
    my $n    = 1;
    for my $c (['exits 2', "#!/bin/sh\necho OLD USAGE >&2\nexit 2\n", $old, qr/OLD USAGE|could not be compared/],
               ['exits 1', "#!/bin/sh\necho ITS REASON >&2\nexit 1\n", qr/ITS REASON.*could not be compared.*\(exit 1\)/s, $old],
               ['is not there', undef, $old, qr/could not be compared/]) {
        my ($name, $text, $said, $not) = @$c;
        if (defined $text) { write_file("$upstream/$rel", $text); chmod 0755, "$upstream/$rel" or die $! }
        else               { unlink "$upstream/$rel" or die $! }
        reseal($upstream, $rel);
        git_ok($upstream, 'add', '-A');
        git_ok($upstream, 'commit', '-q', '-m', "seeder $name");
        my $tag = 'v0.0.' . ++$n;
        git_ok($upstream, 'tag', $tag);
        my ($rc, $out) = do_install($consumer, $upstream, ref => $tag, force => 1);
        is($rc, 0, "a helper that $name: the install completes") or diag $out;
        like($out, $said, '... with its warning');
        unlike($out, $not, '... and no other text');
        like(read_file("$consumer/.cwf/version"), qr/^cwf_version=\Q$tag\E$/m, '... and its version is recorded');
    }
};

subtest 'TC-5 (item 2, failure path): merge failure aborts before version write' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    # Replace the merge helper with a stub that fails, tag a new release.
    my $helper = "$upstream/.cwf/scripts/command-helpers/cwf-claude-settings-merge";
    write_file($helper, "#!/usr/bin/env bash\nexit 1\n");
    chmod 0755, $helper or die "chmod helper: $!";
    reseal($upstream, '.cwf/scripts/command-helpers/cwf-claude-settings-merge');
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (failing settings-merge)');
    git_ok($upstream, 'tag', 'v0.0.2');

    my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree', ref => 'v0.0.2');
    isnt($rc, 0, 'install aborts when settings-merge fails');
    like($out, qr/\[CWF\] ERROR:.*cwf-claude-settings-merge failed/, 'merge failure diagnosed');
    ok(! -e "$consumer/.cwf/version", '.cwf/version NOT written on merge-failure abort');
    unlike($out, qr/installed successfully/, 'success not logged on abort');
    unlike($out, qr/restart Claude Code/i, 'TC-5.3: no restart notice on abort');
};

subtest 'TC-6 (item 2, guard): missing merge helper is tolerated' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    # Simulate an install predating the helper: remove it, tag a new release.
    unlink "$upstream/.cwf/scripts/command-helpers/cwf-claude-settings-merge"
        or die "unlink helper: $!";
    reseal($upstream, '.cwf/scripts/command-helpers/cwf-claude-settings-merge');
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (no settings-merge helper)');
    git_ok($upstream, 'tag', 'v0.0.2');

    my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree', ref => 'v0.0.2');
    is($rc, 0, 'install completes when the merge helper is absent (-x guard skips it)') or diag $out;
    ok(-e "$consumer/.cwf/version", '.cwf/version written (install reached completion)');
};

# TC-7 (item 3) removed by Task 174. It asserted that security-review.md's
# §"Pathspec coverage" enumerated every entry of the helper's
# @CWF_INTERNAL_PREFIXES list. Task 174 deleted that classifier entirely — the
# helper now reviews every changed file, so there is no prefix list to keep the
# doc in sync with, and the invariant this test guarded no longer exists.

# Structural listing of a tree: sorted "kind relpath" lines (l=symlink, d=dir,
# f=file). Used to compare copy- vs read-tree-produced trees (TC-6).
sub tree_list {
    my ($root) = @_;
    return '' unless -d $root;
    my @rel;
    File::Find::find({
        no_chdir => 1,
        wanted => sub {
            return if $_ eq $root;
            (my $r = $_) =~ s{^\Q$root\E/}{};
            my $kind = -l $_ ? 'l' : (-d _ ? 'd' : 'f');
            push @rel, "$kind $r";
        },
    }, $root);
    return join("\n", sort @rel);
}

# Plant escaping symlinks under the upstream's .cwf/ and re-point the tag, so a
# subsequent install of that ref sees a tainted source. @links are link=>target.
sub taint_upstream {
    my ($upstream, $tag, %links) = @_;
    for my $name (keys %links) {
        symlink($links{$name}, "$upstream/.cwf/$name") or die "symlink $name: $!";
    }
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'plant escaping symlink(s)');
    git_ok($upstream, 'tag', '-f', $tag);
}

subtest 'TC-3 (Task 161): fresh copy install refuses an escaping upstream symlink' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    taint_upstream($upstream, 'v0.0.1',
        'abs-leak' => '/etc/passwd',                 # absolute target
        'rel-leak' => '../../../../../etc/passwd');  # ..-escape

    my ($rc, $out) = do_install($consumer, $upstream, method => 'copy');
    isnt($rc, 0, 'fresh copy install aborts on an escaping upstream symlink');
    like($out, qr/out-of-tree symlink/, 'guard message surfaced');
    ok(! -e "$consumer/.cwf", 'no .cwf laid down — refused before any cp -r');
};

subtest 'TC-4 (Task 161): existing install survives a refused copy source (guard before rm -rf)' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");

    # 1) A clean copy install establishes an existing .cwf/, plus a sentinel.
    my ($rc1, $out1) = do_install($consumer, $upstream, method => 'copy', force => 1);
    is($rc1, 0, 'initial clean copy install succeeds') or diag $out1;
    ok(-d "$consumer/.cwf", '.cwf present after the initial install');
    write_file("$consumer/.cwf/SENTINEL", "preserve me\n");

    # 2) Taint the upstream, then force a re-install over the existing tree.
    #    CWF_FORCE=1 means install_copy would rm -rf — but the guard must fire
    #    first, so the existing install is left intact (the blocking-finding
    #    regression guard).
    taint_upstream($upstream, 'v0.0.1', 'leak' => '/etc/passwd');

    my ($rc2, $out2) = do_install($consumer, $upstream, method => 'copy', force => 1);
    isnt($rc2, 0, 'forced re-install aborts on the escaping source');
    like($out2, qr/out-of-tree symlink/, 'guard message surfaced');
    ok(-d "$consumer/.cwf", 'existing .cwf still present (guard ran before rm -rf)');
    ok(-e "$consumer/.cwf/SENTINEL", 'pre-existing install file survived the refused update');
};

subtest 'TC-6 (Task 161): copy and read-tree installs produce a matching .cwf-rules + rules symlinks' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $con_copy = fresh_consumer("$base/con_copy");
    my $con_rt   = fresh_consumer("$base/con_rt");

    my ($rcc, $oc) = do_install($con_copy, $upstream, method => 'copy');
    my ($rcr, $or) = do_install($con_rt,   $upstream, method => 'read-tree');
    is($rcc, 0, 'copy install succeeds')      or diag $oc;
    is($rcr, 0, 'read-tree install succeeds') or diag $or;

    is(tree_list("$con_copy/.cwf-rules"), tree_list("$con_rt/.cwf-rules"),
        '.cwf-rules structure identical across methods (no double-handling)');
    is(tree_list("$con_copy/.claude/rules"), tree_list("$con_rt/.claude/rules"),
        '.claude/rules symlink set identical across methods');
    ok(-l "$con_copy/.claude/rules/cwf-workflow-files.md", 'copy: rules entry is a symlink');
    ok(-l "$con_rt/.claude/rules/cwf-workflow-files.md",   'read-tree: rules entry is a symlink');
};

# Task 306 (e- TC-11): the renamed phase docs keep their old paths as relative
# links, and a forced install over an old layout (a real workflow-steps/
# directory) replaces each with the link, by either method.
subtest 'TC-11 (Task 306): a forced install over the old doc layout leaves the compatibility links' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    ok(-l "$upstream/.cwf/docs/workflow/workflow-steps", 'the release carries the link as a link');
    for my $method (qw(read-tree copy)) {
        my $consumer = fresh_consumer("$base/con-$method");
        my ($rc, $out) = do_install($consumer, $upstream, method => $method);
        is($rc, 0, "$method: initial install succeeds") or diag $out;
        my $wf = "$consumer/.cwf/docs/workflow";
        # Recreate the old layout: real directory and file at the old paths.
        unlink "$wf/workflow-steps", "$wf/workflow-steps.md";
        system('mkdir', '-p', "$wf/workflow-steps") == 0 or die 'mkdir';
        write_file("$wf/workflow-steps/requirements.md", "old copy\n");
        write_file("$wf/workflow-steps.md", "old copy\n");
        git_ok($consumer, 'add', '-A');
        git_ok($consumer, 'commit', '-q', '-m', 'old layout');
        ok(-d "$wf/workflow-steps" && !-l "$wf/workflow-steps", "$method: the old layout is a real directory");
        ($rc, $out) = do_install($consumer, $upstream, method => $method, force => 1);
        is($rc, 0, "$method: forced install over the old layout succeeds") or diag $out;
        is(readlink("$wf/workflow-steps"),    'phases',    "$method: workflow-steps -> phases");
        is(readlink("$wf/workflow-steps.md"), 'phases.md', "$method: workflow-steps.md -> phases.md");
        like(CWFTest::Fixtures::must_read_text("$wf/workflow-steps/requirements.md"),
             qr/\A#/, "$method: a phase doc reads through the old path");
        # read_file follows a symlinked file (must_read_text refuses one), and
        # following this one is the point.
        like(CWFTest::Fixtures::read_file("$wf/workflow-steps.md"), qr/^#+ Status Values/m, "$method: the #status-values heading reads through the old path");
    }
};

done_testing();
