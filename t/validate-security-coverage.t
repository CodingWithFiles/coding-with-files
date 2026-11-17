#!/usr/bin/env perl
#
# validate-security-coverage.t - Coverage guard for .cwf/security/script-hashes.json
#
# Asserts every executable file under .cwf/scripts/command-helpers/** and
# .cwf/scripts/hooks/ is registered in the integrity manifest. No shebang
# filter — every executable script must be registered, regardless of language.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Find;
use File::Spec;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP;
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();

CWFTest::Fixtures::tap_utf8();

my $repo = "$FindBin::Bin/..";

# Every entry hashref in the manifest, from every file-map section — the one
# reader in this file, so a second invariant over the same data does not bring a
# second copy of the open/decode/iterate block with it.
sub manifest_entries {
    my ($path) = @_;
    my $json = CWFTest::Fixtures::must_read_json($path);
    my @entries;
    for my $section (sort keys %$json) {
        next unless ref $json->{$section} eq 'HASH';
        for my $key (sort keys %{ $json->{$section} }) {
            my $entry = $json->{$section}{$key};
            next unless ref $entry eq 'HASH' && defined $entry->{path};
            push @entries, $entry;
        }
    }
    return @entries;
}

sub load_manifest {
    my ($path) = @_;
    my %registered;
    $registered{ $_->{path} } = 1 for manifest_entries($path);
    return \%registered;
}

sub walk_files {
    my ($root) = @_;
    my @files;
    return @files unless -d $root;
    find({
        no_chdir => 1,
        wanted   => sub {
            return if -d $_;
            return if -l $_;
            return unless -f $_;
            push @files, $_;
        },
    }, $root);
    return sort @files;
}

sub rel_to_repo { File::Spec->abs2rel($_[0], $repo) }

my $registered = load_manifest("$repo/.cwf/security/script-hashes.json");

# Walk command-helpers once and partition: top-level files vs files inside a
# `<name>.d/` subcommand directory. Files in non-`.d/` subdirectories are
# deliberately out of scope.
my $helpers_root = "$repo/.cwf/scripts/command-helpers";
my (@top_level, @subd);
for my $abs (walk_files($helpers_root)) {
    my $tail = $abs;
    $tail =~ s{^\Q$helpers_root\E/}{};
    if ($tail !~ m{/}) {
        push @top_level, $abs;
    } elsif ($tail =~ m{^[^/]+\.d/}) {
        push @subd, $abs;
    }
}

#==============================================================================
# TC-C1: Top-level command-helpers registered
#==============================================================================

subtest 'TC-C1: top-level command-helpers registered' => sub {
    plan tests => scalar(@top_level) + 1;
    ok(scalar(@top_level) > 0, 'found at least one top-level command-helper');
    for my $abs (@top_level) {
        my $rel = rel_to_repo($abs);
        ok($registered->{$rel}, "registered: $rel");
    }
};

#==============================================================================
# TC-C2: .d/ subcommands registered
#==============================================================================

subtest 'TC-C2: .d/ subcommands registered' => sub {
    plan tests => scalar(@subd) + 1;
    ok(scalar(@subd) > 0, 'found at least one .d/ subcommand');
    for my $abs (@subd) {
        my $rel = rel_to_repo($abs);
        ok($registered->{$rel}, "registered: $rel");
    }
};

#==============================================================================
# TC-C3: hooks registered
#==============================================================================

subtest 'TC-C3: hooks registered' => sub {
    my @files = walk_files("$repo/.cwf/scripts/hooks");
    plan tests => scalar(@files) + 1;
    ok(scalar(@files) > 0, 'found at least one hook');
    for my $abs (@files) {
        my $rel = rel_to_repo($abs);
        ok($registered->{$rel}, "registered: $rel");
    }
};

#==============================================================================
# TC-U4: walker skips symlinks (self-contained fixture)
#==============================================================================

subtest 'TC-U4: walker skips symlinks' => sub {
    plan tests => 2;
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/sub");
    CWFTest::Fixtures::write_file("$tmp/sub/real-file", "real\n");
    my $linked = symlink("$tmp/sub/real-file", "$tmp/sub/link-file");
    SKIP: {
        skip 'symlink not supported on this platform', 2 unless $linked;
        my @rel = map { File::Spec->abs2rel($_, $tmp) } walk_files($tmp);
        my %seen = map { $_ => 1 } @rel;
        ok($seen{'sub/real-file'}, 'real file is included');
        ok(!$seen{'sub/link-file'}, 'symlink is skipped');
    }
};

# Every recorded `permissions` value carries owner bits only. This is the
# property the ceiling model rests on: git preserves nothing but the execute
# bit, so a checkout lands a file at `0666 & ~umask`, and clamping that yields
# the recorded mode EXACTLY — under any umask — precisely when the recorded mode
# has no group or other bits. A recorded 0444 is unreachable under `umask 0077`,
# which is how the suite came to be conditionally green for eight backlog
# entries.
#
# Umask-independent, so it holds in both checkout arms, and it fires the moment
# a future recorded value regains a group or other bit. It does NOT replace the
# two-umask run; it removes the need to repeat that run to catch the next mode
# change.
subtest 'every recorded permissions value is owner-only' => sub {
    my @recorded = grep { defined $_->{permissions} }
                   manifest_entries("$repo/.cwf/security/script-hashes.json");
    plan tests => 1 + scalar @recorded;
    ok(@recorded >= 1, 'the manifest records at least one permissions value');
    for my $e (@recorded) {
        is(oct($e->{permissions}) & 077, 0,
           "$e->{path}: recorded $e->{permissions} carries owner bits only");
    }
};

# Task 309 (c- D6): every recorded owner-execute bit equals the execute bit git
# records for the file. A drift would make fix-security re-mode the file after
# a laydown, so an upgrade's review could no longer match it to the release and
# would quietly review it in full.
subtest 'every recorded execute bit equals its git mode' => sub {
    my @recorded = grep { defined $_->{permissions} }
                   manifest_entries("$repo/.cwf/security/script-hashes.json");
    my (undef, $staged) = CWFTest::Fixtures::run_cmd({ chdir => $repo }, 'git', 'ls-files', '-s', '-z');
    my %mode = map { /\A(\d{6}) \S+ \d+\t(.+)\z/s ? ($2 => $1) : () } split /\0/, $staged;
    my @tracked = grep { defined $mode{ $_->{path} } } @recorded;
    plan tests => 1 + scalar @tracked;
    ok(@tracked >= 1, 'at least one recorded file is tracked here');
    for my $e (@tracked) {
        is((oct($e->{permissions}) & 0100) ? 1 : 0, $mode{ $e->{path} } eq '100755' ? 1 : 0,
           "$e->{path}: recorded $e->{permissions}, git $mode{ $e->{path} }");
    }
};

done_testing();
