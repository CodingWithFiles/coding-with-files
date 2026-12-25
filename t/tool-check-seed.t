#!/usr/bin/env perl
#
# tool-check-seed.t — integration tests for the tool-check-seed helper (Task 220),
# the single DRY writer behind /cwf-config and /cwf-init.
#
# The helper is impure: it locates the git root (find_git_root shells out), reads
# and atomically writes the checked-in / project-local settings files, and creates
# parent dirs symlink-safely. So each test builds a hermetic git repo under a
# tempdir with a runnable COPY of the helper, the real .cwf/lib on PERL5LIB, and
# $HOME pinned into the tempdir (so the user-global layer is controllable and the
# real ~/.cwf is never touched). The pure policy (resolve_active / merge_seed) is
# covered in tool-check.t; here we bind the wiring: seed idempotency + no-clobber,
# top-level key preservation, the toggle target + gitignore control, symlink-safe
# writes, and unknown-subcommand rejection.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures ();
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Basename qw(dirname);
use JSON::PP;
use POSIX ();
use Errno ();                                  # %! — EEXIST in TC-X2b

CWFTest::Fixtures::tap_utf8();

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/command-helpers/tool-check-seed";

plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $CI_REL = '.cwf/tool-check/bash/settings.json';
my $PL_REL = '.cwf/tool-check/bash/settings.local.json';

# Build a hermetic git repo with a runnable helper copy. Returns ($tmp, $helper).
sub mkrepo {
    my $tmp = tempdir(CLEANUP => 1);
    (CWFTest::Fixtures::run_cmd({ chdir => $tmp }, 'git', 'init', '-q'))[0] == 0 or die 'git init failed';
    make_path("$tmp/.cwf/scripts/command-helpers", "$tmp/home");
    # EXPLICIT. make_path inherits 0777 & ~umask, which is 0700 under the
    # maintainer's umask 0077 but 0755 on a CI default — and seed-agent-scope now
    # refuses a group/other-accessible HOME, so every agent-scope subtest would
    # exit 4 for a reason that has nothing to do with what it is testing.
    chmod 0700, "$tmp/home" or die "chmod $tmp/home: $!";

    my $helper = "$tmp/.cwf/scripts/command-helpers/tool-check-seed";
    # Bytes: a copy of the shipped helper, byte for byte.
    CWFTest::Fixtures::write_file_bytes($helper, CWFTest::Fixtures::must_read_bytes($SRC), 0700);
    return ($tmp, $helper);
}

# Run the helper with cwd at the repo root, $HOME pinned into the tempdir.
# Returns ($exit, $stdout, $stderr); $exit is -2 for a child killed by a signal,
# so a negative-path assertion cannot pass on a crash.
sub run_seed {
    my ($tmp, $helper, @args) = @_;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    local $ENV{HOME} = "$tmp/home";
    return CWFTest::Fixtures::run_cmd({ chdir => $tmp }, $helper, @args);
}

# Run the helper under a scoped %ENV, stdin on /dev/null. Returns
# ($exit, $stdout, $stderr), $exit as run_seed's.
#
# %opt: env  => {}  extra environment (an undef VALUE deletes the variable)
#       args => []  (default seed-agent-scope)
sub run_isolated {
    my ($tmp, $helper, %opt) = @_;
    local %ENV = %ENV;
    $ENV{HOME}     = "$tmp/home";
    $ENV{PERL5LIB} = "$REPO/.cwf/lib";
    my $extra = $opt{env} || {};
    for my $k (keys %$extra) {
        if (defined $extra->{$k}) { $ENV{$k} = $extra->{$k} }
        else                      { delete $ENV{$k} }
    }
    return CWFTest::Fixtures::run_cmd({ chdir => $tmp }, $helper,
                                      @{ $opt{args} || ['seed-agent-scope'] });
}

