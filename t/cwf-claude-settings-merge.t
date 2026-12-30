#!/usr/bin/env perl
#
# cwf-claude-settings-merge.t — Unit tests for the helper that merges Bash
# allowlist + Stop hook entries into .claude/settings.json from the integrity
# manifest.
#
# Each test builds a tempdir with a synthetic .cwf/security/script-hashes.json
# (and stub files on disk so the existence check passes), optionally drops a
# starting .claude/settings.json, then runs the helper with cwd = tempdir.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file write_file_bytes must_read_bytes must_read_json
                         tap_utf8 isolate_git git_must);
use File::Spec;
use File::Path qw(make_path);
use CWF::Privacy ();
use File::Temp qw(tempdir);
use Cwd qw(getcwd);
use JSON::PP;
tap_utf8();

my $REPO    = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER  = "$REPO/.cwf/scripts/command-helpers/cwf-claude-settings-merge";
# Written by every merge, in this order.
my @FILE_DENIES = (@CWF::Privacy::TRUST_FILE_DENIES, @CWF::Privacy::TRANSCRIPT_DENIES,
                   @CWF::Privacy::OWNER_SCRIPT_DENIES, CWF::Privacy::run_record_denies());

# Build a tempdir with a synthetic manifest. $manifest is a hashref shaped like
# { scripts => { name => { path => '.cwf/scripts/...', sha256 => '...',
# permissions => '0500' }, ... } }. Stub files are created on disk for every
# manifest path that lives under .cwf/scripts/, unless the test opts out.
sub build_fixture {
    my (%opts) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    my $manifest = $opts{manifest} || {};
    my $skip_disk = $opts{skip_disk_for} || {};

    my %payload = (
        last_updated => '2026-05-05',
        version      => '2.1',
        scripts      => $manifest,
    );
    write_file("$tmp/.cwf/security/script-hashes.json",
               JSON::PP->new->pretty->canonical->encode(\%payload));

    for my $name (keys %$manifest) {
        next if $skip_disk->{$name};
        my $rel = $manifest->{$name}{path};
        next unless defined $rel && $rel =~ m{^\.cwf/scripts/};
        write_file("$tmp/$rel", "#!/bin/sh\n");
    }
    return $tmp;
}

# Bytes: the checks that use this are about the file left byte-identical.
sub settings_bytes { return must_read_bytes("$_[0]/.claude/settings.json") }

sub write_settings {
    my ($tmp, $obj) = @_;
    make_path("$tmp/.claude");
    CWFTest::Fixtures::write_file("$tmp/.claude/settings.json", JSON::PP->new->pretty->canonical->encode($obj));
}

sub read_settings {
    my ($tmp) = @_;
    my $path = "$tmp/.claude/settings.json";
    return undef unless -e $path;
    return CWFTest::Fixtures::must_read_json($path);
}

# Run the helper with cwd = $tmp. Returns ($exit, $stdout, $stderr).
sub run_helper {
    my ($tmp, @args) = @_;
    return run_cmd({ chdir => $tmp }, $HELPER, @args);
}

sub mk_entry {
    my ($path) = @_;
    return {
        path => $path,
        sha256 => 'a' x 64,
        permissions => '0500',
    };
}

# Standard "one of each" manifest.
sub standard_manifest {
    return {
        'cwf-manage' => mk_entry('.cwf/scripts/cwf-manage'),
        'a-helper'   => mk_entry('.cwf/scripts/command-helpers/a-helper'),
        'a-helper.d/sub' =>
            mk_entry('.cwf/scripts/command-helpers/a-helper.d/sub'),
        'a-hook' => mk_entry('.cwf/scripts/hooks/a-hook'),
    };
}

# ----- TC-U1: empty input — full population --------------------------------
subtest 'TC-U1: empty .claude/settings.json — full population' => sub {
    plan tests => 9;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit, $out, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    # 2 hook entries: the manifest Stop hook + the always-on rules-inject
    # UserPromptSubmit hook (Task 195).
    # 3 manifest-derived allow entries + 5 Task-227 read-only corpus entries.
    like($out, qr/added 8 allowlist entries, 2 hook entries/,
         'summary reports 8 allow (3 manifest + 5 corpus) + 2 hooks');
    my $s = read_settings($tmp);
    ok($s, 'settings.json was created');
    my %allow = map { $_ => 1 } @{ $s->{permissions}{allow} };
    ok($allow{'Bash(.cwf/scripts/cwf-manage:*)'},
       'cwf-manage as :*');
    ok($allow{'Bash(.cwf/scripts/command-helpers/a-helper:*)'},
       'top-level helper as :*');
    ok(!$allow{'Bash(.cwf/scripts/command-helpers/a-helper.d/sub:*)'},
       '.d/ subcommand NOT in allow');
    ok($allow{'Bash(.cwf/scripts/hooks/a-hook)'},
       'hook as exact (no :*)');
    my $hooks = $s->{hooks}{Stop}[0]{hooks};
    is_deeply($hooks, [{ type => 'command',
                         command => '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/a-hook',
                         timeout => 5 }],
              'Stop[0].hooks contains the one hook (CLAUDE_PROJECT_DIR-prefixed)');
    is_deeply($s->{hooks}{UserPromptSubmit},
              [{ hooks => [{ type => 'command',
                             command => 'cat "${CLAUDE_PROJECT_DIR}/.cwf/rules-inject.txt" 2>/dev/null || true' }] }],
              'UserPromptSubmit holds the rules-inject hook (group-wrapper shape)');
};

# ----- Task 294: non-ASCII in settings.json survives the merge --------------
# The file is decoded without ->utf8, so its raw octets arrive as Latin-1
# characters while a \u escape above U+00FF arrives as a wide one. Both must be
# written back exactly, and neither may trip atomic_write_text's bytes check.
subtest 'TC-U1b: raw UTF-8 and a wide \u escape both round-trip' => sub {
    my $tmp = build_fixture(manifest => standard_manifest());
    # Bytes: raw UTF-8 octets in the file are the subject.
    write_file_bytes("$tmp/.claude/settings.json", qq({"note":"caf\xc3\xa9","dash":"\\u2014"}\n));
    my ($exit, undef, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0') or diag $err;
    unlike($err, qr/Wide character|not bytes/, 'no encoding complaint');
    my $s = must_read_json("$tmp/.claude/settings.json");
    is($s->{note}, "caf\x{e9}", 'the raw UTF-8 value is unchanged');
    is($s->{dash}, "\x{2014}", 'the escaped value is unchanged');
};

# ----- TC-U2: pre-populated allowlist — additive, dedup, idempotent ---------
subtest 'TC-U2: pre-populated allowlist preserved + dedup + idempotent' => sub {
    plan tests => 5;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, {
        permissions => {
            allow => [
                'Bash(git status:*)',
                'Bash(.cwf/scripts/cwf-manage:*)',
            ],
        },
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my @allow = @{ $s->{permissions}{allow} };
    is($allow[0], 'Bash(git status:*)', 'existing entry preserved at index 0');
    is($allow[1], 'Bash(.cwf/scripts/cwf-manage:*)',
       'existing CWF entry preserved at index 1 (no dup)');
    my $count = grep { $_ eq 'Bash(.cwf/scripts/cwf-manage:*)' } @allow;
    is($count, 1, 'cwf-manage appears exactly once');

    # Idempotency: re-run, byte-identical output
    my $first = settings_bytes($tmp);
    my ($e2) = run_helper($tmp);
    my $second = settings_bytes($tmp);
    is($first, $second, 'second run produces byte-identical file');
};

# ----- TC-U3: pre-existing RELATIVE CWF hook is re-linked; user hook preserved
# (Task 204) A bare-relative CWF hook command already in settings.json is pruned
# (its now-empty matcher group dropped) and re-emitted in the prefixed form, while
# a non-CWF user hook in the same event is left untouched. This supersedes the
# old "two matcher objects, no-dup append" expectation: the relative CWF entry is
# no longer kept verbatim — it is migrated.
subtest 'TC-U3: relative CWF hook re-linked to ${CLAUDE_PROJECT_DIR}; user hook kept' => sub {
    plan tests => 4;
    my $manifest = {
        'stop-stale' => mk_entry('.cwf/scripts/hooks/stop-stale'),
        'stop-warn'  => mk_entry('.cwf/scripts/hooks/stop-warn'),
    };
    my $tmp = build_fixture(manifest => $manifest);
    write_settings($tmp, {
        hooks => {
            Stop => [
                { hooks => [ { type => 'command',
                               command => 'user-lint',
                               timeout => 10 } ] },
                { hooks => [ { type => 'command',
                               command => '.cwf/scripts/hooks/stop-stale',
                               timeout => 5 } ] },
            ],
        },
    });
    my ($exit, $out) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    like($out, qr/re-linked 1 stale relative CWF hook command /,
         'surfaced the single re-linked relative CWF hook');
    my $s = read_settings($tmp);
    my $stop = $s->{hooks}{Stop};
    is(scalar(@$stop), 1, 'emptied relative-hook group dropped → 1 group remains');
    my @cmds0 = map { $_->{command} } @{ $stop->[0]{hooks} };
    is_deeply(\@cmds0,
              ['user-lint',
               '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/stop-stale',
               '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/stop-warn'],
              'user hook preserved; stop-stale re-linked + stop-warn added, both prefixed');
};

# ----- TC-U4: --dry-run does not write -------------------------------------
subtest 'TC-U4: --dry-run prints, does not write' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit, $out, $err) = run_helper($tmp, '--dry-run');
    is($exit, 0, 'exit 0');
    ok(!-e "$tmp/.claude/settings.json", 'settings.json not created');
    like($out, qr/"permissions"/, 'stdout contains rendered JSON');
    like($out, qr/would add 8 allowlist entries, 2 hook entries \(dry-run\)/,
         'dry-run summary present (3 manifest + 5 corpus allow; incl. rules-inject hook)');
};

# ----- TC-U5(a): manifest path traversal ------------------------------------
subtest 'TC-U5a: refuse manifest path with ..' => sub {
    plan tests => 3;
    my $manifest = {
        'evil' => { path => '.cwf/scripts/../../../etc/passwd',
                    sha256 => 'b' x 64, permissions => '0500' },
    };
    my $tmp = build_fixture(manifest => $manifest, skip_disk_for => { evil => 1 });
    my ($exit, $out, $err) = run_helper($tmp);
    isnt($exit, 0, 'non-zero exit');
    like($err, qr{\Q[CWF] ERROR: refusing manifest path:\E .*\Q..\E},
         'rejects path with ..');
    ok(!-e "$tmp/.claude/settings.json", 'no file written');
};

# ----- TC-U5(b): settings.json is a symlink ---------------------------------
subtest 'TC-U5b: refuse settings.json symlink' => sub {
    plan tests => 5;
    my $tmp = build_fixture(manifest => standard_manifest());
    make_path("$tmp/.claude");
    write_file("$tmp/elsewhere.json", "{}\n");
    symlink("$tmp/elsewhere.json", "$tmp/.claude/settings.json")
        or do { plan skip_all => 'symlink not supported'; return };
    my ($exit, $out, $err) = run_helper($tmp);
    isnt($exit, 0, 'non-zero exit');
    # Task 292: the writability preflight now refuses it first, by name.
    like($err, qr{\Q'.claude/settings.json' (is a symlink)\E},
         'error names the symlinked settings.json');
    ok(-l "$tmp/.claude/settings.json", 'symlink unchanged');
    # --dry-run skips the preflight; read_settings is its only guard there.
    my ($dexit, undef, $derr) = run_helper($tmp, '--dry-run');
    isnt($dexit, 0, '--dry-run: non-zero exit');
    like($derr, qr{\Q.claude/settings.json must be a regular file (found symlink)\E},
         '--dry-run: read_settings refuses the symlink');
};

# ----- TC-U5e (Task 292): settings.json read-only to this process -----------
subtest 'TC-U5e: refuse a read-only settings.json before any change' => sub {
    plan skip_all => 'mode bits do not bind root' if $> == 0;
    plan tests => 6;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, {});
    chmod 0400, "$tmp/.claude/settings.json" or die $!;
    my $before = settings_bytes($tmp);
    my ($exit, $out, $err) = run_helper($tmp);
    isnt($exit, 0, 'non-zero exit');
    like($err, qr/sandbox/, 'names the sandbox as a cause');
    like($err, qr/outside Claude Code/, 'names the remedy');
    unlike($err, qr/disable|dangerouslyDisableSandbox|allow/i, 'no bypass advice');
    my $after = settings_bytes($tmp);
    is($after, $before, 'settings.json byte-identical');
    opendir(my $dh, "$tmp/.claude") or die $!;
    is_deeply([grep { /^\.settings\.json\./ } readdir $dh], [], 'no temp file left in .claude/');
    closedir $dh;
};

