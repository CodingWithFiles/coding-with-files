#!/usr/bin/env perl
#
# cwf-apply-artefacts.t — Tests for the artefact-application helper.
# Builds a synthetic source repo + installed repo per test, runs the helper,
# and asserts file state, exit codes, and log lines.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Find ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git);
use Cwd qw(getcwd);
use JSON::PP;
use Digest::SHA qw(sha256_hex);

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER = "$REPO/.cwf/scripts/command-helpers/cwf-apply-artefacts";

# --- Fixture helpers -------------------------------------------------------

sub write_file {
    my ($path, $content) = @_;
    my (undef, $dir) = File::Spec->splitpath($path);
    make_path($dir) if length $dir && !-d $dir;
    open my $fh, '>:raw', $path or die "write_file($path): $!";
    print $fh $content;
    close $fh;
    return;
}

sub read_file {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return undef;
    local $/;
    my $blob = <$fh>;
    close $fh;
    return $blob;
}

sub sha { return sha256_hex($_[0]); }

# Build a minimal source root: includes a manifest + the source files it
# references. Returns the source root path.
sub build_source {
    my (%opts) = @_;
    my $tmp = tempdir(CLEANUP => 1);

    my $preamble      = $opts{preamble_content}      // "> CWF preamble line.\n";
    my $rule_file     = $opts{rule_file_content}     // "rule body\n";

    write_file("$tmp/.cwf/templates/install/claude-md-preamble.md", $preamble);
    write_file("$tmp/.claude/rules/cwf-workflow-files.md", $rule_file);

    my $manifest = {
        schema_version => 1,
        cwf_version    => 'test',
        generated_at   => '2026-05-05T00:00:00Z',
        artefacts      => [
            {
                id    => 'gitignore-entries',
                kind  => 'line-additive',
                dest  => '.gitignore',
                lines => [ '.cwf/task-stack', '.cwf/.update.lock' ],
            },
            {
                id     => 'cwf-rules-bundle',
                kind   => 'tree',
                source => '.claude/rules/',
                dest   => '.cwf-rules/',
                files  => { 'cwf-workflow-files.md' => sha($rule_file) },
            },
            {
                id           => 'claude-md-preamble',
                kind         => 'embedded-block',
                container    => 'CLAUDE.md',
                marker_start => '<!-- CWF-PREAMBLE-START -->',
                marker_end   => '<!-- CWF-PREAMBLE-END -->',
                source       => '.cwf/templates/install/claude-md-preamble.md',
                sha256       => sha($preamble),
            },
        ],
    };
    if ($opts{manifest_overrides}) {
        for my $k (keys %{$opts{manifest_overrides}}) {
            $manifest->{$k} = $opts{manifest_overrides}{$k};
        }
    }
    write_file("$tmp/.cwf/install-manifest.json",
               JSON::PP->new->pretty->canonical->encode($manifest));
    return ($tmp, $manifest);
}

# Build an installed root: optionally include an existing manifest, .gitignore,
# .cwf-rules/, CLAUDE.md.
sub build_installed {
    my (%opts) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    write_file("$tmp/$_", '') for ();
    if ($opts{gitignore})    { write_file("$tmp/.gitignore", $opts{gitignore}) }
    if ($opts{rule_file})    { write_file("$tmp/.cwf-rules/cwf-workflow-files.md", $opts{rule_file}) }
    if ($opts{claude_md})    { write_file("$tmp/CLAUDE.md", $opts{claude_md}) }
    if ($opts{installed_manifest}) {
        write_file("$tmp/.cwf/install-manifest.json",
                   JSON::PP->new->pretty->canonical->encode($opts{installed_manifest}));
    }
    return $tmp;
}