# Bytes: a re-seed must leave the file byte-identical.
sub slurp { return CWFTest::Fixtures::must_read_bytes($_[0]) }
# Strict UTF-8 on BOTH sides, as the seeder reads and writes: its shipped
# `guidance` carries em-dashes, and a lax round trip mojibakes the file on the
# next rewrite. Same rule as DD6 applied one file over.
sub read_json { return CWFTest::Fixtures::must_read_json($_[0]) }
sub write_json {
    my ($p, $data) = @_;
    make_path(dirname($p));
    # 0600, for the same reason as mkrepo's chmod: a fixture file planted at the
    # user-global layer path must be privately owned or the helper refuses it.
    CWFTest::Fixtures::write_file($p, JSON::PP->new->encode($data), 0600);
}

# ----- TC-S1: seed is idempotent --------------------------------------------
subtest 'TC-S1: seed twice -> identical checked-in file' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    my ($e1) = run_seed($tmp, $h, 'seed');
    is($e1, 0, 'first seed exits 0');
    my $after1 = slurp("$tmp/$CI_REL");
    my ($e2) = run_seed($tmp, $h, 'seed');
    is($e2, 0, 'second seed exits 0');
    is(slurp("$tmp/$CI_REL"), $after1, 'checked-in file byte-identical after re-seed');
};

# ----- TC-S2: re-seed never clobbers a user-edited starter id (AC6) ---------
subtest 'TC-S2: a user-edited starter rule survives re-seeding, skip reported' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    # Pre-plant a checked-in settings whose no-sed-line-range guidance is edited.
    write_json("$tmp/$CI_REL", { rules => [
        { id => 'no-sed-line-range', regex => 'X', guidance => 'MY OWN WORDS' },
    ] });
    my ($e, $o) = run_seed($tmp, $h, 'seed');
    is($e, 0, 'seed exits 0');
    my $j = read_json("$tmp/$CI_REL");
    my ($edited) = grep { $_->{id} eq 'no-sed-line-range' } @{ $j->{rules} };
    is($edited->{guidance}, 'MY OWN WORDS', 'the user-edited rule is preserved (not overwritten)');
    like($o, qr/already present/, 'the skip is reported to the operator');
};

# ----- TC-S3: preserving RMW keeps unrelated top-level keys -----------------
subtest 'TC-S3: seed preserves a pre-existing unrelated top-level key' => sub {
    plan tests => 2;
    my ($tmp, $h) = mkrepo();
    write_json("$tmp/$CI_REL", { rules => [], '_note' => 'keep me' });
    run_seed($tmp, $h, 'seed');
    my $j = read_json("$tmp/$CI_REL");
    is($j->{_note}, 'keep me', 'the unrelated key survived the read-modify-write');
    ok(scalar(@{ $j->{rules} }) >= 1, 'starter rules were still added');
};

# ----- TC-S4: toggle writes only project-local; gitignore control (AC3) -----
subtest 'TC-S4: off touches only settings.local.json; it is git-ignored' => sub {
    plan tests => 4;
    my ($tmp, $h) = mkrepo();
    # Seed the repo .gitignore with the shipped glob (the security control).
    write_json("$tmp/x", {}); unlink "$tmp/x";
    CWFTest::Fixtures::write_file("$tmp/.gitignore", ".cwf/tool-check/*/settings.local.json\n");

    my ($e) = run_seed($tmp, $h, 'off');
    is($e, 0, 'off exits 0');
    ok(-e "$tmp/$PL_REL",  'project-local settings.local.json was written');
    ok(!-e "$tmp/$CI_REL", 'the checked-in settings.json was NOT created by off');

    # git check-ignore: the local file is ignored (exit 0 == matched).
    my ($ci_rc) = CWFTest::Fixtures::run_cmd({ chdir => $tmp }, 'git', 'check-ignore', '-q', $PL_REL);
    is($ci_rc, 0,'git check-ignore reports settings.local.json as ignored');
};

