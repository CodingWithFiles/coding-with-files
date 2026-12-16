package CWF::Seal;
# Seals (Task 324): a review or a waiver is a commit on the task branch whose
# parent is the reviewed end. Coverage is the chain of seals git holds; closure
# is "no work under review differs from the chain's tip". Design: c- D1-D9.
use strict;
use warnings;
use utf8;
use CWF::Common ();
use Exporter 'import';
our @EXPORT_OK = qw(parse tip_of chain_of chain_specs);

my $SHA = qr/\A[0-9a-f]{40}\z/a;
my %TRAILER = (Seal => qr/\A(?:review|waiver)\z/, Phase => qr/\A[a-j]\z/, Start => $SHA, End => $SHA);
# A chain's letters are the round table's: plan = the plan family, exec = changeset.
my %FAMILY = (plan => 'plan', exec => 'changeset', squash => 'changeset');
sub _letters {
    require CWF::WorkflowFiles;
    return values %{ CWF::WorkflowFiles::round_table()->{ $FAMILY{ $_[0] } } };
}

# The chain a phase letter belongs to, or undef (a, h, i, j).
sub chain_of {
    my ($letter) = @_;
    for my $c (qw(plan exec)) { return $c if grep { $_ eq ($letter // '') } _letters($c) }
    return undef;
}

# The owner's waiver line, printed wherever a refusal names that route.
sub waive_line {
    my ($num, $letter, $end) = @_;
    return "! .cwf/scripts/command-helpers/cwf-seal waive $num $letter --end=" . ($end // '<HEAD>');
}

# Pathspecs of the work under review (c- D1, as amended at f-): plan = the
# task's a-e phase files; exec = every path but the f-j phase files, round
# output and BACKLOG.md, so f- reviews the test plan with the code; squash =
# exec without any phase file, so j-'s prose does not reopen it.
sub chain_specs {
    my ($task_rel, $chain) = @_;
    return (":(top,glob)$task_rel/[a-e]-*.md") if $chain eq 'plan';
    my @out = (':(top)', map({ ":(top,glob,exclude)$task_rel/**/$_-reviews/**" } qw(plan changeset)),
               ':(top,literal,exclude)BACKLOG.md',
               ":(top,glob,exclude)$task_rel/[" . ($chain eq 'squash' ? 'a' : 'f') . '-j]-*.md');
    return @out;
}

# parse({sha, parents => [..], message, paths => [[status, path], ..]}, $task_rel)
# -> {sha, kind, phase, start, end, dir, key, problem}. Pure. Strict on CwF-*
# trailers (unknown or repeated fails), other trailers ignored (c- D3).
sub parse {
    my ($r, $task_rel) = @_;
    my %s = (sha => $r->{sha});
    my $fail = sub { $s{problem} = $_[0]; \%s };
    my %seen;
    for my $line (map { s/\n\z//r } split /^/, $r->{message} // '') {
        my ($k, $v) = $line =~ /\ACwF-([A-Za-z-]+):[ \t]*(.*?)[ \t]*\z/ or next;
        return $fail->("unknown trailer CwF-$k") unless $TRAILER{$k};
        return $fail->("repeated trailer CwF-$k") if $seen{$k}++;
        return $fail->("bad CwF-$k value") unless $v =~ $TRAILER{$k};
        $s{lc $k} = $v;
    }
    return $fail->("missing trailer CwF-$_") for grep { !$seen{$_} } sort keys %TRAILER;
    $s{kind} = delete $s{seal};
    return $fail->('not a single-parent commit') unless @{ $r->{parents} // [] } == 1;
    return $fail->('parent is not CwF-End') unless $r->{parents}[0] eq $s{end};
    my @paths = @{ $r->{paths} // [] };
    if ($s{kind} eq 'waiver') {
        return @paths ? $fail->('a waiver that changes files') : \%s;
    }
    my %dirs;
    for my $p (@paths) {
        my ($st, $path) = @$p;
        my ($dir, $key) = $path =~ m{\A(\Q$task_rel\E/(?:plan|changeset)-reviews/[a-z-]+/([0-9a-f]{12}(?:-[0-9]+)?))/[^/]+\z}a;
        return $fail->("changes a path outside one round directory: $path") unless defined $dir && $st eq 'A';
        $dirs{$dir} = $key;
    }
    return $fail->(keys(%dirs) . ' round directories added, not 1') unless keys %dirs == 1;
    @s{qw(dir key)} = %dirs;
    return \%s;
}

# tip_of(\@seals newest first, $baseline) -> ($tip, \@walk oldest first). Pure.
# The newest passing seal whose CwF-Start walk, through passing seals, reaches
# the baseline; else the baseline (c- D2). Seals off the walk are superseded.
sub tip_of {
    my ($seals, $baseline) = @_;
    my @pass = grep { $_->{pass} } @$seals;
    my %by = map { $_->{sha} => $_ } @pass;
    for my $s (@pass) {
        my (@walk, %seen);
        for (my $c = $s; $c && !$seen{ $c->{sha} }++; $c = $by{ $c->{start} }) {
            unshift @walk, $c;
            return ($s->{sha}, \@walk) if $c->{start} eq $baseline;
        }
    }
    return ($baseline, []);
}

# ---- git layer ---------------------------------------------------------------

# The account's own HOME, never the environment's (c- D6): global config is the
# owner's. A package variable so tests can point it at a throwaway HOME.
our $HOME;
sub _home { return $HOME // (getpwuid $<)[7] }

# Beside the location variables: XDG_CONFIG_HOME moves the global config the
# signing level is read from, GNUPGHOME the keyring verify-commit trusts (c- D6).
my @UNSET = (@CWF::Common::GIT_LOCATION_VARS, qw(XDG_CONFIG_HOME GNUPGHOME));
# { xdg => 1 } keeps XDG_CONFIG_HOME: the untracked listing reads the owner's
# global excludes there, and hiding a file gains an agent nothing it lacks
# already (.git/info/exclude).
sub _unset { return $_[0]{xdg} ? [grep { $_ ne 'XDG_CONFIG_HOME' } @UNSET] : [@UNSET] }

# git with history as committed (pinned_git's flags, less --literal-pathspecs:
# the chain specs are magic pathspecs), location variables dropped and HOME the
# account's own; dies naming the call on failure, with git's own words when the
# first argument is { loud => 1 } (the owner's waiver).
sub _git {
    my $o = ref $_[0] eq 'HASH' ? shift : {};
    my ($root, @args) = @_;
    delete local $ENV{GIT_SHALLOW_FILE};
    # No index refresh, no hook, and no signature program run by `log`
    # (log.showSignature): reading must never write the index or run repo config.
    my ($out, $code, undef, $err) = CWF::Common::capture_git({ chdir => $root,
        stderr => $o->{loud} ? 'capture' : 'discard',
        env => { GIT_GRAFT_FILE => '/dev/null', HOME => _home(), GIT_OPTIONAL_LOCKS => '0' },
        unset => _unset($o) },
        '--no-replace-objects', '-c', 'core.hooksPath=/dev/null', '-c', 'log.showSignature=false', @args);
    die "git $args[0] failed (exit $code)" . ($o->{loud} ? ': ' . CWF::Common::printable($err // '') : '') . "\n"
        if $code;
    return $out;
}

# git config or verify-commit, HOME the account's own: ($out, $code).
sub _plain {
    my ($root, @args) = @_;
    return CWF::Common::capture_git({ chdir => $root, stderr => 'discard',
        env => { HOME => _home() }, unset => [@UNSET] }, @args);
}
sub _cfg { my ($out, $code) = _plain(shift, 'config', @_); return $code ? undef : $out }

# 'required' or 'default'; when required, dies on agent-writable signing
# config or a missing global key (c- D6). Every caller checks first.
sub level {
    my ($root) = @_;
    my $v;
    for my $scope (qw(system global)) {
        my $got = _cfg($root, "--$scope", '--no-includes', '--get', 'cwf.reviewSigning');
        $v = $got if defined $got;
    }
    my $required = defined $v && $v =~ /\Arequired\s*\z/i;
    # A key kept under a moved XDG_CONFIG_HOME is never read above: refuse
    # rather than drop to unsigned. An agent setting the variable can only cause this refusal.
    if (!$required && defined $ENV{XDG_CONFIG_HOME} && length $ENV{XDG_CONFIG_HOME}) {
        my $x = _cfg($root, '--file', "$ENV{XDG_CONFIG_HOME}/git/config", '--no-includes',
                     '--get', 'cwf.reviewSigning');
        die "cwf.reviewSigning is set to required under XDG_CONFIG_HOME, which seals do not read:"
            . " move it to ~/.gitconfig\n" if defined $x && $x =~ /\Arequired\s*\z/i;
    }
    return 'default' unless $required;
    for my $scope (qw(local worktree)) {
        my $names = _cfg($root, "--$scope", '--no-includes', '--name-only', '--list') // '';
        for my $k (map { s/\n\z//r } split /^/, $names) {
            die "seal signing is required, but repo-local config sets $k: remove it\n"
                if $k =~ /\A(?:gpg\.|include\.|includeif\.|user\.signingkey\z|cwf\.reviewsigning\z|commit\.gpgsign\z)/i;
        }
    }
    die "seal signing is required: set user.signingKey in your global git config\n"
        unless defined _cfg($root, '--global', '--no-includes', '--get', 'user.signingKey');
    my $fmt = _cfg($root, '--global', '--no-includes', '--get', 'gpg.format') // '';
    die "seal signing is required: set gpg.ssh.allowedSignersFile in your global git config\n"
        if $fmt =~ /\Assh/ && !defined _cfg($root, '--global', '--no-includes', '--get', 'gpg.ssh.allowedSignersFile');
    return 'required';
}

sub verify { return (_plain($_[0], 'verify-commit', $_[1]))[1] == 0 }

# The task's context: {root, rel, num, dir, baseline} from a resolved task.
sub task_context {
    my ($task) = @_;
    # This work tree's top, not the main checkout's: a linked worktree judges its own tree.
    my $dir = $task->{full_path};
    my ($root, $rc) = _plain($dir, 'rev-parse', '--show-toplevel');
    die "the task directory is not in a git work tree\n" if $rc;
    chomp $root;
    die "the task directory is outside the repository\n" unless index($dir, "$root/") == 0;
    my $rel = substr($dir, length($root) + 1);
    # The path goes into glob pathspecs: a metacharacter would widen them.
    die "the task path contains a glob character: " . CWF::Common::printable($rel) . "\n"
        if $rel =~ /[*?\[\]\\]/;
    require CWF::TaskState;
    # Seals review v2.2 tasks only (owner, Task 324): a v2.1 task is not judged as one.
    my $version = CWF::TaskPath::detect_format($dir);
    die "the task is format v$version, and seals review v2.2 tasks only: migrate it with"
        . " .cwf/scripts/migrations/migrate-v2.1-to-v2.2\n" unless CWF::TaskState::shared_rounds($version);
    my ($base, $why) = CWF::TaskState::baseline_get("$dir/a-task-plan.md");
    die "a-task-plan.md records no usable Baseline Commit (" . ($why // 'unreadable') . ")\n"
        unless defined $base;
    return { root => $root, rel => $rel, num => $task->{num}, dir => $dir, baseline => $base,
             version => $version };
}

# Every seal of $chain since the baseline, newest first, each judged (c- D2, D8).
sub records {
    my ($ctx, $chain, $level) = @_;
    my %letters = map { $_ => 1 } _letters($chain);
    my $log = _git($ctx->{root}, 'log', '-z', '--format=%H %P%n%B', '--grep=^CwF-Seal:',
                   "$ctx->{baseline}..HEAD");
    my @out;
    for my $entry (grep { length } split /\0/, $log) {
        my ($sha, $parents, $msg) = $entry =~ /\A([0-9a-f]{40})((?: [0-9a-f]{40})*)\n(.*)\z/s
            or die "git log output unreadable\n";
        my $diff = _git($ctx->{root}, 'diff-tree', '-r', '-z', '--no-commit-id', '--no-renames',
                        '--name-status', $sha);
        my @f = grep { length } split /\0/, $diff;
        my @p;
        push @p, [splice @f, 0, 2] while @f >= 2;
        my $s = parse({ sha => $sha, parents => [grep { length } split / /, $parents],
                        message => $msg, paths => \@p }, $ctx->{rel});
        next unless defined $s->{phase} && $letters{ $s->{phase} };
        $s->{problem} //= _round_problem($ctx, $s, \@p) if $s->{kind} eq 'review';
        $s->{problem} //= 'signature does not verify' if $level eq 'required' && !verify($ctx->{root}, $sha);
        $s->{pass} = !defined $s->{problem};
        push @out, $s;
    }
    return \@out;
}

# D8 from the seal's own commit: the round file verifies (round_record_parse,
# kept on the seal as {record}), every expected lens is recorded, none error or
# missing, and each findings lens's report is in the seal.
sub _round_problem {
    my ($ctx, $s, $paths) = @_;
    my $octets = eval { _git($ctx->{root}, 'cat-file', 'blob', "$s->{sha}:$s->{dir}/round") }
        // return 'the round file cannot be read';
    my ($rec, $why) = CWF::TaskState::round_record_parse($octets,
        family => CWF::TaskState::letter_family($s->{phase}), num => $ctx->{num},
        letter => $s->{phase}, key => $s->{key}, version => $ctx->{version});
    return "the round file does not verify ($why)" unless $rec;
    $s->{record} = $rec;
    my %state = %{ $rec->{lenses} };
    $state{$_} = CWF::Common::skip_reason_state($rec->{skipped}{$_}) // 'error' for keys %{ $rec->{skipped} };
    my ($num) = $ctx->{num} =~ /\A([0-9]+)/;
    my $expected = CWF::TaskState::expected_lenses($s->{phase}, $num);
    return 'no lens set is declared for the phase' unless @$expected;
    my %in = map { $_->[1] => 1 } @$paths;
    for my $lens (map { lc } @$expected) {
        my $st = $state{$lens} // 'missing';
        return "lens $lens is $st" if $st eq 'missing' || $st eq 'error' || $st eq 'capture-absent';
        return "lens $lens has findings but no report" if $st =~ /\Afindings/ && !$in{"$s->{dir}/$lens.md"};
    }
    return undef;
}

# ($tip_sha, $tip_seal|undef, \@walk) for $chain.
sub tip {
    my ($ctx, $chain, $level) = @_;
    my $recs = records($ctx, $chain, $level // level($ctx->{root}));
    my ($sha, $walk) = tip_of($recs, $ctx->{baseline});
    return ($sha, (@$walk ? $walk->[-1] : undef), $walk, $recs);
}

# (\@changed, \@untracked) under review against $tip. Changed: differs in the
# working tree or the index. Untracked (owner, Task 324): a non-ignored symlink,
# or non-empty regular file, below the top level; the top level and empty or
# device files are the sandbox's placeholders, never work.
sub changed_since {
    my ($ctx, $tip, $chain) = @_;
    my @specs = chain_specs($ctx->{rel}, $chain);
    my $root = $ctx->{root};
    my %p;
    $p{$_} = 1 for grep { length } map { split /\0/ }
        _git($root, 'diff', '--name-only', '-z', '--no-renames', $tip, '--', @specs),
        _git($root, 'diff', '--cached', '--name-only', '-z', '--no-renames', $tip, '--', @specs);
    my @u = sort grep { m{/} && (-l "$root/$_" || (-f _ && -s _)) } grep { length } split /\0/,
        _git({ xdg => 1 }, $root, 'ls-files', '--others', '--exclude-standard', '-z', '--', @specs);
    return ([sort keys %p], \@u);
}

# closure($task, $letter, squash => 1) -> () when the phase may close, else
# ($cause, $route). Dies (callers refuse) when history cannot be read.
sub closure {
    my ($task, $letter, %o) = @_;
    my $chain = $o{squash} ? 'squash' : chain_of($letter);
    require CWF::TaskState;
    return () unless $o{squash} || (defined $chain
        && CWF::TaskState::keeps_rounds(CWF::TaskPath::detect_format($task->{full_path}), $letter));
    my $ctx = task_context($task);
    my $level = level($ctx->{root});
    my ($tip, $seal) = tip($ctx, $chain, $level);
    my $waive = waive_line($ctx->{num}, $letter, CWF::Common::head_commit($ctx->{root}));
    # Only this phase's own review seal: another phase's tip resolved its
    # findings at its own closure.
    if (!$o{squash} && $seal && $seal->{kind} eq 'review' && $seal->{phase} eq $letter
        && CWF::TaskState::resolves_findings($letter, $task->{full_path})) {
        my $family = CWF::TaskState::letter_family($letter);
        my ($wf, $why) = CWF::TaskState::review_wf_file($ctx->{dir}, family => $family,
            phase => CWF::TaskState::round_phase($family, $letter));
        die "the phase file of $letter cannot be found ($why)\n" unless defined $wf;
        my @r = CWF::TaskState::finding_resolution_refusal($wf, $letter,
                                                           seal => $seal, root => $ctx->{root});
        return ("the last round has unresolved findings ($r[0]"
                . (ref $r[1] && $r[1]{route} ? ", route $r[1]{route}" : '') . ')',
                'record a flag for each finding (cwf-record-finding-resolution), or the owner waives: '
                . $waive) if @r;
    }
    my ($changed, $untracked) = changed_since($ctx, $tip, $chain);
    # Untracked first: no waiver clears it, as the file still differs from HEAD.
    return ('untracked files under review (' . _show($untracked) . ')',
            'commit each with cwf-seal work --add=<path> and run a review round, or remove'
            . ' or ignore it') if @$untracked;
    return () unless @$changed;
    return ('work changed since the last review or waiver (' . _show($changed) . ')',
            "commit it (cwf-seal work) and run a review round, or the owner runs: $waive");
}

sub _show {
    my ($p) = @_;
    my @show = @$p > 5 ? (@$p[0 .. 4], '...') : @$p;
    return scalar(@$p) . ' paths: ' . join(', ', map { CWF::Common::printable($_) } @show);
}

sub _message {
    my ($ctx, $letter, $kind, $start, $end) = @_;
    return "Task $ctx->{num}: $letter $kind seal\n\nCwF-Seal: $kind\nCwF-Phase: $letter\n"
         . "CwF-Start: $start\nCwF-End: $end\n";
}

sub _sign { return $_[0] eq 'required' ? ('-S') : () }
sub _nosign { return $_[0] eq 'required' ? () : ('-c', 'commit.gpgSign=false') }

# seal_review($task, $letter, $round_dir_rel, $end, $bin) -> ($sha) or (undef, $why).
# Commits only the round directory, parent End, hooks live, privacy-checked.
sub seal_review {
    my ($task, $letter, $dir, $end, $bin) = @_;
    my $ctx = eval { task_context($task) } or return (undef, $@ =~ s/\s+\z//r);
    my $head = CWF::Common::head_commit($ctx->{root}) // '';
    if ($head ne $end) {
        # A re-run after the seal landed: HEAD is that seal, so return it.
        my $s = eval { records($ctx, chain_of($letter), 'default')->[0] };
        return ($head) if $s && $s->{sha} eq $head && $s->{kind} eq 'review'
                       && ($s->{end} // '') eq $end && ($s->{dir} // '') eq $dir;
        return (undef, "HEAD ($head) is not the reviewed end ($end): commit nothing between the"
                     . ' changeset and the seal; re-run the round');
    }
    my $level = eval { level($ctx->{root}) } or return (undef, $@ =~ s/\s+\z//r);
    my ($start) = eval { tip($ctx, chain_of($letter), $level) };
    return (undef, $@ =~ s/\s+\z//r) unless defined $start;
    require CWF::ArtefactHelpers;
    my $st = CWF::ArtefactHelpers::stage($dir);
    return (undef, "the round directory could not be staged") unless $st->{add_ok};
    my $msg = CWF::Common::message_file(_message($ctx, $letter, 'review', $start, $end));
    my ($rc, $pwhy) = CWF::Common::privacy_check($bin, $msg);
    return (undef, "$pwhy; a preserved report is never rewritten: the owner discards the round"
                 . ' (cwf-review-round-discard) and it is redone') if $rc;
    # Retried once on git's own lock message: a background git may hold index.lock.
    my ($rc2, $out) = CWF::ArtefactHelpers::git_with_lock_retry({ chdir => $ctx->{root} },
        _nosign($level), 'commit', _sign($level), '-q', '--only', '-F', $msg, '--', $dir);
    return (CWF::Common::head_commit($ctx->{root})) if defined $rc2 && $rc2 == 0;
    return (undef, 'git commit of the seal failed (' . CWF::Common::printable($out // '')
                 . '); re-run review-report-preserve');
}

# seal_waiver($task, $letter, $end) -> $sha; dies with the cause. Touches no
# index, worktree, filter or hook (c- D5).
sub seal_waiver {
    my ($task, $letter, $end) = @_;
    die "--end must be a 40-hex commit\n" unless ($end // '') =~ $SHA;
    my $ctx = task_context($task);
    my $head = CWF::Common::head_commit($ctx->{root}) // '';
    die "HEAD ($head) is not --end ($end): HEAD moved since the refusal; re-run closure\n"
        unless $head eq $end;
    my $level = level($ctx->{root});
    my $chain = chain_of($letter) // die "phase $letter has no chain\n";
    my ($tip) = tip($ctx, $chain, $level);
    my $root = $ctx->{root};
    my $subject = _git($root, 'log', '-1', '--format=%s', $ctx->{baseline});
    my $count = _git($root, 'rev-list', '--count', "$tip..$end");
    my $paths = _git($root, 'diff', '--name-only', '-z', $tip, $end, '--', chain_specs($ctx->{rel}, $chain));
    # The subject and paths are the agent's to write: shown escaped to the owner.
    chomp $subject;
    my $range = "start $tip\nbaseline $ctx->{baseline} " . CWF::Common::printable($subject)
        . "\nend $end\ncommits $count" . "changed paths:\n"
        . join('', map { '  ' . CWF::Common::printable($_) . "\n" } grep { length } split /\0/, $paths);
    my $new = _git({ loud => 1 }, $root, _nosign($level), 'commit-tree', _sign($level), '-p', $end,
                   '-m', _message($ctx, $letter, 'waiver', $tip, $end), "$end^{tree}");
    chomp $new;
    _git({ loud => 1 }, $root, 'update-ref', '-m', 'cwf-seal waive', 'HEAD', $new, $end);
    return wantarray ? ($new, $range) : $new;
}

1;