# Run the helper. Returns ($exit, $stdout, $stderr).
sub run_helper {
    my ($git_root, $source_root, @args) = @_;
    my $stdout_path = "$git_root/.helper.stdout";
    my $stderr_path = "$git_root/.helper.stderr";
    my $rc = system("$HELPER '$git_root' '$source_root' "
                    . join(' ', map { "'$_'" } @args)
                    . " >'$stdout_path' 2>'$stderr_path' </dev/null");
    my $exit = $rc >> 8;
    return ($exit, read_file($stdout_path) // '', read_file($stderr_path) // '');
}

# --- TC-U-HELP ----
subtest '--help prints usage and exits 0' => sub {
    my $rc = system("$HELPER --help >/dev/null 2>&1");
    is($rc >> 8, 0, '--help exits 0');
};

# --- TC-LA-1: line-additive — append missing lines, leave unrelated alone ---
subtest 'line-additive: append missing lines, idempotent' => sub {
    my ($src) = build_source();
    my $inst  = build_installed(gitignore => "node_modules/\n");
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    my $gi = read_file("$inst/.gitignore");
    like($gi, qr/^node_modules\/\n/m,    'preserves user line');
    like($gi, qr/^\.cwf\/task-stack$/m,   'adds .cwf/task-stack');
    like($gi, qr/^\.cwf\/\.update\.lock$/m, 'adds .cwf/.update.lock');

    # Idempotency
    my $first = read_file("$inst/.gitignore");
    my ($e2) = run_helper($inst, $src, '--bootstrap-init');
    is($e2, 0, 'rerun exit 0');
    is(read_file("$inst/.gitignore"), $first, 'second run is byte-identical');
};

# --- TC-LA-NEWLINE: reject newline-injected manifest line ------------------
subtest 'line-additive: rejects newline injection' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    write_file("$tmp/.cwf/templates/install/rules-inject.txt", '');
    write_file("$tmp/.cwf/templates/install/claude-md-preamble.md", "x\n");
    write_file("$tmp/.claude/rules/cwf-workflow-files.md", "y\n");
    my $manifest = {
        schema_version => 1,
        artefacts => [
            { id => 'gitignore-entries', kind => 'line-additive', dest => '.gitignore',
              lines => [ "evil\n.evil-injected" ] },
        ],
    };
    write_file("$tmp/.cwf/install-manifest.json",
               JSON::PP->new->canonical->encode($manifest));
    my $inst = build_installed();
    my ($e, $o, $err) = run_helper($inst, $tmp);
    is($e, 3, 'exit 3 (path validation)') or diag $err;
    like($err, qr/forbidden newline/, 'rejection logged');
};

# --- TC-FR5-INVALID: invalid env exits 1 -----------------------------------
# Note: TC-RI-1..3 and TC-FR5-KEEP/NEW were retired with Task 167 (rules-inject
# removed from install-manifest inventory). The CWF_UPGRADE_RESOLVE=keep/new
# branches of prompt_resolve are no longer covered by a direct artefact-level
# subtest; see BACKLOG item "Restore CWF_UPGRADE_RESOLVE keep/new coverage
# without rules-inject" for the follow-up.
subtest 'CWF_UPGRADE_RESOLVE invalid value exits 1' => sub {
    local $ENV{CWF_UPGRADE_RESOLVE} = 'maybe';
    my ($src) = build_source();
    my $inst  = build_installed();
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 1, 'exit 1') or diag $err;
    like($err, qr/invalid CWF_UPGRADE_RESOLVE/, 'rejection logged');
};

# --- TC-EB-1: embedded-block — installs preamble with sentinels ------------
subtest 'embedded-block: bootstrap installs into empty CLAUDE.md' => sub {
    my ($src) = build_source(preamble_content => "> hello\n");
    my $inst  = build_installed(claude_md => "# Title\n\nuser stuff\n");
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    my $cm = read_file("$inst/CLAUDE.md");
    like($cm, qr/<!-- CWF-PREAMBLE-START -->/, 'start sentinel');
    like($cm, qr/<!-- CWF-PREAMBLE-END -->/,   'end sentinel');
    like($cm, qr/> hello/,                      'block content present');
    like($cm, qr/user stuff/,                   'pre-existing content preserved');
};

# --- TC-EB-2: embedded-block — wrap legacy block (no sentinels) -----------
subtest 'embedded-block: wraps legacy block in sentinels' => sub {
    my ($src) = build_source(preamble_content => "> CWF block line.\n");
    my $legacy = "# Title\n\n> **CWF (Coding with Files) is installed in this project.**\n> existing line\n\nfooter\n";
    my $inst   = build_installed(claude_md => $legacy);
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    my $cm = read_file("$inst/CLAUDE.md");
    like($cm, qr/<!-- CWF-PREAMBLE-START -->\n> CWF block line\.\n<!-- CWF-PREAMBLE-END -->/s,
         'legacy block replaced and sentinel-wrapped');
    like($cm, qr/footer/, 'post-block content preserved');
};