# ----- TC-S5: seed -> off -> on state transitions ---------------------------
subtest 'TC-S5: effective active tracks on -> off -> on' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    my (undef, $o_seed) = run_seed($tmp, $h, 'seed');
    like($o_seed, qr/effective active:\s*yes/i, 'after seed: effective active yes');
    my (undef, $o_off) = run_seed($tmp, $h, 'off');
    like($o_off, qr/effective active:\s*no/i, 'after off: effective active no');
    my (undef, $o_on) = run_seed($tmp, $h, 'on');
    like($o_on, qr/effective active:\s*yes/i, 'after on: effective active yes');
};

# ----- TC-S6: symlink safety + resulting mode 0600 --------------------------
subtest 'TC-S6: refuses to write through a symlinked target; clean file is 0600' => sub {
    plan tests => 3;
    # (a) target file is a symlink -> refuse, sentinel untouched.
    {
        my ($tmp, $h) = mkrepo();
        my $sentinel = "$tmp/sentinel";
        CWFTest::Fixtures::write_file($sentinel, "PRECIOUS\n");
        make_path(dirname("$tmp/$PL_REL"));
        symlink($sentinel, "$tmp/$PL_REL")
            or do { pass('symlink unsupported'); pass(); pass(); return };
        my ($e) = run_seed($tmp, $h, 'off');
        isnt($e, 0, 'writing through a symlinked target is refused (non-zero exit)');
        is(slurp($sentinel), "PRECIOUS\n", 'the symlink target is untouched');
    }
    # (b) a clean write lands at mode 0600.
    {
        my ($tmp, $h) = mkrepo();
        run_seed($tmp, $h, 'off');
        my $mode = (stat("$tmp/$PL_REL"))[2] & 07777;
        is($mode, 0600, 'a clean project-local write is mode 0600');
    }
};

# ----- TC-S7: unknown subcommand -> non-zero, usage, no write ---------------
subtest 'TC-S7: unknown subcommand exits non-zero with usage and writes nothing' => sub {
    plan tests => 4;
    my ($tmp, $h) = mkrepo();
    my ($e, $o, $err) = run_seed($tmp, $h, 'bogus');
    isnt($e, 0, 'exit non-zero on an unknown subcommand');
    like($err, qr/unknown subcommand/, 'reports the unknown subcommand on stderr');
    like($err, qr/Usage:/, 'prints usage on stderr');
    ok(!-e "$tmp/$CI_REL" && !-e "$tmp/$PL_REL", 'no settings file was written');
};

# ----- TC-S8: seed after a prior off implies on (F3 ordering) ---------------
subtest 'TC-S8: seed clears a prior project-local off -> effective on' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    run_seed($tmp, $h, 'off');
    my $pl_before = read_json("$tmp/$PL_REL");
    ok(JSON::PP::is_bool($pl_before->{active}) && !$pl_before->{active},
        'precondition: project-local active:false is set');

    my (undef, $o) = run_seed($tmp, $h, 'seed');
    ok(scalar(@{ read_json("$tmp/$CI_REL")->{rules} }) >= 1, 'checked-in rules present');
    like($o, qr/effective active:\s*yes/i, 'the prior off was cleared -> effective on');
};

# ----- TC-S9: a broken user-global layer does not corrupt the state echo ----
# Regression for the robustness finding: effective_active must read layers
# non-fatally, so a symlinked/corrupt ~/.cwf user-global settings file cannot turn
# an already-completed toggle write into a misleading non-zero exit.
subtest 'TC-S9: broken user-global settings -> off still exits 0 and writes' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    # Plant a symlinked user-global settings file (a common dotfiles setup).
    my $ug = "$tmp/home/.cwf/tool-check/bash/settings.json";
    make_path(dirname($ug));
    my $real = "$tmp/home/real-ug.json"; write_json($real, { rules => [] });
    symlink($real, $ug) or do { pass('symlink unsupported'); pass(); pass(); return };

    my ($e, $o) = run_seed($tmp, $h, 'off');
    is($e, 0, 'off exits 0 despite the broken user-global layer (echo is non-fatal)');
    ok(-e "$tmp/$PL_REL", 'the project-local write still completed');
    like($o, qr/effective active:/i, 'the state echo line was still printed');
};

