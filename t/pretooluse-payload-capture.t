#!/usr/bin/env perl
#
# pretooluse-payload-capture.t — tests for the opt-in payload recorder (Task 241).
#
# The properties that matter are all about NOT doing things: not capturing when
# the knob is off, not emitting anything on stdout or stderr, not blocking a call
# when the sink is unwritable, and not producing a line that cannot be parsed by
# the gate the capture exists to feed.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);
use File::Path qw(make_path remove_tree);
use File::Spec;
use FindBin;
use JSON::PP;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file write_file_bytes must_read_text must_read_bytes tap_utf8);
tap_utf8();

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $SRC  = "$REPO/.cwf/scripts/hooks/pretooluse-payload-capture";

plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

sub mkrepo {
    my ($capture) = @_;                       # undef -> omit the tool-check block
    my $tmp = tempdir(CLEANUP => 1);
    (run_cmd({ chdir => $tmp }, 'git', 'init', '-q'))[0] == 0 or die 'git init failed';
    make_path("$tmp/.cwf/scripts/hooks", "$tmp/state");
    my $hook = "$tmp/.cwf/scripts/hooks/pretooluse-payload-capture";
    write_file_bytes($hook, must_read_bytes($SRC), 0700);   # the hook, copied byte-for-byte

    my %conf = (name => 'probe');
    $conf{'tool-check'} = { 'payload-capture' => ($capture ? JSON::PP::true : JSON::PP::false) }
        if defined $capture;
    write_file("$tmp/implementation-guide/cwf-project.json", JSON::PP->new->encode(\%conf));
    return ($tmp, $hook);
}

sub run_hook {
    my ($tmp, $hook, $stdin) = @_;
    local $ENV{PERL5LIB} =
        "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
    local $ENV{TMPDIR} = "$tmp/state";
    return run_cmd({ chdir => $tmp, stdin => $stdin // '' }, $hook);
}

sub payload {
    my ($cmd) = @_;
    return JSON::PP->new->encode({ hook_event_name => 'PreToolUse', tool_name => 'Bash',
                                   tool_input => { command => $cmd }, session_id => 'p1' });
}

sub sink_lines {
    my ($tmp) = @_;
    my ($f) = glob("$tmp/state/*-tool-check/payload-capture.jsonl");
    return () unless defined $f && -f $f;
    return split /\n/, must_read_text($f);
}

# ----- the knob, which is the whole safety story ----------------------------
subtest 'the capture is off by default and does nothing when the knob is false' => sub {
    plan tests => 6;
    for my $case ([undef, 'no tool-check block'], [0, 'payload-capture: false']) {
        my ($val, $name) = @$case;
        my ($tmp, $hook) = mkrepo($val);
        my ($e, $o, $err) = run_hook($tmp, $hook, payload('export TOKEN=secret'));
        is($e, 0, "$name -> exit 0");
        is($o, '', "$name -> empty stdout");
        my @captured = sink_lines($tmp);
        is(scalar @captured, 0, "$name -> nothing captured");
    }
};

# ----- TC-22: one valid JSON line per call, newlines and all ----------------
subtest 'TC-22: each record is one valid JSON line, even with embedded newlines' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo(1);
    run_hook($tmp, $hook, payload("echo one\necho two\necho three"));
    run_hook($tmp, $hook, payload('ls'));
    my @lines = sink_lines($tmp);
    is(scalar @lines, 2, 'two calls -> exactly two lines (newlines did not inject records)');
    for my $l (@lines) {
        ok(eval { JSON::PP->new->decode($l) }, 'the line parses as JSON');
    }
    like($lines[0], qr/echo one/, 'the payload is recorded');
};

# ----- TC-23: truncation happens on characters and preserves validity -------
subtest 'TC-23: an over-cap multi-byte payload still yields valid JSON' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo(1);
    my $wide = "\x{263A}" x 9000;                 # ☺, well past CAPTURE_RECORD_MAX_CHARS
    my $json = JSON::PP->new->encode({ hook_event_name => 'PreToolUse', tool_name => 'Bash',
                                       tool_input => { command => $wide } });
    run_hook($tmp, $hook, $json);
    my @lines = sink_lines($tmp);
    is(scalar @lines, 1, 'one line written');
    my $d = eval { JSON::PP->new->decode($lines[0]) };
    ok($d, 'the line is still valid JSON after truncation') or diag $lines[0];
    like($d->{payload}, qr/truncated/, 'the truncation is marked, not silent');
};

