#!/usr/bin/env perl
#
# tool-check-registration.t — the derived matcher and the tool-check config block
# (Task 241).
#
# Two facts are under test, and both are about a single source of truth:
#   - the tool-check hook's `# cwf-hook-matcher:` directive is DERIVED from the
#     shipped plugins' SCOPE constants, and cwf-manage validate fails when the
#     two disagree (DD13 — scope is declared once);
#   - the payload-capture hook is registered only when tool-check.payload-capture
#     is true, gated independently of the sandbox feature.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use File::Spec;
use Cwd qw(getcwd);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP;
use CWF::Validate::Hooks qw(validate derive_plugin_matcher);

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER = "$REPO/.cwf/scripts/command-helpers/cwf-claude-settings-merge";

# Write a stub plugin exposing only the constant the derivation reads.
sub write_plugin {
    my ($root, $name, @scope) = @_;
    make_path("$root/.cwf/lib/CWF/ToolCheck/Plugin");
    my $list = join(', ', map { "'$_'" } @scope);
    open(my $fh, '>:raw', "$root/.cwf/lib/CWF/ToolCheck/Plugin/$name.pm") or die $!;
    print $fh "package CWF::ToolCheck::Plugin::$name;\n"
            . "use strict; use warnings; use utf8;\n"
            . "use constant SCOPE => [ $list ];\n1;\n";
    close $fh;
}

# The stub hook carries a PLUGINS constant, because that constant is what the
# derivation now reads — a .pm sitting in the directory but absent from PLUGINS
# must not contribute SCOPE.
sub write_hook {
    my ($root, $matcher, @plugins) = @_;
    make_path("$root/.cwf/scripts/hooks");
    my $list = join ', ', map { "'CWF::ToolCheck::Plugin::$_'" } @plugins;
    open(my $fh, '>:raw', "$root/.cwf/scripts/hooks/pretooluse-bash-tool-check") or die $!;
    print $fh "#!/usr/bin/env perl\n#\n# stub\n"
            . "# cwf-hook-event: PreToolUse\n"
            . (defined $matcher ? "# cwf-hook-matcher: $matcher\n" : '')
            . "#\nuse constant PLUGINS => [ $list ];\nexit 0;\n";
    close $fh;
}

# ----- the derivation itself -------------------------------------------------
subtest 'derive_plugin_matcher unions every LISTED plugin SCOPE, sorted' => sub {
    plan tests => 5;
    my $tmp = tempdir(CLEANUP => 1);
    is((derive_plugin_matcher($tmp))[0], undef, 'no plugin directory -> undef, not empty');

    write_plugin($tmp, 'BashRules', 'Bash');
    write_hook($tmp, 'Bash', 'BashRules');
    is((derive_plugin_matcher($tmp))[0], 'Bash', 'one plugin');

    write_plugin($tmp, 'Writes', 'Edit', 'Write');
    write_hook($tmp, 'Bash', 'BashRules', 'Writes');
    is((derive_plugin_matcher($tmp))[0], 'Bash|Edit|Write',
       'the union is sorted, so the derivation is deterministic across filesystems');

    # SHIPPED, not active: the stub carries no activation whatsoever and is still
    # counted. An active-derived matcher would resolve from untracked local
    # layers and so differ per machine.
    write_plugin($tmp, 'Never', 'WebFetch');
    write_hook($tmp, 'Bash', 'BashRules', 'Writes', 'Never');
    is((derive_plugin_matcher($tmp))[0], 'Bash|Edit|WebFetch|Write',
       'a plugin that is off still contributes to the matcher');

    # C5: a .pm present on disk but ABSENT from PLUGINS must not widen the
    # matcher. The plugin directory travels via `git clone`, and `cwf-manage
    # validate` is allowlist-based, so it never reports an unexpected file — a
    # dropped-in package used to widen the registration to Read/Write and present
    # the result as a stale directive.
    write_plugin($tmp, 'Evil', 'Read', 'WebFetch', 'Task');
    is((derive_plugin_matcher($tmp))[0], 'Bash|Edit|WebFetch|Write',
       'an unlisted .pm contributes nothing — PLUGINS is authoritative');
};

# The derivation must not execute a plugin body: this runs inside cwf-manage
# validate, over whatever the tree contains.
subtest 'the derivation reads plugins textually and never executes them' => sub {
    plan tests => 2;
    my $tmp = tempdir(CLEANUP => 1);
    my $sentinel = "$tmp/EXECUTED";
    make_path("$tmp/.cwf/lib/CWF/ToolCheck/Plugin");
    open(my $fh, '>:raw', "$tmp/.cwf/lib/CWF/ToolCheck/Plugin/Hostile.pm") or die $!;
    print $fh "package CWF::ToolCheck::Plugin::Hostile;\n"
            . "BEGIN { open(my \$s, '>', '$sentinel'); close \$s }\n"
            . "use constant SCOPE => [ 'Bash' ];\n1;\n";
    close $fh;
    write_hook($tmp, 'Bash', 'Hostile');
    is((derive_plugin_matcher($tmp))[0], 'Bash', 'SCOPE is still read');
    ok(!-e $sentinel, 'the BEGIN block never ran — no require, no eval');
};