# ----- Task 253: seed-agent-scope, and why it is create-once ----------------
#
# The permitted set is an ALLOWLIST. `merge_seed` skips present ids and appends
# absent ones, so a permit the operator DELETED would be silently re-added by
# the next upgrade — and deletion is the security-preserving edit here, so that
# asymmetry runs the unsafe way. `seed-agent-scope` therefore does not merge at
# all; it refuses.
#
# The durability property is what a- criterion 5 rests on ("their change
# survives a CwF upgrade"), and without a test it rests on the helper's prose.
subtest 'TC-A1: seed-agent-scope writes the user-global layer, once' => sub {
    plan tests => 6;
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";

    my ($e1, $o1) = run_seed($tmp, $h, 'seed-agent-scope');
    is($e1, 0, 'first seed exits 0');
    ok(-f $path, 'writes the USER-GLOBAL layer');
    # The repo-side path is the CHECKED-IN provenance, which may only narrow —
    # seeding there would intersect against an empty trusted merge and yield
    # nothing. Assert it is untouched, or a later "tidy-up" moves it.
    ok(!-e "$tmp/.cwf/tool-check/agent-scope/settings.json",
       'and NOT the repo-side checked-in path, which could only narrow');

    my $decoded = read_json($path);
    is(ref $decoded->{rules}, 'ARRAY', 'the file carries a rules array');
    # `activation` is written explicitly so the documented recovery ("set it to
    # off") has a key already present to edit rather than one to know about.
    is($decoded->{activation}, 'enforce', 'and an explicit activation');

    # 0600: this file is the SOLE authority that can widen a bounded agent's
    # Bash, and it is invisible to `cwf-manage validate`, which is
    # allowlist-based and checks only recorded paths.
    my $mode = (stat $path)[2] & 07777;
    is(sprintf('%04o', $mode), '0600', 'written at 0600 — least privilege on the widening authority');
};

subtest 'TC-A2: a DELETED permit stays deleted across a re-seed' => sub {
    plan tests => 4;
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";
    run_seed($tmp, $h, 'seed-agent-scope');

    # The operator removes a permit they do not want, and edits the file — the
    # documented way to narrow the set.
    my $d = read_json($path);
    my $before = scalar @{ $d->{rules} };
    ok($before > 1, 'more than one permit to start with') or return;
    shift @{ $d->{rules} };
    write_json($path, $d);

    # Already-armed is the ORDINARY status on every re-install, so it is a notice
    # on stdout and exit 3 — assert the contract, not merely non-zero.
    my ($e2, $o2) = run_seed($tmp, $h, 'seed-agent-scope');
    is($e2, 3, 're-seeding exits 3 (already armed), not 0 and not a failure');
    like($o2, qr/already exists/, 'and says why, on stdout');

    my $after = read_json($path);
    is(scalar @{ $after->{rules} }, $before - 1,
       'the deleted permit is NOT resurrected');
};