# ----- TC-24: the ceiling writes one final record, then stops ---------------
subtest 'TC-24: the size ceiling announces itself and then stops capturing' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo(1);
    run_hook($tmp, $hook, payload('seed'));       # creates the state dir + sink
    my ($sink) = glob("$tmp/state/*-tool-check/payload-capture.jsonl");
    # Bytes: the cap is a byte size. Private mode, as the hook requires of its sink.
    write_file_bytes($sink, must_read_bytes($sink) . 'x' x (1024 * 1024), 0600);   # past CAPTURE_FILE_MAX_BYTES

    run_hook($tmp, $hook, payload('over the line'));
    my @lines = sink_lines($tmp);
    like($lines[-1], qr/capture-cap-reached/, 'a cap-reached record is written');

    run_hook($tmp, $hook, payload('and another'));
    my @after = sink_lines($tmp);
    is(scalar @after, scalar @lines, 'no further records after the cap');
    unlike(join("\n", @after), qr/and another/, 'the later payload is not captured');
};

# ----- TC-25 / TC-26: silence and fail-open ---------------------------------
subtest 'TC-25/TC-26: silent on every path, and an unwritable sink still allows' => sub {
    plan tests => 8;
    my ($tmp, $hook) = mkrepo(1);

    my ($e, $o, $err) = run_hook($tmp, $hook, payload('ls'));
    is($e, 0, 'success path: exit 0');
    is($o, '', 'success path: empty stdout');
    is($err, '', 'success path: empty stderr');

    # An unwritable sink: replace the state dir with a file so no write can land.
    my ($dir) = glob("$tmp/state/*-tool-check");
    File::Path::remove_tree($dir);
    write_file($dir, '');
    ($e, $o, $err) = run_hook($tmp, $hook, payload('ls'));
    is($e, 0, 'unwritable sink: exit 0 (never blocks the call)');
    is($o, '', 'unwritable sink: empty stdout');
    is($err, '', 'unwritable sink: empty stderr');

    # Malformed stdin.
    ($e, $o, $err) = run_hook($tmp, $hook, 'not json');
    is($o, '', 'malformed stdin: empty stdout');
    is($err, '', 'malformed stdin: empty stderr');
};

# ----- the sink is outside the repo tree ------------------------------------
subtest 'the sink lives outside the repo tree, not where an agent greps' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(1);
    run_hook($tmp, $hook, payload('export TOKEN=secret'));
    ok(!-e "$tmp/.cwf/payload-capture.jsonl", 'nothing is written under .cwf/');
    my ($f) = glob("$tmp/state/*-tool-check/payload-capture.jsonl");
    ok(defined $f && -f $f, 'the sink is in the TMPDIR state dir');
};

# ----- the sink must be OURS, not merely reachable --------------------------
# The path is derived from the repo root, so it is fully predictable, and /tmp is
# world-writable. A pre-created state dir or a pre-created regular sink file
# would otherwise collect every Bash command the user runs — credentials
# included. O_NOFOLLOW catches the symlink case and nothing else, so these two
# are the cases it misses.
subtest 'a group/other-readable state dir disables the capture' => sub {
    plan tests => 3;
    my ($tmp, $hook) = mkrepo(1);
    run_hook($tmp, $hook, payload('seed'));
    my ($dir) = glob("$tmp/state/*-tool-check");
    ok($dir && -d $dir, 'state dir created');

    chmod 0755, $dir;                       # as a foreign pre-creation would look
    my @before = sink_lines($tmp);
    my ($e, $o, $err) = run_hook($tmp, $hook, payload('export TOKEN=secret'));
    my @after = sink_lines($tmp);
    is(scalar @after, scalar @before, 'nothing captured into a world-readable dir');
    is($err, '', 'and it is still silent — refusing is not an error path');
};

