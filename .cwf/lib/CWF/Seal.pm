package CWF::Seal;
# Seals (Task 324): a review or a waiver is a commit on the task branch whose
# parent is the reviewed end. Coverage is the chain of seals git holds; closure
# is "no work under review differs from the chain's tip". Design: c- D1-D9.
use strict;
use warnings;
use utf8;
use CWF::Common ();
use List::Util ();
use Exporter 'import';
our @EXPORT_OK = qw(parse tip_of chain_of chain_specs);

my $SHA = qr/\A[0-9a-f]{40}\z/a;
# A `start` seal (Task 326 D5) is the owner's confirmation of a task's start:
# phase a, no files, admitted to both chains.
my %TRAILER = (Seal => qr/\A(?:review|waiver|start)\z/, Phase => qr/\A[a-j]\z/, Start => $SHA, End => $SHA);
# A chain's letters are the round table's: plan = the plan family, exec = changeset.
my %FAMILY = (plan => 'plan', exec => 'changeset');
sub _letters {
    require CWF::WorkflowFiles;
    return values %{ CWF::WorkflowFiles::round_table()->{ $FAMILY{ $_[0] } } };
}

# The chain a phase letter belongs to, or undef (a, e, h, i).
sub chain_of {
    my ($letter) = @_;
    for my $c (qw(plan exec)) { return $c if grep { $_ eq ($letter // '') } _letters($c) }
    return undef;
}

# The owner's waiver line, printed wherever a refusal names that route.
sub waive_line {
    my ($num, $letter, $end, $start) = @_;
    return "! .cwf/scripts/command-helpers/cwf-seal waive $num $letter"
        . ($letter eq 'start' ? ' --start=' . ($start // '<START>') : '') . ' --end=' . ($end // '<HEAD>');
}

# Pathspecs of the work under review (c- D1, as amended at f-): plan = the
# task's a-e phase files; exec = every path but the f-j phase files, round
# output and BACKLOG.md, so f- reviews the test plan with the code.
# bookkeeping = what a j seal may sign off (Task 325, c- D2): the phase files,
# CHANGELOG, BACKLOG and the project config; non-bookkeeping = the rest, less
# round output; all = every path but round output (exec plus bookkeeping: what
# j- and the squash judge when no j seal covers them, and what a j waiver shows).
sub chain_specs {
    my ($task_rel, $chain) = @_;
    return (":(top,glob)$task_rel/[a-e]-*.md") if $chain eq 'plan';
    require CWF::Versioning;
    my @book = (":(top,glob)$task_rel/[a-j]-*.md", map { ":(top,literal)$_" } _book_names());
    return @book if $chain eq 'bookkeeping';
    my @rounds = map { ":(top,glob,exclude)$task_rel/**/$_-reviews/**" } qw(plan changeset);
    return (':(top)', @rounds) if $chain eq 'all';
    return (':(top)', @rounds, map { s/\A:\(top,/:(top,exclude,/r } @book) if $chain eq 'non-bookkeeping';
    return (':(top)', @rounds, ':(top,literal,exclude)BACKLOG.md', ":(top,glob,exclude)$task_rel/[f-j]-*.md");
}

# The bookkeeping files outside the task directory, by exact name: the one list
# chain_specs and _is_bookkeeping both build from.
sub _book_names {
    require CWF::Versioning;
    return ('CHANGELOG.md', 'BACKLOG.md', CWF::Versioning::config_shown());
}

# Whether $path is exactly a bookkeeping name: the specs above over-match, as a
# literal pathspec also matches files below a same-named directory.
sub _is_bookkeeping {
    my ($task_rel, $path) = @_;
    return 1 if List::Util::any { $path eq $_ } _book_names();
    return $path =~ m{\A\Q$task_rel\E/[a-j]-[^/]*\.md\z} ? 1 : 0;
}

# The specs work at $letter commits and its window reads: j's bookkeeping, else
# its chain's. One choice for cwf-seal work and the producer.
sub work_specs {
    my ($task_rel, $letter) = @_;
    return chain_specs($task_rel, 'bookkeeping') if ($letter // '') eq 'j';
    # An empty list would be every path to git: refuse instead.
    my $chain = chain_of($letter) // die "phase " . ($letter // '') . " has no review chain\n";
    return chain_specs($task_rel, $chain);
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
    if ($s{kind} eq 'start') {
        return $fail->('a start seal not on phase a') unless $s{phase} eq 'a';
        return @paths ? $fail->('a start seal that changes files') : \%s;
    }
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
    # { status => 1 }: the exit code is the answer (0 or 1), as for merge-base
    # --is-ancestor. Could-not-run (-1) and killed (-2) are not answers: they die.
    return $code if $o->{status} && ($code == 0 || $code == 1);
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

# locate($task) -> ($root, $rel) of a resolved task, or () when its directory is
# not in a git work tree; any other failure dies, so a history check is never
# skipped because git could not answer.
sub locate {
    my ($task) = @_;
    # This work tree's top, not the main checkout's: a linked worktree judges its own tree.
    my $dir = $task->{full_path};
    die "the task directory cannot be read: " . CWF::Common::printable($dir) . "\n" unless -d $dir && -x _;
    my ($root, $rc) = _plain($dir, 'rev-parse', '--show-toplevel');
    # 128 is every git fatal error (a bogus .git file, a ceiling variable, dubious
    # ownership), so it means "not in git" only with no .git entry at or above $dir.
    return () if $rc == 128 && !_git_entry_above($dir);
    die "git rev-parse failed in the task directory (exit $rc)\n" if $rc;
    chomp $root;
    die "the task directory is outside the repository\n" unless index($dir, "$root/") == 0;
    my $rel = substr($dir, length($root) + 1);
    # The path goes into glob pathspecs: a metacharacter would widen them.
    die "the task path contains a glob character: " . CWF::Common::printable($rel) . "\n"
        if $rel =~ /[*?\[\]\\]/;
    return ($root, $rel);
}

# Git searches from the resolved directory, so this does too; a path that cannot
# be resolved counts as having an entry, failing closed.
sub _git_entry_above {
    my ($dir) = @_;
    require Cwd;
    require File::Basename;
    my $d = Cwd::abs_path($dir) // return 1;
    while (1) {
        return 1 if -e "$d/.git" || -l "$d/.git";
        my $up = File::Basename::dirname($d);
        return 0 if $up eq $d;
        $d = $up;
    }
}

sub _refuse {
    my ($kind, $message, $route, %more) = @_;
    require CWF::TaskState;
    die CWF::TaskState::Refusal->new(kind => $kind, message => $message, route => $route, %more);
}

sub is_refusal { require CWF::TaskState; return CWF::TaskState::is_refusal($_[0]) }

# The task's first commit (Task 326 D3, D4): CWF::PhaseSetHistory::origin with
# the task base taken from the path (the segments above the task directories).
sub _origin {
    my ($root, $rel) = @_;
    my @seg = split m{/}, $rel;
    pop @seg while @seg && CWF::TaskPath::parse_dirname($seg[-1]);
    require CWF::PhaseSetHistory;
    return CWF::PhaseSetHistory::origin($root, join('/', @seg), $rel);
}

# seals_judge($task) -> the version seals judge it at, or 0 (Task 326 D9): the
# working-tree headers when they read 2.2, else 2.2 history (first_v22 from the
# origin) dies a 'format' Refusal; a history read error dies 'history'. Only
# the history answer is cached, per process and task path.
my %HISTORY_V22;
sub seals_judge {
    my ($task) = @_;
    require CWF::TaskState;
    my $version = CWF::TaskPath::detect_format($task->{full_path});
    return $version if CWF::TaskState::shared_rounds($version);
    my ($root, $rel) = locate($task) or return 0;
    $HISTORY_V22{"$root\0$rel"} //= do {
        my $o = _origin($root, $rel);
        my $f = $o ? CWF::PhaseSetHistory::first_v22($root, $o) : {};
        _refuse('history', "the task's history cannot be read (git failed)")
            if ($f->{why} // '') eq 'git-failed';
        defined $f->{sha} ? 1 : 0;
    };
    _refuse('format', "the task's history is format v2.2 but its headers read v$version",
            'restore the 2.2 headers') if $HISTORY_V22{"$root\0$rel"};
    return 0;
}

# The task's context (Task 326 D3): {root, rel, num, dir, version, origin,
# lower|rootless, end, entries, baseline}. `entries` is the one history read,
# every seal over origin^..HEAD; `baseline` is the derived start (start_of),
# skipped with start => 0.
sub task_context {
    my ($task, %o) = @_;
    my ($root, $rel) = locate($task) or die "the task directory is not in a git work tree\n";
    # Seals review v2.2 tasks only (owner, Task 324): a v2.1 task is not judged as one.
    my $version = seals_judge($task) or die "the task is format v"
        . CWF::TaskPath::detect_format($task->{full_path}) . ", and seals review v2.2 tasks only:"
        . " migrate it with .cwf/scripts/migrations/migrate-v2.1-to-v2.2\n";
    my $origin = _origin($root, $rel)
        // _refuse('uncommitted', 'the task is not committed yet', 'commit a-task-plan.md first');
    my $ctx = { root => $root, rel => $rel, num => $task->{num}, dir => $task->{full_path},
                version => $version, origin => $origin->{commit}, end => 'HEAD' };
    if (defined $origin->{parent}) { $ctx->{lower} = $origin->{parent} } else { $ctx->{rootless} = 1 }
    $ctx->{entries} = _read_seals($ctx);
    $ctx->{baseline} = start_of($ctx) unless exists $o{start} && !$o{start};
    return $ctx;
}

# The context of a task as committed at $sha, its chain started at $start (D1):
# no derivation, so verifying a squash never recurses.
sub task_context_at {
    my ($root, $rel, $sha, $start) = @_;
    my $plan = _blob($root, $sha, "$rel/a-task-plan.md") // die "no a-task-plan.md at $sha\n";
    require CWF::WorkflowFiles;
    my ($num) = CWF::TaskPath::parse_dirname((split m{/}, $rel)[-1]);
    my $ctx = { root => $root, rel => $rel, num => $num, dir => "$root/$rel", end => $sha,
                version => CWF::WorkflowFiles::template_version_of_text($plan) // '2.1',
                lower => $start, baseline => $start };
    $ctx->{entries} = _read_seals($ctx);
    return $ctx;
}

# Every seal commit over lower..end (end alone when the task's first commit is
# the root), trailers only: [sha, \@parents, message], newest first.
sub _read_seals {
    my ($ctx) = @_;
    die "the seal range has no lower bound\n" unless defined $ctx->{lower} || $ctx->{rootless};
    my $range = $ctx->{rootless} ? $ctx->{end} : "$ctx->{lower}..$ctx->{end}";
    my @out;
    for my $entry (grep { length } split /\0/,
                   _git($ctx->{root}, 'log', '-z', '--format=%H %P%n%B', '--grep=^CwF-Seal:', $range)) {
        my ($sha, $parents, $msg) = $entry =~ /\A([0-9a-f]{40})((?: [0-9a-f]{40})*)\n(.*)\z/s
            or die "git log output unreadable\n";
        push @out, [$sha, [grep { length } split / /, $parents], $msg];
    }
    return \@out;
}

# Every seal of $chain in the context's range, newest first, each judged (c- D2,
# D8); a start seal belongs to both chains. Memoised on the context.
sub records {
    my ($ctx, $chain, $level) = @_;
    return $ctx->{judged}{$chain}{$level} if $ctx->{judged}{$chain}{$level};
    my %letters = map { $_ => 1 } _letters($chain);
    my @out;
    for my $e (@{ $ctx->{entries} }) {
        my ($sha, $parents, $msg) = @$e;
        my $diff = _git($ctx->{root}, 'diff-tree', '-r', '-z', '--no-commit-id', '--no-renames',
                        '--name-status', $sha);
        my @f = grep { length } split /\0/, $diff;
        my @p;
        push @p, [splice @f, 0, 2] while @f >= 2;
        my $s = parse({ sha => $sha, parents => $parents, message => $msg, paths => \@p }, $ctx->{rel});
        next unless defined $s->{phase} && ($letters{ $s->{phase} } || ($s->{kind} // '') eq 'start');
        $s->{problem} //= _round_problem($ctx, $s, \@p) if $s->{kind} eq 'review';
        # A j seal signs off bookkeeping only (c- D4); a failure fails this seal alone.
        if ($s->{kind} eq 'review' && $s->{phase} eq 'j' && !defined $s->{problem}) {
            my @off;
            if (eval { @off = bookkeeping_offenders($ctx, $s->{start}, $s->{end}); 1 }) {
                $s->{problem} = 'a j seal covers what it cannot sign off (code, a config change beyond'
                    . ' the version, or a file that is not plain text): ' . _show(\@off) if @off;
            }
            else { my $err = $@; $s->{problem} = 'the j range cannot be read: ' . ($err =~ s/\s+\z//r) }
        }
        $s->{problem} //= 'signature does not verify' if $level eq 'required' && !verify($ctx->{root}, $sha);
        $s->{pass} = !defined $s->{problem};
        push @out, $s;
    }
    return $ctx->{judged}{$chain}{$level} = \@out;
}

# ---- the start (Task 326 D2, D3) --------------------------------------------

# Ancestry through _git, so grafts, a shallow file and replace refs cannot answer it.
sub _ancestor {
    my ($root, $a, $b) = @_;
    return _git({ status => 1 }, $root, 'merge-base', '--is-ancestor', $a, $b) == 0 ? 1 : 0;
}

# The recorded start of a context's seals (rules 1 and 2's record): the newest
# passing start seal's, else each chain's oldest own seal's when it passes.
# ($start, $start_seal|undef) or (); refuses when the two chains disagree.
sub _recorded_start {
    my ($ctx, $level) = @_;
    my %rec = map { $_ => records($ctx, $_, $level) } qw(plan exec);
    my ($ss) = grep { $_->{kind} eq 'start' && $_->{pass} } @{ $rec{plan} };
    return ($ss->{start}, $ss) if $ss;
    my @oldest = map { (grep { $_->{kind} ne 'start' } @{ $rec{$_} })[-1] // () } qw(plan exec);
    my @starts = map { $_->{start} } grep { $_->{pass} } @oldest;
    _refuse('start', "the plan and exec chains record different starts ($starts[0], $starts[1])")
        if @starts == 2 && $starts[0] ne $starts[1];
    return @starts ? ($starts[0], undef) : ();
}

# Why $start may not be confirmed, or undef: it must be a proper ancestor of the
# task's first commit (the first commit itself when that is the root) and, for
# a top-level task with a candidate, no newer than it. A subtask's confirmation
# is bounded by its first commit only (c- D3 rule 2).
sub _start_admissible {
    my ($ctx, $start, $cand) = @_;
    return "$start is not an ancestor of the task's first commit"
        unless $ctx->{rootless} && $start eq $ctx->{origin}
            || ($start ne $ctx->{origin} && _ancestor($ctx->{root}, $start, $ctx->{origin}));
    return "$start narrows the start past the previous task's squash $cand"
        if defined $cand && !_ancestor($ctx->{root}, $start, $cand);
    return undef;
}

# start_of($ctx, $level) -> the task's start, or dies a Refusal of kind
# 'start' whose route is the owner's confirmation (c- D3 rules 1-4). A git
# failure dies as a plain string.
sub start_of {
    my ($ctx, $level) = @_;
    $level //= level($ctx->{root});
    require CWF::TaskPath;
    my $parent = CWF::TaskPath::get_parent($ctx->{num});
    my ($rec, $ss) = eval { _recorded_start($ctx, $level) };
    my $disagree = $@;
    die $disagree if $disagree && !is_refusal($disagree);
    # A subtask's own confirmation is read before its candidate, whose parent may refuse.
    if ($ss && defined $parent) {
        my $why = _start_admissible($ctx, $rec, undef);
        return $rec unless defined $why;
        _start_refusal($ctx, "the confirmed start $why");
    }
    my ($cand, $cand_why, $pctx) = defined $parent ? _subtask_candidate($ctx, $parent, $level)
                                                   : _squash_candidate($ctx);
    my $top_cand = defined $parent ? undef : $cand;
    my $refuse = sub { my ($why, %o) = @_; _start_refusal($ctx, $why, cand => $top_cand, %o) };
    $refuse->($disagree->message) if $disagree;
    if ($ss) {
        my $why = _start_admissible($ctx, $rec, $cand);
        $refuse->("the confirmed start $why") if defined $why;
        return $rec;
    }
    if (defined $rec) {
        return $rec if defined $cand && $rec eq $cand;
        $refuse->("the recorded start $rec is not the previous task's squash commit ("
                  . ($cand // $cand_why) . ')') unless defined $parent;
        return $rec if _on_parent_walk($pctx, $rec, $level);
        $refuse->("the recorded start $rec is not on the parent task's chain");
    }
    $refuse->($cand_why) unless defined $cand;
    if (!defined $parent) {
        my $why = verify_squash($ctx->{root}, $cand, $level);
        $refuse->("the previous task's squash $cand does not verify: $why", unverified => 1) if defined $why;
    }
    return $cand;
}

# Dies the start Refusal: the cause, then what the owner's confirmation would
# waive on both chains (proposal..HEAD), and, when the proposal is a candidate
# that failed verification, that commit's own change. The route proposes the
# top-level candidate (cand => $sha), else the first commit's parent.
sub _start_refusal {
    my ($ctx, $why, %o) = @_;
    my ($root, $cand) = ($ctx->{root}, $o{cand});
    my $proposal = $cand // $ctx->{lower} // $ctx->{origin};
    my @all = chain_specs($ctx->{rel}, 'all');
    chomp(my $count = _git($root, 'rev-list', '--count', "$proposal..HEAD"));
    my $msg = "the task's start cannot be confirmed: $why; confirming $proposal waives $proposal..HEAD"
        . " on both chains ($count commits, " . _show(_paths_between($root, $proposal, 'HEAD', @all)) . ')';
    if ($o{unverified}) {
        chomp(my $subject = _git($root, 'log', '-1', '--format=%s', $cand));
        $msg .= '; the proposed start is unverified, and its own change ('
             . CWF::Common::printable($subject) . ', ' . _show(_paths_between($root, "$cand^", $cand, @all))
             . ') is not reviewed';
    }
    _refuse('start', $msg, waive_line($ctx->{num}, 'start', CWF::Common::head_commit($root), $proposal),
            candidate => $cand);
}

# A top-level task's candidate (D2 mark): the newest squash below the task's
# first commit. ($sha) or (undef, $why).
sub _squash_candidate {
    my ($ctx) = @_;
    return (undef, 'the task starts at the root commit, so no previous task closed before it')
        if $ctx->{rootless};
    return find_squash($ctx->{root}, $ctx->{lower});
}

# find_squash($root, $from, $num) -> ($sha) or (undef, $why): the newest
# first-parent commit from $from whose subject starts `Task ` (`Task <num>: `
# with $num), which must carry the D2 mark; an older one is never tried.
sub find_squash {
    my ($root, $from, $num) = @_;
    my $want = defined $num ? qr/\ATask \Q$num\E: / : qr/\ATask /;
    for my $line (grep { length } split /\0/,
                  _git($root, 'log', '--first-parent', '-z', '--format=%H %s', $from)) {
        my ($sha, $subject) = $line =~ /\A([0-9a-f]{40}) (.*)\z/s or die "git log output unreadable\n";
        next unless $subject =~ $want;
        my ($n, $why) = _squash_mark($root, $sha);
        return (undef, "$sha looks like a squash commit but is not one ($why)") unless defined $n;
        return ($sha);
    }
    return (undef, defined $num ? "no squash commit for task $num in the first-parent history"
                                : 'no previous task closed before this one (no squash commit in its history)');
}

# The D2 mark of a candidate: ($num, $task_dir_rel) or (undef, $why).
sub _squash_mark {
    my ($root, $sha) = @_;
    my ($parents, $msg) = _git($root, 'log', '-1', '--format=%P%n%B', $sha) =~ /\A([^\n]*)\n(.*)\z/s;
    my ($num) = $msg =~ /\ATask ($CWF::TaskPath::TASK_NUM_RE): \S/
        or return (undef, 'its subject is not "Task <num>: <title>"');
    return (undef, 'it does not have exactly one parent') unless split(' ', $parents) == 1;
    return (undef, 'it carries a CwF-Seal trailer') if $msg =~ /^CwF-Seal:/m;
    for my $p (grep { length } split /\0/, _git($root, 'diff-tree', '-r', '-z', '--no-commit-id',
                                                '--name-only', '--diff-filter=A', "$sha^", $sha)) {
        my @seg = split m{/}, $p;
        for my $i (0 .. $#seg - 1) {
            my ($n) = CWF::TaskPath::parse_dirname($seg[$i]) or next;
            last unless $n eq $num;
            my $dir = join('/', @seg[0 .. $i]);
            # The path goes into glob pathspecs, from a commit anyone can write.
            return (undef, 'its task path contains a glob character') if $dir =~ /[*?\[\]\\]/;
            # Added by this commit, not a file added to a task that already existed.
            return (undef, "task $num\'s directory exists before it")
                if length _git($root, 'ls-tree', '-d', '-z', '--name-only', "$sha^", '--', $dir);
            return ($num, $dir);
        }
    }
    return (undef, "it does not add task $num\'s directory");
}

# A subtask's candidate: the parent's newest passing seal reachable from the
# subtask's first commit, else the parent's own start. ($sha, undef, $pctx),
# the parent's context kept for the walk check.
sub _subtask_candidate {
    my ($ctx, $parent_num, $level) = @_;
    require File::Basename;
    my $pctx = task_context({ full_path => File::Basename::dirname($ctx->{dir}), num => $parent_num },
                            start => 0);
    my %seen;
    my @pass = grep { $_->{pass} && !$seen{ $_->{sha} }++ && _ancestor($ctx->{root}, $_->{sha}, $ctx->{origin}) }
               map { @{ records($pctx, $_, $level) } } qw(plan exec);
    my $newest = List::Util::reduce { _ancestor($ctx->{root}, $a->{sha}, $b->{sha}) ? $b : $a } @pass;
    return ($newest->{sha}, undef, $pctx) if $newest;
    $pctx->{baseline} = start_of($pctx, $level);
    return ($pctx->{baseline}, undef, $pctx);
}

# Whether $sha is a passing parent seal whose CwF-Start walk reaches the parent's start.
sub _on_parent_walk {
    my ($pctx, $sha, $level) = @_;
    $pctx->{baseline} //= start_of($pctx, $level);
    return 1 if $sha eq $pctx->{baseline};
    my %by = map { $_->{sha} => $_ } grep { $_->{pass} } map { @{ records($pctx, $_, $level) } } qw(plan exec);
    my %seen;
    for (my $c = $by{$sha}; $c && !$seen{ $c->{sha} }++; $c = $by{ $c->{start} }) {
        return 1 if $c->{start} eq $pctx->{baseline};
    }
    return 0;
}

# verify_squash($root, $sha, $level) -> undef when $sha is a verified closure of
# the previous task, else the cause (c- D2 steps 1-6).
sub verify_squash {
    my ($root, $sha, $level) = @_;
    $level //= level($root);
    my ($num, $rel) = _squash_mark($root, $sha);
    return "it looks like a squash commit but is not one ($rel)" unless defined $num;
    my @cp = grep {
        my $n = s{\Arefs/heads/}{}r;
        $n =~ s/-checkpoints\z// && do { my ($bn) = CWF::TaskPath::parse_branch($n); defined $bn && $bn eq $num };
    } grep { /-checkpoints\z/ } map { s/\n\z//r } split /^/,
        _git($root, 'for-each-ref', '--format=%(refname)', 'refs/heads/');
    return "task $num has " . (@cp ? 'several checkpoints branches' : 'no local checkpoints branch')
        unless @cp == 1;
    chomp(my $tip = _git($root, 'rev-parse', '--verify', "$cp[0]^{commit}"));
    chomp(my $st = _git($root, 'rev-parse', "$sha^{tree}"));
    chomp(my $tt = _git($root, 'rev-parse', "$tip^{tree}"));
    return 'its tree differs from its checkpoints branch: was this task branched before the'
         . ' previous task was squashed?' unless $st eq $tt;
    my ($base) = $rel =~ m{\A(.*)/[^/]+\z};
    my @dirs = grep { my ($n) = CWF::TaskPath::parse_dirname($_); defined $n && $n eq $num }
               map { s{\A.*/}{}r } grep { length }
               split /\0/, _git($root, 'ls-tree', '-d', '-z', '--name-only', $tip, defined $base ? "$base/" : '.');
    return "the checkpoints tip holds " . scalar(@dirs) . " directories for task $num, not 1" unless @dirs == 1;
    chomp(my $parent = _git($root, 'rev-parse', "$sha^"));
    # Any failure reading the tip is this squash's cause, so the start refuses with a route.
    my $cause;
    return $cause if eval { $cause = _verify_tip($root, $rel, $tip, $parent, $level); 1 };
    my $e = $@ || 'unknown error';
    return 'its checkpoints branch cannot be read: ' . (is_refusal($e) ? $e->message : $e =~ s/\s+\z//r);
}

# Steps 5 and 6: the tip's seals start at the squash's parent and close there.
sub _verify_tip {
    my ($root, $rel, $tip, $parent, $level) = @_;
    my $ctx = task_context_at($root, $rel, $tip, $parent);
    my ($rec) = _recorded_start($ctx, $level);
    return 'its checkpoints branch has no seal (made before seals)' unless defined $rec;
    return "its checkpoints branch starts at $rec, not at the squash's parent" unless $rec eq $parent;
    my ($cause) = closure(undef, 'j', squash => 1, ctx => $ctx, end => $tip, level => $level);
    return defined $cause ? "its checkpoints branch does not close: $cause" : undef;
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
    # A lens outside the phase's full set (any vintage) is not this phase's round.
    my %full = map { lc($_) => 1 }
        @{ CWF::TaskState::expected_lenses($s->{phase}, CWF::TaskState::PRIVACY_LENS_CUTOVER()) };
    for my $lens (sort keys %state) {
        return 'lens ' . CWF::Common::printable($lens) . ' is not in the phase\'s set' unless $full{$lens};
    }
    return undef;
}

# The paths in $from..$to a j seal cannot sign off (c- D3/D4): any path but the
# bookkeeping; the config when it changed beyond its version. The Baseline
# Commit line is informational since Task 326, so moving it is bookkeeping.
# Dies when the range cannot be read.
sub bookkeeping_offenders {
    my ($ctx, $from, $to) = @_;
    my $root = $ctx->{root};
    my @off = @{ _paths_between($root, $from, $to, chain_specs($ctx->{rel}, 'non-bookkeeping')) };
    # A bookkeeping match must be exactly a bookkeeping name (a literal
    # pathspec also matches files below a same-named directory), and must not
    # become anything but a plain file: a symlink, a gitlink or a new mode is
    # not text j- wrote.
    my $cfg = CWF::Versioning::config_shown();
    my @raw = split /\0/, _git($root, 'diff', '--raw', '-z', '--no-renames', $from, $to, '--',
                               chain_specs($ctx->{rel}, 'bookkeeping'));
    while (my ($meta, $path) = splice @raw, 0, 2) {
        my ($old, $new) = $meta =~ /\A:([0-7]{6}) ([0-7]{6}) /a or die "git diff --raw output unreadable\n";
        push @off, $path unless _is_bookkeeping($ctx->{rel}, $path);
        push @off, $path unless $new eq '100644' || $new eq '000000';
    }
    push @off, $cfg if CWF::Versioning::differs_beyond_version(map { _blob($root, $_, $cfg) } $from, $to);
    my %seen;
    return sort grep { !$seen{$_}++ } @off;
}

# [paths] changed between two commits under @specs.
sub _paths_between {
    my ($root, $from, $to, @specs) = @_;
    return [grep { length } split /\0/, _git($root, 'diff', '--name-only', '-z', '--no-renames',
                                              $from, $to, '--', @specs)];
}

# The octets of $path at $commit, or undef when the commit has no such file.
sub _blob {
    my ($root, $commit, $path) = @_;
    return undef unless length _git($root, 'ls-tree', '-z', '--full-tree', $commit, '--', $path);
    return _git($root, 'cat-file', 'blob', "$commit:$path");
}

# ($tip_sha, $tip_seal|undef, \@walk) for $chain.
sub tip {
    my ($ctx, $chain, $level) = @_;
    my $recs = records($ctx, $chain, $level // level($ctx->{root}));
    my ($sha, $walk) = tip_of($recs, $ctx->{baseline});
    return ($sha, (@$walk ? $walk->[-1] : undef), $walk, $recs);
}

# phase_closed($task, $file) -> the commit that closed the phase file $file (a
# name, e.g. f-implementation-exec.md) on HEAD's first-parent history, or undef
# (c- D5). Takes the task: task_context dies for v2.1. A checkpoint subject
# closes a reviewed v2.2 phase only above one of its own seals, so a hand-made
# subject cannot. A git failure dies.
sub phase_closed {
    my ($task, $file) = @_;
    require CWF::WorkflowFiles;
    my ($letter, $stem) = (CWF::WorkflowFiles::phase_letter_of($file), CWF::WorkflowFiles::phase_stem_of($file));
    die "not a phase file name\n" unless defined $letter && defined $stem;
    my ($root, $rel) = locate($task) or return undef;
    my $chain = chain_of($letter);
    my ($ctx, %own);
    if (seals_judge($task)) {
        $ctx = eval { task_context($task, start => 0) };
        if (my $e = $@) { return undef if is_refusal($e) && $e->kind eq 'uncommitted'; die $e }
        %own = map { $_->{phase} eq $letter && $_->{pass} ? ($_->{sha} => 1) : () }
               @{ records($ctx, $chain, level($root)) }
            if $chain;
    }
    else {
        my $o = _origin($root, $rel) // return undef;
        $ctx = { origin => $o->{commit}, defined $o->{parent} ? (lower => $o->{parent}) : (rootless => 1) };
        $chain = undef;
    }
    require CWF::TaskLayout;
    my @log = split /\0/, _git($root, 'log', '--first-parent', '-z', '--format=%H%x00%s',
                               $ctx->{rootless} ? 'HEAD' : "$ctx->{lower}..HEAD");
    my ($num, @c) = ($task->{num});
    push @c, [splice @log, 0, 2] while @log >= 2;
    return $ctx->{origin} if _closed_by_squash($root, $rel, $num, $ctx->{origin}, \@c);
    my $match;
    for my $commit (@c) {
        return $match if $own{ $commit->[0] };
        next if $match || (CWF::TaskLayout::checkpoint_stem($num, $commit->[1]) // '') ne $stem;
        $match = $commit->[0];
        return $match unless $chain;
    }
    return undef;
}

# A squashed task's one commit closes every phase: the oldest in the range, not
# a checkpoint subject, no later commit of the task, the squash mark, and a
# Finished retrospective in its tree, which a hand-made first commit lacks.
sub _closed_by_squash {
    my ($root, $rel, $num, $origin, $c) = @_;
    require CWF::TaskState;
    require CWF::TaskLayout;
    return 0 if !@$c || $c->[-1][0] ne $origin
        || defined CWF::TaskLayout::checkpoint_stem($num, $c->[-1][1])
        || List::Util::any { $_->[1] =~ /\ATask \Q$num\E: / } @$c[0 .. $#$c - 1];
    return 0 unless ((_squash_mark($root, $origin))[0] // '') eq $num;
    my $j = _blob($root, $origin, "$rel/j-retrospective.md") // return 0;
    return CWF::TaskState::status_of_lines([split /^/m, $j]) eq 'Finished' ? 1 : 0;
}

# (\@changed, \@untracked) under review against $tip. Changed: differs in the
# working tree or the index. Untracked (owner, Task 324): a non-ignored symlink,
# or non-empty regular file, below the top level; the top level and empty or
# device files are the sandbox's placeholders, never work.
sub changed_since {
    my ($ctx, $tip, $chain) = @_;
    my @specs = ref $chain ? @$chain : chain_specs($ctx->{rel}, $chain);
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
# ($cause, $route). At HEAD by default; with end => $sha, the chain as committed
# at $sha, no working tree read and no finding checks (D1); ctx => is accepted
# only with end. A start Refusal is returned as (message, route); any other
# failure dies (callers refuse).
sub closure {
    my ($task, $letter, %o) = @_;
    die "closure: ctx without end\n" if $o{ctx} && !defined $o{end};
    my @r = eval { _closure($task, $letter, %o) };
    if (my $e = $@) {
        return ($e->message, $e->route // 'see the cause') if is_refusal($e) && $e->kind ne 'history';
        die $e;
    }
    return @r;
}

sub _closure {
    my ($task, $letter, %o) = @_;
    my $chain = $o{squash} ? 'exec' : chain_of($letter);
    require CWF::TaskState;
    my $at = $o{end};
    return () unless $o{ctx} || $o{squash} || (defined $chain
        && CWF::TaskState::keeps_rounds(seals_judge($task) || CWF::TaskPath::detect_format($task->{full_path}),
                                        $letter));
    my $ctx = $o{ctx} // task_context($task);
    my $level = $o{level} // level($ctx->{root});
    my ($tip, $seal, undef, $recs) = tip($ctx, $chain, $level);
    my $waive = waive_line($ctx->{num}, $letter, CWF::Common::head_commit($ctx->{root}));
    # Only this phase's own review seal: another phase's tip resolved its
    # findings at its own closure. The squash asks for j, the last phase, so a
    # j round's findings hold it too. Not at a commit: the phase files describe
    # the current task.
    if (!defined $at && $seal && $seal->{kind} eq 'review' && $seal->{phase} eq $letter
        && CWF::TaskState::resolves_findings($letter, $task->{full_path})) {
        my $family = CWF::TaskState::letter_family($letter);
        my ($wf, $why) = CWF::TaskState::review_wf_file($ctx->{dir}, family => $family,
            phase => CWF::TaskState::round_phase($family, $letter));
        die "the phase file of $letter cannot be found ($why)\n" unless defined $wf;
        # At the round limit the limit decision answers, as control does (c- D6, FR8).
        my ($ans, $d) = CWF::TaskState::limit_decision($ctx->{dir}, $family, $letter, $wf);
        # The decision reads the newest round, passing or not: it may close only
        # when that round is the tip's.
        my $newest = List::Util::first { $_->{kind} eq 'review' && $_->{phase} eq $letter } @$recs;
        $ans = 'not-at-limit' if $ans eq 'agent-close' && $newest->{sha} ne $seal->{sha};
        if ($ans eq 'owner') {
            my $q = CWF::TaskState::owner_question(undef, undef, undef, [$ans, $d]);
            return ("the round limit is reached: $q->[1]", "the owner runs: $waive");
        }
        return ('the last round has unflagged findings at the round limit',
                'record a flag for each finding (cwf-record-finding-resolution)')
            if $ans eq 'flags-pending';
        my @r = $ans eq 'agent-close' ? ()
              : CWF::TaskState::finding_resolution_refusal($wf, $letter, seal => $seal, root => $ctx->{root});
        return ("the last round has unresolved findings ($r[0]"
                . (ref $r[1] && $r[1]{route} ? ", route $r[1]{route}" : '') . ')',
                'record a flag for each finding (cwf-record-finding-resolution), or the owner waives: '
                . $waive) if @r;
    }
    my $is_j = $o{squash} || $letter eq 'j';
    my $j_tip = $is_j && $seal && $seal->{phase} eq 'j';
    my ($changed, $untracked);
    my $since = sub {
        my @specs = ref $_[0] ? @{ $_[0] } : chain_specs($ctx->{rel}, $_[0]);
        return changed_since($ctx, $tip, \@specs) unless defined $at;
        return (_paths_between($ctx->{root}, $tip, $at, @specs), []);
    };
    if ($j_tip) {
        # After the j seal (c- D5): every tracked path, less the j round's own
        # directory; j-retrospective.md passes when only its masked lines moved.
        ($changed, $untracked) = $since->([':(top)',
            $seal->{kind} eq 'review' ? (":(top,glob,exclude)$seal->{dir}/**") : ()]);
        my $jf = "$ctx->{rel}/j-retrospective.md";
        @$changed = grep { $_ ne $jf } @$changed
            if grep({ $_ eq $jf } @$changed) && _j_masked_same($ctx, $tip, $jf, $at);
    }
    else {
        # With no j seal, j's bookkeeping is unread too (c- D3), whichever skill ran.
        ($changed, $untracked) = $since->($is_j ? 'all' : $chain);
    }
    # Untracked first: no waiver clears it, as the file still differs from HEAD.
    return ('untracked files under review (' . _show($untracked) . ')',
            'commit each with cwf-seal work --add=<path> and run a review round, or remove'
            . ' or ignore it') if @$untracked;
    return () unless @$changed;
    my $cause = 'work changed since the last review or waiver (' . _show($changed) . ')';
    my $newest = $recs->[0];
    $cause .= '; the newest j seal does not pass: ' . $newest->{problem}
        if $is_j && $newest && $newest->{phase} eq 'j' && !$newest->{pass};
    if ($is_j) {
        # Code is never signed off at j-: no round or cwf-seal work there covers it.
        return ($cause, "work outside the bookkeeping cannot be signed off at j-: revert it, or the owner runs: $waive")
            if List::Util::any { !_is_bookkeeping($ctx->{rel}, $_) } @$changed;
    }
    return ($cause, 'run the privacy round (.cwf/docs/skills/retrospective-extras.md § "Privacy round'
            . " (Step 9a)\"), or the owner runs: $waive") if $is_j && !$j_tip;
    return ($cause, "commit it (cwf-seal work) and run a review round, or the owner runs: $waive");
}

# Whether j-retrospective.md, in the working tree and the index (or at commit
# $at), differs from the seal's end in masked lines only.
sub _j_masked_same {
    my ($ctx, $end, $jf, $at) = @_;
    my $then = _blob($ctx->{root}, $end, $jf) // return 0;
    require CWF::IO;
    my ($now) = defined $at ? _blob($ctx->{root}, $at, $jf) : CWF::IO::read_bytes("$ctx->{root}/$jf");
    my $staged = defined $at ? $now : eval { _git($ctx->{root}, 'cat-file', 'blob', ":$jf") };
    return 0 unless defined $now && defined $staged;
    my @k = ('j', $ctx->{num}, $ctx->{version});
    my $want = CWF::TaskState::review_record_masked_hash($then, @k);
    return $want eq CWF::TaskState::review_record_masked_hash($now, @k)
        && $want eq CWF::TaskState::review_record_masked_hash($staged, @k);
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
    my ($task, $letter, $end, %o) = @_;
    die "--end must be a 40-hex commit\n" unless ($end // '') =~ $SHA;
    return _seal_start($task, $end, $o{start}) if $letter eq 'start';
    my $ctx = task_context($task);
    my $level = _owner_end($ctx, $end);
    my $chain = chain_of($letter) // die "phase $letter has no chain\n";
    my ($tip) = tip($ctx, $chain, $level);
    chomp(my $subject = _git($ctx->{root}, 'log', '-1', '--format=%s', $ctx->{baseline}));
    # j shows everything but round output, its prose included: that is what is waived.
    return _write_seal($ctx, $level, letter => $letter, kind => 'waiver', start => $tip, end => $end,
        specs => [chain_specs($ctx->{rel}, $letter eq 'j' ? 'all' : $chain)],
        extra => "baseline $ctx->{baseline} " . CWF::Common::printable($subject) . "\n");
}

# The owner's start confirmation (D5): accepted only when start_of refuses with
# kind 'start' and _start_admissible holds. It waives start..HEAD on both chains.
sub _seal_start {
    my ($task, $end, $start) = @_;
    die "--start must be a 40-hex commit\n" unless ($start // '') =~ $SHA;
    my $ctx = task_context($task, start => 0);
    my $level = _owner_end($ctx, $end);
    _git($ctx->{root}, 'cat-file', '-e', "$start^{commit}");
    my $held = eval { start_of($ctx, $level); 1 };
    my $e = $@;
    die "the task's start holds: there is nothing to confirm\n" if $held;
    die $e unless is_refusal($e) && $e->kind eq 'start';
    my $why = _start_admissible($ctx, $start, $e->{candidate});
    die "--start $why\n" if defined $why;
    return _write_seal($ctx, $level, letter => 'a', kind => 'start', start => $start, end => $end,
                       specs => [chain_specs($ctx->{rel}, 'all')]);
}

# The owner's routes write at the HEAD the refusal named: the signing level, or dies.
sub _owner_end {
    my ($ctx, $end) = @_;
    my $head = CWF::Common::head_commit($ctx->{root}) // '';
    die "HEAD ($head) is not --end ($end): HEAD moved since the refusal; re-run closure\n"
        unless $head eq $end;
    return level($ctx->{root});
}

# The one writer of a seal that changes no files: the range shown to the owner
# (subject and paths escaped: they are the agent's to write), then the commit,
# parent $end, and HEAD moved to it. Touches no index, worktree, filter or hook.
sub _write_seal {
    my ($ctx, $level, %o) = @_;
    my ($root, $start, $end) = ($ctx->{root}, $o{start}, $o{end});
    my $count = _git($root, 'rev-list', '--count', "$start..$end");
    my $range = "start $start\n" . ($o{extra} // '') . "end $end\ncommits $count" . "changed paths:\n"
        . join('', map { '  ' . CWF::Common::printable($_) . "\n" } @{ _paths_between($root, $start, $end, @{ $o{specs} }) });
    my $new = _git({ loud => 1 }, $root, _nosign($level), 'commit-tree', _sign($level), '-p', $end,
                   '-m', _message($ctx, $o{letter}, $o{kind}, $start, $end), "$end^{tree}");
    chomp $new;
    _git({ loud => 1 }, $root, 'update-ref', '-m', "cwf-seal waive $o{kind}", 'HEAD', $new, $end);
    return wantarray ? ($new, $range) : $new;
}

1;
