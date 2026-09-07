#!/usr/bin/env perl
#
# security-review-changeset-adapters.t — TC-26 and TC-27 (Task 272).
#
# The two delegating adapters in security-review-changeset hold that file's
# failure policy: capture_git aborts, capture_git_soft degrades and discards.
# The property under test is the one the implementation-plan security lens
# raised and that no other case reaches: they branch on `$code != 0`, NOT on
# `$code > 0`.
#
# Why that distinction is worth a file of its own. `> 0` would read -1 (fork
# failed) and -2 (signalled) as SUCCESS. The adapter would return empty output,
# the helper would write a zero-body changeset, and security-review-classify
# records a zero-body changeset as `no findings: empty changeset` — a git
# failure laundered into a clean security review. That is the one direction
# NFR5 forbids.
#
# THIS FILE DELIBERATELY DOES NOT RUN security-review-changeset.
# An earlier version of TC-26 did, with a stub git on PATH, and it destroyed the
# live phase's reviewer reports: the helper owns the changeset-family run
# boundary and sweeps the current phase's `.out` files as its first act. It has
# no scratch-dir override, so there is no way to invoke it from a test without
# writing into the real per-task scratch. The two halves of the property are
# therefore asserted separately — the shared function's behaviour for real, and
# the adapters' branch structurally — and the gap between them is stated in
# g-testing-exec.md rather than papered over.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use File::Temp ();
use Cwd ();

use CWF::Common ();

my $ROOT   = Cwd::abs_path("$FindBin::Bin/..");
my $SCRIPT = "$ROOT/.cwf/scripts/command-helpers/security-review-changeset";

# NOT skip_all. The helper is a committed repo invariant, not an optional
# dependency, so an absent one is a failure — a skip here would turn this file
# green on the day the thing it guards stops existing, and the property it
# guards is the difference between catching a signalled git and laundering it
# into `no findings: empty changeset`.
die "security-review-changeset is missing from the tree: $SCRIPT\n" unless -f $SCRIPT;

sub _slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "open $path: $!";
    my $c = do { local $/; <$fh> };
    close $fh;
    return $c;
}

# The body of a named sub, with #-comments removed.
#
# Comments are stripped because the assertions below are about CODE. The
# aborting adapter's own comment reads "`!= 0`, never `> 0`" — so matching over
# the raw region means one clarifying edit to that comment ("never `$code > 0`")
# fails the test against correct code, and the test would be measuring prose.
#
# The extraction is line-based rather than a lazy regex bounded by `\n}`: that
# form depends on the closing brace sitting at column 0, so reindenting the sub
# would silently change what is asserted rather than fail loudly.
sub _sub_body {
    my ($src, $name) = @_;
    my @lines = split /^/, $src;
    my ($start, $indent);
    for my $i (0 .. $#lines) {
        next unless $lines[$i] =~ /\A(\s*)sub\s+\Q$name\E\s*\{/;
        ($start, $indent) = ($i, length $1);
        last;
    }
    return undef unless defined $start;
    for my $i ($start + 1 .. $#lines) {
        next unless $lines[$i] =~ /\A\s{$indent}\}\s*\z/;
        my $body = join '', @lines[ $start + 1 .. $i - 1 ];
        $body =~ s/^\s*#.*$//mg;
        return $body;
    }
    return undef;
}

subtest 'TC-26/27: the shared function really does hand back a partial capture on a signal' => sub {
    plan tests => 3;

    # The premise both adapters exist to handle, driven for real: a child killed
    # mid-write returns bytes AND a failure code. An adapter that tested `> 0`
    # would take this for success and pass the truncated bytes on.
    my $tmp = File::Temp->newdir(CLEANUP => 1);
    my $bin = "$tmp/bin";
    mkdir($bin) or die "mkdir $bin: $!";
    open my $fh, '>', "$bin/git" or die "open stub: $!";
    print { $fh } "#!/usr/bin/env perl\n\$| = 1;\nprint \"half a diff\";\nkill 'TERM', \$\$;\nsleep 5;\n";
    close $fh or die "close stub: $!";
    chmod 0700, "$bin/git" or die "chmod stub: $!";

    local $ENV{PATH} = "$bin:$ENV{PATH}";
    my ($out, $code, $detail) = CWF::Common::capture_git({ stderr => 'discard' }, 'diff');
    is($code, -2, 'a signalled child is -2');
    is($detail, 15, 'and the signal number is carried');
    is($out, 'half a diff',
       'with the partial bytes returned — which is why an adapter must discard them');
};

subtest 'TC-26: the aborting adapter branches on `!= 0`, and then aborts' => sub {
    plan tests => 4;

    my $abort = _sub_body(_slurp($SCRIPT), 'capture_git');
    ok(defined $abort, 'the aborting adapter is present');

    like($abort, qr/\$code\s*!=\s*0/, 'it tests `!= 0`');
    unlike($abort, qr/\$code\s*>\s*0/, 'and never `> 0`, which would read -1 and -2 as success');
    # Branching correctly and then RETURNING is not the property AC3 names. An
    # adapter that warned and carried on would pass the two assertions above and
    # still hand an empty capture to the changeset writer.
    like($abort, qr/\bexit\s+1\b/, 'and it aborts rather than returning');
};

subtest 'TC-27: the soft adapter discards output on any non-zero code' => sub {
    plan tests => 3;

    my $soft = _sub_body(_slurp($SCRIPT), 'capture_git_soft');
    ok(defined $soft, 'the soft adapter is present');

    like($soft, qr/\$code\s*==\s*0/, 'success is `== 0`, so every other value degrades');
    # The empty-string return is the refusal to hand back a truncated diff, which
    # the first subtest just showed the shared function is capable of producing.
    like($soft, qr/\(\s*''\s*,\s*0\s*\)/, "and failure returns ('', 0) — the partial is thrown away");
};

done_testing();
