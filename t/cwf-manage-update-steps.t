#!/usr/bin/env perl
#
# cwf-manage-update-steps.t — Task 313.3: the resume marker's kept-path record
# (c- D7), the restore lines (D5), the steps left after an update (D6) and the
# removal lines for kept files an update created (D3). Loads cwf-manage via do().
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWFTest::Fixtures qw(read_file write_file tap_utf8);
use CWF::KeptPaths ();
tap_utf8();

my $ROOT   = File::Spec->catdir($FindBin::Bin, '..');
my $SCRIPT = File::Spec->catfile($ROOT, '.cwf', 'scripts', 'cwf-manage');

do $SCRIPT;
die "Failed to load $SCRIPT: $@" if $@;
{
    no warnings 'redefine', 'once';
    *main::die_msg = sub { die "[CWF] ERROR: @_\n" };
}

my $M = CWF::KeptPaths::runtime_matchers(read_file("$ROOT/.cwf/install-manifest.json"));

# The lines cwf-manage would print through log_msg while $code runs.
sub captured {
    my ($code) = @_;
    my @lines;
    no warnings 'redefine';
    local *main::log_msg = sub { push @lines, "[CWF] @_\n"; return };
    $code->();
    return join '', @lines;
}

subtest 'D7: marker round trip and refusals' => sub {
    my $h = 'a' x 40;
    my @kept = ('.cwf/task-stack', ".cwf/tool-check/x'y\n/settings.local.json");
    my ($head, $rec) = main::parse_marker(main::marker_text($h, @kept));
    is($head, $h, 'head');
    is_deeply($rec, \@kept, 'record, any bytes');
    ($head, $rec) = main::parse_marker("resume_head=$h\n");
    ok($head && !defined $rec, 'the old one-line shape: no record');
    is_deeply([ main::parse_marker(main::marker_text($h)) ], [$h, []], 'an empty record');
    is_deeply([ main::parse_marker(main::marker_text($h, ('p') x 65)) ], [], 'more than 64: refused');
    is_deeply([ main::parse_marker(main::marker_text($h, 'p' x 256)) ], [], 'a name over 255: refused');
    is_deeply([ main::parse_marker("resume_head=$h\nkept=6\nkept_end\n") ], [], 'odd hex: refused');
    is_deeply([ main::parse_marker("resume_head=$h\nkept=zz\nkept_end\n") ], [], 'non-hex: refused');
    is_deeply([ main::parse_marker("resume_head=$h\nkept=70\n") ], [], 'no kept_end: refused');
};

subtest 'D5: the restore lines are INSTALL.md\'s, one line each, no backslash' => sub {
    my $install = read_file("$ROOT/INSTALL.md");
    my ($block) = $install =~ /^### Undoing an uncommitted upgrade\n.*?^```bash\n(.*?)^```/ms
        or return fail('restore block not found');
    my @lines = main::restore_lines($M);
    is_deeply([ split /\n/, $block ], \@lines, 'same four lines');
    ok(!grep({ /\\/ || /\n/ } @lines), 'no continuation');
};

subtest 'D5: running the restore lines keeps the kept files and leaves the check line empty' => sub {
    my $d = tempdir(CLEANUP => 1);
    my $git = sub { system('git', '-C', $d, @_) == 0 or die "git @_" };
    $git->('init', '-q'); $git->('config', 'user.email', 't@e.x'); $git->('config', 'user.name', 'T');
    mkdir "$d/.cwf"; write_file("$d/.cwf/version", "v\n");
    $git->('add', '.'); $git->('commit', '-q', '-m', 'i');
    # The update laid down new files and staged them; the kept files are untracked.
    write_file("$d/.cwf/added", "a\n"); $git->('add', '.cwf/added');
    write_file("$d/.cwf/task-stack", "t\n");
    mkdir "$d/.cwf/tool-check"; mkdir "$d/.cwf/tool-check/bash";
    write_file("$d/.cwf/tool-check/bash/settings.json", "{}\n");
    write_file("$d/.cwf/tool-check/bash/settings.local.json", "{}\n");
    # A hook that would leave a mark if anything ran it.
    mkdir "$d/hooks";
    write_file("$d/hooks/post-checkout", "#!/bin/sh\ntouch '$d/MARK'\n");
    chmod 0700, "$d/hooks/post-checkout";
    $git->('config', 'core.hooksPath', "$d/hooks");
    my @lines = main::restore_lines($M);
    my $check = pop @lines;
    for my $l (@lines) {
        my ($rc) = CWFTest::Fixtures::run_printed_line($d, $l);
        is($rc, 0, "ran: $l");
    }
    ok(!-e "$d/.cwf/added", 'the added file is gone');
    ok(-e "$d/.cwf/task-stack" && -e "$d/.cwf/tool-check/bash/settings.json"
       && -e "$d/.cwf/tool-check/bash/settings.local.json", 'the kept files stay');
    ok(!-e "$d/MARK", 'no hook ran');
    is((CWFTest::Fixtures::run_printed_line($d, $check))[1], '',
       'the check line prints nothing');
};

