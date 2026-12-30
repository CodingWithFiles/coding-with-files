#!/usr/bin/env perl
#
# cwf-source-home-form.t — Task 321. A cwf_source recorded with the home as `~`
# (by `cwf-manage source-record`, or by the privacy step) resolves back to the
# same directory; a form that cannot be resolved stops with one message.
#
# The home is pinned through CWF::ReportPreserve's $HOME_OF (in-process) or
# CWFTest::PrivacyHome (child processes), never $HOME.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use Cwd ();
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWFTest::Fixtures ();
use CWF::IO qw(decode_text encode_text);
use CWF::ReportPreserve qw(source_form home_locations private_locations normalise_paths);
CWFTest::Fixtures::tap_utf8();

my $REPO_ROOT = Cwd::realpath("$FindBin::Bin/..");
my $SCRIPT    = "$REPO_ROOT/.cwf/scripts/cwf-manage";
my $INSTALL   = "$REPO_ROOT/scripts/install.bash";
my $TLIB      = "$FindBin::Bin/lib";

do $SCRIPT;
die "Failed to load $SCRIPT: $@" if $@;
{
    no warnings 'redefine', 'once';
    *main::die_msg = sub { die "[CWF] ERROR: @_\n" };
}

# A temp home: real directory R, symlink H to it.
my $BASE = Cwd::realpath(tempdir(CLEANUP => 1));
my $R    = "$BASE/real-home";
my $H    = "$BASE/home";
mkdir $R or die "mkdir $R: $!";
symlink($R, $H) or die "symlink: $!";

# source-record in a child, home pinned. Returns (rc, stdout bytes, stderr).
sub source_record {
    my ($home, @args) = @_;
    # CWFTest::Fixtures pins every child's home through this variable.
    local $ENV{CWFTEST_PRIVACY_HOME} = $home;
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd_bytes(
        { chdir => $REPO_ROOT },
        'perl', "-I$TLIB", "-MCWFTest::PrivacyHome", $SCRIPT, 'source-record', @args);
    $out =~ s/\n\z// if defined $out;
    return ($rc, $out, $err);
}

sub resolve_record {
    my ($home, $record_bytes) = @_;
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    local %ENV = %ENV;
    delete $ENV{CWF_SOURCE};
    # .cwf/version is read with read_text: the record reaches resolve_source decoded.
    my %v = (cwf_source => decode_text($record_bytes));
    my ($src) = main::resolve_source(\%v);
    return $src;
}

sub resolve_env {
    my ($home, $env) = @_;
    local $CWF::ReportPreserve::HOME_OF = sub { $home };
    local $ENV{CWF_SOURCE} = $env;
    my ($src) = main::resolve_source({});
    return $src;
}

# Both must exist: realpath accepts a missing last component.
sub same_dir { my ($a, $b) = @_; return -d $a && -d $b && Cwd::realpath($a) eq Cwd::realpath($b) }

# --- source_form ----------------------------------------------------------------

subtest 'source_form' => sub {
    my %want = (
        '~' => 'home', '~/x' => 'home', 'file://~' => 'home', 'file://~/x' => 'home',
        '~x' => 'other', 'file://~x' => 'other', 'https://h/~u/x' => 'other', '/a/b' => 'other',
        '{homedir}/x' => 'unresolvable', '<repo>/x' => 'unresolvable',
        '<scratch>/x' => 'unresolvable', '-~/x' => 'unresolvable',
        '/tmp/claude-{uid}/x' => 'unresolvable', '~/x/-~' => 'unresolvable',
        '/srv/x-~old' => 'other', '/tmp/cwf-~x' => 'unresolvable',
    );
    is(source_form($_), $want{$_}, "$_ is $want{$_}") for sort keys %want;
};

# --- TC-1 .. TC-6: writer -> reader -----------------------------------------------

