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
use CWFTest::Fixtures qw(isolate_git run_cmd tap_utf8 read_file);
use CWF::IO ();
use Cwd qw(getcwd);
use JSON::PP;
use Digest::SHA qw(sha256_hex);
tap_utf8();

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER = "$REPO/.cwf/scripts/command-helpers/cwf-apply-artefacts";

# --- Fixture helpers -------------------------------------------------------

sub write_file {
    my ($path, $content) = @_;
    my (undef, $dir) = File::Spec->splitpath($path);
    make_path($dir) if length $dir && !-d $dir;
    CWFTest::Fixtures::write_file($path, $content);
    return;
}


# sha256 over octets: text is encoded first, as the helper hashes the file's bytes.
sub sha { return sha256_hex(CWF::IO::encode_text($_[0])); }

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
    return run_cmd({}, $HELPER, $git_root, $source_root, @args);
}

# --- TC-U-HELP ----
subtest '--help prints usage and exits 0' => sub {
    my ($rc) = run_cmd({}, $HELPER, '--help');
    is($rc, 0, '--help exits 0');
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
            my @st = lstat $File::Find::name;
            # Bytes: the digest is over the file's octets, whatever they hold.
            my $what = -l _ ? 'link:' . readlink($File::Find::name)
                     : -d _ ? 'dir'
                     : 'file:' . sha256_hex(CWFTest::Fixtures::must_read_bytes($File::Find::name));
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
        or diag "still exists: " . (run_cmd({}, 'ls', '-la', "$inst/.claude/rules/"))[1];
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

# --- Task 310: the rules bundle on a fresh install --------------------------

my $R1 = 'cwf-a.md';
my $R2 = 'cwf-b.md';

# One root, as /cwf-init runs the helper (`<root> <root>`). %o:
#   rules    => { name => content } listed in the manifest (default: $R1)
#   files    => manifest `files` map override (default: sha of each rule)
#   layout   => 'installed' (.cwf-rules/ regular, .claude/rules/ links into it)
#             | 'checkout'  (.claude/rules/ regular, no .cwf-rules/)
#   no_bundle_entry => 1 to leave cwf-rules-bundle out of the manifest
#   bundle_source / gitignore_dest / schema_version => override those manifest values
sub rules_root {
    my (%o) = @_;
    my $root = tempdir(CLEANUP => 1);
    my $rules = $o{rules} // { $R1 => "rule a\n" };
    my $layout = $o{layout} // 'installed';
    write_file("$root/.cwf/templates/install/claude-md-preamble.md", "> preamble\n");
    for my $name (sort keys %$rules) {
        if ($layout eq 'installed') {
            write_file("$root/.cwf-rules/$name", $rules->{$name});
            make_path("$root/.claude/rules");
            symlink("../../.cwf-rules/$name", "$root/.claude/rules/$name") or die $!;
        } else {
            write_file("$root/.claude/rules/$name", $rules->{$name});
        }
    }
    my @art = (
        { id => 'gitignore-entries', kind => 'line-additive', dest => $o{gitignore_dest} // '.gitignore',
          lines => ['.cwf/task-stack'] },
        { id => 'claude-md-preamble', kind => 'embedded-block', container => 'CLAUDE.md',
          marker_start => '<!-- CWF-PREAMBLE-START -->', marker_end => '<!-- CWF-PREAMBLE-END -->',
          source => '.cwf/templates/install/claude-md-preamble.md', sha256 => sha("> preamble\n") },
    );
    unless ($o{no_bundle_entry}) {
        push @art, { id => 'cwf-rules-bundle', kind => 'tree',
                     source => $o{bundle_source} // '.claude/rules/',
                     dest => '.cwf-rules/',
                     files => $o{files} // { map { $_ => sha($rules->{$_}) } keys %$rules } };
    }
    write_file("$root/.cwf/install-manifest.json",
               JSON::PP->new->canonical->encode({ schema_version => $o{schema_version} // 1, artefacts => \@art }));
    return $root;
}

# A snapshot of a tree: every path under $dir with its kind and content.
sub snapshot {
    my ($dir) = @_;
    return 'absent' unless -e $dir || -l $dir;
    my %s;
    File::Find::find({ no_chdir => 1, wanted => sub {
        my $p = $File::Find::name;
        my $k = -l $p ? 'L:' . readlink($p) : -d $p ? 'D' : -f $p ? 'F:' . read_file($p) : 'O';
        $s{substr($p, length $dir)} = $k;
    } }, $dir);
    return join "\n", map { "$_=$s{$_}" } sort keys %s;
}

sub bootstrap { my ($root) = @_; return run_helper($root, $root, '--bootstrap-init') }

subtest 'TC-B1: installed layout passes, three runs, idempotent' => sub {
    my $root = rules_root(rules => { $R1 => "rule a\n", $R2 => "rule b\n" });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 0, 'run 1 exit 0') or diag $err;
    unlike($err, qr/mismatch|does not match/, 'no mismatch reported');
    for my $n ($R1, $R2) {
        ok(-f "$root/.cwf-rules/$n" && !-l "$root/.cwf-rules/$n", "$n is a regular file");
        is(sha(read_file("$root/.cwf-rules/$n")), sha($n eq $R1 ? "rule a\n" : "rule b\n"), "$n digest");
        is(readlink("$root/.claude/rules/$n"), "../../.cwf-rules/$n", "$n link");
    }
    my @paths = map { "$root/$_" } qw(.gitignore .gitattributes CLAUDE.md .cwf-rules .claude/rules .githooks);
    my @before = map { snapshot($_) } @paths;
    for my $run (2, 3) {
        my ($e2, undef, $err2) = bootstrap($root);
        is($e2, 0, "run $run exit 0") or diag $err2;
        unlike($err2, qr/bootstrap-init overwrote/, "run $run overwrote nothing");
        is_deeply([map { snapshot($_) } @paths], \@before, "run $run left every artefact byte-identical");
    }
};

subtest 'TC-B2: own checkout with matching file is accepted' => sub {
    my $root = rules_root(layout => 'checkout');
    my ($e, undef, $err) = bootstrap($root);
    is($e, 0, 'exit 0') or diag $err;
    ok(-f "$root/.claude/rules/$R1" && !-l "$root/.claude/rules/$R1", 'source still a regular file');
    is(read_file("$root/.claude/rules/$R1"), "rule a\n", 'source bytes unchanged');
    is(read_file("$root/.cwf-rules/$R1"), "rule a\n", '.cwf-rules copy holds the same bytes');
};

# Each case: [label, setup($root), path named, cause regex, options].
my $sha_re = qr/[0-9a-f]{64}/;
my @refusals = (
    [ 'a: installed layout, .cwf-rules file tampered', 'installed',
      sub { write_file("$_[0]/.cwf-rules/$R1", "tampered\n") },
      ".cwf-rules/$R1", qr/content does not match the manifest \(manifest=$sha_re, file=$sha_re\)/ ],
    [ 'b: own checkout, source tampered', 'checkout',
      sub { write_file("$_[0]/.claude/rules/$R1", "tampered\n") },
      ".claude/rules/$R1", qr/content does not match the manifest \(manifest=$sha_re, file=$sha_re\)/ ],
    [ 'c: link present, .cwf-rules file absent', 'installed',
      sub { unlink "$_[0]/.cwf-rules/$R1" or die $! },
      ".cwf-rules/$R1", qr/missing/ ],
    [ 'd: directory at the source', 'checkout',
      sub { unlink "$_[0]/.claude/rules/$R1"; mkdir "$_[0]/.claude/rules/$R1" or die $! },
      ".claude/rules/$R1", qr/not a regular file/ ],
    [ 'e: FIFO at the source', 'checkout',
      sub { require POSIX; unlink "$_[0]/.claude/rules/$R1"; POSIX::mkfifo("$_[0]/.claude/rules/$R1", 0600) or die $! },
      ".claude/rules/$R1", qr/not a regular file/ ],
    [ 'f: unreadable source', 'checkout',
      sub { chmod 0000, "$_[0]/.claude/rules/$R1" },
      ".claude/rules/$R1", qr/not readable \(.+\)/, {skip_root => 1 } ],
    [ 'g: no .claude/rules', 'checkout',
      sub { unlink "$_[0]/.claude/rules/$R1"; rmdir "$_[0]/.claude/rules" or die $! },
      '.claude/rules/', qr/missing/, {guard_form => 1 } ],
    [ 'h: .cwf-rules is a symlink', 'installed',
      sub { my $r = $_[0]; rename "$r/.cwf-rules", "$r/real-rules" or die $!; symlink 'real-rules', "$r/.cwf-rules" or die $! },
      '.cwf-rules', qr/is a symlink/, {guard_form => 1 } ],
    [ 'i: .claude/rules is a symlink', 'checkout',
      sub { my $r = $_[0]; rename "$r/.claude/rules", "$r/real-rules" or die $!; symlink '../real-rules', "$r/.claude/rules" or die $! },
      '.claude/rules', qr/is a symlink/, {guard_form => 1 } ],
    [ 'j: .claude is a symlink', 'checkout',
      sub { my $r = $_[0]; rename "$r/.claude", "$r/real-claude" or die $!; symlink 'real-claude', "$r/.claude" or die $! },
      '.claude', qr/is a symlink/, {guard_form => 1 } ],
    [ 'k: .cwf-rules file is itself a symlink', 'installed',
      sub { my $r = $_[0]; rename "$r/.cwf-rules/$R1", "$r/elsewhere.md" or die $!; symlink '../elsewhere.md', "$r/.cwf-rules/$R1" or die $! },
      ".cwf-rules/$R1", qr/is a symlink/ ],
    [ 'l: directory at the destination', 'checkout',
      sub { make_path("$_[0]/.cwf-rules/$R1") },
      ".cwf-rules/$R1", qr/destination is not a regular file/ ],
);
for my $c (@refusals) {
    my ($label, $layout, $setup, $path, $cause, $o) = @$c;
    $o //= {};
    subtest "TC-B3$label: refused" => sub {
        plan skip_all => 'root reads a mode-0000 file' if $o->{skip_root} && $> == 0;
        my $root = rules_root(layout => $layout);
        $setup->($root);
        my $before = snapshot("$root/.cwf-rules");
        local $SIG{ALRM} = sub { die "timed out\n" };
        alarm 20;
        my ($e, undef, $err) = bootstrap($root);
        alarm 0;
        is($e, 3, 'exit 3') or diag $err;
        my $prefix = $o->{guard_form} ? 'cwf-rules-bundle' : "cwf-rules-bundle/$R1";
        like($err, qr/^\[CWF\] ERROR: \Q$prefix\E: refused \Q$path\E: $cause(?:\n|\z)/m,'one refusal line naming the path and cause')
            or diag $err;
        unlike($err, qr/manifest=\S*, file=,|file=\)/, 'no empty digest');
        is(snapshot("$root/.cwf-rules"), $before, '.cwf-rules unchanged');
    };
}

subtest 'TC-B3m: a good file before a bad one: nothing written, no directory made' => sub {
    my $root = rules_root(layout => 'checkout', rules => { $R1 => "rule a\n", $R2 => "rule b\n" });
    write_file("$root/.claude/rules/$R2", "tampered\n");
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/cwf-rules-bundle\/\Q$R2\E: refused \.claude\/rules\/\Q$R2\E: content does not match/, 'names the second file');
    ok(!-e "$root/.cwf-rules", '.cwf-rules still absent');
};

subtest 'TC-B3n: a nested manifest name is refused' => sub {
    my $root = rules_root(layout => 'checkout', files => { 'sub/x.md' => sha("x\n") });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr{cwf-rules-bundle/sub/x\.md: refused \.claude/rules/sub/x\.md: not a plain file name}, 'refused by name');
    ok(!-e "$root/.cwf-rules", 'nothing written');
};

subtest 'TC-B4: separate roots, symlinked source, absent destination' => sub {
    my $src = rules_root(layout => 'installed');
    unlink "$src/.cwf-rules/$R1";            # the source link now dangles
    my $dst = tempdir(CLEANUP => 1);
    my ($e, undef, $err) = run_helper($dst, $src, '--bootstrap-init');
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/cwf-rules-bundle\/\Q$R1\E: refused \.cwf-rules\/\Q$R1\E: missing\n/, 'refused as missing');
};

