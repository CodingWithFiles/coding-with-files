package T304;
# Test support: a scratch directory under analysis/ (the only place --out may
# point), a fixture git repo, and running a script for its exit and output.
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Temp ();
use File::Spec;
use File::Path ();
use FindBin;
use CWF::IO qw(capture_cmd write_text);
use Analysis qw(TASK_REL analysis_dir read_tsv);

our @EXPORT_OK = qw(scratch make_repo git run_script script_path put commit_all report_text
                    exec_wf_text write_tsv rows_of @RCOLS @FCOLS @DCOLS round_row finding_row
                    decision_row);

# --- Synthetic census TSVs ----------------------------------------------------
our @RCOLS = qw(task phase family run_key epoch round_idx era lenses_launched lens_states lens_source
                owner_record owner_verified round_limit round_limit_source format_version has_round_record
                report_commit);
our @FCOLS = qw(task phase run_key round_idx lens finding disposition disposition_source report_path);
our @DCOLS = qw(task phase seq run_key owner_choice verified record start_source recommended chosen
                matched_session extra_questions decision_round placed);

sub write_tsv {
    my ($dir, $rel, $cols, @rows) = @_;
    write_text(File::Spec->catfile("$dir", $rel),
               join('', map { join("\t", @$_) . "\n" } $cols, @rows), mode => 0600);
}

sub rows_of { return read_tsv($_[0], optional => 1) }

# round_row($task, $phase, $key, $idx, $era, %o): states (default
# `security=findings`), epoch, limit, commit.
sub round_row {
    my ($t, $p, $k, $i, $era, %o) = @_;
    return [ $t, $p, $o{family} // 'plan', $k, ($o{epoch} // 1000) + $i, $i, $era, 'x',
             $o{states} // 'security=findings', 'round-record', '-', '-', $o{limit} // 3, 'x', '2.2', 1,
             $o{commit} // '-' ];
}

sub finding_row {
    my ($t, $p, $k, $i, $lens, $n, $disp, $src, $path) = @_;
    return [ $t, $p, $k, $i, $lens, $n, $disp // 'applied', $src // 'author-response', $path // "rp/$t/$k/$lens" ];
}

sub decision_row {
    my ($t, $p, $seq, $k, $choice, $rec, $round, $placed, $record) = @_;
    return [ $t, $p, $seq, $k, $choice, 'verified', $record // 'current', 'run-key', $rec,
             $choice eq 'waived' ? 'waive' : 're-review', 's', 0, $round // '-', $placed // '-' ];
}

sub scratch {
    return File::Temp->newdir('tmp-XXXXXX', DIR => File::Spec->catdir(analysis_dir(), 't'),
                              CLEANUP => 1);
}

sub script_path { return File::Spec->catfile(analysis_dir(), 'scripts', $_[0]) }

sub git {
    my ($repo, @args) = @_;
    my ($out, $code) = capture_cmd({ chdir => $repo, stderr => 'discard' }, 'git', @args);
    die "git @args failed ($code)\n" if $code;
    return $out;
}

sub put {
    my ($root, $rel, $text) = @_;
    my $path = File::Spec->catfile($root, $rel);
    write_text($path, $text, mode => 0600);
    return $path;
}

# make_repo(%opt) -> a temp git repo holding this task's directory path.
sub make_repo {
    my (%o) = @_;
    my $dir = File::Temp->newdir('t304-repo-XXXXXX', TMPDIR => 1, CLEANUP => 1);
    git("$dir", 'init', '-q', '-b', 'main');
    git("$dir", 'config', 'user.name', $o{name}) if defined $o{name};
    git("$dir", 'config', 'user.email', 'fixture' . '@' . 'example.invalid');
    git("$dir", 'config', 'commit.gpgsign', 'false');
    File::Path::make_path(File::Spec->catdir("$dir", TASK_REL));
    return $dir;
}

sub commit_all {
    my ($repo, $msg, $when) = @_;
    git("$repo", 'add', '-A');
    my ($out, $code) = capture_cmd({ chdir => "$repo", stderr => 'merge',
        env => { GIT_AUTHOR_DATE => "\@$when +0000", GIT_COMMITTER_DATE => "\@$when +0000" } },
        'git', '-c', 'core.hooksPath=/dev/null', 'commit', '-q', '--allow-empty', '-m', $msg);
    die "commit failed ($code): $out\n" if $code;
    return;
}

# report_text(ar => $text|undef, body => $text, state => 'findings'|...) -> a
# preserved report with a synthetic body.
sub report_text {
    my (%o) = @_;
    my $t = "<!-- fixture report -->\n\n";
    $t .= "# Author Response\n\n$o{ar}\n\n" if defined $o{ar};
    $t .= "Fixture review of the plan.\n\n$o{body}\n\n";
    $t .= "```cwf-review\nstate: $o{state}\nsummary: fixture\n```\n" if defined $o{state};
    return $t;
}

# exec_wf_text($version, $run_key, %states) -> an f- file whose review sections
# record one round.
sub exec_wf_text {
    my ($version, $key, %states) = @_;
    my $t = "# Fixture - Implementation Execution\n\n## Task Reference\n"
          . "- **Template Version**: $version\n\n## Status\n**Status**: Finished\n\n";
    $t .= "Run key: `$key`\n\n" if defined $key;
    for my $h (sort keys %states) {
        $t .= "## $h Review\n\n**State**: $states{$h}\n\n";
    }
    return $t;
}

# run_script([\%env,] $name, @args) -> ($exit, $stdout_and_stderr). Global and
# system git config are cut off by HOME, so only the fixture repo's applies.
my $HOME = File::Temp->newdir('t304-home-XXXXXX', TMPDIR => 1, CLEANUP => 1);

sub run_script {
    my $env = ref $_[0] eq 'HASH' ? shift : {};
    my ($name, @args) = @_;
    my ($out, $code) = capture_cmd(
        { stderr => 'merge', unset => ['XDG_CONFIG_HOME'],
          env => { HOME => "$HOME", GIT_CONFIG_NOSYSTEM => 1, %$env } },
        script_path($name), @args);
    return ($code, $out);
}

1;