# ----- TC-U5(c): .claude/ is a symlink --------------------------------------
subtest 'TC-U5c: refuse .claude/ symlink' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    make_path("$tmp/elsewhere");
    symlink("$tmp/elsewhere", "$tmp/.claude")
        or do { plan skip_all => 'symlink not supported'; return };
    my ($exit, $out, $err) = run_helper($tmp);
    isnt($exit, 0, 'non-zero exit');
    like($err, qr{\Q'.claude' (is a symlink)\E},
         'error names the symlinked .claude');
    ok(!-e "$tmp/elsewhere/settings.json", 'no file written into target');
};

# ----- TC-U5(d): malformed JSON in settings.json ----------------------------
subtest 'TC-U5d: refuse malformed settings.json' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_file("$tmp/.claude/settings.json", "{ this is not valid json");
    my ($exit, $out, $err) = run_helper($tmp);
    isnt($exit, 0, 'non-zero exit');
    like($err, qr{\Q[CWF] ERROR: cannot parse .claude/settings.json\E},
         'parse-error message');
    my $blob = settings_bytes($tmp);
    is($blob, "{ this is not valid json", 'original file untouched');
};

# ----- TC-U6: missing-on-disk manifest entry warns and skips ----------------
subtest 'TC-U6: manifest entry references missing file — warn-and-skip' => sub {
    plan tests => 4;
    my $manifest = standard_manifest();
    $manifest->{'missing'} = mk_entry('.cwf/scripts/command-helpers/missing-helper');
    my $tmp = build_fixture(
        manifest      => $manifest,
        skip_disk_for => { missing => 1 },
    );
    my ($exit, $out, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0 (warn-and-skip is non-fatal)');
    like($err,
         qr{\Q[CWF] WARN: manifest entry .cwf/scripts/command-helpers/missing-helper not found on disk; skipping\E},
         'WARN line emitted');
    my $s = read_settings($tmp);
    my %allow = map { $_ => 1 } @{ $s->{permissions}{allow} };
    ok(!$allow{'Bash(.cwf/scripts/command-helpers/missing-helper:*)'},
       'missing helper not in allowlist');
    ok($allow{'Bash(.cwf/scripts/command-helpers/a-helper:*)'},
       'present helper still in allowlist');
};

# ----- env.PERL5OPT is read only (Task 303.1.3) -----------------------------
# CwF no longer sets PERL5OPT. The helper never adds or changes it; it is silent
# when the key is absent or exactly the value CwF used to set, and asks for a
# review of any other value, which may load code into every Perl run.

subtest 'TC-U7: no env object — none is created, nothing is said' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit, $out, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok(!exists $s->{env}, 'no env object created');
    unlike($err, qr/PERL5OPT/, 'no warning');
    unlike($out, qr/env key/, 'the summary counts no env change');
};

subtest 'TC-U8: env without PERL5OPT, or exactly -CDSLA — unchanged and silent' => sub {
    plan tests => 6;
    for my $env ({ FOO => 'bar' }, { PERL5OPT => '-CDSLA' }) {
        my $tmp = build_fixture(manifest => standard_manifest());
        write_settings($tmp, { env => $env });
        my ($exit, $out, $err) = run_helper($tmp);
        my $label = join ',', sort keys %$env;
        is($exit, 0, "exit 0 ($label)");
        is_deeply(read_settings($tmp)->{env}, $env, "env exactly as it was ($label)");
        unlike($err, qr/PERL5OPT/, "no warning ($label)");
    }
};

subtest 'TC-U9: any other value — kept, and one review warning' => sub {
    plan tests => 9;
    for my $v ('-CDSL', '-MFoo', "-C\x1b[2J") {
        my $tmp = build_fixture(manifest => standard_manifest());
        write_settings($tmp, { env => { PERL5OPT => $v } });
        my ($exit, $out, $err) = run_helper($tmp);
        (my $label = $v) =~ s/\x1b/ESC/;
        is($exit, 0, "exit 0 ($label)");
        is(read_settings($tmp)->{env}{PERL5OPT}, $v, "value kept ($label)");
        my @w = $err =~ /^(\[CWF\] WARN: \.claude\/settings\.json env\.PERL5OPT .*)$/mg;
        is(scalar @w, 1, "one review warning ($label)");
    }
};

subtest 'TC-U9b: a control character is shown escaped' => sub {
    plan tests => 2;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { env => { PERL5OPT => "-C\x1b[2J" } });
    my (undef, undef, $err) = run_helper($tmp);
    like($err, qr/env\.PERL5OPT is "-C\\x\{1b\}\[2J"/, 'shown in display() form');
    unlike($err, qr/\x1b/, 'the raw byte never reaches the terminal');
};

subtest 'TC-U10: env present but not an object — warn, untouched' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { env => 'not-an-object' });
    my ($exit, $out, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    is(read_settings($tmp)->{env}, 'not-an-object', 'env left untouched');
    like($err, qr{\Q[CWF] WARN: .claude/settings.json 'env' is present but not an object\E},
         'non-object env warning emitted');
};

subtest 'TC-U11: env.PERL5OPT not a string — warn, untouched' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { env => { PERL5OPT => ['x'] } });
    my ($exit, $out, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    is_deeply(read_settings($tmp)->{env}{PERL5OPT}, ['x'], 'non-scalar value left untouched');
    like($err, qr{\Q[CWF] WARN: .claude/settings.json env.PERL5OPT is not a string\E},
         'non-string warning emitted');
};

subtest 'TC-U13: --dry-run warns and writes nothing' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { env => { PERL5OPT => '-CDSL' } });
    my ($exit, $out, $err) = run_helper($tmp, '--dry-run');
    is($exit, 0, 'exit 0');
    like($err, qr{\Q[CWF] WARN: .claude/settings.json env.PERL5OPT is "-CDSL"\E},
         'review warning fires under --dry-run');
    is(read_settings($tmp)->{env}{PERL5OPT}, '-CDSL', 'on-disk value unchanged by dry-run');
};

# Overwrite a stub file (created by build_fixture) with explicit content —
# used to give a hook stub its registration directives.
sub overwrite_file {
    my ($tmp, $rel, $content) = @_;
    my $abs = "$tmp/$rel";
    CWFTest::Fixtures::write_file($abs, $content);
}

# ----- TC-M1: matcher-less Stop group carries no `matcher` key --------------
subtest 'TC-M1: directive-less hook → matcher-less Stop group (no matcher key)' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my $stop = $s->{hooks}{Stop};
    is(scalar(@$stop), 1, 'one Stop group');
    ok(!exists $stop->[0]{matcher}, 'Stop group has no matcher key');
    ok(!exists $s->{hooks}{SubagentStop},
       'no SubagentStop event for a directive-less hook');
};

# ----- TC-M2: SubagentStop + matcher directives → matchered group -----------
subtest 'TC-M2: directives register under hooks.SubagentStop as {matcher,hooks}' => sub {
    plan tests => 5;
    my $manifest = {
        'sa-guard' => mk_entry('.cwf/scripts/hooks/sa-guard'),
    };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/sa-guard',
        "#!/usr/bin/env perl\n"
      . "# cwf-hook-event: SubagentStop\n"
      . "# cwf-hook-matcher: cwf-security-reviewer-changeset\n");
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my $sas = $s->{hooks}{SubagentStop};
    is(scalar(@$sas), 1, 'one SubagentStop group');
    is($sas->[0]{matcher}, 'cwf-security-reviewer-changeset', 'matcher set from directive');
    is_deeply($sas->[0]{hooks},
              [{ type => 'command',
                 command => '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/sa-guard',
                 timeout => 5 }],
              'hook entry under the matcher group (prefixed)');
    ok(!exists $s->{hooks}{Stop} || !grep({
            grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/sa-guard' } @{ $_->{hooks} || [] }
        } @{ $s->{hooks}{Stop} }),
       'SubagentStop hook not duplicated under Stop');
};

# ----- TC-M3: idempotency across events -------------------------------------
subtest 'TC-M3: re-run adds nothing; one group per event' => sub {
    plan tests => 3;
    my $manifest = {
        'a-hook'   => mk_entry('.cwf/scripts/hooks/a-hook'),
        'sa-guard' => mk_entry('.cwf/scripts/hooks/sa-guard'),
    };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/sa-guard',
        "#!/usr/bin/env perl\n# cwf-hook-event: SubagentStop\n"
      . "# cwf-hook-matcher: cwf-security-reviewer-changeset\n");
    my ($e1) = run_helper($tmp);
    my $first = settings_bytes($tmp);
    my ($e2) = run_helper($tmp);
    my $second = settings_bytes($tmp);
    is($e2, 0, 'second run exit 0');
    is($first, $second, 'second run byte-identical (idempotent)');
    my $s = read_settings($tmp);
    is(scalar(@{ $s->{hooks}{SubagentStop} }), 1, 'still one SubagentStop group');
};

# ----- TC-M4: bogus directive values fall back to defaults ------------------
subtest 'TC-M4: invalid event/matcher directives → Stop / no matcher' => sub {
    plan tests => 4;
    my $manifest = { 'sneaky' => mk_entry('.cwf/scripts/hooks/sneaky') };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/sneaky',
        "#!/usr/bin/env perl\n"
      . "# cwf-hook-event: PreToolUse;rm\n"          # not in {Stop,SubagentStop}
      . "# cwf-hook-matcher: ../../evil path\n");    # fails [A-Za-z0-9_-]+
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok(!exists $s->{hooks}{'PreToolUse;rm'}, 'attacker event key not created');
    my $stop = $s->{hooks}{Stop};
    my @cmds = map { @{ $_->{hooks} } } @$stop;
    ok((grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/sneaky' } @cmds),
       'hook fell back to Stop event');
    ok(!exists $stop->[0]{matcher}, 'no matcher applied from invalid directive');
};

# ----- TC-M4b: an unsupported event falls back LOUDLY (Task 273) -------------
# The fallback itself is TC-M4's subject; this pins the warning. A hook whose
# event is not in the allowlist registers under Stop with its own matcher, so it
# never fires — and before this warning existed, nothing said so at registration,
# at validate, or at run time. Separate from TC-M4 because a silent fallback and
# a warned one are indistinguishable by the settings file alone.
subtest 'TC-M4b: unsupported cwf-hook-event warns, never silently downgrades' => sub {
    plan tests => 3;
    my $manifest = { 'futuristic' => mk_entry('.cwf/scripts/hooks/futuristic') };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/futuristic',
        "#!/usr/bin/env perl\n"
      . "# cwf-hook-event: Notification\n");    # plausible, and not in the set
    my ($exit, undef, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0 — the fallback is not fatal');
    like($err, qr/unsupported cwf-hook-event 'Notification'/,
         'the unsupported event is named on stderr');
    like($err, qr/falling back to 'Stop'/,
         'the warning states what it fell back to');
};

# ----- TC-M1 (Task 283.2): SessionStart is a registerable event --------------
# TC-M4b used SessionStart as its unsupported example until this task added it.
subtest 'TC-M1: SessionStart directive registers under hooks.SessionStart' => sub {
    plan tests => 4;
    my $manifest = { 'ss-check' => mk_entry('.cwf/scripts/hooks/ss-check') };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/ss-check',
        "#!/usr/bin/env perl\n# cwf-hook-event: SessionStart\n");
    my ($exit, undef, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    unlike($err, qr/unsupported cwf-hook-event/, 'no fallback warning');
    my $ss = $tmp && read_settings($tmp)->{hooks}{SessionStart};
    is(scalar(@{ $ss || [] }), 1, 'one SessionStart group');
    ok(!exists $ss->[0]{matcher}, 'no matcher: every source runs it');
};

# ----- TC-M7: SubagentStart is a registerable event (Task 273) --------------
# Red before the allowlist was widened: 'SubagentStart' failed the event regex,
# left $event at its 'Stop' default, and the ledger hook registered under Stop
# with a reviewer matcher — where it would never fire and emit no error.
subtest 'TC-M7: SubagentStart directive registers under hooks.SubagentStart' => sub {
    plan tests => 4;
    my $manifest = { 'sa-ledger' => mk_entry('.cwf/scripts/hooks/sa-ledger') };
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/sa-ledger',
        "#!/usr/bin/env perl\n"
      . "# cwf-hook-event: SubagentStart\n"
      . "# cwf-hook-matcher: cwf-security-reviewer-changeset\n");
    my ($exit, undef, $err) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    unlike($err, qr/unsupported cwf-hook-event/, 'no fallback warning');
    my $sas = $tmp && read_settings($tmp)->{hooks}{SubagentStart};
    is(scalar(@{ $sas || [] }), 1, 'one SubagentStart group');
    is($sas->[0]{matcher}, 'cwf-security-reviewer-changeset',
       'matcher carried onto the SubagentStart group');
};

