#!/usr/bin/env perl
#
# cwf-manage-update-end-to-end.t — End-to-end tests for the converged subtree
# update path (Task 155). Builds a real CWF-shaped upstream fixture (a git repo
# containing scripts/install.bash + .cwf/ + .claude/{skills,rules,agents}) with
# multiple version tags, installs it into a consumer repo via install.bash
# (subtree method), then exercises `cwf-manage update` — which now delegates
# laydown back to the *target* ref's install.bash.
#
# Covered: FR2 (target-version laydown), FR3 (no subtree-pull squash conflict
# across a version gap), FR5 (exact perms ⇒ validate passes), FR6 (manifest-SHA
# pin survives a second update), FR9 (ref injection rejected), FR10 / staged-work
# isolation (force-reinstall commit does not sweep unrelated staged work).
#
# Out of scope (per e-testing-plan.md): SIGKILL-during-rename atomicity,
# interactive D/A prompt branches.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir tempfile);
use Cwd qw(getcwd abs_path);
use JSON::PP ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);   # reseal; write_file over a read-only fixture file
use CWF::IO ();
use CWF::ArtefactHelpers ();
CWFTest::Fixtures::tap_utf8();

my $REPO_ROOT = File::Spec->rel2abs(File::Spec->catdir($FindBin::Bin, '..'));

# Deterministic git identity for every child git process (install.bash commits
# during the force remove-then-add). Set in %ENV so all subprocesses inherit.
local $ENV{GIT_AUTHOR_NAME}     = 'CWF Test';
local $ENV{GIT_AUTHOR_EMAIL}    = 'test@example.invalid';
local $ENV{GIT_COMMITTER_NAME}  = 'CWF Test';
local $ENV{GIT_COMMITTER_EMAIL} = 'test@example.invalid';

# Bash 4+ and git are prerequisites of install.bash; skip cleanly if absent.
my (undef, $bash_ok) = CWFTest::Fixtures::run_cmd({}, 'bash', '-c', 'echo $BASH_VERSINFO');
plan skip_all => 'bash 4+ required for install.bash'
    unless ($bash_ok // '') =~ /\A(\d+)/ && $1 >= 4;

# install.bash reads the user's own list of commands for CwF's reviewers, and an older
# release writes one, so no run here may see the real $HOME.
local $ENV{HOME} = tempdir(CLEANUP => 1);

# cmd => [...], dir => path (optional). One stream: stderr merged into stdout.
sub run {
    my (%a) = @_;
    my ($rc, $out) = CWFTest::Fixtures::run_cmd(
        { ($a{dir} ? (chdir => $a{dir}) : ()), stderr => 'merge' }, @{$a{cmd}});
    return ($rc, $out);
}

# Copy a path with cp -rp (preserve perms so recorded perms survive).
sub cp_rp { system('cp', '-rp', $_[0], $_[1]) == 0 or die "cp -rp $_[0] $_[1]: $?"; }

sub write_file {
    my ($path, $content) = @_;
    CWFTest::Fixtures::write_file($path, $content);
}


# git helper: run git in $dir, die on failure.
sub git_ok {
    my ($dir, @args) = @_;
    my ($rc, $out) = run(cmd => ['git', '-C', $dir, @args]);
    die "git @args failed (rc=$rc): $out" if $rc != 0;
    return $out;
}

# Build an upstream CWF source repo at $dir with tags v0.0.1..v0.0.N. Each
# version writes a distinct marker into .cwf/E2E-MARKER so a later assertion can
# prove the *target* version's laydown ran (FR2).
sub build_upstream {
    my ($dir, $n_versions) = @_;
    system('mkdir', '-p', $dir) == 0 or die "mkdir $dir";
    git_ok($dir, 'init', '-q');

    # CWF-shaped content from the real repo.
    cp_rp("$REPO_ROOT/scripts",        "$dir/scripts");
    cp_rp("$REPO_ROOT/.cwf",           "$dir/.cwf");
    CWFTest::Fixtures::strip_runtime_files($dir);
    system('mkdir', '-p', "$dir/.claude");
    cp_rp("$REPO_ROOT/.claude/skills", "$dir/.claude/skills");
    cp_rp("$REPO_ROOT/.claude/rules",  "$dir/.claude/rules");
    cp_rp("$REPO_ROOT/.claude/agents", "$dir/.claude/agents");

    for my $i (1 .. $n_versions) {
        write_file("$dir/.cwf/E2E-MARKER", "v0.0.$i\n");
        git_ok($dir, 'add', '-A');
        git_ok($dir, 'commit', '-q', '-m', "release v0.0.$i");
        git_ok($dir, 'tag', "v0.0.$i");
    }
    return $dir;
}

# Install CWF into a fresh consumer repo from the upstream via install.bash.
# $method defaults to 'copy' (method-agnostic update mechanics); pass 'read-tree'
# for that path. The subtree method was removed in Task 185; subtree→read-tree
# migration is covered by t/cwf-manage-update-migrate.t.
sub install_consumer {
    my ($consumer, $upstream, $ref, $method) = @_;
    $method //= 'copy';
    system('mkdir', '-p', $consumer) == 0 or die "mkdir $consumer";
    git_ok($consumer, 'init', '-q');
    write_file("$consumer/README.md", "consumer\n");
    git_ok($consumer, 'add', 'README.md');
    git_ok($consumer, 'commit', '-q', '-m', 'initial');

    my @r;
    {
        local $ENV{CWF_METHOD} = $method;
        local $ENV{CWF_SOURCE} = "file://$upstream";
        local $ENV{CWF_REF}    = $ref;
        @r = run(cmd => ['bash', "$upstream/scripts/install.bash"], dir => $consumer);
    }
    # Mirror post-/cwf-init consumer state: the runtime lock is gitignored
    # (transient), and the rest of the install (incl. .cwf/version) is committed
    # so the working tree is clean for `update`'s check_clean_tree.
    if ($r[0] == 0) {
        write_file("$consumer/.gitignore", ".cwf/.update.lock\n");
        git_ok($consumer, 'add', '-A');
        git_ok($consumer, 'commit', '-q', '-m', 'install CWF');
    }
    return @r;
}

# Run the consumer's installed cwf-manage. CWF_UPGRADE_RESOLVE=new makes
# apply-artefacts resolve any rules-inject/CLAUDE.md conflict non-interactively
# (interactive D/A prompt branches are out of scope per e-testing-plan.md).
sub consumer_manage { return manage_resolving('new', @_) }

# As consumer_manage, with CWF_UPGRADE_RESOLVE set to $resolve, or unset if undef.
sub manage_resolving {
    my ($resolve, $consumer, @args) = @_;
    local %ENV = %ENV;
    if (defined $resolve) { $ENV{CWF_UPGRADE_RESOLVE} = $resolve }
    else                  { delete $ENV{CWF_UPGRADE_RESOLVE} }
    return run(
        cmd => ['perl', "-I$consumer/.cwf/lib", "$consumer/.cwf/scripts/cwf-manage", @args],
        dir => $consumer,
    );
}

# Tag a further upstream release after $change->($upstream) edits the tree.
sub release {
    my ($upstream, $tag, $change) = @_;
    $change->($upstream);
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', "release $tag");
    git_ok($upstream, 'tag', $tag);
    return;
}

sub resume_marker { return "$_[0]/.git/cwf-update-in-progress" }

#==============================================================================

subtest 'FR9: malformed refs rejected before any side effect' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install.bash install succeeds') or diag $iout;

    for my $bad ('--foo', ';rm', '$(touch pwned)', '../escape') {
        my ($rc, $out) = consumer_manage($consumer, 'update', $bad);
        isnt($rc, 0, "ref '$bad' rejected");
        like($out, qr/Invalid ref/, "ref '$bad' names the validation error");
    }
    ok(!-e "$consumer/pwned", 'no injection side effect');
};