subtest 'TC-1: recorded home forms resolve to the same directory' => sub {
    mkdir "$R/cwf" or die "mkdir: $!";
    mkdir encode_text("$R/cwf-ü") or die "mkdir: $!";
    for my $case (["$H/cwf", "$H/cwf"], [$H, $H], ["$R/cwf", "$H/cwf"],
                  [encode_text("$H/cwf-ü"), encode_text("$H/cwf-ü")],
                  ["file://$H/cwf", "file://$H/cwf"]) {
        my ($src, $dir) = @$case;
        my ($rc, $rec, $err) = source_record($H, $src);
        is($rc, 0, "source-record exits 0 for $src") or diag $err;
        is(source_form($rec), 'home', "recorded as a home form: $rec");
        my $back = resolve_record($H, $rec);
        (my $path = $back) =~ s{\Afile://}{};
        ok(same_dir($path, $src =~ s{\Afile://}{}r), "resolves to the same directory: $back");
    }
};

subtest 'TC-2/TC-3/TC-5: other sources are recorded and resolved unchanged' => sub {
    my $dashed = $H =~ s{/}{-}gr;
    for my $src ("${H}x/cwf", "$dashed/cwf", "host:$H/cwf", 'https://example.invalid/cwf.git',
                 "$BASE/elsewhere", 'rel/cwf', 'https://example.invalid/~u/cwf.git') {
        my ($rc, $rec) = source_record($H, $src);
        is($rc, 0, "exit 0: $src");
        is($rec, $src, "recorded as given: $src");
    }
    for my $src ('https://example.invalid/cwf.git', "$BASE/elsewhere", 'rel/cwf',
                 'https://example.invalid/~u/cwf.git') {
        is(resolve_record($H, $src), $src, "resolved unchanged: $src");
    }
};

subtest 'TC-4: home of / records as given with a note' => sub {
    my ($rc, $rec, $err) = source_record('/', '/x/cwf');
    is($rc, 0, 'exit 0');
    is($rec, '/x/cwf', 'recorded as given');
    like($err, qr/NOTE: the source is recorded as given/, 'notes on stderr');
};

subtest 'TC-6: a non-UTF-8 source is printed byte-for-byte' => sub {
    my $src = "$BASE/cwf-\xff";
    my ($rc, $rec) = source_record($H, $src);
    is($rc, 0, 'exit 0');
    is($rec, $src, 'bytes unchanged');
};

subtest 'a second home in the source is recorded as given' => sub {
    for my $src ("$H/a:$H/b", "$H/a//$H/b") {
        my ($rc, $rec) = source_record($H, $src);
        is($rc, 0, "exit 0: $src");
        is($rec, $src, "recorded as given: $src");
    }
};

subtest 'a release without source-record gets the resolved source recorded' => sub {
    my $root = tempdir(CLEANUP => 1);
    mkdir "$root/.cwf" or die "mkdir: $!";
    mkdir "$root/.cwf/scripts" or die "mkdir: $!";
    CWFTest::Fixtures::write_file("$root/.cwf/scripts/cwf-manage", "#!/bin/sh\nexit 1\n");
    chmod 0700, "$root/.cwf/scripts/cwf-manage" or die "chmod: $!";
    my @log;
    no warnings 'redefine', 'once';
    local *main::log_msg = sub { push @log, "@_"; return };
    local $CWF::ReportPreserve::HOME_OF = sub { $H };
    # A one-off override must not reach the record.
    local $ENV{CWF_SOURCE} = 'file:///elsewhere/mirror';
    my %v = (cwf_source => 'file://~/upstream');
    main::keep_source_readable($root, \%v);
    is($v{cwf_source}, "file://$H/upstream", 'older release: the record is expanded, not CWF_SOURCE');

    # A home whose expansion is not UTF-8 cannot be recorded as text: keep it, and say so.
    local $CWF::ReportPreserve::HOME_OF = sub { "$BASE/h\xff" };
    %v = (cwf_source => 'file://~/upstream');
    @log = ();
    main::keep_source_readable($root, \%v);
    is($v{cwf_source}, 'file://~/upstream', 'undecodable expansion: record kept');
    like("@log", qr/NOTE: this release cannot read the ~ in cwf_source/, 'and the NOTE is logged');

    # An unknown home must take the NOTE, not stop the update part-way.
    local $CWF::ReportPreserve::HOME_OF = sub { '' };
    %v = (cwf_source => 'file://~/upstream');
    @log = ();
    main::keep_source_readable($root, \%v);
    is($v{cwf_source}, 'file://~/upstream', 'unknown home: record kept');
    like("@log", qr/NOTE: this release cannot read the ~ in cwf_source/, 'and the NOTE is logged');

    CWFTest::Fixtures::write_file("$root/.cwf/scripts/cwf-manage", "#!/bin/sh\nexit 0\n");
    chmod 0700, "$root/.cwf/scripts/cwf-manage" or die "chmod: $!";
    %v = (cwf_source => 'file://~/upstream');
    main::keep_source_readable($root, \%v);
    is($v{cwf_source}, 'file://~/upstream', 'a release with source-record keeps the ~ form');
};

subtest 'the version file refuses a value holding a line break' => sub {
    my $root = tempdir(CLEANUP => 1);
    mkdir "$root/.cwf" or die "mkdir: $!";
    eval { main::write_version_file($root, cwf_source => "/a\ncwf_method=x") };
    like($@, qr/holds a line break/, 'a newline is refused');
    ok(!-e "$root/.cwf/version", 'nothing written');
    # A CR splits no line for any reader, and a record holding one must not strand a resume.
    eval { main::write_version_file($root, cwf_source => "/a\rb") };
    is($@, '', 'a carriage return is written');
    my %back = main::read_version_file($root);
    is($back{cwf_source}, "/a\rb", 'and reads back unchanged');
};

subtest 'source-record usage' => sub {
    my ($rc) = source_record($H);
    is($rc, 2, 'no argument exits 2');
    ($rc) = source_record($H, 'a', 'b');
    is($rc, 2, 'two arguments exit 2');
};

# --- TC-7 .. TC-11: reader -------------------------------------------------------

subtest 'TC-7: home forms resolve from the record and from CWF_SOURCE' => sub {
    for my $f (['file://~/cwf', "file://$H/cwf"], ['~/cwf', "$H/cwf"], ['file://~', "file://$H"]) {
        is(resolve_record($H, $f->[0]), $f->[1], "record $f->[0]");
        is(resolve_env($H, $f->[0]), $f->[1], "env $f->[0]");
    }
    my $tail = encode_text('~/cwf-ü');
    is(resolve_env($H, $tail), "$H/" . encode_text('cwf-ü'), 'env, non-ASCII tail');
};

my $FR5 = qr/The CwF source .* \(from: (?:\.cwf\/version|CWF_SOURCE env var)\) cannot be used here: .*Set CWF_SOURCE/;

subtest 'TC-8: unresolvable forms stop with FR5' => sub {
    for my $v ('{homedir}/x', '<repo>/x', '<scratch>/x', '-~/x', '/tmp/claude-{uid}/x', '~/x/-~') {
        eval { resolve_record($H, $v) };
        like($@, $FR5, "record $v");
        like($@, qr/\(from: \.cwf\/version\)/, "names the origin: $v");
        eval { resolve_env($H, $v) };
        like($@, qr/\(from: CWF_SOURCE env var\)/, "env $v");
    }
};

subtest 'TC-9: a home form with no usable home stops with FR5' => sub {
    for my $home ('', 'rel/home', '/') {
        eval { resolve_record($home, '~/cwf') };
        like($@, $FR5, "home '$home'");
    }
};

subtest 'TC-10: a dash-led source stops before any git call' => sub {
    eval { resolve_env($H, '--upload-pack=touch pwned') };
    like($@, qr/it starts with "-"/, 'env refused');
    eval { resolve_record($H, '-x') };
    like($@, qr/it starts with "-"/, 'record refused');
};

subtest 'TC-11: control bytes are escaped in messages' => sub {
    eval { resolve_record($H, "-\e[31m") };
    unlike($@, qr/\e/, 'no raw ESC in the FR5 message');
    like($@, qr/\\x\{1b\}/, 'ESC shown escaped');
    my $repo = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::run_cmd({}, 'git', 'init', '-q', $repo);
    mkdir "$repo/.cwf" or die "mkdir: $!";
    CWFTest::Fixtures::write_file("$repo/.cwf/version", "cwf_source=/x\e[2J\n");
    my (undef, $out) = CWFTest::Fixtures::run_cmd({ chdir => $repo, stderr => 'merge' },
                                                 'perl', $SCRIPT, 'status');
    unlike($out, qr/\e/, 'status prints no raw ESC');
    like($out, qr/Source:\s+\/x\\x\{1b\}/, 'status shows it escaped');
};

# --- TC-12: the privacy step is unchanged ---------------------------------------

subtest 'TC-12: private_locations with a / home warns, does not refuse' => sub {
    my @warn;
    local $SIG{__WARN__} = sub { push @warn, @_ };
    local $CWF::ReportPreserve::HOME_OF = sub { '/' };
    my ($locs, $why) = private_locations($REPO_ROOT);
    ok($locs, 'not refused') or diag $why;
    # The scratch parent is listed once or twice (as given, and as its realpath if that differs).
    my %kinds = map { $_->{kind} => 1 } @{ $locs // [] };
    is_deeply([sort keys %kinds], [qw(repo scratch)], 'repo and scratch entries only');
    like("@warn", qr/the home directory is \//, 'warns');

    local $CWF::ReportPreserve::HOME_OF = sub { '' };
    my (undef, $w2, $d2) = private_locations($REPO_ROOT);
    is($w2, 'location-undetermined', 'an empty home refuses');
    like($d2, qr/user database could not be read/, "today's detail");

    # realpath accepts a missing last component, so the parent is missing too.
    local $CWF::ReportPreserve::HOME_OF = sub { "$BASE/no-such/home" };
    my (undef, $w3, $d3) = private_locations($REPO_ROOT);
    is($w3, 'location-undetermined', 'an unresolvable home refuses');
    like($d3, qr/cannot resolve the home directory/, "today's detail");
};

subtest 'home_locations' => sub {
    local $CWF::ReportPreserve::HOME_OF = sub { $H };
    my ($locs) = home_locations();
    my %lit = map { $_->{literal} => $_->{kind} } @$locs;
    is($lit{$H}, 'home', 'the home as given');
    is($lit{$R}, 'home', 'and its realpath');
    is(normalise_paths("$R/x", $locs, literals_only => 1), '~/x', 'normalises the realpath');
    local $CWF::ReportPreserve::HOME_OF = sub { '/' };
    my (undef, $why) = home_locations();
    is($why, 'home-is-root', 'a / home has no entries');
};

# --- TC-14 .. TC-17: installer integration --------------------------------------

my (undef, $bash_ok) = CWFTest::Fixtures::run_cmd({}, 'bash', '-c', 'echo "$BASH_VERSINFO"');
chomp $bash_ok if defined $bash_ok;
SKIP: {
    skip 'bash 4+ required for install.bash', 1 unless defined $bash_ok && $bash_ok >= 4;

    local $ENV{GIT_AUTHOR_NAME}     = 'CWF Test';
    local $ENV{GIT_AUTHOR_EMAIL}    = 'test@example.invalid';
    local $ENV{GIT_COMMITTER_NAME}  = 'CWF Test';
    local $ENV{GIT_COMMITTER_EMAIL} = 'test@example.invalid';
    # install.bash reads the user's own list under $HOME, so it may not see the real one.
    local $ENV{HOME} = tempdir(CLEANUP => 1);

    my $run = sub {
        my ($dir, @cmd) = @_;
        return CWFTest::Fixtures::run_cmd({ chdir => $dir, stderr => 'merge' }, @cmd);
    };
    my $git = sub {
        my ($dir, @a) = @_;
        my ($rc, $out) = $run->($dir, 'git', @a);
        die "git @a: $out" if $rc;
        return $out;
    };
    my $upstream = "$H/upstream";
    mkdir $upstream or die "mkdir: $!";
    $git->($upstream, 'init', '-q');
    system('cp', '-rp', "$REPO_ROOT/$_", "$upstream/$_") == 0 or die "cp $_" for qw(scripts .cwf);
    CWFTest::Fixtures::strip_runtime_files($upstream);
    mkdir "$upstream/.claude" or die "mkdir: $!";
    system('cp', '-rp', "$REPO_ROOT/.claude/$_", "$upstream/.claude/$_") == 0 or die "cp $_"
        for qw(skills rules agents);
    $git->($upstream, 'add', '-A');
    $git->($upstream, 'commit', '-q', '-m', 'release v0.0.1');
    $git->($upstream, 'tag', 'v0.0.1');

    my $n = 0;
    my $consumer = sub {
        my $c = "$BASE/consumer" . ++$n;
        mkdir $c or die "mkdir: $!";
        $git->($c, 'init', '-q');
        CWFTest::Fixtures::write_file("$c/README.md", "consumer\n");
        $git->($c, 'add', 'README.md');
        $git->($c, 'commit', '-q', '-m', 'initial');
        return $c;
    };
    my $install = sub {
        my ($c, $source, %o) = @_;
        local $ENV{CWF_METHOD} = 'copy';
        local $ENV{CWF_SOURCE} = $source;
        local $ENV{CWF_REF}    = 'v0.0.1';
        local $ENV{CWFTEST_PRIVACY_HOME} = $H;
        local $ENV{PERL5OPT}   = "-I$TLIB -MCWFTest::PrivacyHome" . ($o{perl5opt} // '');
        return $run->($c, 'bash', $INSTALL);
    };
    my $recorded = sub {
        my ($c) = @_;
        my $v = CWFTest::Fixtures::read_file("$c/.cwf/version");
        return $v =~ /^cwf_source=(.*)$/m ? $1 : undef;
    };

    subtest 'TC-14: a fresh install records the home form' => sub {
        my $c = $consumer->();
        my ($rc, $out) = $install->($c, "file://$H/upstream");
        is($rc, 0, 'install succeeds') or diag $out;
        is($recorded->($c), 'file://~/upstream', 'cwf_source=file://~/upstream');
        unlike(CWFTest::Fixtures::read_file("$c/.cwf/version"), qr/\Q$BASE\E/, 'no home path in the record');
    };

    subtest 'TC-15: source-record failing leaves the source as given, with a NOTE' => sub {
        my $c = $consumer->();
        my $fail = tempdir(CLEANUP => 1);
        CWFTest::Fixtures::write_file("$fail/FailSourceRecord.pm",
            "package FailSourceRecord; exit 1 if \$0 =~ /cwf-manage\\z/ && (\$ARGV[0] // '') eq 'source-record'; 1;\n");
        my ($rc, $out) = $install->($c, "file://$H/upstream", perl5opt => " -I$fail -MFailSourceRecord");
        is($rc, 0, 'install completes') or diag $out;
        is($recorded->($c), "file://$H/upstream", 'recorded as given');
        like($out, qr/NOTE: cwf_source is recorded as given/, 'prints the NOTE');
    };

    subtest 'TC-16: the installer refuses home-form, dash-led and newline sources' => sub {
        for my $src ('~/x', 'file://~/x', '-x', "/a\nb") {
            my $c = $consumer->();
            my ($rc, $out) = $install->($c, $src);
            isnt($rc, 0, 'refused: ' . ($src =~ s/\n/\\n/r));
            like($out, qr/The CwF source cannot be used here: .*Set CWF_SOURCE/, 'FR5 wording');
            unlike($out, qr/Cloning CWF source/, 'before the clone');
        }
    };

    subtest 'TC-17: update from a file://~ record succeeds and keeps the record' => sub {
        my $c = $consumer->();
        my ($rc, $out) = $install->($c, "file://$H/upstream");
        is($rc, 0, 'install') or diag $out;
        CWFTest::Fixtures::write_file("$c/.gitignore", ".cwf/.update.lock\n");
        $git->($c, 'add', '-A');
        $git->($c, 'commit', '-q', '-m', 'install CWF');
        local $ENV{CWF_UPGRADE_RESOLVE} = 'new';
        local $ENV{CWFTEST_PRIVACY_HOME} = $H;
        local $ENV{PERL5OPT} = "-I$TLIB -MCWFTest::PrivacyHome";
        my ($urc, $uout) = $run->($c, "$c/.cwf/scripts/cwf-manage", 'update', 'v0.0.1');
        is($urc, 0, 'update succeeds') or diag $uout;
        like($uout, qr/Cloning CWF source from file:\/\/\Q$H\E\/upstream/, 'names the absolute source');
        is($recorded->($c), 'file://~/upstream', 'record unchanged');
    };
}

done_testing();