# --- TC-EB-3: embedded-block — already up to date with sentinels ----------
subtest 'embedded-block: no-op when on-disk matches' => sub {
    my $block = "> SAME\n";
    my ($src) = build_source(preamble_content => $block);
    my $cm = "# Title\n\n<!-- CWF-PREAMBLE-START -->\n${block}<!-- CWF-PREAMBLE-END -->\n";
    my $inst  = build_installed(claude_md => $cm);
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    like($err, qr/claude-md-preamble: already up to date/, 'no-op log');
};

# --- Task 292: marker-less CLAUDE.md (no CwF block on disk) ---------------
{
    my $user = "# My project\n\nuser text\n";
    my $installed = { schema_version => 1, artefacts => [
        { id => 'claude-md-preamble', kind => 'embedded-block', sha256 => sha("> old\n") } ] };
    # Source manifest with or without the preamble's sha256.
    my $source = sub {
        my ($with_sha) = @_;
        my ($src, $m) = build_source(preamble_content => "> new\n");
        unless ($with_sha) {
            delete $_->{sha256} for grep { $_->{id} eq 'claude-md-preamble' } @{ $m->{artefacts} };
            write_file("$src/.cwf/install-manifest.json",
                       JSON::PP->new->pretty->canonical->encode($m));
        }
        return $src;
    };
    my $marked = qr/\A\Q$user\E\n?<!-- CWF-PREAMBLE-START -->\n> new\n<!-- CWF-PREAMBLE-END -->\n\z/;

    for my $resolve (undef, qw(new abort keep)) {
        my $r = $resolve // 'unset';
        subtest "no installed entry, sha, resolve=$r: inserted silently" => sub {
            local %ENV = %ENV;
            if (defined $resolve) { $ENV{CWF_UPGRADE_RESOLVE} = $resolve }
            else                  { delete $ENV{CWF_UPGRADE_RESOLVE} }
            my $inst = build_installed(claude_md => $user);
            my ($e, $o, $err) = run_helper($inst, $source->(1));
            is($e, 0, 'exit 0') or diag $err;
            like(read_file("$inst/CLAUDE.md"), $marked, 'block appended; user text byte-identical');
            unlike($err, qr/no CwF block/, 'no marker-less notice on a first apply');
        };
    }
    for my $resolve (undef, qw(new abort)) {
        my $r = $resolve // 'unset';
        subtest "installed entry, sha, resolve=$r: inserted with a notice" => sub {
            local %ENV = %ENV;
            if (defined $resolve) { $ENV{CWF_UPGRADE_RESOLVE} = $resolve }
            else                  { delete $ENV{CWF_UPGRADE_RESOLVE} }
            my $inst = build_installed(claude_md => $user, installed_manifest => $installed);
            my ($e, $o, $err) = run_helper($inst, $source->(1));
            is($e, 0, 'exit 0') or diag $err;
            like(read_file("$inst/CLAUDE.md"), $marked, 'block appended; user text byte-identical');
            like($err, qr/no CwF block in CLAUDE\.md; inserted \(set CWF_UPGRADE_RESOLVE=keep to leave it out\)/,
                 'logs the insert and the opt-out');
        };
    }
    subtest 'installed entry, sha, resolve=keep: left marker-less' => sub {
        local $ENV{CWF_UPGRADE_RESOLVE} = 'keep';
        my $inst = build_installed(claude_md => $user, installed_manifest => $installed);
        my ($e, $o, $err) = run_helper($inst, $source->(1));
        is($e, 0, 'exit 0') or diag $err;
        is(read_file("$inst/CLAUDE.md"), $user, 'CLAUDE.md byte-identical');
        like($err, qr/kept marker-less/, 'logs the keep');
    };
    for my $with_entry (0, 1) {
        subtest "no sha, installed entry=$with_entry: prompts (no TTY => abort)" => sub {
            local %ENV = %ENV;
            delete $ENV{CWF_UPGRADE_RESOLVE};
            my $inst = build_installed(claude_md => $user,
                                       $with_entry ? (installed_manifest => $installed) : ());
            my ($e, $o, $err) = run_helper($inst, $source->(0));
            is($e, 1, 'abort status') or diag $err;
            like($err, qr/no TTY/, 'reached the prompt');
            is(read_file("$inst/CLAUDE.md"), $user, 'CLAUDE.md byte-identical');
        };
    }
    subtest 'no CLAUDE.md at all: created holding exactly the block' => sub {
        my $inst = build_installed(installed_manifest => $installed);
        my ($e, $o, $err) = run_helper($inst, $source->(1));
        is($e, 0, 'exit 0') or diag $err;
        is(read_file("$inst/CLAUDE.md"),
           "<!-- CWF-PREAMBLE-START -->\n> new\n<!-- CWF-PREAMBLE-END -->\n", 'created with the block');
    };
    my $S = '<!-- CWF-PREAMBLE-START -->';
    my $E = '<!-- CWF-PREAMBLE-END -->';
    # [start count, end count, text, where the start marker is, where the end is]
    my %bad = (
        'lone start'      => [1, 0, "$user$S\n> x\n", 'line 4', 'absent'],
        'lone end'        => [0, 1, "$user> x\n$E\n", 'absent', 'line 5'],
        'two pairs'       => [2, 2, "$S\n> a\n$E\n$user$S\n> b\n$E\n", 'lines 1, 7', 'lines 3, 9'],
        'end before start'=> [1, 1, "$E\n$user$S\n", 'line 5', 'line 1'],
    );
    for my $name (sort keys %bad) {
        my ($ns, $ne, $text, $at_s, $at_e) = @{ $bad{$name} };
        subtest "bad marker shape ($name): refused, untouched, located" => sub {
            local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
            my $inst = build_installed(claude_md => $text, installed_manifest => $installed);
            my ($e, $o, $err) = run_helper($inst, $source->(1));
            is($e, 1, 'abort status') or diag $err;
            like($err, qr/has $ns start \/ $ne end CwF markers; repair by hand/, 'names the counts');
            like($err, qr/^  \Q$S\E: \Q$at_s\E$/m, "start marker: $at_s");
            like($err, qr/^  \Q$E\E: \Q$at_e\E$/m, "end marker: $at_e");
            like($err, qr/one of each with the start first, or neither/, 'states the allowed shapes');
            like($err, qr/a marker quoted as an example counts\), then re-run/, 'states the fix');
            like($err, qr/CLAUDE\.md was not changed/, 'says nothing changed');
            is(read_file("$inst/CLAUDE.md"), $text, 'CLAUDE.md byte-identical');
        };
    }
    subtest 'divergent marked block still prompts (=abort => abort)' => sub {
        local $ENV{CWF_UPGRADE_RESOLVE} = 'abort';
        my $text = "$user$S\n> edited by hand\n$E\n";
        my $inst = build_installed(claude_md => $text, installed_manifest => $installed);
        my ($e, $o, $err) = run_helper($inst, $source->(1));
        is($e, 1, 'abort status') or diag $err;
        is(read_file("$inst/CLAUDE.md"), $text, 'CLAUDE.md byte-identical');
    };

    # --- Task 292 TC-16: the installed baseline comes from HEAD ------------
    # As an update runs the helper: the laydown has already put the target's
    # manifest on disk, and only HEAD still holds the one that was installed.
    my $git = sub {
        my ($dir, @args) = @_;
        local %ENV = %ENV;
        isolate_git(tempdir(CLEANUP => 1));
        system('git', '-C', $dir, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid',
               @args) == 0 or die "git @args failed";
    };
    my $committed = sub {
        my (%o) = @_;   # claude_md, head_manifest (bytes), track_manifest
        my ($src) = build_source(preamble_content => "> new\n");
        my $inst = build_installed(claude_md => $o{claude_md});
        $git->($inst, 'init', '-q');
        if ($o{track_manifest}) {
            write_file("$inst/.cwf/install-manifest.json", $o{head_manifest});
            $git->($inst, 'add', '.cwf/install-manifest.json');
        }
        $git->($inst, 'add', 'CLAUDE.md');
        $git->($inst, 'commit', '-q', '-m', 'installed');
        # The laydown's replacement, uncommitted.
        write_file("$inst/.cwf/install-manifest.json", read_file("$src/.cwf/install-manifest.json"));
        return ($inst, $src);
    };
    my $old_manifest = JSON::PP->new->canonical->encode({ schema_version => 1, artefacts => [
        { id => 'claude-md-preamble', kind => 'embedded-block', sha256 => sha("> old\n") } ] });
    my $old_text = "$user$S\n> old\n$E\n";

    subtest 'TC-16a: untouched old block, old manifest at HEAD => replaced silently' => sub {
        local %ENV = %ENV; delete $ENV{CWF_UPGRADE_RESOLVE};
        my ($inst, $src) = $committed->(claude_md => $old_text, head_manifest => $old_manifest,
                                        track_manifest => 1);
        my ($e, $o, $err) = run_helper($inst, $src);
        is($e, 0, 'exit 0') or diag $err;
        like(read_file("$inst/CLAUDE.md"), qr/\Q$S\E\n> new\n\Q$E\E/, 'new block in place');
        unlike($err, qr/conflict|no TTY/i, 'no conflict');
    };
    subtest 'TC-16b: hand-edited block, old manifest at HEAD => conflict' => sub {
        local %ENV = %ENV; delete $ENV{CWF_UPGRADE_RESOLVE};
        my $text = "$user$S\n> edited\n$E\n";
        my ($inst, $src) = $committed->(claude_md => $text, head_manifest => $old_manifest,
                                        track_manifest => 1);
        my ($e, $o, $err) = run_helper($inst, $src);
        is($e, 1, 'abort status') or diag $err;
        like($err, qr/no TTY/, 'reached the prompt');
        is(read_file("$inst/CLAUDE.md"), $text, 'CLAUDE.md byte-identical');
    };
    subtest 'TC-16c: corrupt manifest at HEAD => refused, never the on-disk fallback' => sub {
        local %ENV = %ENV; delete $ENV{CWF_UPGRADE_RESOLVE};
        my ($inst, $src) = $committed->(claude_md => $old_text, head_manifest => "{ not json\n",
                                        track_manifest => 1);
        my ($e, $o, $err) = run_helper($inst, $src);
        is($e, 1, 'abort status') or diag $err;
        like($err, qr/cannot read \.cwf\/install-manifest\.json as committed at HEAD/, 'names HEAD\'s copy');
        is(read_file("$inst/CLAUDE.md"), $old_text, 'CLAUDE.md byte-identical');
    };
    subtest 'TC-16d: manifest not tracked => the on-disk copy is the baseline' => sub {
        local %ENV = %ENV; delete $ENV{CWF_UPGRADE_RESOLVE};
        my ($inst, $src) = $committed->(claude_md => $old_text, track_manifest => 0);
        my ($e, $o, $err) = run_helper($inst, $src);
        is($e, 1, 'the on-disk (new) manifest makes the old block a conflict') or diag $err;
        like($err, qr/no TTY/, 'reached the prompt');
    };

    # --- Task 292 TC-17: --dry-run writes nothing in any strategy ----------
    # Everything under the root as [type, mode, size, content-or-target digest].
    my $snapshot = sub {
        my ($root) = @_;
        my %seen;
        File::Find::find({ no_chdir => 1, wanted => sub {
            my $rel = File::Spec->abs2rel($File::Find::name, $root);
            return if $rel =~ /\A\.helper\.std(?:out|err)\z/;   # run_helper's own capture
            my @st = lstat $File::Find::name;
            my $what = -l _ ? 'link:' . readlink($File::Find::name)
                     : -d _ ? 'dir'
                     : 'file:' . sha(read_file($File::Find::name) // '');
            $seen{$rel} = sprintf '%s %04o %d', $what, $st[2] & 07777, -d _ ? 0 : $st[7];
        } }, $root);
        return \%seen;
    };
    subtest 'TC-17: dry run over work for every strategy changes nothing' => sub {
        local $ENV{CWF_UPGRADE_RESOLVE} = 'keep';
        my ($src) = build_source(preamble_content => "> new\n");
        for my $case ('nothing present', 'links to fix') {
            my $inst = build_installed(gitignore => "node_modules/\n", claude_md => "$user$S\n> old\n$E\n",
                                       installed_manifest => $installed);
            if ($case eq 'links to fix') {
                write_file("$inst/.cwf-rules/cwf-workflow-files.md", "stale rule\n");
                make_path("$inst/.claude/rules");
                symlink('../../.cwf-rules/cwf-gone.md', "$inst/.claude/rules/cwf-gone.md") or die $!;
                symlink('elsewhere.md', "$inst/.claude/rules/cwf-workflow-files.md") or die $!;
            }
            my $before = $snapshot->($inst);
            my ($e, $o, $err) = run_helper($inst, $src, '--dry-run');
            is($e, 0, "$case: exit 0") or diag $err;
            is_deeply($snapshot->($inst), $before, "$case: every path, mode and link target unchanged");
        }
    };
}