subtest 'TC-B5: a refused bundle skips the link step; later rows still run' => sub {
    my $root = rules_root(layout => 'installed');
    write_file("$root/.cwf-rules/$R1", "tampered\n");
    write_file("$root/.cwf-rules/cwf-unlisted.md", "x\n");   # the link step would link it
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/claude-rules-symlinks: skipped: cwf-rules-bundle was refused/, 'link step skipped');
    ok(!-e "$root/.claude/rules/cwf-unlisted.md" && !-l "$root/.claude/rules/cwf-unlisted.md", 'no link created');
    is(readlink("$root/.claude/rules/$R1"), "../../.cwf-rules/$R1", 'existing link unchanged');
    like(read_file("$root/CLAUDE.md"), qr/CWF-PREAMBLE-START/, 'preamble still written');
};

subtest 'TC-B6: no bundle entry in the manifest: links still made' => sub {
    my $root = rules_root(layout => 'installed', no_bundle_entry => 1);
    unlink "$root/.claude/rules/$R1";
    my ($e, undef, $err) = bootstrap($root);
    is($e, 0, 'exit 0') or diag $err;
    like($err, qr/cwf-rules-bundle: not found in source manifest/, 'warned');
    is(readlink("$root/.claude/rules/$R1"), "../../.cwf-rules/$R1", 'link created');
};