subtest 'FR2/FR3/FR5: cross-version-gap update runs target laydown' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 3);

    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;
    is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.1\n", 'installed marker is v0.0.1');

    # Task 340: the pre-push part and the denied push, in a fresh install and in one
    # updated from a version that had no such part.
    my $release_check = sub {
        my ($when) = @_;
        for my $f (['pre-push', 'hook-stub'], ['pre-push.d/17-cwf-release', 'pre-push.d/17-cwf-release']) {
            is(read_file("$consumer/.githooks/$f->[0]"), read_file("$REPO_ROOT/.cwf/templates/install/githooks/$f->[1]"),
               "$when: .githooks/$f->[0]");
            ok(-x "$consumer/.githooks/$f->[0]", '...executable');
        }
        my (undef, $said) = CWFTest::Fixtures::run_cmd({ chdir => $consumer,
            stdin => JSON::PP->new->encode({ hook_event_name => 'PreToolUse', tool_name => 'Bash', session_id => $when,
                                             tool_input => { command => 'git push --no-verify origin v1.0.0' } }) },
            "$consumer/.cwf/scripts/hooks/pretooluse-bash-tool-check");
        like($said, qr/"permissionDecision":"deny"/, "$when: the agent's git push --no-verify is denied");
    };
    # What /cwf-init runs after install.bash.
    my ($arc, $aout) = run(cmd => ["$consumer/.cwf/scripts/command-helpers/cwf-apply-artefacts", $consumer, $consumer,
                                   '--bootstrap-init'], dir => $consumer);
    is($arc, 0, 'initialised') or diag $aout;
    $release_check->('fresh');
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'rm', '-rqf', '.githooks/pre-push', '.githooks/pre-push.d');
    git_ok($consumer, 'commit', '-q', '--no-verify', '-m', 'as before the pre-push part');

    # Update across a gap (v0.0.1 -> v0.0.3): the target version's laydown runs.
    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.3');
    is($urc, 0, 'update v0.0.1 -> v0.0.3 succeeds') or diag $uout;
    unlike($uout, qr/conflict|CONFLICT/, 'no conflict markers in update output');
    is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.3\n",
       'marker now v0.0.3 — target version laydown ran (FR2)');
    $release_check->('updated');

    # Exact laydown sets perms to recorded; recorded == ceiling, so the
    # ceiling check passes. Guards exact-mode from drifting above the ceiling.
    my ($vrc, $vout) = consumer_manage($consumer, 'validate');
    is($vrc, 0, 'validate passes post-update (exact perms ≤ ceiling, FR5)') or diag $vout;
};

# Task 308 NFR5 / AC10: an update over a project holding a v2.0 task succeeds and
# leaves that task's files byte-identical.
subtest 'Task 308: update with a v2.0 task leaves it byte-identical' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;
    my $old = "$consumer/implementation-guide/3-feature-old";
    my %want;
    for my $f (qw(a-plan.md b-requirements.md c-design.md d-implementation.md)) {
        $want{$f} = "# $f\n\n## Status\n**Status**: Finished\n";
        write_file("$old/$f", $want{$f});
    }
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'a v2.0 task');
    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($urc, 0, 'update succeeds') or diag $uout;
    is(read_file("$old/$_"), $want{$_}, "$_ byte-identical") for sort keys %want;
    my (undef, $porc) = run(cmd => ['git', '-C', $consumer, 'status', '--porcelain', '--', 'implementation-guide/3-feature-old']);
    is($porc, '', 'nothing changed or added in its directory');
};