subtest 'D3: removal lines for kept files the update created' => sub {
    my $d = tempdir(CLEANUP => 1);
    mkdir "$d/.cwf"; mkdir "$d/.cwf/tool-check"; mkdir "$d/.cwf/tool-check/bash";
    mkdir "$d/.cwf/tool-check/q'x";
    write_file("$d/.cwf/task-stack", "t\n");
    write_file("$d/.cwf/.update.lock", '');
    write_file("$d/.cwf/tool-check/bash/settings.local.json", "{}\n");
    write_file("$d/.cwf/tool-check/q'x/settings.local.json", "{}\n");
    my @l = main::created_kept_lines($d, $M, { '.cwf/task-stack' => 1 }, 1);
    like($l[0], qr/created files at paths CwF keeps/, 'heading');
    ok((grep { $_ eq "  rm -f -- '.cwf/tool-check/bash/settings.local.json'" } @l), 'a removal line');
    ok((grep { /q'x.*remove it by hand/ } @l), 'an unquotable name: by hand');
    for my $name ("\xc3\xa9", "a\xe2\x80\xaeb") {   # UTF-8 é; a right-to-left override
        my $e = tempdir(CLEANUP => 1);
        mkdir "$e/.cwf"; mkdir "$e/.cwf/tool-check"; mkdir "$e/.cwf/tool-check/$name";
        write_file("$e/.cwf/tool-check/$name/settings.local.json", "{}\n");
        my @n = main::created_kept_lines($e, $M, {}, 1);
        ok(!(grep { /^  rm / } @n), 'a non-ASCII name: no command');
        ok((grep { /remove it by hand/ } @n), 'a non-ASCII name: by hand');
    }
    ok(!(grep { /task-stack|update\.lock/ } @l), 'not the owner\'s file, not the lock');
    is_deeply([ main::created_kept_lines($d, $M, { map { $_ => 1 }
        keys %{ main::kept_present($d, $M) } }, 1) ], [], 'nothing new: no lines');
};

sub steps_for {
    my ($root, $loaded, %fake) = @_;
    no warnings 'redefine', 'once';
    local *CWF::Validate::Workflow::validate        = $fake{validate} // sub { () };
    local *CWF::Validate::Workflow::unmigrated_count = sub { $fake{unmigrated} // 0 };
    local *CWF::Validate::Workflow::pool_read        = sub { $fake{pool} // 1 };
    local *CWF::Validate::Workflow::undetected_format_tasks = sub { () };
    return captured(sub { main::print_remaining_steps($root, $loaded) });
}

subtest 'D6: the steps left' => sub {
    require CWF::Validate::Workflow;
    my $d = tempdir(CLEANUP => 1);
    mkdir "$d/implementation-guide";
    my $out = steps_for($d, 1);
    my @n = $out =~ /^\[CWF\]   (\d)\. /mg;
    is_deeply(\@n, [3, 4, 5, 6], 'steps 3-6, in order; no step 7 with nothing to migrate');
    like(steps_for($d, 1, unmigrated => 2), qr/^\[CWF\]   7\. Migrate/m, 'step 7 with v2.1 tasks');
    like(steps_for($d, 1, pool => 0), qr/   7\. /, 'step 7 when the pool was not read');
    like(steps_for($d, 0), qr/   7\. /, 'step 7 when the preload failed');
    like(steps_for($d, 1, validate => sub { die "boom\n" }), qr/   7\. /, 'step 7 when the check dies');
    my $out2 = steps_for($d, 1, validate => sub {
        CWF::TaskPath::broken_tree([{ rule => 'r', entry => 'e', level => 0 }]) });
    like($out2, qr/   7\. /, 'a broken tree: step 7');
    like($out2, qr/task tree is broken/, 'and says so, without exiting');
    my %before = map { $_ => 1 } grep { m{^CWF/} } keys %INC;
    like(steps_for($d, 1, validate => sub { require CWF::NoSuchModuleLoadedLate; () }), qr/   7\. /,
         'a CWF module not loaded before the laydown is refused: step 7');
    is_deeply([ sort grep { m{^CWF/} && !$before{$_} } keys %INC ], [], 'no CWF module loaded late');
    {
        # A release lib dir holding a non-CWF module: cwf-manage's own lib dir
        # is "$FindBin::Bin/../lib", so point it at the decoy's.
        my $t = tempdir(CLEANUP => 1);
        mkdir "$t/scripts"; mkdir "$t/lib";
        write_file("$t/lib/CWFDecoyLate.pm", "package CWFDecoyLate;\n\$main::DECOY_RAN = 1;\n1;\n");
        no warnings 'once';
        local $FindBin::Bin = "$t/scripts";
        local @INC = (@INC, "$t/scripts/../lib");
        local $main::DECOY_RAN;
        like(steps_for($d, 1, validate => sub { require CWFDecoyLate; () }), qr/   7\. /,
             'a non-CWF module only in the release lib dir: not found, step 7');
        ok(!$main::DECOY_RAN, 'and its code did not run');
        steps_for($d, 1, validate => sub { require Text::Abbrev; () });
        ok(exists $INC{'Text/Abbrev.pm'}, 'core modules still load');
    }
    my $none = tempdir(CLEANUP => 1);
    unlike(steps_for($none, 1, pool => 0), qr/   7\. /, 'no task tree: no step 7');
};

subtest 'D6: the step numbers and names are INSTALL.md\'s' => sub {
    my $install = read_file("$ROOT/INSTALL.md");
    my ($steps) = $install =~ /^## Upgrading an existing install\n(.*?)^### /ms or return fail('no section');
    my $d = tempdir(CLEANUP => 1);
    mkdir "$d/implementation-guide";
    my $out = steps_for($d, 0);
    for my $line ($out =~ /^\[CWF\]   (\d\. .*)$/mg) {
        my ($n, @w) = split ' ', $line;
        my $words = join ' ', @w[0 .. 2];
        $words =~ s/[:,]\z//;
        like($steps, qr/^\Q$n\E \Q$words\E/m, "step $n begins '$words' in INSTALL.md");
    }
    ok(!grep({ /\\/ } split /\n/, $out), 'no continuation');
};

done_testing();