# ----- Task 256: the exit contract ------------------------------------------
subtest 'TC-E0: a clean host arms, verifies, and prints the behaviour notice' => sub {
    plan tests => 8;
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";
    my ($e, $o) = run_seed($tmp, $h, 'seed-agent-scope');
    is($e, 0, 'exits 0');
    ok(-f $path, 'the layer file is there');
    like($o, qr/BEHAVIOUR CHANGE/, 'the notice is printed');
    # Both scopes, not just the host-wide one: naming only that leaves a reader
    # thinking it is all-or-nothing.
    like($o, qr/\Q$path\E\s+\(this host, every project\)/,
         'the notice names the host-wide scope');
    like($o, qr/settings\.local\.json\s+\(that project only/,
         'and the per-project one');
    # tool-check-rules.md prescribes observe-before-off, and the project-local
    # layer as the default remedy. A notice that offered only `off`, or named
    # the host-wide scope first, would walk the reader past both.
    like($o, qr/"observe" before "off"/, 'observe is offered as the graduated response');
    ok(index($o, 'settings.local.json') < index($o, "$path  (this host"),
       'the project-local scope is listed FIRST');
    unlike($o, qr/drift against the shipped set/, 'no drift report on a fresh arm');
};

subtest 'TC-N2/TC-N3: the notice is not repeated, and nothing waits for input' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    run_seed($tmp, $h, 'seed-agent-scope');
    my ($e2, $o2) = run_seed($tmp, $h, 'seed-agent-scope');
    is($e2, 3, 'second run exits 3');
    unlike($o2, qr/BEHAVIOUR CHANGE/,
           'the notice is NOT reprinted on an already-armed host');

    # No consent gate. A prompt added later would not fail loudly — it would hang
    # every non-interactive install — so assert the arming path never reads stdin.
    my ($tmp3, $h3) = mkrepo();
    # run_cmd's exit, not `>> 8`: a hang killed by a signal would decode to 0 under
    # the shift, so the assertion whose whole point is "this does not wait for
    # input" would pass on exactly the failure it exists to catch.
    my ($rc) = run_isolated($tmp3, $h3);            # stdin defaults to /dev/null
    is($rc, 0, 'arming completes with stdin closed — there is no prompt');
};

# One table over (setup, expected exit). The 0750 row is the point of the table:
# HOME_MODE 0750 is the shipped default in /etc/login.defs on Debian-family
# systems and is what this repository's own host has. An earlier revision applied
# the full owned_and_private predicate to $HOME, which rejects any group or other
# bit, so the seeder refused to arm the MAJORITY of Linux hosts while the suite
# stayed green — the fixture had been set to 0700 in the same change. $HOME is
# now checked on the WRITE bits only.
subtest 'TC-X1: the $HOME gate — write bits refuse, read/execute bits do not' => sub {
    my @cases = (
        [ 'HOME at 0750 (the system default)', 0,
          sub { my ($t) = @_; chmod 0750, "$t/home"; return {} } ],
        [ 'HOME at 0755',                      0,
          sub { my ($t) = @_; chmod 0755, "$t/home"; return {} } ],
        [ 'HOME group-WRITABLE (0770)',        4,
          sub { my ($t) = @_; chmod 0770, "$t/home"; return {} } ],
        [ 'HOME other-WRITABLE (0707)',        4,
          sub { my ($t) = @_; chmod 0707, "$t/home"; return {} } ],
        [ 'HOME empty',                        4, sub { return { HOME => '' } } ],
        [ 'HOME truly unset',                  4, sub { return { HOME => undef } } ],
        [ 'HOME unresolvable',                 4,
          sub { my ($t) = @_; return { HOME => "$t/home/nope" } } ],
        [ 'SUDO_USER set',                     4, sub { return { SUDO_USER => 'someone' } } ],
        [ 'unsafe existing parent',            4, sub {
              my ($t) = @_;
              make_path("$t/home/.cwf/tool-check");
              chmod 0755, "$t/home/.cwf/tool-check";
              return {};
          } ],
        [ 'existing layer another account can write', 4, sub {
              my ($t) = @_;
              my $p = "$t/home/.cwf/tool-check/agent-scope/settings.json";
              write_json($p, { activation => 'enforce', rules => [] });
              chmod 0664, $p;
              return {};
          } ],
        [ 'symlinked ~/.cwf is a REFUSAL (4), not a failure (1)', 4, sub {
              my ($t) = @_;
              # An ordinary dotfiles arrangement. It used to exit 1, which dies
              # the install at cwf-manage:549 -- before the permission clamp.
              mkdir "$t/elsewhere"; chmod 0700, "$t/elsewhere";
              symlink "$t/elsewhere", "$t/home/.cwf";
              return {};
          } ],
    );
    plan tests => scalar @cases;
    for my $c (@cases) {
        my ($name, $want, $setup) = @$c;
        my ($tmp, $h) = mkrepo();
        my $env = $setup->($tmp);
        my ($rc) = run_isolated($tmp, $h, env => $env);
        is($rc, $want, "$name -> exit $want");
    }
};