subtest 'FR6: manifest-SHA pin survives a second update' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);
    my ($irc) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1');

    my ($u1, $u1out) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($u1, 0, 'first update writes the pin') or diag $u1out;
    like(read_file("$consumer/.cwf/version"), qr/cwf_install_manifest_sha=\w+/,
         '.cwf/version carries cwf_install_manifest_sha');

    # Real usage commits the update before the next one (the update modifies
    # tracked files); commit so the second update's clean-tree check passes.
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'apply update v0.0.2');

    my ($u2, $u2out) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($u2, 0, 'second update does not false-positive on manifest tamper check') or diag $u2out;
    unlike($u2out, qr/tampered/, 'no tamper false-positive');
};

subtest 'FR6: downgrade to an earlier tag succeeds' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 3);
    my ($irc) = install_consumer($consumer, $upstream, 'v0.0.3');
    is($irc, 0, 'install v0.0.3');

    my ($drc, $dout) = consumer_manage($consumer, 'update', 'v0.0.1');
    is($drc, 0, 'downgrade v0.0.3 -> v0.0.1 succeeds') or diag $dout;
    is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.1\n", 'marker downgraded to v0.0.1');
};

subtest 'FR10: unrelated staged work is not swept into the reinstall commit' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);
    my ($irc) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1');

    # Stage an unrelated file before the update.
    write_file("$consumer/UNRELATED.txt", "do not commit me\n");
    git_ok($consumer, 'add', 'UNRELATED.txt');

    # Since Task 185 neither laydown method creates a commit at all (read-tree
    # stages; copy writes the worktree) — so there is no reinstall *remove
    # commit* that could ever capture unrelated staged work. The guarantee is
    # structural: confirm no such commit exists and the work is never lost.
    consumer_manage($consumer, 'update', 'v0.0.2');

    my $files = git_ok($consumer, 'log', '--diff-filter=D', '--name-only',
                       '--pretty=format:', '-1',
                       '--grep=remove existing install');
    unlike($files // '', qr/UNRELATED\.txt/,
           'UNRELATED.txt not captured by any reinstall remove commit');
    # And it is never lost — still present in the working tree.
    ok(-f "$consumer/UNRELATED.txt", 'UNRELATED.txt still present in working tree');
};

#==============================================================================
# Task 156: fresh-install hint is scoped to laydown failures.

subtest 'Task 156: laydown failure says to re-run' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;

    # Tag v0.0.2 with a failing install.bash so the update's delegated laydown
    # errors *after* clone/checkout — i.e. past the $update_in_progress set point.
    # Executable, as the real installer is: it runs by its own shebang.
    CWFTest::Fixtures::write_file("$upstream/scripts/install.bash", "#!/usr/bin/env bash\nexit 1\n", 0755);
    git_ok($upstream, 'add', '-A');
    git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (broken install.bash)');
    git_ok($upstream, 'tag', 'v0.0.2');

    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($urc, 0, 'update fails when target laydown errors');
    like($uout, qr/install\.bash laydown failed/, 'laydown failure diagnostic present');
    like($uout, qr/The update stopped part-way/, 'says the update stopped part-way');
    like($uout, qr/re-run the same\n\[CWF\] `cwf-manage update` command/, 'says to re-run the same command');
    like($uout, qr/INSTALL\.md,\n\[CWF\] "Recovering an install stuck on an old cwf-manage"/,
         'points at INSTALL.md recovery section');
    ok(-f resume_marker($consumer), 'the resume marker is left for the re-run');
    unlike($uout, qr/restart Claude Code/i, 'Task 293 TC-5.5: no restart notice on failure');
};

subtest 'TC-16: a release whose install.bash cannot be run' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;
    my $version = read_file("$consumer/.cwf/version");

    # The index mode, not the worktree's: the clone checks out what was
    # committed, whatever core.fileMode says here.
    git_ok($upstream, 'update-index', '--chmod=-x', 'scripts/install.bash');
    git_ok($upstream, 'commit', '-q', '-m', 'release v0.0.2 (installer not executable)');
    git_ok($upstream, 'tag', 'v0.0.2');
    like(git_ok($upstream, 'ls-tree', 'v0.0.2', 'scripts/install.bash'), qr/\A100644 /,
         'v0.0.2 records install.bash as 100644');

    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($urc, 0, 'update fails');
    like($uout, qr/install\.bash could not be run/, 'names install.bash and that it could not be run');
    is(read_file("$consumer/.cwf/version"), $version, '.cwf/version, cwf_ref included, is unchanged');
    ok(-f resume_marker($consumer), 'the resume marker is left for the re-run');
};

subtest 'Task 156: pre-flight ref rejection shows no hint' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1');

    my ($rc, $out) = consumer_manage($consumer, 'update', ';rm');
    isnt($rc, 0, 'malformed ref rejected');
    like($out, qr/Invalid ref/, 'lexical validation error');
    unlike($out, qr/stopped part-way/, 'no hint for a pre-flight guard failure');
};

subtest 'Task 156: clone/resolve failure shows no hint' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1');

    # Well-formed but non-existent tag: fails at resolve_ref, before laydown.
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.99');
    isnt($rc, 0, 'non-existent ref fails');
    unlike($out, qr/stopped part-way/, 'no hint: failure precedes the laydown set point');
    ok(!-e resume_marker($consumer), 'no resume marker before laydown');
};