# ----- TC-M5: directive read refuses a symlinked hook path ------------------
subtest 'TC-M5: symlinked hook path → directives not read (default Stop)' => sub {
    plan tests => 3;
    my $manifest = { 'linky' => mk_entry('.cwf/scripts/hooks/linky') };
    my $tmp = build_fixture(manifest => $manifest);
    # Target holds SubagentStop directives; if the guard fails and follows the
    # symlink, the hook would wrongly land under SubagentStop.
    write_file("$tmp/real-hook", "#!/usr/bin/env perl\n# cwf-hook-event: SubagentStop\n"
                               . "# cwf-hook-matcher: cwf-security-reviewer-changeset\n");
    unlink "$tmp/.cwf/scripts/hooks/linky";
    symlink("$tmp/real-hook", "$tmp/.cwf/scripts/hooks/linky")
        or do { plan skip_all => 'symlink not supported'; return };
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok(!exists $s->{hooks}{SubagentStop},
       'symlinked directives ignored — no SubagentStop group');
    my @cmds = map { @{ $_->{hooks} } } @{ $s->{hooks}{Stop} };
    ok((grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/linky' } @cmds),
       'hook registered under default Stop event');
};

# ----- TC-M6: directives are read from the whole leading comment block -------
# (Task 180) The real CWF hooks place their registration directives at ~line 18,
# inside a long header comment. The directive scan must cover the leading
# comment block (stop at the first non-comment line), not a too-small fixed
# window — otherwise a hook's directives are silently missed and it falls back
# to Stop/no-matcher (the latent miss this rewrite fixes for the R3 + R1 hooks).
subtest 'TC-M6: directives deep in the header block are still read' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => { 'deep' => mk_entry('.cwf/scripts/hooks/deep') });
    # A realistic header: shebang + 16 comment lines, THEN the directives, THEN
    # the first code line. Directives sit at lines 18-19, past the old 15 cap.
    my $hdr = "#!/usr/bin/env perl\n" . ("# filler\n" x 16)
            . "# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Edit|Write\n"
            . "use strict;\n# cwf-hook-event: Stop\n";   # post-code line ignored
    overwrite_file($tmp, '.cwf/scripts/hooks/deep', $hdr);
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok($s->{hooks}{PreToolUse}, 'PreToolUse event read from line ~18');
    is($s->{hooks}{PreToolUse}[0]{matcher}, 'Edit|Write',
       'matcher read from the header block (post-code directive ignored)');
};

#=============================================================================
# Task 179 — CWF-managed sandboxing
#=============================================================================

# Write implementation-guide/cwf-project.json into the fixture. $sandbox is a
# hashref for the `sandbox` block, or undef to omit the block entirely.
sub write_config {
    my ($tmp, $sandbox) = @_;
    make_path("$tmp/implementation-guide");
    my %cfg = (
        'supported-task-types' => [qw(feature bugfix hotfix chore discovery)],
    );
    $cfg{sandbox} = $sandbox if defined $sandbox;
    CWFTest::Fixtures::write_file("$tmp/implementation-guide/cwf-project.json", JSON::PP->new->pretty->canonical->encode(\%cfg));
}

sub deny_set { return { map { $_ => 1 } @{ $_[0]{permissions}{deny} || [] } } }

# ----- TC-1: sandbox OFF — no sandbox surface, no regression ----------------
subtest 'TC-1: OFF (no config / block absent) adds zero sandbox surface' => sub {
    plan tests => 8;
    # (a) config file absent entirely
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($e1) = run_helper($tmp);
    is($e1, 0, '(a) exit 0');
    my $s = read_settings($tmp);
    ok(!exists $s->{sandbox}, '(a) no sandbox key');
    # The privacy trust-file denies are written whatever the sandbox (Task 317):
    # the file tools are not sandboxed.
    is_deeply($s->{permissions}{deny}, [@FILE_DENIES],
              '(a) only the trust-file denies');
    ok($s->{permissions}{allow} && @{ $s->{permissions}{allow} }, '(a) allow still populated');

    # (b) config present, sandbox block absent
    my $tmp2 = build_fixture(manifest => standard_manifest());
    write_config($tmp2, undef);
    my ($e2) = run_helper($tmp2);
    is($e2, 0, '(b) exit 0');
    my $s2 = read_settings($tmp2);
    ok(!exists $s2->{sandbox}, '(b) no sandbox key');
    is_deeply($s2->{permissions}{deny}, [@FILE_DENIES],
              '(b) only the trust-file denies');
    ok(!exists $s2->{env}, '(b) no env object added');
};

# ----- TC-2: absent vs malformed -------------------------------------------
subtest 'TC-2: malformed sandbox config surfaces (never silent-OFF)' => sub {
    plan tests => 6;
    # unparseable JSON
    my $tmp = build_fixture(manifest => standard_manifest());
    write_file("$tmp/implementation-guide/cwf-project.json", "{ not valid");
    my ($e1, $o1, $err1) = run_helper($tmp);
    isnt($e1, 0, 'unparseable JSON → non-zero exit');
    like($err1, qr/\Q[CWF] ERROR:\E/, 'unparseable surfaces [CWF] ERROR');

    # wrong-typed switch
    my $tmp2 = build_fixture(manifest => standard_manifest());
    write_config($tmp2, { enabled => 'yes' });
    my ($e2, $o2, $err2) = run_helper($tmp2);
    isnt($e2, 0, 'non-bool enabled → non-zero exit');
    like($err2, qr/\Qsandbox.enabled must be a boolean\E/, 'names the bad field');

    # non-array deny-list
    my $tmp3 = build_fixture(manifest => standard_manifest());
    write_config($tmp3, { enabled => JSON::PP::true, 'credential-deny-list' => '~/.ssh' });
    my ($e3, $o3, $err3) = run_helper($tmp3);
    isnt($e3, 0, 'non-array deny-list → non-zero exit');
    like($err3, qr/\Qcredential-deny-list must be an array\E/, 'names the bad field');
};