# RENAMED, because the old name claimed a mechanism this subtest never reaches.
# A symlink at the target makes the existing layer unusable, so
# control returns EXIT_REFUSED long before ensure_parent, atomic_write or link().
# What it actually asserts — that a planted symlink is refused rather than
# followed — is worth asserting; it is just not the link() EEXIST branch.
#
# The EEXIST branch itself is NOT REACHABLE from this suite: it requires the
# target to appear BETWEEN the caller's -e test and the publish, and there is no
# hook to inject that race. The OS property the design rests on is asserted
# directly below instead, per d-'s instruction to assert link()'s behaviour here
# rather than assume it.
subtest 'TC-X2: a planted symlink at the target is refused, not followed' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    my $dir  = "$tmp/home/.cwf/tool-check/agent-scope";
    my $path = "$dir/settings.json";
    make_path($dir); chmod 0700, $dir;

    my $sentinel = "$tmp/home/sentinel";
    CWFTest::Fixtures::write_file($sentinel, "PRECIOUS\n", 0600);
    SKIP: {
        skip 'symlink unsupported here', 3 unless eval { symlink($sentinel, $path); 1 };
        my ($e) = run_seed($tmp, $h, 'seed-agent-scope');
        # A symlink at the target reads as an unusable layer, so it never reaches the publish -- and link() would refuse it anyway.
        is($e, 4, 'a symlink at the target path is refused, not followed');
        is(slurp($sentinel), "PRECIOUS\n", 'the symlink target is untouched');
        ok(-l $path, 'and the symlink itself was not replaced');
    }
};

# The platform property atomic_write's `exclusive` mode rests on. d- required
# this be asserted rather than assumed ("link's behaviour here has not been
# exercised in this tree"), and it had not been until now: the subtest that
# claimed to cover it never reached the call.
subtest 'TC-X2b: link() fails EEXIST on an existing target, and on a symlink' => sub {
    plan tests => 4;
    my $tmp = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file("$tmp/src", "x");

    CWFTest::Fixtures::write_file("$tmp/dst", '');
    ok(!link("$tmp/src", "$tmp/dst"), 'link onto an existing regular file fails');
    ok($!{EEXIST}, '  ... with EEXIST, which is what maps to EXIT_ALREADY');

    SKIP: {
        skip 'symlink unsupported here', 2
            unless eval { symlink("$tmp/src", "$tmp/link"); 1 } && -l "$tmp/link";
        ok(!link("$tmp/src", "$tmp/link"), 'link onto a planted SYMLINK also fails');
        ok($!{EEXIST}, '  ... EEXIST too — the link is not followed and not replaced');
    }
};

subtest 'TC-E1: a layer that verifies inert exits 1 and is REMOVED' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";

    # Force the post-write verification to fail. Shim load(), not DEFAULT_RULES:
    # the latter is a `use constant` and is INLINED at compile time, so a runtime
    # redefine of it never takes effect. load() is an ordinary sub.
    my $shim = "$tmp/shim";
    make_path($shim);
    CWFTest::Fixtures::write_file("$shim/override.pm", <<'PERL');