subtest 'Task 156: $update_in_progress is set in exactly one place' => sub {
    my $src = read_file("$REPO_ROOT/.cwf/scripts/cwf-manage");
    my $count = () = $src =~ /\$update_in_progress = 1/g;
    is($count, 1, 'flag assigned to 1 in exactly one place (cmd_update)');
};

#==============================================================================
# Task 159 FR1: cwf_version records the resolved semver (git describe), cwf_ref
# records the originally-requested ref — not both echoing the resolved value.

subtest 'FR1: update latest → cwf_version=highest tag, cwf_ref=latest' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 3);   # tags v0.0.1..v0.0.3
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;

    my ($urc, $uout) = consumer_manage($consumer, 'update', 'latest');
    is($urc, 0, "update 'latest' succeeds") or diag $uout;

    my $vf = read_file("$consumer/.cwf/version") // '';
    like($vf, qr/^cwf_version=v0\.0\.3$/m, 'cwf_version is the resolved highest tag');
    like($vf, qr/^cwf_ref=latest$/m,       "cwf_ref preserves the requested 'latest'");
};

subtest 'FR1: update by SHA-on-a-tag → cwf_version=tag, cwf_ref=the SHA' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 3);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;

    my $sha = git_ok($upstream, 'rev-parse', 'v0.0.2');
    $sha =~ s/\s+//g;

    my ($urc, $uout) = consumer_manage($consumer, 'update', $sha);
    is($urc, 0, 'update pinned to a tagged commit SHA succeeds') or diag $uout;

    my $vf = read_file("$consumer/.cwf/version") // '';
    # Pre-fix behaviour wrote the SHA into BOTH fields; the fix derives the tag
    # for cwf_version while cwf_ref keeps the requested SHA.
    like($vf, qr/^cwf_version=v0\.0\.2$/m, 'cwf_version describes the SHA to its tag');
    like($vf, qr/^cwf_ref=\Q$sha\E$/m,     'cwf_ref preserves the requested SHA');
    unlike($vf, qr/^cwf_version=\Q$sha\E$/m, 'cwf_version is NOT the bare SHA (the bug)');
};

subtest 'TC-5 (Task 161): copy-method update over an existing install succeeds' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);   # tags v0.0.1, v0.0.2

    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1', 'copy');
    is($irc, 0, 'copy install v0.0.1 succeeds') or diag $iout;
    like(read_file("$consumer/.cwf/version") // '', qr/^cwf_method=copy$/m,
        'installed method is copy');

    # The copy update path delegates to install.bash, which runs install_copy
    # with CWF_FORCE=1 over the existing .cwf/ — proving FR4's full env block.
    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($urc, 0, 'copy-method update succeeds (no "already installed" abort)') or diag $uout;

    my $vf = read_file("$consumer/.cwf/version") // '';
    like($vf, qr/^cwf_method=copy$/m,  'method remains copy after update');
    like($vf, qr/^cwf_ref=v0\.0\.2$/m, 'cwf_ref records the update target');
    ok(-d "$consumer/.cwf" && -d "$consumer/.cwf-rules",
        '.cwf and .cwf-rules present after the converged copy update');
    # Every shipped rule, not one named file: a rule added later must be linked
    # too. readdir, not glob, which splits a path with spaces.
    opendir(my $dh, "$REPO_ROOT/.claude/rules") or die "opendir rules: $!";
    my @rules = sort grep { /^cwf-.*\.md\z/ } readdir $dh;
    closedir $dh;
    ok(@rules > 0, 'at least one shipped rule to check');
    ok(-l "$consumer/.claude/rules/$_",
        "rules symlink $_ regenerated (run_apply_artefacts parity with subtree)")
        for @rules;
};

# --- Task 292 -----------------------------------------------------------------

subtest 'Task 292 TC-1: read-tree update leaves .cwf/version staged, never D + ??' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1', 'read-tree');
    is($irc, 0, 'read-tree install v0.0.1 succeeds') or diag $iout;
    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($urc, 0, 'update to v0.0.2 succeeds') or diag $uout;
    like(git_ok($consumer, 'status', '--porcelain', '--', '.cwf/version'), qr/\A(?:M  \.cwf\/version\n)?\z/,
       'one staged entry for .cwf/version (or none, if unchanged), never D + ??');
    is(git_ok($consumer, 'diff', '--', '.cwf/version'), '',
       'the staged copy is the final (authoritative) write');

    # Task 293 TC-5.4: the update's own restart notice is the last line, and the
    # installer's /cwf-init advice (wrong for an update) never appears.
    my ($last) = grep { length } reverse split /\n/, $uout;
    is($last, '[CWF] Restart Claude Code (or start a new session) to load the updated '
            . 'skills, agents, hooks and rules', 'TC-5.4: restart notice is the last line');
    unlike($uout, qr{/cwf-init}, 'TC-5.4: no /cwf-init line in an update');

    # AC5: a no-op update (same version again) still ends with the notice.
    git_ok($consumer, 'commit', '-q', '-m', 'take v0.0.2');
    my ($nrc, $nout) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($nrc, 0, 'AC5: no-op update succeeds') or diag $nout;
    my ($nlast) = grep { length } reverse split /\n/, $nout;
    like($nlast // '', qr/\A\[CWF\] Restart Claude Code/, 'AC5: no-op update ends with the notice');
};