# ----- TC-4/TC-5: paired rules + exact form ---------------------------------
subtest 'TC-4/5: ON emits paired denyRead + Read(...) in the doc-specified form' => sub {
    plan tests => 7;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_config($tmp, {
        enabled                => JSON::PP::true,
        'credential-deny-list' => ['~/.ssh', '~/.aws'],
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok($s->{sandbox}{enabled}, 'sandbox.enabled true');
    is_deeply($s->{sandbox}{filesystem}{denyRead}, ['~/.ssh', '~/.aws'],
              'denyRead == the list (~ form, expands to $HOME per Task 178)');
    my $deny = deny_set($s);
    # Exact string-form (Perl cannot exercise Claude Code's runtime matcher).
    ok($deny->{'Read(~/.ssh)'},    'Read(~/.ssh) present');
    ok($deny->{'Read(~/.ssh/**)'}, 'Read(~/.ssh/**) present');
    ok($deny->{'Read(~/.aws)'},    'Read(~/.aws) present');
    ok($deny->{'Read(~/.aws/**)'}, 'Read(~/.aws/**) present');
};

#=============================================================================
# Task 352 — the merge removes only what git shows CwF wrote
#=============================================================================

my @FILES     = ('.claude/settings.json', 'implementation-guide/cwf-project.json');
my $KEPT_LINE = qr/^\Q[CWF] settings: kept sandbox.enabled and sandbox.failIfUnavailable.\E/m;
my $NEW_LINE  = qr/sandbox entry:|settings: (?:would change|changed|kept|to keep)/;
my %ON        = (enabled => JSON::PP::true, failIfUnavailable => JSON::PP::true);

sub on  { return { enabled => JSON::PP::true, 'credential-deny-list' => [@_] } }
sub off { return { enabled => JSON::PP::false, 'credential-deny-list' => [@_] } }
sub rules_of { return map { ("Read($_)", "Read($_/**)") } @_ }

# A fixture that is a repository. Call inside `local %ENV = %ENV;`.
sub repo_fixture {
    my $tmp = build_fixture(manifest => standard_manifest());
    isolate_git(tempdir(CLEANUP => 1));
    git_must($tmp, 'init', '-q');
    git_must($tmp, 'config', 'user.name', 'Test');
    git_must($tmp, 'config', 'user.email', 'test@example.invalid');
    return $tmp;
}

# Commit the named files alone (both of them by default).
sub commit_files {
    my ($tmp, @files) = @_;
    @files = @FILES unless @files;
    git_must($tmp, 'add', '--', @files);
    git_must($tmp, 'commit', '-q', '--allow-empty', '-m', 'x', '--', @files);
    return;
}

# Merge, expecting success and a quiet Perl. Returns stdout.
sub merge_ok {
    my ($tmp, @args) = @_;
    my ($exit, $out, $err) = run_helper($tmp, @args);
    is($exit, 0, 'merge exits 0') or diag($err);
    unlike($err, qr/ at \S+ line \d+/, 'no Perl warning');
    return $out;
}

# The user's denies: everything but the trust-file denies every merge writes.
sub user_denies {
    my ($tmp) = @_;
    my %trust = map { $_ => 1 } @FILE_DENIES;
    my @deny = @{ read_settings($tmp)->{permissions}{deny} };
    is(scalar(grep { $trust{$_} } @deny), scalar(keys %trust), 'each trust-file deny is there once');
    return [ grep { !$trust{$_} } @deny ];
}

# A repository in which the feature wrote @paths, on top of $settings, committed.
sub written_and_committed {
    my ($settings, @paths) = @_;
    my $tmp = repo_fixture();
    write_settings($tmp, $settings);
    write_config($tmp, on(@paths));
    merge_ok($tmp);
    commit_files($tmp);
    return $tmp;
}

subtest 'Task 352 TC-1: the feature never on — nothing is lost' => sub {
    my %network = (network => { allowedDomains => ['example.org'] });
    my @cases = (
        ['own rule and key', ['Read(./.env)'], { %network }, 0],
        ['enabled alone',    ['Read(./.env)'], { enabled => JSON::PP::true }, 0],
        ['the whole pattern', [rules_of('~/.ssh')],
         { %ON, %network, filesystem => { denyRead => ['~/.ssh'] } }, 1],
    );
    for my $case (@cases) {
        my ($name, $deny, $sandbox, $kept) = @$case;
        for my $commit (0, 1) {
            local %ENV = %ENV;
            my $tmp = repo_fixture();
            write_config($tmp, off('~/.ssh'));
            write_settings($tmp, { permissions => { deny => $deny }, sandbox => $sandbox });
            commit_files($tmp) if $commit;
            my $out = merge_ok($tmp);
            is_deeply(user_denies($tmp), $deny, "$name: denies kept in order (committed: $commit)");
            is_deeply(read_settings($tmp)->{sandbox}, $sandbox, "$name: sandbox kept");
            $kept ? like($out, $KEPT_LINE, 'the line for kept keys') : unlike($out, $NEW_LINE, 'no new line');
            my $first = settings_bytes($tmp);
            merge_ok($tmp);
            is(settings_bytes($tmp), $first, "$name: second merge byte-identical");
        }
    }
};

subtest 'Task 352 TC-2: own entries survive the feature on, and off again' => sub {
    local %ENV = %ENV;
    my @own = ('Bash(curl *)', 'Read(./.env)', rules_of('~/own'));
    my $network = { allowedDomains => ['example.org'] };
    my $tmp = written_and_committed({
        permissions => { deny => [@own] },
        sandbox     => { network => $network, filesystem => { denyRead => ['~/own'] } },
    }, '~/.ssh');
    is_deeply(user_denies($tmp), [@own, rules_of('~/.ssh')], 'on: own denies first, in order');
    is_deeply(read_settings($tmp)->{sandbox},
              { %ON, network => $network, filesystem => { denyRead => ['~/own', '~/.ssh'] } }, 'on: own keys kept');
    write_config($tmp, off('~/.ssh'));
    merge_ok($tmp);
    is_deeply(user_denies($tmp), \@own, 'off: own denies kept');
    is_deeply(read_settings($tmp)->{sandbox},
              { network => $network, filesystem => { denyRead => ['~/own'] } }, 'off: own keys kept');
};

subtest "Task 352 TC-3: CwF's own entries go, each printed once" => sub {
    for my $commit (0, 1) {
        local %ENV = %ENV;
        my $tmp = written_and_committed({}, '~/.ssh', '~/.aws');
        write_config($tmp, on('~/.aws'));
        commit_files($tmp, $FILES[1]) if $commit;
        my ($exit, $dry) = run_helper($tmp, '--dry-run');
        my $out = merge_ok($tmp);
        is_deeply(user_denies($tmp), [rules_of('~/.aws')], "one path off the list (config committed: $commit)");
        is_deeply(read_settings($tmp)->{sandbox}{filesystem}, { denyRead => ['~/.aws'] }, 'and off denyRead');
        is_deeply([$out =~ /^\Q[CWF] settings: removed CwF sandbox entry: \E(.*)$/mg],
                  ['sandbox.filesystem.denyRead: ~/.ssh', rules_of('~/.ssh')], 'each removal printed once');
        is_deeply([$dry =~ /^\Q[CWF] settings: would remove CwF sandbox entry: \E(.*)$/mg],
                  ['sandbox.filesystem.denyRead: ~/.ssh', rules_of('~/.ssh')], 'dry run: the same lines as "would"');
        like($out, qr/^\Q[CWF] settings: to keep one of these as your own, commit .claude\/settings.json and implementation-guide\/cwf-project.json, then add it back to .claude\/settings.json\E$/m, 'how to keep one');

        local %ENV = %ENV;
        $tmp = written_and_committed({}, '~/.ssh', '~/.aws');
        write_config($tmp, off('~/.ssh', '~/.aws'));
        commit_files($tmp, $FILES[1]) if $commit;
        $out = merge_ok($tmp);
        is_deeply(user_denies($tmp), [], "off: both sets gone (config committed: $commit)");
        ok(!exists read_settings($tmp)->{sandbox}, 'off: no sandbox object left');
        like($out, qr/^\Q[CWF] settings: removed CwF sandbox entry: $_\E$/m, "$_ printed")
            for qw(sandbox.enabled sandbox.failIfUnavailable);
    }
};

subtest 'Task 352 TC-4: turning off — an old release, an empty list, a non-ASCII path' => sub {
    local %ENV = %ENV;
    # The order v1.1.257 wrote: the sets, then the trust-file denies.
    my $tmp = repo_fixture();
    write_settings($tmp, {
        permissions => { deny => [rules_of('~/.ssh', '~/.aws'), @CWF::Privacy::TRUST_FILE_DENIES] },
        sandbox     => { %ON, filesystem => { denyRead => ['~/.ssh', '~/.aws'] } },
    });
    write_config($tmp, on('~/.ssh', '~/.aws'));
    commit_files($tmp);
    write_config($tmp, off('~/.ssh', '~/.aws'));
    merge_ok($tmp);
    is_deeply(user_denies($tmp), [], 'v1.1.257: the sets go');
    ok(!exists read_settings($tmp)->{sandbox}, 'v1.1.257: the block goes');

    local %ENV = %ENV;
    $tmp = written_and_committed({});
    write_config($tmp, off());
    merge_ok($tmp);
    ok(!exists read_settings($tmp)->{sandbox}, 'empty list: the two keys go');

    local %ENV = %ENV;
    $tmp = written_and_committed({}, '~/café');
    write_config($tmp, off('~/café'));
    my $out = merge_ok($tmp);
    is_deeply(user_denies($tmp), [], 'non-ASCII path: the set goes');
    like($out, qr/entry: \QRead(~\/café)\E$/m, 'and prints readably');
};

subtest 'Task 352 TC-5: the last path goes; a narrowed path keeps the shared rule' => sub {
    local %ENV = %ENV;
    my $tmp = written_and_committed({}, '~/.ssh');
    write_config($tmp, on());
    merge_ok($tmp);
    is_deeply(read_settings($tmp)->{sandbox}, { %ON }, 'no empty filesystem or denyRead stays');

    local %ENV = %ENV;
    $tmp = written_and_committed({}, '~/.config');
    write_config($tmp, on('~/.config/**'));
    my $out = merge_ok($tmp);
    is_deeply(user_denies($tmp), ['Read(~/.config/**)', 'Read(~/.config/**/**)'], 'the narrower set');
    unlike($out, qr/entry: \QRead(~\/.config\/**)\E$/m, 'the shared rule is not printed as removed');
};

subtest 'Task 352 TC-6: identical user entries go, and can be put back for good' => sub {
    local %ENV = %ENV;
    my $tmp = written_and_committed({
        permissions => { deny => ['Read(~/.ssh)'] }, sandbox => { enabled => JSON::PP::true },
    }, '~/.ssh');
    write_config($tmp, off('~/.ssh'));
    my $out = merge_ok($tmp);
    is_deeply(user_denies($tmp), [], 'removed');
    like($out, qr/entry: \Q$_\E$/m, "$_ named") for 'Read(~/.ssh)', 'sandbox.enabled';
    commit_files($tmp);

    my $s = read_settings($tmp);
    push @{ $s->{permissions}{deny} }, rules_of('~/.ssh');
    $s->{sandbox} = { %ON, filesystem => { denyRead => ['~/.ssh'] } };
    write_settings($tmp, $s);
    for my $commit (0, 1) {
        commit_files($tmp, $FILES[0]) if $commit;
        merge_ok($tmp);
        is_deeply(user_denies($tmp), [rules_of('~/.ssh')], "put back, they stay (committed: $commit)");
        is_deeply(read_settings($tmp)->{sandbox}, $s->{sandbox}, 'the block too');
    }
};

subtest 'Task 352 TC-7: with no record, entries are kept and the user is told' => sub {
    my %block = (%ON, filesystem => { denyRead => ['~/.ssh'] });
    my $whole = { permissions => { deny => [rules_of('~/.ssh')] }, sandbox => {%block} };
    my %case = (
        'merged, never committed' => sub {
            my $tmp = repo_fixture();
            write_settings($tmp, {});
            write_config($tmp, off());
            commit_files($tmp);
            write_config($tmp, on('~/.ssh'));
            merge_ok($tmp);
            return $tmp;
        },
        'on without a merge, settings not committed' => sub {
            my $tmp = repo_fixture();
            write_settings($tmp, $whole);
            write_config($tmp, off());
            commit_files($tmp);
            write_config($tmp, on('~/.ssh'));
            commit_files($tmp, $FILES[1]);
            return $tmp;
        },
        'taken out of git' => sub {
            my $tmp = written_and_committed({}, '~/.ssh');
            git_must($tmp, 'rm', '-q', '--cached', $FILES[0]);
            git_must($tmp, 'commit', '-q', '-m', 'x');
            return $tmp;
        },
        "another repository's location variables" => sub {
            my $other = written_and_committed({}, '~/.ssh');
            my $tmp = repo_fixture();
            write_settings($tmp, $whole);
            $ENV{GIT_DIR}       = "$other/.git";
            $ENV{GIT_WORK_TREE} = $other;
            return $tmp;
        },
    );
    for my $name (sort keys %case) {
        local %ENV = %ENV;
        my $tmp = $case{$name}->();
        write_config($tmp, off('~/.ssh'));
        my $out = merge_ok($tmp);
        is_deeply(user_denies($tmp), [rules_of('~/.ssh')], "$name: the set stays");
        is_deeply(read_settings($tmp)->{sandbox}, \%block, "$name: the block stays");
        like($out, $KEPT_LINE, 'the line for kept keys');
    }
};

subtest 'Task 352 TC-8: a path dropped before a commit stays; restoring the file clears it' => sub {
    local %ENV = %ENV;
    my $tmp = written_and_committed({}, '~/.ssh');
    my $committed = settings_bytes($tmp);
    write_config($tmp, on('~/.ssh', '~/.aws'));
    merge_ok($tmp);
    write_config($tmp, on('~/.ssh'));
    merge_ok($tmp);
    is_deeply(user_denies($tmp), [rules_of('~/.ssh', '~/.aws')], 'the dropped set stays');
    write_file_bytes("$tmp/$FILES[0]", $committed);
    merge_ok($tmp);
    is_deeply(user_denies($tmp), [rules_of('~/.ssh')], 'restored and merged: the present list only');
};

subtest 'Task 352 TC-9: a line break or control character prints escaped' => sub {
    local %ENV = %ENV;
    my $tmp = written_and_committed({}, "~/a\nb\e[2J");
    write_config($tmp, off());
    my $before = settings_bytes($tmp);
    my ($exit, $dry) = run_helper($tmp, '--dry-run');
    is(settings_bytes($tmp), $before, 'dry run writes nothing');
    my $out = merge_ok($tmp);
    my $shown = 'CwF sandbox entry: Read(~/a\x{a}b\x{1b}[2J)' . "\n";
    ok(index($out, "[CWF] settings: removed $shown") >= 0, 'one escaped line') or diag($out);
    ok(index($dry, "[CWF] settings: would remove $shown") >= 0, 'dry run too');
};

subtest 'Task 352 TC-10: while on, the knob wins and the change is printed' => sub {
    local %ENV = %ENV;
    my $tmp = repo_fixture();
    write_settings($tmp, { sandbox => { failIfUnavailable => JSON::PP::false } });
    write_config($tmp, on());
    my $out = merge_ok($tmp);
    is_deeply(read_settings($tmp)->{sandbox}, { %ON }, 'the knob is written');
    like($out, qr/^\Q[CWF] settings: changed sandbox.failIfUnavailable from false to true, as implementation-guide\/cwf-project.json sets it\E$/m, 'printed');
    unlike($out, qr/changed sandbox\.enabled/, 'a key that was missing is not a change');
    unlike(merge_ok($tmp), $NEW_LINE, 'the second run prints none');
};

subtest 'Task 352 TC-11: a value of the wrong type' => sub {
    my %bad = (
        'sandbox'                     => sub { $_[0]{sandbox} = 'x' },
        'sandbox.filesystem'          => sub { $_[0]{sandbox}{filesystem} = [] },
        'sandbox.filesystem.denyRead' => sub { $_[0]{sandbox}{filesystem}{denyRead} = '~/.ssh' },
    );
    for my $name (sort keys %bad) {
        local %ENV = %ENV;
        my $tmp = written_and_committed({}, '~/.ssh');
        my $s = read_settings($tmp);
        $bad{$name}->($s);
        write_settings($tmp, $s);
        my $before = settings_bytes($tmp);
        my ($exit, undef, $err) = run_helper($tmp);
        isnt($exit, 0, "$name: refused while on");
        like($err, qr/^\Q[CWF] ERROR: .claude\/settings.json: $name must be a JSON \E/m, 'names the key');
        is(settings_bytes($tmp), $before, 'the file is unchanged');
        write_config($tmp, off('~/.ssh'));
        merge_ok($tmp);
        is_deeply(user_denies($tmp), [], "$name: off, the denies still go");
        my $sandbox = read_settings($tmp)->{sandbox};
        my $value = $name eq 'sandbox'            ? $sandbox
                  : $name eq 'sandbox.filesystem' ? $sandbox->{filesystem}
                  :                                 $sandbox->{filesystem}{denyRead};
        is_deeply($value, $name eq 'sandbox' ? 'x' : $name eq 'sandbox.filesystem' ? [] : '~/.ssh', 'the odd value stays');
    }
};

subtest 'Task 352 TC-11: a key of the wrong type, the feature off' => sub {
    for my $box ({ enabled => JSON::PP::true, failIfUnavailable => 'true' },
                 { enabled => 'true', failIfUnavailable => JSON::PP::true }) {
        local %ENV = %ENV;
        my $tmp = repo_fixture();
        write_settings($tmp, { sandbox => $box });
        write_config($tmp, off());
        commit_files($tmp);
        unlike(merge_ok($tmp), $NEW_LINE, 'nothing is said');
        is_deeply(read_settings($tmp)->{sandbox}, $box, 'and nothing changes');
    }
};

subtest 'Task 352 TC-12: a committed file that cannot be read is no record' => sub {
    my $good = { sandbox => on('~/.ssh') };
    my %bad = (
        'config not JSON'      => [1, '{ no'],
        'config a list'        => [1, '[]'],
        'sandbox a string'     => [1, '{"sandbox":"on"}'],
        'enabled a string'     => [1, '{"sandbox":{"enabled":"yes"}}'],
        'list an object'       => [1, '{"sandbox":{"enabled":true,"credential-deny-list":{}}}'],
        'settings not JSON'    => [0, '{ no'],
        'permissions a string' => [0, '{"permissions":"x","sandbox":{"enabled":true,"failIfUnavailable":true,"filesystem":7}}'],
    );
    for my $name (sort keys %bad) {
        local %ENV = %ENV;
        my ($which, $text) = @{ $bad{$name} };
        my $tmp = written_and_committed({}, '~/.ssh');
        my $settings = settings_bytes($tmp);
        write_file("$tmp/$FILES[$which]", $text);
        # The settings file must change for this commit to be its last.
        write_file_bytes("$tmp/$FILES[0]", "$settings\n") if $which;
        commit_files($tmp);
        write_file_bytes("$tmp/$FILES[0]", $settings);
        write_config($tmp, on());
        merge_ok($tmp);
        is_deeply(user_denies($tmp), [rules_of('~/.ssh')], "$name: the set stays");
    }
};

# ----- TC-6c: retired run-record Write denies --------------------------------
# Task 329: the six strings Task 322 wrote, as literals so the test pins them.
subtest 'TC-6c: retired run-record Write denies are removed' => sub {
    plan tests => 4;
    my @retired = map { ("Write(**/plan-reviews/*/$_)", "Write(**/changeset-reviews/*/$_)") }
                  qw(blank discarded migrated);
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { permissions => { deny =>
        ['Bash(curl *)', @retired, 'Write(**/plan-reviews/*/other)'] } });
    run_helper($tmp);
    my $s = read_settings($tmp);
    my $deny = $s->{permissions}{deny};
    is_deeply($deny, ['Bash(curl *)', 'Write(**/plan-reviews/*/other)',
                      @FILE_DENIES],
              'retired denies gone; user denies kept in order');
    ok(!grep({ m{^Write\(\*\*/(plan|changeset)-reviews/\*/(blank|discarded|migrated)\)$} } @$deny),
       'no retired run-record Write deny remains');
    my $d = deny_set($s);
    ok($d->{'Write(~/.cwf/privacy/**)'} && $d->{'Write(~/.claude/projects/**/*.jsonl)'}
       && $d->{'Write(//tmp/claude-*/**/owner-route-*.sh)'},
       'the other Write denies are unchanged');
    my $first = settings_bytes($tmp);
    run_helper($tmp);
    is(settings_bytes($tmp), $first, 'second run byte-identical');
};