subtest 'TC-B7: dry run writes nothing' => sub {
    my $root = rules_root(layout => 'checkout');
    my ($e, undef, $err) = run_helper($root, $root, '--bootstrap-init', '--dry-run');
    is($e, 0, 'exit 0') or diag $err;
    like($err, qr/would install \.cwf-rules\/\Q$R1\E/, 'logs would install');
    ok(!-e "$root/.cwf-rules", 'no .cwf-rules created');
};

subtest 'TC-B3o: control bytes in a manifest digest are not echoed' => sub {
    my $root = rules_root(layout => 'checkout', files => { $R1 => "bad\e[2J\ndigest" });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/refused \.claude\/rules\/\Q$R1\E: the manifest digest is not a sha256/, 'refused, digest not echoed');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
    unlike($err, qr/^digest/m, 'no forged line from the digest');
};

subtest 'TC-B3p: a manifest name outside printable ASCII is refused, escaped' => sub {
    my $name = "cwf-\x{9b}x\n.md";
    my $root = rules_root(layout => 'checkout', files => { $name => sha("x\n") });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/files key has unsafe path: cwf-\\x\{9b\}x/, 'refused at load, escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f\x{80}-\x{9f}]/, 'no raw C0 or C1 control reaches stderr');
    ok(!-e "$root/.cwf-rules", 'nothing written');
};