# --- TC-RS-1: regenerate-symlinks — creates fresh symlinks ----------------
subtest 'regenerate-symlinks: creates relative symlinks' => sub {
    my ($src) = build_source();
    my $inst  = build_installed(rule_file => "rule body\n");
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    my $link = "$inst/.claude/rules/cwf-workflow-files.md";
    ok(-l $link, 'symlink created');
    is(readlink($link), '../../.cwf-rules/cwf-workflow-files.md',
       'relative target');
};

# --- TC-RS-2: regenerate-symlinks — sweeps broken symlinks ----------------
subtest 'regenerate-symlinks: removes broken cwf-* symlinks' => sub {
    my ($src) = build_source();
    my $inst  = build_installed();
    make_path("$inst/.claude/rules");
    symlink('../../.cwf-rules/cwf-removed.md', "$inst/.claude/rules/cwf-removed.md");
    my ($e, $o, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0') or diag $err;
    ok(! -e "$inst/.claude/rules/cwf-removed.md", 'broken symlink removed')
        or diag "still exists: " . `ls -la $inst/.claude/rules/`;
};

# --- TC-RS-3: regenerate-symlinks — leaves user files alone ---------------
subtest 'regenerate-symlinks: leaves non-symlink files alone' => sub {
    my ($src) = build_source();
    my $inst  = build_installed(rule_file => "x\n");
    write_file("$inst/.claude/rules/cwf-user.md", "user content\n");
    my ($e) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 0, 'exit 0');
    ok(! -l "$inst/.claude/rules/cwf-user.md", 'still a regular file');
    is(read_file("$inst/.claude/rules/cwf-user.md"), "user content\n",
       'content preserved');
};