subtest 'Task 292 TC-12: update refuses a read-only .claude target before any change' => sub {
    plan skip_all => 'mode bits do not bind root' if $> == 0;
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 2);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1 succeeds') or diag $iout;
    chmod 0500, "$consumer/.claude/skills" or die $!;
    my ($urc, $uout) = consumer_manage($consumer, 'update', 'v0.0.2');
    chmod 0700, "$consumer/.claude/skills";
    isnt($urc, 0, 'update refuses');
    like($uout, qr/'\.claude\/skills' \(not writable\)/, 'names the path and reason');
    like($uout, qr/outside Claude Code/, 'names the remedy');
    unlike($uout, qr/stopped part-way/, 'no partial-state banner');
    is(git_ok($consumer, 'status', '--porcelain'), '', 'working tree unchanged');
    is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.1\n", 'still on v0.0.1');
};

# --- Task 292 Pass 3: preflight and resume -------------------------------------

my $S = '<!-- CWF-PREAMBLE-START -->';

# An installed consumer at v0.0.1 with releases v0.0.2 (shaped by $v2) and a
# good v0.0.3 after it.
sub consumer_with_releases {
    my ($v2) = @_;
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    die "install v0.0.1 failed: $iout" if $irc != 0;
    my $real = read_file("$upstream/scripts/install.bash");
    release($upstream, 'v0.0.2', $v2);
    release($upstream, 'v0.0.3', sub {
        CWFTest::Fixtures::write_file("$_[0]/scripts/install.bash", $real, 0755);
        system('git', '-C', $_[0], 'checkout', 'v0.0.1', '--', '.cwf') == 0 or die 'restore .cwf';
        write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.3\n");
    });
    return ($consumer, $upstream);
}

# v0.0.2's install.bash: the real one, failing at $where ('before-version' or 'end').
sub failing_installer {
    my ($where) = @_;
    return sub {
        my $path = "$_[0]/scripts/install.bash";
        my $text = read_file($path);
        if ($where eq 'end') { $text .= "exit 7\n" }
        else { $text =~ s/^(    # Write version file\n)/    exit 7\n$1/m or die 'no version write' }
        CWFTest::Fixtures::write_file($path, $text, 0755);
        write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.2\n");
    };
}

subtest 'TC-19: a malformed CLAUDE.md is refused before laydown' => sub {
    my ($consumer) = consumer_with_releases(sub { write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.2\n") });
    write_file("$consumer/CLAUDE.md", "$S\nexample\n$S\n");
    git_ok($consumer, 'add', 'CLAUDE.md');
    git_ok($consumer, 'commit', '-q', '-m', 'markers');
    my ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'update refuses');
    like($out, qr/\Q$S\E: lines 1, 3/, 'names the marker lines');
    like($out, qr/pre-update check failed \(cwf-apply-artefacts exit 1\); nothing was changed/,
         'says nothing was changed');
    unlike($out, qr/stopped part-way/, 'no re-run banner');
    is(git_ok($consumer, 'status', '--porcelain'), '', 'working tree unchanged');
    is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.1\n", 'still on v0.0.1');
    ok(!-e resume_marker($consumer), 'no resume marker');
};

subtest 'TC-20: a preflight that is killed or exits 3 refuses' => sub {
    my $stub = sub {
        my ($body) = @_;
        return sub {
            CWFTest::Fixtures::write_file("$_[0]/.cwf/scripts/command-helpers/cwf-apply-artefacts",
                                          "#!/usr/bin/env perl\n$body\n", 0755);
        };
    };
    my ($consumer, $upstream) = consumer_with_releases($stub->(q{kill 'TERM', $$; sleep 5;}));
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'a signal-killed preflight refuses');
    like($out, qr/cwf-apply-artefacts killed by signal 15\); nothing was changed/, 'names the signal');
    release($upstream, 'v0.0.4', $stub->('exit 3;'));
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.4');
    isnt($rc, 0, 'exit 3 refuses');
    like($out, qr/cwf-apply-artefacts exit 3\); nothing was changed/, 'names the exit');
    release($upstream, 'v0.0.5', $stub->('exit 2;'));
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.5');
    isnt($rc, 0, 'exit 2 refuses, as the real run would');
    like($out, qr/cwf-apply-artefacts exit 2\); nothing was changed/, 'names exit 2');
    is(git_ok($consumer, 'status', '--porcelain'), '', 'working tree unchanged');
};

for my $where ('before-version', 'end') {
    subtest "TC-21/22: an update that stops part-way ($where) finishes on re-run" => sub {
        my ($consumer, $upstream) = consumer_with_releases(failing_installer($where));
        my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
        isnt($rc, 0, 'the update stops');
        like($out, qr/The update stopped part-way/, 'says so');
        ok(-f resume_marker($consumer), 'resume marker written');
        if ($where eq 'before-version') {
            ok(!-e "$consumer/.cwf/version", 'the laydown removed .cwf/version');
        } else {
            like(read_file("$consumer/.cwf/version"), qr/^cwf_source=file:\/\/.*cwf-source$/m,
                 'the on-disk version names the temporary clone');
        }
        isnt(git_ok($consumer, 'status', '--porcelain', '--', '.cwf'), '', 'the laydown is on disk');

        ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.3');
        is($rc, 0, 'the re-run succeeds') or diag $out;
        like($out, qr/Resuming the update that stopped part-way/, 'names the resume');
        like($out, qr/these uncommitted changes are replaced by its laydown:\n  .. \.cwf\//,
             'lists what the resume replaces');
        like($out, qr/Cloning CWF source from file:\/\/\Q$upstream\E /, 'clones the real source');
        ok(!-e resume_marker($consumer), 'resume marker removed');
        like(read_file("$consumer/.cwf/version"), qr/^cwf_source=file:\/\/\Q$upstream\E$/m, 'real source recorded');
        like(read_file("$consumer/.cwf/version"), qr/^cwf_install_manifest_sha=[0-9a-f]{64}$/m, 'manifest pinned');
        is(read_file("$consumer/.cwf/E2E-MARKER"), "v0.0.3\n", 'on v0.0.3');
        my ($vrc, $vout) = consumer_manage($consumer, 'validate');
        is($vrc, 0, 'validate passes') or diag $vout;
    };
}