subtest 'TC-B3q: a manifest source outside printable ASCII is refused, escaped' => sub {
    my $root = rules_root(layout => 'checkout', bundle_source => ".claude/rules/\x{9b}\e[2J\n");
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/source path rejected: \.claude\/rules\/\\x\{9b\}/, 'refused at load, escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f\x{80}-\x{9f}]/, 'no raw C0 or C1 control reaches stderr');
    ok(!-e "$root/.cwf-rules", 'nothing written');
};

subtest 'TC-B3r: the load-time path check escapes a rejected files key' => sub {
    my $root = rules_root(layout => 'checkout', files => { "\e[2J/../x" => sha("x\n") });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/files key has unsafe path: \\x\{1b\}\[2J\/\.\.\/x/, 'rejected value shown escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
};

subtest 'TC-B3s: the load-time path check escapes a rejected source' => sub {
    my $root = rules_root(layout => 'checkout', bundle_source => "\e[2J/x");
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/source path rejected: \\x\{1b\}\[2J\/x/, 'rejected value shown escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
};

subtest 'TC-B3t: an unsupported schema_version is shown escaped' => sub {
    my $root = rules_root(layout => 'checkout', schema_version => "\e[2J");
    my ($e, undef, $err) = bootstrap($root);
    is($e, 1, 'exit 1') or diag $err;
    like($err, qr/source manifest schema_version=\\x\{1b\}\[2J not supported/, 'version shown escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
};

subtest 'TC-B3u: a line-additive dest outside printable ASCII is refused, escaped' => sub {
    my $root = rules_root(layout => 'checkout', gitignore_dest => ".gitignore\e[2J");
    my ($e, undef, $err) = bootstrap($root);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/dest path rejected: \.gitignore\\x\{1b\}\[2J/, 'refused at load, escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
    ok(!-e "$root/.gitignore", 'nothing written');
};

subtest 'TC-B3v: a newer installed schema_version is shown escaped' => sub {
    my $src  = rules_root(layout => 'checkout');
    my $inst = build_installed(installed_manifest => { schema_version => "2\e[2J", artefacts => [] });
    my ($e, undef, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 1, 'exit 1') or diag $err;
    like($err, qr/installed manifest schema_version=2\\x\{1b\}\[2J newer/, 'version shown escaped');
    unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, 'no raw control byte reaches stderr');
};

# Rewrite the source manifest's embedded-block entry with %set.
sub embedded_source {
    my (%set) = @_;
    my ($src, $manifest) = build_source();
    my ($blk) = grep { $_->{kind} eq 'embedded-block' } @{ $manifest->{artefacts} };
    $blk->{$_} = $set{$_} for keys %set;
    write_file("$src/.cwf/install-manifest.json",
               JSON::PP->new->pretty->canonical->encode($manifest));
    return $src;
}

subtest 'TC-B3w: an embedded-block container outside the allowlist is refused' => sub {
    my $src    = embedded_source(container => '../escape.md');
    my $parent = tempdir(CLEANUP => 1);
    my $inst   = "$parent/repo";
    make_path($inst);
    my ($e, undef, $err) = run_helper($inst, $src, '--bootstrap-init');
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/container path rejected: \.\.\/escape\.md/, 'refused at load');
    ok(!-e "$parent/escape.md", 'nothing written outside the repo');
};

subtest 'TC-B3x: a container or marker outside printable ASCII is refused, escaped' => sub {
    for my $case ([container => "CLAUDE.md\e[2J"], [marker_start => "<!-- S\e[2J -->"],
                  [marker_end => "<!-- E\e[2J -->"]) {
        my ($f, $v) = @$case;
        my $inst = build_installed();
        my ($e, undef, $err) = run_helper($inst, embedded_source($f => $v), '--bootstrap-init');
        is($e, 3, "$f: exit 3") or diag $err;
        like($err, qr/\Q$f\E.*\\x\{1b\}\[2J/, "$f: shown escaped");
        unlike($err, qr/[\x00-\x08\x0b-\x1f\x7f]/, "$f: no raw control byte reaches stderr");
        ok(!-e "$inst/CLAUDE.md", "$f: nothing written");
    }
};

subtest 'TC-B8: an empty listed rule is installed, not taken for an absent one' => sub {
    my $root = rules_root(layout => 'checkout', rules => { $R1 => '' });
    my ($e, undef, $err) = bootstrap($root);
    is($e, 0, 'exit 0') or diag $err;
    ok(-f "$root/.cwf-rules/$R1", 'the empty file was written');
};

subtest 'TC-U5: an existing empty file matching its baseline updates silently' => sub {
    my ($src, $inst) = update_pair(on_disk => '', baseline => '');
    delete local $ENV{CWF_UPGRADE_RESOLVE};
    my ($e, undef, $err) = run_helper($inst, $src);
    is($e, 0, 'exit 0, no conflict') or diag $err;
    is(read_file("$inst/.cwf-rules/$R1"), "new\n", 'source bytes installed');
};

# --- Update path ---
# A clone source (own-checkout shape) and an installed root at an older version.
sub update_pair {
    my (%o) = @_;
    my $src = rules_root(layout => 'checkout', rules => $o{rules} // { $R1 => "new\n" });
    my $inst = tempdir(CLEANUP => 1);
    write_file("$inst/.cwf-rules/$R1", $o{on_disk} // "old\n");
    my $im = { schema_version => 1, artefacts => [
        { id => 'cwf-rules-bundle', kind => 'tree', source => '.claude/rules/', dest => '.cwf-rules/',
          files => { $R1 => sha($o{baseline} // "old\n") } } ] };
    write_file("$inst/.cwf/install-manifest.json", JSON::PP->new->canonical->encode($im));
    return ($src, $inst);
}

subtest 'TC-U1: a file missing from the clone is skipped, its destination untouched' => sub {
    my ($src, $inst) = update_pair(rules => { $R1 => "new\n", $R2 => "b\n" });
    unlink "$src/.claude/rules/$R2" or die $!;
    make_path("$inst/.cwf-rules/$R2");
    my ($e, undef, $err) = run_helper($inst, $src);
    is($e, 0, 'exit 0') or diag $err;
    like($err, qr/\Q$R2\E: source file missing.*skipping/, 'warned and skipped');
    ok(-d "$inst/.cwf-rules/$R2", 'the directory there was not refused or touched');
};

for my $mode (qw(keep new)) {
    subtest "TC-U" . ($mode eq 'keep' ? 2 : 3) . ": CWF_UPGRADE_RESOLVE=$mode on a conflict" => sub {
        my ($src, $inst) = update_pair(on_disk => "user edit\n");
        local $ENV{CWF_UPGRADE_RESOLVE} = $mode;
        my ($e, undef, $err) = run_helper($inst, $src);
        is($e, 0, 'exit 0') or diag $err;
        is(read_file("$inst/.cwf-rules/$R1"), $mode eq 'keep' ? "user edit\n" : "new\n",
           $mode eq 'keep' ? 'on-disk kept' : 'source bytes installed');
    };
}

subtest 'TC-U4: a symlinked .claude/rules is refused on update too' => sub {
    my ($src, $inst) = update_pair();
    make_path("$inst/real-rules");
    make_path("$inst/.claude");
    symlink '../real-rules', "$inst/.claude/rules" or die $!;
    my ($e, undef, $err) = run_helper($inst, $src);
    is($e, 3, 'exit 3') or diag $err;
    like($err, qr/cwf-rules-bundle: refused \.claude\/rules: is a symlink/, 'bundle refused');
    like($err, qr/claude-rules-symlinks: skipped: cwf-rules-bundle was refused/, 'link step skipped after it');
};

# --- TC-FIXTURE-HYGIENE: no real-looking secrets in this test file --------
subtest 'no API keys / model names in test fixtures' => sub {
    my $self = CWFTest::Fixtures::must_read_text($FindBin::Bin . '/cwf-apply-artefacts.t');
    unlike($self, qr/sk-(ant|live)-[a-z0-9]/, 'no live API keys');
    unlike($self, qr/(claude|gpt)-[0-9]/i,    'no real model names');
};

done_testing();