subtest 'a group/other-readable sink file disables the capture' => sub {
    plan tests => 2;
    my ($tmp, $hook) = mkrepo(1);
    run_hook($tmp, $hook, payload('seed'));
    my ($sink) = glob("$tmp/state/*-tool-check/payload-capture.jsonl");
    ok($sink && -f $sink, 'sink created');

    chmod 0666, $sink;                      # a pre-created file another uid owns
    my @before = sink_lines($tmp);
    run_hook($tmp, $hook, payload('export TOKEN=secret'));
    my @after = sink_lines($tmp);
    is(scalar @after, scalar @before,
       'nothing appended to a sink that is not private to us');
};

# ----- a relative TMPDIR must not put the sink inside the repo --------------
# DD9 required the sink path be validated absolute. That guard was dropped when
# the plan moved to the scratch helpers and not reinstated when the sink moved
# back, so it is pinned here. A relative TMPDIR resolves against the hook's cwd —
# which is the repo root — putting a file of captured credentials exactly where
# DD9 refused to put it, in the tree that reviewer subagents Grep.
subtest 'a relative TMPDIR falls back to /tmp rather than landing in the repo' => sub {
    plan tests => 4;
    my ($tmp, $hook) = mkrepo(1);
    {
        local $ENV{PERL5LIB} =
            "$REPO/.cwf/lib" . (defined $ENV{PERL5LIB} ? ":$ENV{PERL5LIB}" : '');
        local $ENV{TMPDIR} = 'relative-not-absolute';
        run_cmd({ chdir => $tmp, stdin => payload('export TOKEN=secret') }, $hook);
    }
    ok(!-e "$tmp/relative-not-absolute",
       'no sink directory created relative to the repo root');
    my @stray = glob("$tmp/*-tool-check");
    is(scalar @stray, 0, 'and none anywhere else inside the repo tree');
  SKIP: {
        use filetest 'access';    # plain -w says yes on a read-only mount
        skip '/tmp is not writable here, so the hook made nothing', 2 unless -w '/tmp';
        # By the hook's own state_dir rule. Nothing else removes this one (Task 346).
        (my $dash = abs_path($tmp)) =~ s{[^A-Za-z0-9]+}{-}g;
        my $made = "/tmp/$dash-tool-check";
        ok(-f "$made/payload-capture.jsonl", 'the capture is under /tmp');
        remove_tree($made);
        ok(!-e $made, 'and is removed');
    }
};

# ----- the two state_dir derivations must not drift -------------------------
# c-design-plan.md predicted this exact hazard when it proposed moving state_dir
# to CWF::Common ("duplicating the dashify-and-mkdir logic would let the two drift
# into different directories"). The move was correctly dropped — CWF::Common
# deliberately does not read $TMPDIR — which leaves the duplication standing, so
# this is the cheap substitute: assert the two copies agree. If they ever diverge
# the capture lands somewhere the docs do not name, silently.
subtest 'the capture and tool-check hooks derive the SAME state dir' => sub {
    plan tests => 2;
    my $extract = sub {
        my ($path) = @_;
        my $body = must_read_text($path);
        $body =~ /sub state_dir \{(.*?)\n\}/s or return undef;
        my $src = $1;
        $src =~ s/^\s+//mg;
        $src =~ s/^#.*$//mg;                 # comments may differ; code may not
        $src =~ s/;\s+#.*$/;/mg;             # ...including trailing ones
        $src =~ s/\n+/\n/g;
        return $src;
    };
    my $a = $extract->("$REPO/.cwf/scripts/hooks/pretooluse-payload-capture");
    my $b = $extract->("$REPO/.cwf/scripts/hooks/pretooluse-bash-tool-check");
    ok(defined $a && defined $b, 'both hooks define state_dir');
    is($a, $b, 'the two derivations are character-identical once comments are stripped');
};

done_testing();