package override;
use strict; use warnings;
use CWF::ToolCheck::Plugin::AgentScope ();
{
    no warnings 'redefine';
    *CWF::ToolCheck::Plugin::AgentScope::load = sub {
        return { inert => 1, lint_emptied => 3, dropped => [
                    { id => 'a-shipped-id', why => 'uncompilable' } ] };
    };
}
1;
PERL

    my ($rc, undef, $err) = run_isolated($tmp, $h, env => {
        PERL5LIB => "$shim:$REPO/.cwf/lib",
        PERL5OPT => '-Moverride',
    });
    is($rc, 1, 'a layer that will not load exits 1');
    ok(!-e $path, 'and the create-once file is GONE, so the host stays re-seedable');
    like($err, qr/removing it/, 'and says so');
};

subtest 'TC-D0-D3: drift is reported as counts, with no operator rule text' => sub {
    plan tests => 6;
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";
    run_seed($tmp, $h, 'seed-agent-scope');

    my (undef, $clean) = run_seed($tmp, $h, 'seed-agent-scope');
    like($clean, qr/0 absent, 0 local, 0 with a differing regex, 0 with differing guidance/,
         'an untouched set reports zero drift on every axis');

    my $d = read_json($path);
    my $kept = shift @{ $d->{rules} };                    # one absent
    push @{ $d->{rules} }, { id => 'my-own-permit',       # one local
                             regex => 'SECRET-REGEX-TEXT',
                             guidance => 'SECRET-GUIDANCE-TEXT' };
    $d->{rules}[0]{regex}    = 'edited';                  # one regex-differing
    $d->{rules}[1]{guidance} = 'edited';                  # one guidance-differing
    write_json($path, $d);

    my (undef, $drifted) = run_seed($tmp, $h, 'seed-agent-scope');
    like($drifted, qr/1 absent, 1 local, 1 with a differing regex, 1 with differing guidance/,
         'each drift axis is counted separately');
    like($drifted, qr/absent: \Q$kept->{id}\E/, 'a SHIPPED id may be named');
    unlike($drifted, qr/my-own-permit/,  'an operator-authored id is NOT named');
    unlike($drifted, qr/SECRET-REGEX-TEXT/,    'no rule regex is printed');
    unlike($drifted, qr/SECRET-GUIDANCE-TEXT/, 'no rule guidance is printed');
};

subtest 'TC-20 (342): an existing layer is judged as the hook judges it' => sub {
    my ($tmp, $h) = mkrepo();
    my $path = "$tmp/home/.cwf/tool-check/agent-scope/settings.json";
    run_seed($tmp, $h, 'seed-agent-scope');
    my $good = slurp($path);

    chmod 0644, $path;
    is((run_seed($tmp, $h, 'seed-agent-scope'))[0], 3, 'sound at 0644: already armed');

    # Exit 4 and never 1: the seeder's own message tells operators to edit this
    # file, so a slip in it must not abort their next upgrade.
    for my $c (['another account can write to it', $good, 0664, 'exposed'],
               ['not JSON', "{ this is not json\n", 0600, 'unparseable']) {
        my ($name, $text, $mode, $state) = @$c;
        CWFTest::Fixtures::write_file_bytes($path, $text, $mode);
        my ($e, undef, $err) = run_seed($tmp, $h, 'seed-agent-scope');
        is($e, 4, "$name: exit 4");
        like($err, qr/user-global layer is not used \($state\).*\Q$path\E/, '... saying what is wrong, and where');
        is(slurp($path), $text, '... the file is unchanged');
        is(CWFTest::Fixtures::file_mode($path), $mode, '... and so is its mode');
    }
};