# --- TC-PATH-TRAVERSAL: dest containing .. is rejected --------------------
subtest 'path traversal in manifest dest is rejected' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    write_file("$tmp/.cwf/templates/install/rules-inject.txt", '');
    write_file("$tmp/.cwf/templates/install/claude-md-preamble.md", "x\n");
    write_file("$tmp/.claude/rules/cwf-workflow-files.md", "y\n");
    my $manifest = {
        schema_version => 1,
        artefacts => [
            { id => 'rules-inject', kind => 'file',
              source => '.cwf/templates/install/rules-inject.txt',
              dest => '../../etc/passwd',
              sha256 => sha('') },
        ],
    };
    write_file("$tmp/.cwf/install-manifest.json",
               JSON::PP->new->canonical->encode($manifest));
    my $inst = build_installed();
    my ($e, $o, $err) = run_helper($inst, $tmp);
    is($e, 3, 'exit 3 (path validation)') or diag $err;
    like($err, qr/dest path/, 'rejection logged');
};

# --- TC-9-NO-SOURCE-MANIFEST: skip with WARN ------------------------------
subtest 'no source manifest → exit 2, WARN logged' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $inst = build_installed();
    my ($e, $o, $err) = run_helper($inst, $tmp);
    is($e, 2, 'exit 2 (bootstrap manifest missing)');
    like($err, qr/source manifest not found/, 'WARN logged');
};

# --- TC-FIXTURE-HYGIENE: no real-looking secrets in this test file --------
subtest 'no API keys / model names in test fixtures' => sub {
    open my $fh, '<', $FindBin::Bin . '/cwf-apply-artefacts.t' or die $!;
    local $/;
    my $self = <$fh>;
    close $fh;
    unlike($self, qr/sk-(ant|live)-[a-z0-9]/, 'no live API keys');
    unlike($self, qr/(claude|gpt)-[0-9]/i,    'no real model names');
};

done_testing();