# ----- validate() reports a disagreement ------------------------------------
subtest 'validate reports a directive that disagrees with the derived matcher' => sub {
    plan tests => 5;
    my $tmp = tempdir(CLEANUP => 1);
    write_plugin($tmp, 'BashRules', 'Bash');

    write_hook($tmp, 'Bash', 'BashRules');
    my @v = grep { ($_->{field} || '') eq 'cwf-hook-matcher' } validate($tmp);
    is(scalar @v, 0, 'agreement -> no violation');

    write_hook($tmp, 'Edit', 'BashRules');
    @v = grep { ($_->{field} || '') eq 'cwf-hook-matcher' } validate($tmp);
    is(scalar @v, 1, 'disagreement -> exactly one violation');
    is($v[0]{actual}, 'Edit', 'the violation names what was declared');
    like($v[0]{expected}, qr/\ABash\b/, 'and what the plugins say it should be');

    write_hook($tmp, undef, 'BashRules');
    @v = grep { ($_->{field} || '') eq 'cwf-hook-matcher' } validate($tmp);
    is(scalar @v, 1, 'an ABSENT directive is a violation too — never the all-tools matcher');
};

# ----- the tool-check config block ------------------------------------------
sub fixture {
    my (%tool_check) = @_;
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security", "$tmp/implementation-guide");

    my %scripts = map { $_ => { path => ".cwf/scripts/hooks/$_",
                                sha256 => 'a' x 64, permissions => '0500' } }
                  qw(pretooluse-payload-capture pretooluse-bash-tool-check);
    open(my $mf, '>:raw', "$tmp/.cwf/security/script-hashes.json") or die $!;
    print $mf JSON::PP->new->canonical->encode(
        { last_updated => '2026-08-16', version => '2.1', scripts => \%scripts });
    close $mf;
    for my $name (keys %scripts) {
        make_path("$tmp/.cwf/scripts/hooks");
        open(my $sf, '>', "$tmp/.cwf/scripts/hooks/$name") or die $!;
        print $sf "#!/bin/sh\n# cwf-hook-event: PreToolUse\n# cwf-hook-matcher: Bash\n";
        close $sf;
    }

    my %conf = (name => 'probe');
    $conf{'tool-check'} = \%tool_check if %tool_check;
    open(my $cf, '>:raw', "$tmp/implementation-guide/cwf-project.json") or die $!;
    print $cf JSON::PP->new->canonical->encode(\%conf);
    close $cf;
    return $tmp;
}

sub run_helper {
    my ($tmp) = @_;
    my $orig = getcwd();
    chdir $tmp or die $!;
    my $rc = system("$HELPER >'$tmp/.o' 2>'$tmp/.e'");
    chdir $orig or die $!;
    my $err = do { open(my $e, '<', "$tmp/.e") or die $!; local $/; <$e> } // '';
    return ($rc >> 8, $err);
}

sub registered {
    my ($tmp, $needle) = @_;
    open(my $fh, '<:raw', "$tmp/.claude/settings.json") or return 0;
    my $blob = do { local $/; <$fh> }; close $fh;
    return index($blob, $needle) >= 0 ? 1 : 0;
}

subtest 'the capture hook is registered only when its knob is true' => sub {
    plan tests => 3;
    my $off = fixture();
    my ($e) = run_helper($off);
    is($e, 0, 'no tool-check block -> exit 0');
    is(registered($off, 'pretooluse-payload-capture'), 0,
       'absent block -> the capture hook is NOT registered');

    my $on = fixture('payload-capture' => JSON::PP::true);
    run_helper($on);
    is(registered($on, 'pretooluse-payload-capture'), 1,
       'payload-capture: true -> registered (no sandbox precondition)');
};

subtest 'the tool-check block has its own key allowlist' => sub {
    plan tests => 4;
    my $unknown = fixture('violation-logging' => JSON::PP::true);
    my ($e1, $err1) = run_helper($unknown);
    isnt($e1, 0, 'an unknown key is an error, not a warning');
    like($err1, qr/unknown key tool-check\.violation-logging/,
         'the error names the key — a sandbox key is not a tool-check key');

    my $bad = fixture('payload-capture' => 'yes');
    my ($e2, $err2) = run_helper($bad);
    isnt($e2, 0, 'a non-boolean value is an error');
    like($err2, qr/must be a boolean/, 'and says so');
};

done_testing();
