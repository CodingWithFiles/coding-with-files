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

# Task 256: install.bash arms the agent-scope permitted set under $HOME, and that
# write is CREATE-ONCE — an unpinned $HOME would consume the maintainer's one
# write and leave the real host unre-seedable.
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

# Task 256. The seeder's exit 3 ("already armed") is the ORDINARY status on every
# re-install and every upgrade after the first. install.bash runs under
# `set -euo pipefail`, so a bare call would abort the install on it. Exercised
# through post_install, not through the helper alone: the helper's own contract
# is tested in t/tool-check-seed.t, and it is the SHELL that gets this wrong.
subtest 'TC-I3 (Task 256): a re-install completes when the seeder reports exit 3' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    local $ENV{HOME} = tempdir(CLEANUP => 1);      # fresh: the first run arms it

    my ($rc1, $out1) = do_install($consumer, $upstream, method => 'read-tree');
    is($rc1, 0, 'first install succeeds') or diag $out1;
    ok(-f "$ENV{HOME}/.cwf/tool-check/agent-scope/settings.json",
       'and the agent-scope permitted set was armed');
    like($out1, qr/BEHAVIOUR CHANGE/, 'the arm-time notice reaches the install output');

    my ($rc2, $out2) = do_install($consumer, $upstream, method => 'read-tree', force => 1);
    is($rc2, 0, 'the RE-install completes despite the seeder exiting 3') or diag $out2;
    like($out2, qr/already exists/, 'and the already-armed notice is shown');
    unlike($out2, qr/BEHAVIOUR CHANGE/, 'without repeating the behaviour notice');
    ok(-f "$consumer/.cwf/version", 'the version file was still written');
};

# TC-I4 / TC-I1: the other two dispositions, driven through post_install with a
# stubbed seeder. The helper's own contract is covered in t/tool-check-seed.t;
# what these pin is the SHELL's handling of it, which is what `set -euo pipefail`
# gets wrong.
subtest 'TC-I4/TC-I1 (Task 256): exit 4 warns and continues; exit 1 aborts' => sub {
    # exit 4 -- a host-hygiene condition in $HOME. The install must finish, and
    # say so in terms the developer can act on.
    {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $consumer = fresh_consumer("$base/consumer");
        local $ENV{HOME} = tempdir(CLEANUP => 1);

        my $seed = "$upstream/.cwf/scripts/command-helpers/tool-check-seed";
        write_file($seed, "#!/usr/bin/env bash\nexit 4\n");
        chmod 0755, $seed or die "chmod seed: $!";
        reseal($upstream, '.cwf/scripts/command-helpers/tool-check-seed');
        git_ok($upstream, 'add', '-A');
        git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (seeder refuses)');
        git_ok($upstream, 'tag', 'v0.0.2');

        my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree',
                                    ref => 'v0.0.2');
        is($rc, 0, 'exit 4 does NOT abort the install') or diag $out;
        like($out, qr/could not arm agent-scope on this host/,
             'the warning names the condition');
        like($out, qr/--check/, 'and points at the diagnostic');
        # log() supplies the [CWF] prefix itself, so the string passed to it must
        # not carry its own. Scoped to the warning LINE: install.bash emits a
        # bare `log ""` near the end, so an unscoped `\[CWF\]\s*\[CWF\]` matches
        # that blank line and its successor instead.
        my ($warn) = $out =~ /^(.*could not arm agent-scope.*)$/m;
        like($warn // '', qr/^\[CWF\] WARNING: could not arm/,
             'the warning is singly prefixed');
        ok(-f "$consumer/.cwf/version", 'and the install reached the version write');

        # The CLOSING summary must match the state of the host. A mid-stream
        # WARNING scrolls away, and `SUDO_USER=x` alone is enough to reach this
        # branch -- so an unqualified "installed successfully" as the last line
        # the operator reads is the wrong thing for it to say.
        my ($tail) = $out =~ /(installed successfully.*)\z/s;
        like($tail // '', qr/agent-scope: NOT set up on this host/,
             'the closing summary says agent-scope was not set up');
        unlike($tail // '', qr/unbounded/, 'and claims nothing about what is in force');
        like($tail // '', qr/--check/, 'and points at the diagnostic');
    }
    # exit 1 -- a genuine failure. This one SHOULD stop, before the version file
    # records a release the install did not fully reach.
    {
        my $base     = tempdir(CLEANUP => 1);
        my $upstream = build_upstream("$base/upstream");
        my $consumer = fresh_consumer("$base/consumer");
        local $ENV{HOME} = tempdir(CLEANUP => 1);

        my $seed = "$upstream/.cwf/scripts/command-helpers/tool-check-seed";
        write_file($seed, "#!/usr/bin/env bash\nexit 1\n");
        chmod 0755, $seed or die "chmod seed: $!";
        reseal($upstream, '.cwf/scripts/command-helpers/tool-check-seed');
        git_ok($upstream, 'add', '-A');
        git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (seeder fails)');
        git_ok($upstream, 'tag', 'v0.0.2');

        my ($rc, $out) = do_install($consumer, $upstream, method => 'read-tree',
                                    ref => 'v0.0.2');
        isnt($rc, 0, 'exit 1 aborts the install');
        like($out, qr/seed-agent-scope failed \(exit 1\)/, 'naming the status');
        ok(!-f "$consumer/.cwf/version",
           'and no version was recorded for an install that did not complete');
    }
};

# TC-S1 (AC1): the ordinary setup path arms a clean host, with no hand-typed
# seed command anywhere -- then --check confirms the plugin is actually live.
subtest 'TC-S1 (Task 256): a clean host ends up enforcing, via the install path alone' => sub {
    my $base     = tempdir(CLEANUP => 1);
    my $upstream = build_upstream("$base/upstream");
    my $consumer = fresh_consumer("$base/consumer");
    local $ENV{HOME} = tempdir(CLEANUP => 1);

    my ($rc) = do_install($consumer, $upstream, method => 'read-tree');
    is($rc, 0, 'install succeeds');

    my ($crc, $chk) = run(cmd => ['perl', "-I$consumer/.cwf/lib",
                                  "$consumer/.cwf/scripts/hooks/pretooluse-bash-tool-check",
                                  '--check'], dir => $consumer);
    like($chk, qr/\[agent-scope\]/,        'agent-scope is reported');
    like($chk, qr/activation: enforce/,    'activation is enforce');
    like($chk, qr/inert: no/,              'and it is NOT inert -- the bound is live');
    # Scoped to the agent-scope block: bash-rules legitimately reports
    # "effective rules (0)" on a fresh install, so an unscoped negative match
    # would fail against the wrong plugin.
    my ($as) = $chk =~ /\[agent-scope\](.*)\z/s;
    like($as // '', qr/effective rules \((?!0\))\d+\)/, 'with a non-empty rule set');

    # THE END-TO-END HALF OF DD6, which nothing else covers. TC-U8 pins the
    # hook's ->utf8 decode against a fixture the TEST wrote, and
    # t/tool-check-seed.t's helpers were made self-consistent on both sides —
    # so a systematic double-encode would pass every one of them. This is the
    # only path where the real SEEDER writes the file and the real HOOK reads it
    # back, and four shipped `guidance` strings carry U+2014. Before DD6 this
    # assertion failed; after it, it passes. run_cmd has already proved the
    # output well-formed UTF-8 (it dies otherwise).
    like($as // '', qr/\x{2014}/,
         'a shipped em-dash survives seeder -> layer file -> hook (no mojibake)');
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