# ----- TC-6b: idempotent ON re-run ------------------------------------------
subtest 'TC-6b: ON re-run is byte-identical (idempotent)' => sub {
    plan tests => 1;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_config($tmp, { enabled => JSON::PP::true, 'credential-deny-list' => ['~/.ssh'] });
    run_helper($tmp);
    my $first = settings_bytes($tmp);
    run_helper($tmp);
    my $second = settings_bytes($tmp);
    is($first, $second, 'second ON run byte-identical');
};

# ----- TC-7: failIfUnavailable authoritative (knob wins) --------------------
subtest 'TC-7: failIfUnavailable is authoritative from the knob' => sub {
    plan tests => 2;
    # default true
    my $tmp = build_fixture(manifest => standard_manifest());
    write_config($tmp, { enabled => JSON::PP::true });
    run_helper($tmp);
    ok(read_settings($tmp)->{sandbox}{failIfUnavailable}, 'default → true');

    # knob false reflected
    my $tmp2 = build_fixture(manifest => standard_manifest());
    write_config($tmp2, { enabled => JSON::PP::true, 'fail-if-unavailable' => JSON::PP::false });
    run_helper($tmp2);
    ok(!read_settings($tmp2)->{sandbox}{failIfUnavailable}, 'knob false → false (reflected)');
};

# ----- TC-8: dep probe + first-run guard ------------------------------------
SKIP: {
    skip 'dep-probe guard is a no-op on darwin (Seatbelt)', 1 if $^O eq 'darwin';
    subtest 'TC-8: missing-dep guard warns; empty/. PATH segment not resolved' => sub {
        plan tests => 4;
        my $tmp = build_fixture(manifest => standard_manifest());
        write_config($tmp, { enabled => JSON::PP::true });
        # A bin dir with ONLY a perl symlink (so the #!/usr/bin/env perl shebang
        # still resolves) and neither bwrap nor socat.
        my $bin = "$tmp/fakebin";
        make_path($bin);
        symlink($^X, "$bin/perl")
            or do { plan skip_all => 'symlink not supported'; return };
        # Plant a fake `bwrap` in the fixture cwd to prove '.'/'' are skipped.
        write_file("$tmp/bwrap", "#!/bin/sh\n", 0755);

        local $ENV{PATH} = "$bin:.:";   # '.' + trailing empty segment
        my ($exit, $out, $err) = run_helper($tmp);
        is($exit, 0, 'guard never blocks (exit 0)');
        like($err, qr/\Q'bwrap' (package: bubblewrap)\E/,
             "bwrap reported missing — '.'/'' segments not resolved to cwd");
        like($err, qr/\Q'socat' (package: socat)\E/, 'socat reported missing');
        like($err, qr/\Qsandbox.fail-if-unavailable\E/, 'message names the knob to flip');
    };
}