subtest 'TC-18 (342): nothing is written when a layer to be rewritten is unusable' => sub {
    my $big = JSON::PP->new->canonical->encode({ note => 'x' x 70_000, rules => [], active => JSON::PP::false });
    my $ok  = '{"active":false,"rules":[]}';
    for my $c (['exposed', $ok, 0620], ['oversize', $big, 0600], ['unparseable', '{', 0600]) {
        my ($state, $text, $mode) = @$c;
        for my $cmd (qw(on off seed)) {
            my ($tmp, $h) = mkrepo();
            write_json("$tmp/$CI_REL", { rules => [], note => 'mine' });
            my $ci = slurp("$tmp/$CI_REL");
            CWFTest::Fixtures::write_file("$tmp/$PL_REL", $text, $mode);
            my ($e, undef, $err) = run_seed($tmp, $h, $cmd);
            is($e, 1, "$cmd, project-local $state: exit 1");
            like($err, qr/project-local layer is not used \($state\).*Nothing was written/, '... and says why');
            is(slurp("$tmp/$PL_REL"), $text, '... that file is unchanged');
            is(CWFTest::Fixtures::file_mode("$tmp/$PL_REL"), $mode, '... its mode too');
            is(slurp("$tmp/$CI_REL"), $ci, '... and so is the checked-in one');
        }
    }
    my ($tmp, $h) = mkrepo();
    CWFTest::Fixtures::write_file("$tmp/$CI_REL", '{', 0600);
    run_seed($tmp, $h, 'off');
    my $pl = slurp("$tmp/$PL_REL");
    my ($e, undef, $err) = run_seed($tmp, $h, 'seed');
    is($e, 1, 'seed, checked-in unparseable: exit 1');
    is_deeply([slurp("$tmp/$CI_REL"), slurp("$tmp/$PL_REL")], ['{', $pl], '... neither file is changed');

    # A layer just within the limit, whose rewrite would be over it.
    write_json("$tmp/$CI_REL", { rules => [], note => 'x' x 65_400 });
    my $ci = slurp("$tmp/$CI_REL");
    ($e, undef, $err) = run_seed($tmp, $h, 'seed');
    is($e, 1, 'a rewrite over the limit: exit 1');
    like($err, qr/over the limit of 65536/, '... naming the limit');
    is_deeply([slurp("$tmp/$CI_REL"), slurp("$tmp/$PL_REL")], [$ci, $pl], '... neither file is changed');
};

subtest 'TC-19 (342): the state that on and off print leaves an unusable layer out' => sub {
    my ($tmp, $h) = mkrepo();
    my $ug = "$tmp/home/.cwf/tool-check/bash/settings.json";
    write_json($ug, { rules => [], active => JSON::PP::false });
    # seed writes no project-local `active`, so the user-global layer decides.
    like((run_seed($tmp, $h, 'seed'))[1], qr/effective active: no/, 'sound: the user-global off counts');
    chmod 0620, $ug;
    like((run_seed($tmp, $h, 'seed'))[1], qr/effective active: yes/, 'exposed: it does not');
};

subtest 'TC-E2: the pre-existing exit 2 still means what it meant' => sub {
    plan tests => 3;
    my ($tmp, $h) = mkrepo();
    # Named because the contract now claims to ENUMERATE its statuses, so the
    # one it did not introduce has to be pinned too.
    my ($e1, undef, $err1) = run_seed($tmp, $h, 'no-such-subcommand');
    is($e1, 2, 'unknown subcommand -> exit 2');
    like($err1, qr/Usage:/, 'usage on stderr');
    ok(!-e "$tmp/home/.cwf/tool-check/agent-scope/settings.json",
       'and nothing was written');
};

subtest 'TC-E4 (write assertion): a refused host has NOTHING written' => sub {
    plan tests => 2;
    # The status alone is not the assertion that matters. A refusal that still
    # left a file behind would consume the create-once write.
    my ($tmp, $h) = mkrepo();
    chmod 0770, "$tmp/home" or die $!;
    my ($e) = run_seed($tmp, $h, 'seed-agent-scope');
    is($e, 4, 'a group-writable HOME is refused');
    ok(!-e "$tmp/home/.cwf/tool-check/agent-scope/settings.json",
       'and no layer file was created');
};

done_testing();
