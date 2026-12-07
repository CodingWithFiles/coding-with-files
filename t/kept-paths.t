#!/usr/bin/env perl
# CWF::KeptPaths (Task 313.3, c- D1): the matcher shape, the lstat walk, the
# release check, and drift against the two places the kept set comes from.
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file write_file);
use CWF::KeptPaths qw(runtime_matchers lock_matchers layer_paths present is_runtime release_hits);
use CWF::Upstream ();
CWFTest::Fixtures::tap_utf8();

my $root = "$FindBin::Bin/..";
my $MANIFEST = read_file("$root/.cwf/install-manifest.json");

sub manifest_with {
    my (@lines) = @_;
    my $j = JSON::PP->new->canonical;
    return $j->encode({ artefacts => [{ id => 'gitignore-entries', lines => \@lines }] });
}

subtest 'drift: matchers are the manifest gitignore lines under the four directories' => sub {
    my $data = JSON::PP->new->decode(CWF::IO::decode_text($MANIFEST, 'the manifest'));
    my ($e) = grep { $_->{id} eq 'gitignore-entries' } @{ $data->{artefacts} };
    my %dest = map { $_ => 1 } CWF::Upstream::dests();
    my @want = grep { $dest{ (split m{/})[0] } } @{ $e->{lines} };
    is_deeply([ map { join '/', @$_ } @{ runtime_matchers($MANIFEST) } ], \@want, 'same lines');
    ok(scalar(grep { $_ eq '.cwf/.update.lock' } @want), 'the update lock is a runtime file');
};

subtest 'drift: layer paths are the hook\'s checked-in layers for each plugin' => sub {
    my $hook = read_file("$root/.cwf/scripts/hooks/pretooluse-bash-tool-check");
    my ($list) = $hook =~ /use constant PLUGINS => \[(.*?)\];/s or return fail('PLUGINS not found');
    my @dirs;
    for my $pkg ($list =~ /'([\w:]+)'/g) {
        (my $file = "$pkg.pm") =~ s{::}{/}g;
        require $file;
        my $id = $pkg->can('PLUGIN_ID') ? $pkg->PLUGIN_ID : undef;
        ok(defined $id, "$pkg has an id") or next;
        next if $pkg->can('ALWAYS_ON') && $pkg->ALWAYS_ON;   # reads no layer (Task 317)
        push @dirs, $id eq 'bash-rules' ? 'bash' : $id;   # plugin_dir's one mapping
    }
    like($hook, qr/return \$id eq 'bash-rules' \? 'bash' : \$id;/, 'plugin_dir maps as assumed');
    like($hook, qr{"\$root/\.cwf/tool-check/\$plugin_dir/settings\.json"}, 'the checked-in layer path');
    is_deeply([ layer_paths() ], [ map { ".cwf/tool-check/$_/settings.json" } @dirs ], 'same layers');
};

subtest 'matcher shape' => sub {
    is_deeply(runtime_matchers(manifest_with('.cwf/a', '.cwf/t/*/s.json', 'other/x', '/abs')),
              [['.cwf', 'a'], ['.cwf', 't', '*', 's.json'], ['.cwf', '.update.lock']],
              'kept: plain and one-component *; others skipped; the update lock always');
    ok(!eval { runtime_matchers(manifest_with('/.cwf/task-stack')); 1 },
       'an anchored line under the four directories is refused, not skipped');
    for my $bad ('.cwf/../x', '.cwf/./x', '.cwf//x', '.cwf/x/', ".cwf/a'b", '.cwf/a b', '.cwf/$x',
                 '.cwf/**', '.cwf/a*', '.cwf/[ab]', '.cwf/a?') {
        ok(!eval { runtime_matchers(manifest_with($bad)); 1 }, "refuses " . $bad);
    }
    ok(!eval { runtime_matchers('{not json'); 1 }, 'refuses a manifest that does not parse');
    is_deeply(runtime_matchers(JSON::PP->new->encode({ artefacts => [] })), lock_matchers(),
              'no gitignore-entries: the update lock only');
};