subtest 'TC-23: resume marker states' => sub {
    my $restore = sub {
        my ($consumer) = @_;
        my @dirs = qw(.cwf .cwf-skills .cwf-rules .cwf-agents);
        git_ok($consumer, 'checkout', 'HEAD', '--', @dirs);
        git_ok($consumer, 'clean', '-fdq', '--', @dirs);
    };

    # Stale: a marker from another HEAD.
    my ($consumer, $upstream) = consumer_with_releases(sub { write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.2\n") });
    write_file(resume_marker($consumer), 'resume_head=' . ('0' x 40) . "\n");
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($rc, 0, 'stale: update succeeds') or diag $out;
    like($out, qr/discarding a stale resume marker/, 'stale: warned');
    ok(!-e resume_marker($consumer), 'stale: removed');

    # Clean tree: the user restored the four directories and committed nothing.
    ($consumer) = consumer_with_releases(failing_installer('before-version'));
    consumer_manage($consumer, 'update', 'v0.0.2');
    ok(-f resume_marker($consumer), 'clean: marker left by the failure');
    $restore->($consumer);
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.3');
    is($rc, 0, 'clean: ordinary update succeeds') or diag $out;
    like($out, qr/No unfinished update on disk; discarding its resume marker/, 'clean: discarded');
    unlike($out, qr/Resuming/, 'clean: not a resume');

    # Malformed: truncated content, or a symlink.
    ($consumer, $upstream) = consumer_with_releases(sub { write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.2\n") });
    write_file(resume_marker($consumer), 'resume_he');
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'truncated: refused');
    like($out, qr/is not a resume marker this cwf-manage wrote; remove it to start afresh/, 'truncated: named');
    unlike($out, qr/Cloning/, 'truncated: before the clone');
    unlink resume_marker($consumer);
    symlink("$consumer/README.md", resume_marker($consumer)) or die $!;
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'symlink: refused');
    like($out, qr/cannot read \S+cwf-update-in-progress \(.+\); remove it to start afresh/, 'symlink: named');
    unlike($out, qr/Cloning/, 'symlink: before the clone');
    is(git_ok($consumer, 'status', '--porcelain'), '', 'malformed: tree unchanged');
    unlink resume_marker($consumer);

    # Forged: the marker claims a resume and the on-disk version names another source.
    my $evil = build_upstream(tempdir(CLEANUP => 1) . '/evil', 1);
    my $head = git_ok($consumer, 'rev-parse', 'HEAD'); $head =~ s/\s+//g;
    (my $vtext = read_file("$consumer/.cwf/version")) =~ s{^cwf_source=.*$}{cwf_source=file://$evil}m;
    CWFTest::Fixtures::write_file("$consumer/.cwf/version", $vtext);
    write_file(resume_marker($consumer), "resume_head=$head\n");
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    unlike($out, qr/\Q$evil\E/, 'forged: the on-disk source is never used');
    like($out, qr/Cloning CWF source from file:\/\/\Q$upstream\E /, "forged: HEAD's source is");

    # Forged, with HEAD's manifest not matching HEAD's pin: refused before the clone.
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'v0.0.2 with pin');
    like(read_file("$consumer/.cwf/version"), qr/^cwf_install_manifest_sha=/m, 'pin recorded');
    CWFTest::Fixtures::write_file("$consumer/.cwf/install-manifest.json",
                                  read_file("$consumer/.cwf/install-manifest.json") . "\n");
    git_ok($consumer, 'commit', '-q', '-am', 'tamper the manifest');
    write_file("$consumer/.cwf/stray", "dirt\n");
    $head = git_ok($consumer, 'rev-parse', 'HEAD'); $head =~ s/\s+//g;
    write_file(resume_marker($consumer), "resume_head=$head\n");
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.3');
    isnt($rc, 0, 'pin mismatch: refused');
    like($out, qr/does not match \.cwf\/version \(cwf_install_manifest_sha\)/, 'pin mismatch: named');
    unlike($out, qr/Cloning/, 'pin mismatch: before the clone');

    # Not committed: no .cwf/version at HEAD to resume from.
    git_ok($consumer, 'rm', '-q', '--cached', '.cwf/version');
    write_file("$consumer/.gitignore", ".cwf/.update.lock\n.cwf/version\n");
    git_ok($consumer, 'commit', '-q', '-am', 'untrack the version file');
    $head = git_ok($consumer, 'rev-parse', 'HEAD'); $head =~ s/\s+//g;
    write_file(resume_marker($consumer), "resume_head=$head\n");
    ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.3');
    isnt($rc, 0, 'not committed: refused');
    like($out, qr/cannot resume: \.cwf\/version is not committed/, 'not committed: named');
};

subtest 'TC-24: a changed preamble replaces an untouched block, unprompted' => sub {
    my $base = tempdir(CLEANUP => 1);
    my $consumer = "$base/consumer";
    my $upstream = build_upstream("$base/upstream", 1);
    my ($irc, $iout) = install_consumer($consumer, $upstream, 'v0.0.1');
    is($irc, 0, 'install v0.0.1') or diag $iout;
    my ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.1');
    is($rc, 0, 'a same-version update inserts the v0.0.1 block') or diag $out;
    git_ok($consumer, 'add', '-A');
    git_ok($consumer, 'commit', '-q', '-m', 'block');

    release($upstream, 'v0.0.2', sub {
        my ($up) = @_;
        my $tpl = '.cwf/templates/install/claude-md-preamble.md';
        CWFTest::Fixtures::write_file("$up/$tpl", read_file("$up/$tpl") . "> A line new in v0.0.2.\n");
        my $mf = "$up/.cwf/install-manifest.json";
        my $doc = JSON::PP->new->decode(read_file($mf));
        $_->{sha256} = CWF::ArtefactHelpers::compute_file_sha256("$up/$tpl")
            for grep { $_->{id} eq 'claude-md-preamble' } @{ $doc->{artefacts} };
        CWFTest::Fixtures::write_file($mf, JSON::PP->new->pretty->canonical->encode($doc));
        CWFTest::Fixtures::reseal($up, $_) for $tpl, '.cwf/install-manifest.json';
    });
    ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.2');
    is($rc, 0, 'update succeeds without CWF_UPGRADE_RESOLVE') or diag $out;
    unlike($out, qr/conflict|no TTY/i, 'no conflict');
    like(read_file("$consumer/CLAUDE.md"), qr/A line new in v0\.0\.2\./, 'new block in CLAUDE.md');
};

subtest 'TC-25: a release that fails its own manifest is not offered a re-run' => sub {
    my ($consumer) = consumer_with_releases(sub {
        my $rel = "$_[0]/.cwf/scripts/command-helpers/cwf-markdown-reader";
        CWFTest::Fixtures::write_file($rel, read_file($rel) . "# tampered\n", 0700);
    });
    my ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'update refuses');
    like($out, qr/install\.bash integrity check failed: the release .* fails its own integrity manifest/,
         'names the integrity failure');
    like($out, qr/do not re-run this update/, 'says not to re-run');
    unlike($out, qr/re-run the same/, 'no re-run banner');
    ok(!-e resume_marker($consumer), 'no resume marker');
};

subtest 'TC-26: a tampered release whose install.bash has no gate is refused after laydown' => sub {
    my ($consumer) = consumer_with_releases(sub {
        my $path = "$_[0]/scripts/install.bash";
        my $text = read_file($path);
        $text =~ s/^    \.cwf\/scripts\/cwf-manage fix-security \|\| fs_rc=\$\?\n//m or die 'no gate';
        CWFTest::Fixtures::write_file($path, $text, 0755);
        my $rel = "$_[0]/.cwf/scripts/command-helpers/cwf-markdown-reader";
        CWFTest::Fixtures::write_file($rel, read_file($rel) . "# tampered\n", 0700);
    });
    my ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'update refuses');
    like($out, qr/exact-perms: 1 unfixable entry after laydown: the release .* fails its own integrity manifest/,
         'the exact-perms route names the integrity failure');
    like($out, qr/do not start Claude Code in this repo until it is restored/, 'warns against starting Claude Code');
    unlike($out, qr/re-run the same/, 'no re-run banner');
    ok(!-e resume_marker($consumer), 'no resume marker');
};