# ----- TC-9: R3 hook registration gated on violation-logging ----------------
subtest 'TC-9: R3 hook registers only when violation-logging is true' => sub {
    plan tests => 4;
    my $manifest = standard_manifest();
    $manifest->{'r3'} = mk_entry('.cwf/scripts/hooks/pretooluse-sandbox-logging');

    # ON + violation-logging true → registers under PreToolUse with Bash matcher
    my $tmp = build_fixture(manifest => $manifest);
    overwrite_file($tmp, '.cwf/scripts/hooks/pretooluse-sandbox-logging',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Bash\n");
    write_config($tmp, { enabled => JSON::PP::true, 'violation-logging' => JSON::PP::true });
    run_helper($tmp);
    my $s = read_settings($tmp);
    my $grp = $s->{hooks}{PreToolUse};
    is($grp->[0]{matcher}, 'Bash', 'registered under PreToolUse with Bash matcher');
    ok((grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/pretooluse-sandbox-logging' }
            @{ $grp->[0]{hooks} }), 'R3 hook command present');

    # ON + violation-logging false → not registered, not in allow
    my $tmp2 = build_fixture(manifest => $manifest);
    overwrite_file($tmp2, '.cwf/scripts/hooks/pretooluse-sandbox-logging',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Bash\n");
    write_config($tmp2, { enabled => JSON::PP::true, 'violation-logging' => JSON::PP::false });
    run_helper($tmp2);
    my $s2 = read_settings($tmp2);
    ok(!exists $s2->{hooks}{PreToolUse}, 'logging off → no PreToolUse registration');
    my %allow = map { $_ => 1 } @{ $s2->{permissions}{allow} };
    ok(!$allow{'Bash(.cwf/scripts/hooks/pretooluse-sandbox-logging)'},
       'logging off → R3 hook not in allowlist');
};

# ----- TC-10: matcher widened to a pipe-alternation of tool-name tokens ------
# (Task 180, FR1/AC1a-b/d, D5). Rewritten: the old TC-10 asserted Edit|Write was
# REJECTED (matcher-less fallback). Widening the regex to admit a pipe-separated
# allowlist of [A-Za-z0-9_-]+ tokens inverts that — Edit|Write now registers as a
# real matcher group — while every malformed alternation still falls back.
subtest 'TC-10: Edit|Write matcher accepted; malformed alternations rejected' => sub {
    plan tests => 8;
    # (a) well-formed two-token alternation → real matcher group
    my $tmp = build_fixture(manifest => { 'gen' => mk_entry('.cwf/scripts/hooks/gen-hook') });
    overwrite_file($tmp, '.cwf/scripts/hooks/gen-hook',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Edit|Write\n");
    my ($exit) = run_helper($tmp);
    is($exit, 0, '(a) exit 0');
    my $s = read_settings($tmp);
    ok($s->{hooks}{PreToolUse}, '(a) PreToolUse event present');
    is($s->{hooks}{PreToolUse}[0]{matcher}, 'Edit|Write',
       '(a) matcher registered as "Edit|Write"');

    # (b) malformed alternations → matcher-less fallback (no matcher key, no
    # attacker string reaches a settings key). Edit|;rm fails because `;` is
    # outside [A-Za-z0-9_-], so the anchored alternation rejects the whole value.
    for my $bad ('Edit|', '|Write', '||', 'Edit|;rm') {
        my $t = build_fixture(manifest => { 'gen' => mk_entry('.cwf/scripts/hooks/gen-hook') });
        overwrite_file($t, '.cwf/scripts/hooks/gen-hook',
            "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: $bad\n");
        run_helper($t);
        my $st = read_settings($t);
        ok(!exists $st->{hooks}{PreToolUse}[0]{matcher},
           "(b) malformed matcher '$bad' → matcher-less fallback");
    }

    # (c) single-token matcher still works (TC-M2 semantics unchanged)
    my $t2 = build_fixture(manifest => { 'gen' => mk_entry('.cwf/scripts/hooks/gen-hook') });
    overwrite_file($t2, '.cwf/scripts/hooks/gen-hook',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Bash\n");
    run_helper($t2);
    is(read_settings($t2)->{hooks}{PreToolUse}[0]{matcher}, 'Bash',
       '(c) single-token matcher unchanged');
};

#=============================================================================
# Task 180 — planning-write guard
#=============================================================================

# ----- TC-PG1: merge-time enum validator dies on a malformed knob -----------
# validate_sandbox_block_or_die rejects a bad planning-write-guard at merge
# time (not only cwf-manage validate) — a corrupt enum must surface, never
# silently degrade.
subtest 'TC-PG1: malformed planning-write-guard → [CWF] ERROR (helper dies)' => sub {
    plan tests => 4;
    # valid value merges cleanly
    my $ok = build_fixture(manifest => standard_manifest());
    write_config($ok, { enabled => JSON::PP::true, 'planning-write-guard' => 'observe' });
    my ($e_ok) = run_helper($ok);
    is($e_ok, 0, 'valid planning-write-guard:observe → exit 0');

    # bogus string value dies
    my $bad = build_fixture(manifest => standard_manifest());
    write_config($bad, { enabled => JSON::PP::true, 'planning-write-guard' => 'on' });
    my ($e_bad, undef, $err_bad) = run_helper($bad);
    isnt($e_bad, 0, 'bogus planning-write-guard → non-zero exit');
    like($err_bad, qr/\Q[CWF] ERROR:\E/, 'surfaces [CWF] ERROR');
    like($err_bad, qr/\Qsandbox.planning-write-guard\E/, 'names the bad field');
};

# Manifest that includes the guard hook (with its real PreToolUse + Edit|Write
# directives), the R3 hook, and the standard one-of-each set.
sub guard_manifest {
    my $m = standard_manifest();
    $m->{'guard'} = mk_entry('.cwf/scripts/hooks/pretooluse-planning-write-guard');
    $m->{'r3'}    = mk_entry('.cwf/scripts/hooks/pretooluse-sandbox-logging');
    return $m;
}
sub stub_guard_directives {
    my ($tmp) = @_;
    overwrite_file($tmp, '.cwf/scripts/hooks/pretooluse-planning-write-guard',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Edit|Write\n");
    overwrite_file($tmp, '.cwf/scripts/hooks/pretooluse-sandbox-logging',
        "#!/usr/bin/env perl\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Bash\n");
}
sub guard_group {
    my ($s) = @_;
    for my $g (@{ $s->{hooks}{PreToolUse} || [] }) {
        for my $h (@{ $g->{hooks} || [] }) {
            return $g if $h->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/pretooluse-planning-write-guard';
        }
    }
    return undef;
}

# ----- TC-PG2: guard registration gated on the knob, independent of R3 ------
subtest 'TC-PG2: guard hook registers only when planning-write-guard ne off' => sub {
    plan tests => 11;

    # (a) ON + guard off → not registered, not in allow
    my $off = build_fixture(manifest => guard_manifest());
    stub_guard_directives($off);
    write_config($off, { enabled => JSON::PP::true, 'planning-write-guard' => 'off' });
    run_helper($off);
    my $s_off = read_settings($off);
    ok(!guard_group($s_off), '(a) guard off → not registered');
    my %allow_off = map { $_ => 1 } @{ $s_off->{permissions}{allow} };
    ok(!$allow_off{'Bash(.cwf/scripts/hooks/pretooluse-planning-write-guard)'},
       '(a) guard off → not in allowlist');

    # (b) ON + guard observe → registered under PreToolUse, matcher Edit|Write
    my $obs = build_fixture(manifest => guard_manifest());
    stub_guard_directives($obs);
    write_config($obs, { enabled => JSON::PP::true, 'planning-write-guard' => 'observe' });
    run_helper($obs);
    my $g_obs = guard_group(read_settings($obs));
    ok($g_obs, '(b) guard observe → registered');
    is($g_obs->{matcher}, 'Edit|Write', '(b) matcher is Edit|Write');

    # (c) ON + guard enforce → registered too
    my $enf = build_fixture(manifest => guard_manifest());
    stub_guard_directives($enf);
    write_config($enf, { enabled => JSON::PP::true, 'planning-write-guard' => 'enforce' });
    run_helper($enf);
    my $g_enf = guard_group(read_settings($enf));
    ok($g_enf, '(c) guard enforce → registered');
    is($g_enf->{matcher}, 'Edit|Write', '(c) matcher is Edit|Write');
    my %allow_enf = map { $_ => 1 } @{ read_settings($enf)->{permissions}{allow} };
    ok($allow_enf{'Bash(.cwf/scripts/hooks/pretooluse-planning-write-guard)'},
       '(c) guard enforce → in allowlist');

    # (d) sandbox OFF + guard enforce → not registered (gate needs sandbox on)
    my $sboff = build_fixture(manifest => guard_manifest());
    stub_guard_directives($sboff);
    write_config($sboff, { enabled => JSON::PP::false, 'planning-write-guard' => 'enforce' });
    run_helper($sboff);
    ok(!guard_group(read_settings($sboff)),
       '(d) sandbox off → guard not registered even at enforce');

    # (e) R3 independence: guard enforce + violation-logging false → R3 absent,
    #     guard present; and guard off + violation-logging true → R3 present,
    #     guard absent.
    my $only_guard = build_fixture(manifest => guard_manifest());
    stub_guard_directives($only_guard);
    write_config($only_guard, { enabled => JSON::PP::true,
        'planning-write-guard' => 'enforce', 'violation-logging' => JSON::PP::false });
    run_helper($only_guard);
    my $s1 = read_settings($only_guard);
    ok(guard_group($s1), '(e) guard present');
    my $r3_cmds = join ' ', map { @{ $_->{hooks} } ? map { $_->{command} } @{ $_->{hooks} } : () }
                            @{ $s1->{hooks}{PreToolUse} || [] };
    unlike($r3_cmds, qr/pretooluse-sandbox-logging/,
       '(e) R3 absent (violation-logging false) — gates independent');

    my $only_r3 = build_fixture(manifest => guard_manifest());
    stub_guard_directives($only_r3);
    write_config($only_r3, { enabled => JSON::PP::true,
        'planning-write-guard' => 'off', 'violation-logging' => JSON::PP::true });
    run_helper($only_r3);
    my $s2 = read_settings($only_r3);
    ok(!guard_group($s2) && grep({ grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/pretooluse-sandbox-logging' } @{ $_->{hooks} } }
            @{ $s2->{hooks}{PreToolUse} || [] }),
       '(e) R3 present, guard absent — gates independent');
};

#=============================================================================
# Task 195 — rules-inject UserPromptSubmit hook + dead-entry migration
#=============================================================================

my $RULES_INJECT_CMD = 'cat "${CLAUDE_PROJECT_DIR}/.cwf/rules-inject.txt" 2>/dev/null || true';

# The dead PreToolUse group that pre-fix /cwf-init wrote (matcher can never fire).
sub dead_group {
    return { matcher => 'UserPromptSubmit',
             hooks   => [ { type => 'command', command => $RULES_INJECT_CMD } ] };
}

# ----- TC-UPS1: fresh add → correct group-wrapper UserPromptSubmit shape -----
subtest 'TC-UPS1: fresh add registers UserPromptSubmit in group-wrapper shape' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    # Exact structure: group wrapper present, no matcher key, not the flat form.
    is_deeply($s->{hooks}{UserPromptSubmit},
              [{ hooks => [{ type => 'command', command => $RULES_INJECT_CMD }] }],
              'UserPromptSubmit == [ { hooks => [ {type,command} ] } ]');
    ok(!exists $s->{hooks}{UserPromptSubmit}[0]{matcher},
       'no matcher key on the UserPromptSubmit group');
};

# ----- TC-UPS2: migration removes the dead entry, preserves siblings ---------
subtest 'TC-UPS2: dead PreToolUse/UserPromptSubmit pruned; sibling preserved' => sub {
    plan tests => 6;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, {
        hooks => {
            PreToolUse => [
                dead_group(),
                { matcher => 'Edit|Write',
                  hooks   => [ { type => 'command', command => 'x' } ] },
            ],
        },
    });
    my ($exit, $out) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my $pre = $s->{hooks}{PreToolUse};
    is(scalar(@$pre), 1, 'one PreToolUse group remains');
    is($pre->[0]{matcher}, 'Edit|Write', 'the Edit|Write sibling is preserved');
    ok(!grep({ ref($_) eq 'HASH' && ($_->{matcher} // '') eq 'UserPromptSubmit' } @$pre),
       'no PreToolUse group with matcher UserPromptSubmit survives');
    is_deeply($s->{hooks}{UserPromptSubmit},
              [{ hooks => [{ type => 'command', command => $RULES_INJECT_CMD }] }],
              'rules-inject now lives under UserPromptSubmit in the right shape');
    like($out, qr{\Q(migrated 1 legacy dead PreToolUse/UserPromptSubmit hook entry)\E},
         'stdout surfaces the migration count');
};

# ----- TC-UPS3: PreToolUse key dropped when it empties -----------------------
subtest 'TC-UPS3: PreToolUse key removed when the dead group was its only member' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { hooks => { PreToolUse => [ dead_group() ] } });
    my ($exit, $out) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    ok(!exists $s->{hooks}{PreToolUse}, 'empty PreToolUse key absent (not [])');
    like($out, qr/\Qmigrated 1 legacy dead\E/, 'migration surfaced');
};

# ----- TC-UPS4: idempotent re-run -------------------------------------------
subtest 'TC-UPS4: re-run after convergence is byte-identical, adds 0 hooks' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { hooks => { PreToolUse => [ dead_group() ] } });
    run_helper($tmp);
    my $first = settings_bytes($tmp);
    my ($e2, $out2) = run_helper($tmp);
    my $second = settings_bytes($tmp);
    is($e2, 0, 'second run exit 0');
    is($first, $second, 'second run byte-identical (idempotent)');
    like($out2, qr/added 0 allowlist entries, 0 hook entries/,
         'second run adds nothing and prunes nothing (no migrate note)');
};

# ----- TC-UPS5: defensive against malformed settings (never dies) -----------
subtest 'TC-UPS5: malformed PreToolUse shapes never crash; hook still registered' => sub {
    plan tests => 8;
    my @cases = (
        [ 'PreToolUse not an array', { foo => 1 } ],
        [ 'group is not a hash',     [ 'a-string', { matcher => 'Edit|Write', hooks => [] } ] ],
        [ 'group missing matcher',   [ { hooks => [] } ] ],
        [ 'matcher non-scalar',      [ { matcher => ['x'], hooks => [] } ] ],
    );
    for my $c (@cases) {
        my ($label, $pre) = @$c;
        my $tmp = build_fixture(manifest => standard_manifest());
        write_settings($tmp, { hooks => { PreToolUse => $pre } });
        my ($exit) = run_helper($tmp);
        is($exit, 0, "$label: exit 0 (no die)");
        my $s = read_settings($tmp);
        ok($s->{hooks}{UserPromptSubmit}
           && grep({ ($_->{command} // '') eq $RULES_INJECT_CMD }
                   map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{UserPromptSubmit} }),
           "$label: rules-inject still registered under UserPromptSubmit");
    }
};

# ----- TC-UPS6: index-0 matcher-bearing UserPromptSubmit group --------------
subtest 'TC-UPS6: rules-inject appended into a pre-existing index-0 group; dedupes' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, {
        hooks => { UserPromptSubmit => [ { matcher => 'X', hooks => [] } ] },
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my $grp = $s->{hooks}{UserPromptSubmit};
    is(scalar(@$grp), 1, 'still one UserPromptSubmit group (appended into index 0)');
    is_deeply($grp->[0],
              { matcher => 'X',
                hooks   => [ { type => 'command', command => $RULES_INJECT_CMD } ] },
              'rules-inject appended into the existing matcher-bearing group');
    # Re-run must not add a second copy.
    run_helper($tmp);
    my $s2 = read_settings($tmp);
    my $n = grep { ($_->{command} // '') eq $RULES_INJECT_CMD }
            map { @{ $_->{hooks} || [] } } @{ $s2->{hooks}{UserPromptSubmit} };
    is($n, 1, 're-run dedupes — rules-inject present exactly once');
};

# ----- TC-UPS7: --dry-run writes nothing even with a dead entry -------------
subtest 'TC-UPS7: --dry-run previews migration but writes nothing' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { hooks => { PreToolUse => [ dead_group() ] } });
    my $before = settings_bytes($tmp);
    my ($exit, $out) = run_helper($tmp, '--dry-run');
    is($exit, 0, 'exit 0');
    my $after = settings_bytes($tmp);
    is($before, $after, 'on-disk file untouched by --dry-run');
    like($out, qr/\Qmigrated 1 legacy dead\E.*\Q(dry-run)\E/, 'dry-run previews the migration');
    like($out, qr/"UserPromptSubmit"/, 'dry-run JSON shows the registered hook');
};

# ----- TC-UPS8: directive-driven UserPromptSubmit honoured (D4 widening) -----
subtest 'TC-UPS8: a hook requesting UserPromptSubmit registers there, not Stop' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => { 'ups' => mk_entry('.cwf/scripts/hooks/ups-hook') });
    overwrite_file($tmp, '.cwf/scripts/hooks/ups-hook',
        "#!/usr/bin/env perl\n# cwf-hook-event: UserPromptSubmit\n");
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my @ups_cmds = map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{UserPromptSubmit} || [] };
    ok((grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/ups-hook' } @ups_cmds),
       'directive hook registered under UserPromptSubmit (not downgraded to Stop)');
    my @stop_cmds = map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{Stop} || [] };
    ok(!(grep { $_->{command} eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/ups-hook' } @stop_cmds),
       'directive hook NOT under Stop');
};

#=============================================================================
# Task 204 — hook commands resolve from any cwd (${CLAUDE_PROJECT_DIR} prefix)
#=============================================================================

my $PFX       = '${CLAUDE_PROJECT_DIR}/';                       # literal, single-quoted
my $LEGACY_RI = 'cat .cwf/rules-inject.txt 2>/dev/null || true'; # pre-Task-204 form

# TC-13: every emitted CWF hook command carries the non-empty literal prefix.
subtest 'TC-13: hook commands emitted with literal ${CLAUDE_PROJECT_DIR}/ prefix' => sub {
    plan tests => 4;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my @cmds = map { @{ $_->{hooks} || [] } }
               map { @{ $s->{hooks}{$_} || [] } } keys %{ $s->{hooks} };
    my @hookcmds = grep { $_->{command} =~ m{\.cwf/scripts/hooks/} } @cmds;
    ok(@hookcmds, 'at least one hooks/ command emitted');
    ok((!grep { index($_->{command}, $PFX) != 0 } @hookcmds),
       'every hooks/ command begins with the literal ${CLAUDE_PROJECT_DIR}/ (non-empty)');
    my ($ri) = grep { index($_->{command}, 'rules-inject') >= 0 } @cmds;
    is($ri->{command}, 'cat "${CLAUDE_PROJECT_DIR}/.cwf/rules-inject.txt" 2>/dev/null || true',
       'rules-inject command is prefixed');
};

# TC-14: prune is gate-state-independent + replaces (no duplicates) + surfaces count.
subtest 'TC-14: stale relative CWF hooks pruned regardless of sandbox gate; no dups' => sub {
    plan tests => 5;
    # Manifest includes the sandbox-gated R3 hook, but sandbox is OFF (no config),
    # so R3 is NOT re-emitted — yet a prior install's relative R3 entry must still
    # be pruned (gate-state-independence).
    my $manifest = standard_manifest();
    $manifest->{'r3'} = mk_entry('.cwf/scripts/hooks/pretooluse-sandbox-logging');
    my $tmp = build_fixture(manifest => $manifest);
    write_settings($tmp, {
        hooks => {
            Stop => [ { hooks => [
                { type => 'command', command => '.cwf/scripts/hooks/a-hook', timeout => 5 },
            ] } ],
            PreToolUse => [ { matcher => 'Bash', hooks => [
                { type => 'command', command => '.cwf/scripts/hooks/pretooluse-sandbox-logging', timeout => 5 },
            ] } ],
            UserPromptSubmit => [ { hooks => [
                { type => 'command', command => $LEGACY_RI },
            ] } ],
        },
    });
    my ($exit, $out) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    like($out, qr/re-linked 3 stale relative CWF hook commands/,
         'a-hook + R3 + legacy rules-inject all pruned (gate-independent)');
    my $s = read_settings($tmp);
    my @allcmds = map { $_->{command} } map { @{ $_->{hooks} || [] } }
                  map { @{ $s->{hooks}{$_} || [] } } keys %{ $s->{hooks} };
    ok((!grep { $_ eq '.cwf/scripts/hooks/pretooluse-sandbox-logging' } @allcmds),
       'stale relative R3 entry gone (even though R3 not re-emitted under sandbox-off)');
    ok((!grep { $_ eq '.cwf/scripts/hooks/a-hook' } @allcmds),
       'no bare-relative a-hook remains');
    my $dup = grep { $_ eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/a-hook' } @allcmds;
    is($dup, 1, 'a-hook present exactly once (prefixed) — no relative+prefixed duplicate');
};

# TC-15: prune is ownership-scoped — a user hook merely CONTAINING the substring is kept.
subtest 'TC-15: prune never deletes a user hook by substring match' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    my $userwrap = 'wrap .cwf/scripts/hooks/a-hook --verbose';  # contains substring, not exact
    write_settings($tmp, {
        hooks => { Stop => [ { hooks => [
            { type => 'command', command => $userwrap, timeout => 5 },
        ] } ] },
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my @cmds = map { $_->{command} } map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{Stop} };
    ok((grep { $_ eq $userwrap } @cmds), 'user wrapper hook preserved (no substring deletion)');
    ok((grep { $_ eq '${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/a-hook' } @cmds),
       'canonical a-hook still emitted prefixed alongside it');
};

# TC-16: the prefixed command resolves+executes from a NON-ROOT cwd (fail-open closed);
# the pre-fix bare-relative form fails (exit 127) from the same cwd.
subtest 'TC-16: prefixed hook resolves from a non-root cwd; relative form does not' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    run_helper($tmp);
    my $s = read_settings($tmp);
    my ($cmd) = grep { defined && m{/a-hook$} }
                map { $_->{command} } map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{Stop} };
    ok(defined $cmd, 'found the prefixed a-hook command');
    chmod 0755, "$tmp/.cwf/scripts/hooks/a-hook";   # make the stub runnable
    my $sub = "$tmp/sub/dir";
    make_path($sub);
    # Mirror the harness firing a hook from the session cwd with CLAUDE_PROJECT_DIR set.
    # A shell on purpose: the harness runs the hook command through one, so the
    # shell's parse of the generated command text is the subject. The project
    # dir arrives by environment, never in the command text.
    my $hook_sh = write_file("$tmp/hook-command.sh", "#!/bin/sh\n$cmd\n", 0700);
    my $rc_pfx;
    {
        local $ENV{CLAUDE_PROJECT_DIR} = $tmp;
        ($rc_pfx) = run_cmd({ chdir => $sub }, $hook_sh);
    }
    is($rc_pfx, 0, 'prefixed command runs from a non-root cwd (fail-open closed)');
    my ($rc_rel) = run_cmd({ chdir => $sub }, 'sh', '-c', '.cwf/scripts/hooks/a-hook');
    isnt($rc_rel, 0, 'bare relative command fails from the same non-root cwd');
};

# TC-17: hook allowlist entries stay RELATIVE (agent-invoked surface, D6).
subtest 'TC-17: hook allowlist entries remain relative' => sub {
    plan tests => 2;
    my $tmp = build_fixture(manifest => standard_manifest());
    run_helper($tmp);
    my $s = read_settings($tmp);
    my %allow = map { $_ => 1 } @{ $s->{permissions}{allow} };
    ok($allow{'Bash(.cwf/scripts/hooks/a-hook)'},
       'hook allowlist entry is the bare relative Bash(.cwf/scripts/hooks/a-hook)');
    ok((!grep { /CLAUDE_PROJECT_DIR/ } keys %allow),
       'no allowlist entry carries the ${CLAUDE_PROJECT_DIR} prefix');
};

# ===========================================================================
# Task 227: read-only generic-command allowlist seed
# ===========================================================================
#
# is_read_only_safe() is the fail-closed membership gate for the corpus. It is
# authored HERE from the admission criterion's first principles (read-only for
# every argument vector the glob admits), NEVER by transforming the script's
# @READ_ONLY_ALLOWLIST — deriving it from the corpus would make this check a
# tautology that rubber-stamps whatever the corpus already contains. The two
# sets below are hand-verified and independent of the script.
#
# %SAFE_PREFIX_KEYS — command (+ subcommand) words whose ENTIRE Bash(<key>:*)
#   glob space is read-only: no flag or subcommand anywhere in their option
#   space can mutate, exec an arbitrary child, or do network I/O.
# %SAFE_EXACT_KEYS — inner strings safe ONLY as an exact Bash(<inner>) entry,
#   because the prefix form WOULD admit a mutating sibling (e.g. the
#   `git branch:*` prefix admits `git branch -D`). Kept in a separate set so a
#   prefix entry can never be accepted through an exact slot.
my %SAFE_PREFIX_KEYS = map { $_ => 1 } (
    'ls', 'pwd', 'git status', 'git rev-parse',
);
my %SAFE_EXACT_KEYS = map { $_ => 1 } (
    'git branch --show-current',
);

sub is_read_only_safe {
    my ($entry) = @_;
    return 0 unless defined $entry;
    # Parse Bash(<inner>): negated char class (no greedy .*), ASCII, fully
    # anchored with \A/\z so a trailing newline can never sneak past.
    return 0 unless $entry =~ m{\ABash\(([^()]+)\)\z}aa;
    my $inner = $1;
    # Split the :* suffix by exact substr, not a backtracking regex.
    if (length($inner) >= 2 && substr($inner, -2) eq ':*') {
        my $key = substr($inner, 0, -2);
        return $SAFE_PREFIX_KEYS{$key} ? 1 : 0;
    }
    return $SAFE_EXACT_KEYS{$inner} ? 1 : 0;
}

# ----- TC-RO1: predicate accept/reject controls (both directions, one case) -
subtest 'TC-RO1: is_read_only_safe accepts the corpus, rejects unsafe neighbours' => sub {
    plan tests => 13;
    # Positive controls — the 5 corpus entries (4 prefix + 1 exact).
    ok(is_read_only_safe('Bash(ls:*)'),               'ls:* accepted');
    ok(is_read_only_safe('Bash(pwd:*)'),              'pwd:* accepted');
    ok(is_read_only_safe('Bash(git status:*)'),       'git status:* accepted');
    ok(is_read_only_safe('Bash(git rev-parse:*)'),    'git rev-parse:* accepted');
    ok(is_read_only_safe('Bash(git branch --show-current)'),
       'git branch --show-current (exact) accepted');
    # Negative controls — each unsafe for a distinct reason (see design KD2).
    ok(!is_read_only_safe('Bash(git diff:*)'),  'git diff:* rejected (--output/--ext-diff escape)');
    ok(!is_read_only_safe('Bash(rg:*)'),        'rg:* rejected (--pre child exec)');
    ok(!is_read_only_safe('Bash(git:*)'),       'bare git:* rejected (commit/push/branch -D)');
    ok(!is_read_only_safe('Bash(find:*)'),      'find:* rejected (-exec/-delete)');
    ok(!is_read_only_safe('Bash(sed -i:*)'),    'sed -i:* rejected (in-place write)');
    ok(!is_read_only_safe('Bash(git branch:*)'),
       'git branch:* rejected (nearest dangerous neighbour: -D)');
    # The prefix form of the exact entry — MUST be rejected by the set split.
    ok(!is_read_only_safe('Bash(git branch --show-current:*)'),
       'prefix form of the exact entry rejected (exact/prefix split)');
    # Anchor discipline: a trailing newline must not slip past \z.
    ok(!is_read_only_safe("Bash(ls:*)\n"),
       'trailing-newline entry rejected (\\z, not $, anchoring)');
};

# ----- TC-RO2: exact/prefix split proven independent ------------------------
subtest 'TC-RO2: exact entry accepted, its prefix + parent prefix rejected' => sub {
    plan tests => 3;
    ok(is_read_only_safe('Bash(git branch --show-current)'),
       'exact git branch --show-current accepted');
    ok(!is_read_only_safe('Bash(git branch --show-current:*)'),
       'its prefix form cannot hit the exact slot');
    ok(!is_read_only_safe('Bash(git branch:*)'),
       'the parent prefix stays rejected');
};

# ----- TC-RO3: corpus present after a clean merge; only-safe generic entries -
subtest 'TC-RO3: clean merge seeds the corpus; every generic entry is safe' => sub {
    plan tests => 8;
    my $tmp = build_fixture(manifest => standard_manifest());
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my @allow = @{ $s->{permissions}{allow} };
    my %allow = map { $_ => 1 } @allow;
    # All 5 corpus entries present.
    ok($allow{'Bash(ls:*)'},                        'ls:* seeded');
    ok($allow{'Bash(pwd:*)'},                       'pwd:* seeded');
    ok($allow{'Bash(git status:*)'},                'git status:* seeded');
    ok($allow{'Bash(git rev-parse:*)'},             'git rev-parse:* seeded');
    ok($allow{'Bash(git branch --show-current)'},   'git branch --show-current seeded');
    # Every allow entry that is NOT a .cwf/scripts/ manifest entry is the
    # generic corpus — each must pass the independent safety gate...
    my @generic = grep { !m{\.cwf/scripts/} } @allow;
    ok((!grep { !is_read_only_safe($_) } @generic),
       'every generic allow entry passes is_read_only_safe');
    # ...and the generic set must equal exactly the expected corpus.
    my @expected = ('Bash(ls:*)', 'Bash(pwd:*)', 'Bash(git status:*)',
                    'Bash(git rev-parse:*)', 'Bash(git branch --show-current)');
    is_deeply([sort @generic], [sort @expected],
              'generic allow set equals exactly the corpus');
};

# ----- TC-RO4: additive — a pre-existing user entry survives ----------------
subtest 'TC-RO4: corpus adds alongside a pre-existing non-CWF user entry' => sub {
    plan tests => 3;
    my $tmp = build_fixture(manifest => standard_manifest());
    write_settings($tmp, { permissions => { allow => ['Bash(npm test:*)'] } });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);
    my %allow = map { $_ => 1 } @{ $s->{permissions}{allow} };
    ok($allow{'Bash(npm test:*)'}, 'pre-existing user entry preserved');
    ok($allow{'Bash(ls:*)'},       'corpus added alongside it');
};

# ----- TC-RO5: idempotent — re-run adds zero corpus duplicates --------------
subtest 'TC-RO5: re-running the merge adds no duplicate corpus entries' => sub {
    plan tests => 2;
    my $tmp = build_fixture(manifest => standard_manifest());
    run_helper($tmp);
    run_helper($tmp);
    my $s = read_settings($tmp);
    my @allow = @{ $s->{permissions}{allow} };
    my $ls_count = grep { $_ eq 'Bash(ls:*)' } @allow;
    is($ls_count, 1, 'Bash(ls:*) appears exactly once after a second merge');
    my %uniq; $uniq{$_}++ for @allow;
    ok((!grep { $_ > 1 } values %uniq), 'no allow entry is duplicated');
};

#==============================================================================
# Supersession + dead-entry pruning (Task 239)
#==============================================================================

# Write a hook stub carrying a matcher directive, so the helper's directive
# reader produces the matcher under test.
sub write_hook_with_matcher {
    my ($tmp, $rel, $event, $matcher) = @_;
    my $abs = "$tmp/$rel";
    my ($vol, $dir, undef) = File::Spec->splitpath($abs);
    make_path($dir) unless -d $dir;
    CWFTest::Fixtures::write_file($abs, "#!/usr/bin/env perl\n#\n# stub\n#\n"
            . "# cwf-hook-event: $event\n"
            . "# cwf-hook-matcher: $matcher\n"
            . "#\nexit 0;\n");
    return;
}

# ----- TC-MATCHER-SUPERSEDE: a matcher change actually takes effect ---------
# Named, not numbered. This file already had a TC-17 (line ~1213) and a duplicate
# ID inside one file cannot carry a pass/fail claim in g-testing-exec's results
# table. A free number was no better: e-testing-plan.md numbers TC globally across
# five t/ files while each t/ file numbers its own, so every spare integer is
# claimed on one side or the other. A name collides with neither scheme, matching
# the existing TC-SYMLINK / TC-ROUNDTRIP-LIVE-CHANGELOG idiom.
# e-testing-plan.md calls this case TC-17 in its global sequence.
# This is the defect that made Task 239's own fix ineffective: the old
# dedupe-by-command saw the command already present under its stale matcher and
# skipped the widened entry, so the matcher never changed.
subtest 'TC-MATCHER-SUPERSEDE: widened matcher supersedes the stale registration' => sub {
    plan tests => 5;
    my $rel = '.cwf/scripts/hooks/a-hook';
    my $tmp = build_fixture(manifest => standard_manifest());
    write_hook_with_matcher($tmp, $rel, 'SubagentStop', 'agent-one|agent-two');

    my $cmd = "\${CLAUDE_PROJECT_DIR}/$rel";
    write_settings($tmp, {
        hooks => { SubagentStop => [
            { matcher => 'agent-one',
              hooks   => [ { type => 'command', command => $cmd, timeout => 5 } ] },
        ] },
    });

    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $grp = read_settings($tmp)->{hooks}{SubagentStop};

    my @with = grep { grep { ($_->{command} // '') eq $cmd } @{ $_->{hooks} || [] } } @$grp;
    is(scalar @with, 1, 'the command is registered exactly once');
    is($with[0]{matcher}, 'agent-one|agent-two',
       'the emitted matcher is the WIDENED one, not the stale single name');
    ok(!grep({ ($_->{matcher} // '') eq 'agent-one' } @$grp),
       'the stale single-name group is gone');

    # Idempotence: a second run must not re-add or re-widen.
    run_helper($tmp);
    my $n = grep { ($_->{command} // '') eq $cmd }
            map { @{ $_->{hooks} || [] } } @{ read_settings($tmp)->{hooks}{SubagentStop} };
    is($n, 1, 're-run dedupes on (command, matcher) — still exactly one');
};

# ----- TC-18: registrations of removed scripts are pruned -------------------
subtest 'TC-18: dead CWF hook registrations pruned from hooks AND allow' => sub {
    plan tests => 5;
    my $tmp = build_fixture(manifest => standard_manifest());
    my $gone = '.cwf/scripts/hooks/renamed-away';
    my $gone_cmd = "\${CLAUDE_PROJECT_DIR}/$gone";

    write_settings($tmp, {
        hooks => { SubagentStop => [
            { matcher => 'old-matcher',
              hooks   => [ { type => 'command', command => $gone_cmd, timeout => 5 } ] },
        ] },
        permissions => { allow => [
            "Bash($gone)",
            'Bash(.cwf/scripts/hooks/a-hook)',      # still exists — must survive
            'Bash(some-third-party-tool:*)',        # not ours — must survive
        ] },
    });

    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my $s = read_settings($tmp);

    my $still = grep { ($_->{command} // '') eq $gone_cmd }
                map { @{ $_->{hooks} || [] } } @{ $s->{hooks}{SubagentStop} || [] };
    is($still, 0, 'hooks entry for the removed script is gone');
    ok(!grep({ $_ eq "Bash($gone)" } @{ $s->{permissions}{allow} }),
       'permissions.allow entry for the removed script is gone (merge_allow never pruned)');
    ok(scalar(grep { $_ eq 'Bash(some-third-party-tool:*)' } @{ $s->{permissions}{allow} }),
       'unrelated third-party allow entry untouched');
    ok(scalar(grep { $_ eq 'Bash(.cwf/scripts/hooks/a-hook)' } @{ $s->{permissions}{allow} }),
       'allow entry for a CWF hook that still exists is untouched');
};

# ----- Task 308 D6: dead command-helper grants pruned, each one named --------
subtest 'Task 308: dead helper grants pruned and reported, nothing else' => sub {
    my $disp = '.cwf/scripts/command-helpers/cwf-record-code-review-disposition';
    my $tmp  = build_fixture(manifest => { %{ standard_manifest() },
                                          'cwf-record-code-review-disposition' => mk_entry($disp) });
    my $H = '.cwf/scripts/command-helpers';
    my @dead = ("Bash($H/context-inheritance-v2.0:*)", "Bash($H/status-aggregator-v2.0:*)");
    my @keep = (
        "Bash($H/status-aggregator-v2.0)",          # an adopter's other shape
        "Bash(./$H/status-aggregator-v2.0:*)",      # and another
        "Bash($disp --halt:*)",                     # live, route-scoped
        "Bash($disp --dialog:*)",                   # live, route-scoped (Task 319)
        "Bash($disp --question:*)",                 # live, route-scoped (Task 319)
        "Bash($H/gone --waive:*)",                  # a scope the table does not name
        "Bash($H/gone helper:*)",                   # a name with a space
        "Bash($H/go\e[31mne:*)",                    # a control byte: helper grant
        "Bash(.cwf/scripts/hooks/ba\e[31md)",       # ...hook allow
    );
    my $hostile_cmd = "\${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/ba\e[31md";
    write_settings($tmp, {
        hooks => { SubagentStop => [ { matcher => 'm',
                    hooks => [ { type => 'command', command => $hostile_cmd } ] } ] },
        permissions => { allow => [ @dead, @keep ] },
    });
    my ($exit, $out) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my %allow = map { $_ => 1 } @{ read_settings($tmp)->{permissions}{allow} };
    ok(!$allow{$_}, "removed: $_") for @dead;
    ok($allow{$_}, 'kept: ' . ($_ =~ s/\e/<ESC>/gr)) for @keep;
    my $cmds = join "\n", map { $_->{command} // '' }
               map { @{ $_->{hooks} || [] } } @{ read_settings($tmp)->{hooks}{SubagentStop} || [] };
    like($cmds, qr/\Q$hostile_cmd\E/, 'a hostile hook command is not matched');
    my @lines = $out =~ /^\[CWF\] settings: removed stale CwF permission: (.*)$/mg;
    is_deeply([ sort @lines ], [ sort @dead ], 'one line per removed entry');
    unlike($out, qr/pruned \d+ registration/, 'no count line');
    unlike($out, qr/\e/, 'no control byte printed');

    ($exit, $out) = run_helper($tmp);
    unlike($out, qr/removed stale/, 'a second run: nothing reported');
};

# Task 319: each route-scoped grant is pruned once the helper is gone.
subtest 'Task 319: --halt, --dialog and --question grants pruned with the helper' => sub {
    my $disp = '.cwf/scripts/command-helpers/cwf-record-code-review-disposition';
    my $tmp  = build_fixture(manifest => standard_manifest());
    my @grants = map { "Bash($disp $_:*)" } qw(--halt --dialog --question);
    write_settings($tmp, { permissions => { allow => [@grants] } });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'exit 0');
    my %allow = map { $_ => 1 } @{ read_settings($tmp)->{permissions}{allow} || [] };
    ok(!$allow{$_}, "removed: $_") for @grants;
};

# ----- TC-ROUTE-SCOPE: a helper whose routes are not equally authorised ------
#
# `cwf-record-code-review-disposition` records a bar with --halt and DISCHARGES
# one with --waive/--defer/--clear, and the discharging routes may not be taken
# by self-assessment. A `Bash(<path>:*)` grant makes all four prompt-free, which
# retires the only mechanical gate on a model discharging its own halt — so this
# helper is granted its --halt route only.
#
# Pinned because the failure is silent and in the safe-looking direction: the
# generator emitting the wildcard again would simply make everything work, and
# nothing else in the suite would notice.
subtest 'TC-ROUTE-SCOPE: the disposition helper is granted only its --halt route'
    => sub {
    plan tests => 4;

    my $path = '.cwf/scripts/command-helpers/cwf-record-code-review-disposition';
    my $tmp  = build_fixture(manifest => {
        'cwf-record-code-review-disposition' => mk_entry($path),
        'a-helper' => mk_entry('.cwf/scripts/command-helpers/a-helper'),
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'merge succeeds');

    my %allow = map { $_ => 1 } @{ read_settings($tmp)->{permissions}{allow} };
    ok($allow{"Bash($path --halt:*)"},
       'the route-scoped grant is emitted');
    ok($allow{"Bash($path --dialog:*)"} && $allow{"Bash($path --question:*)"},
       'and the --dialog and --question grants (Task 319)');
    ok(!$allow{"Bash($path:*)"},
       'and the wildcard that would also grant --waive/--defer/--clear is NOT');
};

# Task 324 (e- TC-36): cwf-seal is granted its work route only; waive is the owner's.
subtest 'TC-36: cwf-seal is granted only its work route' => sub {
    plan tests => 2;
    my $path = '.cwf/scripts/command-helpers/cwf-seal';
    my $tmp  = build_fixture(manifest => { 'cwf-seal' => mk_entry($path) });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'merge succeeds');
    is_deeply([grep { index($_, $path) >= 0 } @{ read_settings($tmp)->{permissions}{allow} }],
              ["Bash($path work:*)"], 'only the work grant');
};

# Task 353 (e- TC-18): the merge changes the user's own list, so it always prompts.
subtest 'TC-18 (353): tool-check-seed is granted by subcommand' => sub {
    my $path = '.cwf/scripts/command-helpers/tool-check-seed';
    my $tmp  = build_fixture(manifest => { 'tool-check-seed' => mk_entry($path) });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'merge succeeds');
    is_deeply([sort grep { index($_, $path) >= 0 } @{ read_settings($tmp)->{permissions}{allow} }],
              [map { "Bash($path $_:*)" } qw(compare-agent-scope off on seed)], 'four subcommands, no broad grant');
};

# TC-4.24 (Task 302.4): the owner's answers stay unseeded — no grant reaches
# `--waive --round` or `--re-review` — while the judgement helper, which cannot
# record an owner answer, is seeded like any helper.
subtest 'TC-4.24: owner routes unseeded; the judgement helper seeded' => sub {
    my $disp = '.cwf/scripts/command-helpers/cwf-record-code-review-disposition';
    my $judge = '.cwf/scripts/command-helpers/cwf-record-finding-resolution';
    my $tmp  = build_fixture(manifest => {
        'cwf-record-code-review-disposition' => mk_entry($disp),
        'cwf-record-finding-resolution'      => mk_entry($judge),
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'merge succeeds');
    my @allow = @{ read_settings($tmp)->{permissions}{allow} };
    is_deeply([grep { index($_, $disp) >= 0 } @allow],
              [map { "Bash($disp $_:*)" } qw(--halt --dialog --question)],
              'the disposition helper has only its --halt, --dialog and --question grants');
    ok((grep { $_ eq "Bash($judge:*)" } @allow), 'cwf-record-finding-resolution is seeded');
    done_testing;
};

# ----- TC-NO-GRANT: what only git hooks run gets no agent grant (Task 283.1) --
#
# git runs the dispatcher through a .githooks stub, and a hook part runs the
# closure check; no agent needs to. A grant would let an agent run any hook's
# parts, project-authored ones included, unprompted.
subtest 'TC-NO-GRANT: the helpers only git hooks run are not granted' => sub {
    plan tests => 5;

    my $path = '.cwf/scripts/command-helpers/cwf-git-hook-dispatch';
    my $tmp  = build_fixture(manifest => {
        'cwf-git-hook-dispatch' => mk_entry($path),
        'cwf-commit-closure-check' => mk_entry('.cwf/scripts/command-helpers/cwf-commit-closure-check'),
        'cwf-release-check' => mk_entry('.cwf/scripts/command-helpers/cwf-release-check'),
        'a-helper' => mk_entry('.cwf/scripts/command-helpers/a-helper'),
    });
    my ($exit) = run_helper($tmp);
    is($exit, 0, 'merge succeeds');

    my @allow = @{ read_settings($tmp)->{permissions}{allow} };
    ok(!(grep { index($_, $path) >= 0 } @allow), 'no grant names the dispatcher');
    ok(!(grep { /cwf-commit-closure-check/ } @allow), 'no grant names the closure check');
    ok(!(grep { /cwf-release-check/ } @allow), 'no grant names the release check, which uses the owner\'s credentials');
    ok((grep { $_ eq 'Bash(.cwf/scripts/command-helpers/a-helper:*)' } @allow),
       'another helper is still granted');
};

# Task 339 (e- TC-11): the hook that acts on the owner's answer is registered, but no
# agent may start it unprompted.
subtest 'the owner-tap hook is registered and not granted' => sub {
    my ($tap, $other) = map { ".cwf/scripts/hooks/posttooluse-$_" } qw(owner-tap other);
    my $tmp = build_fixture(manifest => { a => mk_entry($tap), b => mk_entry($other) });
    overwrite_file($tmp, $_, "#!/usr/bin/env perl\n# cwf-hook-event: PostToolUse\n# cwf-hook-matcher: AskUserQuestion\n")
        for $tap, $other;
    for my $run ('a first merge', 'a second') {
        is((run_helper($tmp))[0], 0, "$run succeeds");
        my $s = read_settings($tmp);
        my @groups = @{ $s->{hooks}{PostToolUse} };
        is($groups[0]{matcher}, 'AskUserQuestion', '...with its matcher');
        is_deeply([sort map { $_->{command} } map { @{ $_->{hooks} } } @groups],
                  [map { "\${CLAUDE_PROJECT_DIR}/$_" } $other, $tap], '...both are registered');
        is_deeply([grep { /posttooluse/ } @{ $s->{permissions}{allow} }], ["Bash($other)"], '...one is granted');
    }
};

# ----- Task 303.2: question-timeout warning ---------------------------------
subtest 'Task 303.2: warns unless user settings set askUserQuestionTimeout' => sub {
    my $tmp = build_fixture(manifest => standard_manifest());
    my $home = tempdir(CLEANUP => 1);
    make_path("$home/.claude");
    local $ENV{HOME} = $home;
    delete local $ENV{CLAUDE_CONFIG_DIR};
    delete local $ENV{CLAUDE_AFK_TIMEOUT_MS};
    my $warn = qr/askUserQuestionTimeout is not set/;

    my (undef, undef, $err) = run_helper($tmp, '--dry-run');
    like($err, $warn, 'no user settings file: warns');

    # Claude Code does not read the key from project settings.
    write_settings($tmp, { askUserQuestionTimeout => '10m' });
    (undef, undef, $err) = run_helper($tmp, '--dry-run');
    like($err, $warn, 'project-level value only: still warns');

    write_file("$home/.claude/settings.json", qq({"askUserQuestionTimeout": "never"}\n));
    (undef, undef, $err) = run_helper($tmp, '--dry-run');
    like($err, $warn, '"never": warns');

    write_file("$home/.claude/settings.json", qq({"askUserQuestionTimeout": "10m"}\n));
    my $exit;
    ($exit, undef, $err) = run_helper($tmp, '--dry-run');
    is($exit, 0, 'exit 0');
    unlike($err, $warn, 'user-level 10m: no warning');

    # A dotfile manager's symlink is followed.
    my $dots = tempdir(CLEANUP => 1);
    write_file("$dots/settings.json", qq({"askUserQuestionTimeout": "5m"}\n));
    unlink "$home/.claude/settings.json" or die "unlink: $!";
    symlink "$dots/settings.json", "$home/.claude/settings.json" or die "symlink: $!";
    (undef, undef, $err) = run_helper($tmp, '--dry-run');
    unlike($err, $warn, 'symlinked user settings with 5m: no warning');

    # CLAUDE_CONFIG_DIR moves the user settings; HOME's copy no longer counts.
    my $cfg = tempdir(CLEANUP => 1);
    {
        local $ENV{CLAUDE_CONFIG_DIR} = $cfg;
        (undef, undef, $err) = run_helper($tmp, '--dry-run');
        like($err, qr/askUserQuestionTimeout is not set .* in \Q$cfg\E\/settings\.json/s,
             'CLAUDE_CONFIG_DIR without the key: warns, naming that file');
        write_file("$cfg/settings.json", qq({"askUserQuestionTimeout": "60s"}\n));
        (undef, undef, $err) = run_helper($tmp, '--dry-run');
        unlike($err, $warn, 'CLAUDE_CONFIG_DIR with 60s: no warning');
    }

    unlink "$home/.claude/settings.json" or die "unlink: $!";
    {
        local $ENV{CLAUDE_AFK_TIMEOUT_MS} = '120000';
        (undef, undef, $err) = run_helper($tmp, '--dry-run');
        unlike($err, $warn, 'CLAUDE_AFK_TIMEOUT_MS set: no warning');
    }
    (undef, undef, $err) = run_helper($tmp, '--dry-run');
    like($err, qr/safe only with CwF's question-stop hook registered/,
         'the warning ties a timeout to the stop hook');
};

done_testing();