subtest 'is_runtime' => sub {
    my $m = runtime_matchers($MANIFEST);
    ok(is_runtime('.cwf/task-stack', $m), 'task stack');
    ok(is_runtime('.cwf/tool-check/bash/settings.local.json', $m), 'one component under *');
    ok(!is_runtime('.cwf/tool-check/a/b/settings.local.json', $m), 'not two components');
    ok(!is_runtime('.cwf/task-stack.old', $m), 'not a sibling');
    ok(!is_runtime('.cwf/tool-check//settings.local.json', $m), 'not an empty component');
};

subtest 'present: types, leading components, * expansion' => sub {
    my $m = runtime_matchers($MANIFEST);
    my $d = tempdir(CLEANUP => 1);
    mkdir "$d/.cwf"; mkdir "$d/.cwf/tool-check"; mkdir "$d/.cwf/tool-check/bash";
    mkdir "$d/.cwf/tool-check/x*y";
    write_file("$d/.cwf/task-stack", "a\n");
    write_file("$d/.cwf/tool-check/bash/settings.json", "{}\n");
    write_file("$d/.cwf/tool-check/x*y/settings.local.json", "{}\n");
    symlink '/etc/hostname', "$d/.cwf/task-stack.lock" or die $!;
    mkdir "$d/.cwf/sandbox-violations.log";
    my $p = present($d, $m);
    is($p->{'.cwf/task-stack'}{type}, 'file', 'a file');
    is($p->{'.cwf/task-stack.lock'}{type}, 'link', 'a link, not followed');
    is($p->{'.cwf/sandbox-violations.log'}{type}, 'dir', 'a directory');
    is($p->{'.cwf/tool-check/bash/settings.json'}{type}, 'file', 'a layer');
    ok($p->{'.cwf/tool-check/x*y/settings.local.json'}{leaf}, 'a glob-character name, itself only');
    ok(!exists $p->{'.cwf/.update.lock'}, 'absent is absent');

    my $l = tempdir(CLEANUP => 1);
    symlink $d, "$l/.cwf" or die $!;
    is_deeply(present($l, $m), { '.cwf' => { type => 'link', leaf => 0 } },
              'a .cwf link is reported as itself and not followed');

    my $f = tempdir(CLEANUP => 1);
    mkdir "$f/.cwf"; write_file("$f/.cwf/tool-check", "x\n");
    is_deeply(present($f, $m)->{'.cwf/tool-check'}, { type => 'other', leaf => 0 },
              'a file where a directory is expected');
};

subtest 'release_hits maps kept paths back through the pairs' => sub {
    my $m = runtime_matchers($MANIFEST);
    my $c = tempdir(CLEANUP => 1);
    mkdir "$c/.cwf"; mkdir "$c/.claude"; mkdir "$c/.claude/skills";
    write_file("$c/.cwf/version", "x\n");
    is_deeply([ release_hits($c, $m, CWF::Upstream::source_pairs()) ], [], 'a clean release');
    mkdir "$c/.cwf/tool-check"; mkdir "$c/.cwf/tool-check/bash";
    write_file("$c/.cwf/tool-check/bash/settings.local.json", "{}\n");
    write_file("$c/.cwf/tool-check/bash/settings.json", "{}\n");
    is_deeply([ release_hits($c, $m, CWF::Upstream::source_pairs()) ],
              ['.cwf/tool-check/bash/settings.json', '.cwf/tool-check/bash/settings.local.json'],
              'a runtime file and a layer, by source path');
    my $s = tempdir(CLEANUP => 1);
    mkdir "$s/.cwf"; symlink '/etc', "$s/.cwf/tool-check" or die $!;
    is_deeply([ release_hits($s, $m, CWF::Upstream::source_pairs()) ], ['.cwf/tool-check'],
              'a link at a leading component is a hit, not followed');
};

subtest 'the repo tracks no kept path, so its own releases pass the check' => sub {
    my ($rc, $out) = CWFTest::Fixtures::run_cmd({}, 'git', '-C', $root, 'ls-files', '-z', '--',
        '.cwf/tool-check', '.cwf/task-stack', '.cwf/.update.lock');
    is($rc, 0, 'git ls-files ran');
    my @tracked = grep { length } split /\0/, $out;
    is_deeply(\@tracked, [], 'nothing tracked at a kept path');
};

done_testing();