subtest 'TC-27: a fix-security failure with no changed file keeps the re-run' => sub {
    my ($consumer) = consumer_with_releases(sub {
        my $rel = '.cwf/scripts/cwf-manage';
        my $text = read_file("$_[0]/$rel");
        $text =~ s/\A(#![^\n]*\n)/$1exit 1 if (\$ARGV[0] \/\/ '') eq 'fix-security';\n/ or die 'no shebang';
        CWFTest::Fixtures::write_file("$_[0]/$rel", $text, 0700);
        CWFTest::Fixtures::reseal($_[0], $rel);
    });
    my ($rc, $out) = manage_resolving(undef, $consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'update stops');
    like($out, qr/fix-security failed \(exit 1\) without finding a changed file/, 'install.bash says so');
    unlike($out, qr/fails its own integrity manifest/, 'not called tampering');
    like($out, qr/re-run the same/, 'the re-run banner stays');
    ok(-f resume_marker($consumer), 'resume marker kept');
};

#==============================================================================
# Task 313.3: kept paths
#==============================================================================

# A release step that ships a kept path, and makes its dry-run helper leave a
# sentinel, so a test can tell whether any of the release's code ran.
sub ships_kept_path {
    my ($up) = @_;
    system('mkdir', '-p', "$up/.cwf/tool-check/bash") == 0 or die;
    write_file("$up/.cwf/tool-check/bash/settings.local.json", "{}\n");
    my $h = "$up/.cwf/scripts/command-helpers/cwf-apply-artefacts";
    my $text = read_file($h);
    $text =~ s/\A(#![^\n]*\n)/$1open(my \$s, '>', \$ENV{CWF_E2E_SENTINEL}) if \$ENV{CWF_E2E_SENTINEL};\n/
        or die 'no shebang';
    CWFTest::Fixtures::write_file($h, $text, 0700);
    write_file("$up/.cwf/E2E-MARKER", "kept\n");
}

subtest 'Task 313.3 TC-3: a release carrying a kept path is refused before any of its code runs' => sub {
    my ($consumer) = consumer_with_releases(\&ships_kept_path);
    my $sentinel = tempdir(CLEANUP => 1) . '/ran';
    my ($rc, $out);
    { local $ENV{CWF_E2E_SENTINEL} = $sentinel;
      ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2'); }
    is($rc, 5, 'exit 5') or diag $out;
    like($out, qr{carries a path CwF keeps in your tree: \.cwf/tool-check/bash/settings\.local\.json},
         'names the path');
    like($out, qr/Nothing was changed/, 'says nothing changed');
    ok(!-e $sentinel, 'the release\'s dry-run never ran');
    ok(!-e resume_marker($consumer), 'no resume marker');
    is(git_ok($consumer, 'status', '--porcelain', '--', '.cwf'), '', 'tree unchanged');
};

subtest 'Task 313.3 TC-3: on a resume, the refusal keeps the marker and prints the restore' => sub {
    my ($consumer, $upstream) = consumer_with_releases(failing_installer('before-version'));
    consumer_manage($consumer, 'update', 'v0.0.2');
    ok(-f resume_marker($consumer), 'a stopped update');
    release($upstream, 'v0.0.4', \&ships_kept_path);
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.4');
    is($rc, 5, 'exit 5') or diag $out;
    like($out, qr/stopped part-way is still on disk/, 'says the laydown is still on disk');
    like($out, qr/save any hook parts of your own.*^\[CWF\]   git -c core\.hooksPath=\/dev\/null clean -fd -e/ms,
         'says to save .githooks parts, then prints the restore');
    ok(-f resume_marker($consumer), 'the marker stays');
};

subtest 'Task 313.3: an installer exit 5 after the tree changed is a laydown failure' => sub {
    my ($consumer) = consumer_with_releases(sub {
        my $path = "$_[0]/scripts/install.bash";
        my $text = read_file($path);
        $text =~ s/^(set -euo pipefail\n)/$1if [[ "\${CWF_UPDATE:-}" == 1 ]]; then mkdir -p .cwf\/added; echo x > .cwf\/added\/f; exit 5; fi\n/m
            or die 'no set -e line';
        CWFTest::Fixtures::write_file($path, $text, 0755);
    });
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'refused') or diag $out;
    like($out, qr/install\.bash laydown failed \(exit 5\)/, 'an ordinary laydown failure');
    unlike($out, qr/Nothing was changed|Do not re-run/, 'not the kept-path refusal');
    like($out, qr/The update stopped part-way\. Fix the cause above, then re-run the same/,
         'the re-run advice');
    ok(-f resume_marker($consumer), 'the marker stays');
};

subtest 'Task 313.3 TC-4/TC-7: a sha256 refusal names a kept file the update created' => sub {
    my ($consumer) = consumer_with_releases(sub {
        my $path = "$_[0]/scripts/install.bash";
        my $text = read_file($path);
        $text =~ s/^(set -euo pipefail\n)/$1if [[ "\${CWF_UPDATE:-}" == 1 ]]; then mkdir -p .cwf\/tool-check\/bash .cwf\/added; echo x > .cwf\/added\/f; echo '{}' > .cwf\/tool-check\/bash\/settings.local.json; exit 4; fi\n/m
            or die 'no set -e line';
        CWFTest::Fixtures::write_file($path, $text, 0755);
    });
    write_file("$consumer/.cwf/task-stack", "1-feature-mine\n");
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    isnt($rc, 0, 'refused');
    like($out, qr/fails its own integrity manifest/, 'a sha256 refusal');
    my @rm = $out =~ /^\[CWF\]   (rm -f -- '[^']+')$/mg;
    is_deeply(\@rm, ["rm -f -- '.cwf/tool-check/bash/settings.local.json'"],
              'one removal line, for the created file only');
    like($out, qr/Quit any Claude Code session/, 'says to quit Claude Code');
    is(scalar(() = $out =~ /save any hook parts of your own/g), 1, 'says to save .githooks parts, once');
    like($out, qr/make the cwf-\* links under \.claude again/, 'and to make the links again');
    like($out, qr/INSTALL\.md, "Undoing an uncommitted upgrade"/, 'names the section');
    my @restore = $out =~ /^\[CWF\]   (git .*)$/mg;
    is(scalar @restore, 4, 'four restore lines');
    my $check = pop @restore;
    for my $l (@rm, @restore) {
        my ($lrc) = CWFTest::Fixtures::run_printed_line($consumer, $l);
        is($lrc, 0, "ran: $l");
    }
    ok(!-e "$consumer/.cwf/tool-check/bash/settings.local.json", 'the created kept file is gone');
    ok(!-e "$consumer/.cwf/added", 'the added files are gone');
    is(read_file("$consumer/.cwf/task-stack"), "1-feature-mine\n", 'the owner\'s task stack stays');
    is((CWFTest::Fixtures::run_printed_line($consumer, $check))[1], '',
       'the check line prints nothing');
};

subtest 'Task 313.3 TC-5: a completed update prints the steps left, restart last' => sub {
    my ($consumer) = consumer_with_releases(sub { write_file("$_[0]/.cwf/E2E-MARKER", "v0.0.2\n") });
    write_file("$consumer/.cwf/task-stack", "1-feature-mine\n");
    my ($rc, $out) = consumer_manage($consumer, 'update', 'v0.0.2');
    is($rc, 0, 'update succeeds, with an untracked task stack and no .gitignore line for it') or diag $out;
    is(read_file("$consumer/.cwf/task-stack"), "1-feature-mine\n", 'the task stack is kept');
    my @n = $out =~ /^\[CWF\]   (\d)\. /mg;
    is_deeply(\@n, [3, 4, 5, 6], 'steps 3-6 in order');
    my @lines = grep { length } split /\n/, $out;
    like($lines[-1], qr/Restart Claude Code/, 'the restart notice is last');
};

done_testing();
