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
# { index => 1 } keeps GIT_INDEX_FILE: in a commit hook that index is the commit
# (git's own lock file under -a or a pathspec), and the real one is not.
sub _unset {
    my %keep = (XDG_CONFIG_HOME => $_[0]{xdg}, GIT_INDEX_FILE => $_[0]{index});
    return [grep { !$keep{$_} } @UNSET];
}

# git with history as committed (pinned_git's flags, less --literal-pathspecs:
# the chain specs are magic pathspecs), location variables dropped and HOME the
# account's own; dies naming the call on failure, with git's own words when the
# first argument is { loud => 1 } (the owner's waiver). { stdin => $octets } feeds it.
sub _git {
    my $o = ref $_[0] eq 'HASH' ? shift : {};
    my ($root, @args) = @_;
    delete local $ENV{GIT_SHALLOW_FILE};
    # No index refresh, no hook, and no signature program run by `log`
    # (log.showSignature): reading must never write the index or run repo config.
    my ($out, $code, undef, $err) = CWF::Common::capture_git({ chdir => $root,
        stderr => $o->{loud} ? 'capture' : 'discard',
        defined $o->{stdin} ? (stdin => $o->{stdin}) : (),
        env => { GIT_GRAFT_FILE => '/dev/null', HOME => _home(), GIT_OPTIONAL_LOCKS => '0' },
        unset => _unset($o) },
        '--no-replace-objects', '-c', 'core.hooksPath=/dev/null', '-c', 'log.showSignature=false', @args);
    # { status => 1 }: the exit code is the answer (0 or 1), as for merge-base
    # --is-ancestor. Could-not-run (-1) and killed (-2) are not answers: they die.
    return $code if $o->{status} && ($code == 0 || $code == 1);
    if ($code) {
        splice @args, 0, 2 while $args[0] eq '-c';
        die "git $args[0] failed (exit $code)" . ($o->{loud} ? ': ' . CWF::Common::printable($err // '') : '') . "\n";
    }
    return $out;
}

# git config or verify-commit, HOME the account's own: capture_git's values.
# { merge => 1 } puts what git says on stderr in the output.
sub _plain {
    my $o = ref $_[0] eq 'HASH' ? shift : {};
    my ($root, @args) = @_;
    return CWF::Common::capture_git({ chdir => $root, stderr => $o->{merge} ? 'merge' : 'discard',
        env => { HOME => _home() }, unset => [@UNSET] }, @args);
}

# One git config read: its output, or undef for "not set". git exits 1 for that,
# and also for a file it cannot open; only the second prints anything. Dies on
# every failure, so a broken config never reads as an unsigned one. The message
# is asked for apart, after a failure: merged into a value it would change it,
# and capturing it needs a temporary file, which a sandbox may not allow.
sub _cfg {
    my ($root, @args) = @_;
    my ($out, $code, $detail) = _plain($root, 'config', @args);
    return $out if $code == 0;
    my ($err, $again) = _plain({ merge => 1 }, $root, 'config', @args);
    $err =~ s/\s+\z//;
    return undef if $code == 1 && $again == 1 && !length $err;
    die CWF::Common::git_failed(CWF::Common::printable("config @args"), $code, $detail)
        . (length $err ? ': ' . CWF::Common::printable($err) : '') . "\n";
}

# 'required' or 'default'; when required, dies on agent-writable signing
# config or a missing global key (c- D6). Every caller checks first. reads =>
# \%reads: as CWF::PhaseSetHistory::origin's.
sub level {
    my ($root, %o) = @_;
    return ($o{reads} // {})->{level}{$root} //= _level($root);
}

sub _level {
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
    # Listed and filtered here: git's own --get-regexp compares a pattern with
    # the lower-cased key, so one in the usual spelling matches nothing.
    for my $line (split /^/, _cfg($root, qw(--show-scope --no-includes --name-only --list)) // '') {
        my ($scope, $k) = $line =~ /\A([a-z]+)\t(.+)\n\z/ or die "git config output unreadable\n";
        die "seal signing is required, but repo-local config sets $k: remove it\n"
            if ($scope eq 'local' || $scope eq 'worktree')
            && $k =~ /\A(?:gpg\.|include\.|includeif\.|user\.signingkey\z|cwf\.reviewsigning\z|commit\.gpgsign\z)/i;
    }
    die "seal signing is required: set user.signingKey in your global git config\n"
        unless defined _cfg($root, '--global', '--no-includes', '--get', 'user.signingKey');
    my $fmt = _cfg($root, '--global', '--no-includes', '--get', 'gpg.format') // '';
    die "seal signing is required: set gpg.ssh.allowedSignersFile in your global git config\n"
        if $fmt =~ /\Assh/ && !defined _cfg($root, '--global', '--no-includes', '--get', 'gpg.ssh.allowedSignersFile');
    return 'required';
}

# verify-commit's exit code: 0 verified; 1 not, or an object git cannot read
# (it does not tell them apart); anything else is no answer.
sub _verify_code { return (_plain($_[0], 'verify-commit', $_[1]))[1] }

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
    my ($root, $rel, $reads) = @_;
    my @seg = split m{/}, $rel;
    pop @seg while @seg && CWF::TaskPath::parse_dirname($seg[-1]);
    require CWF::PhaseSetHistory;
    return CWF::PhaseSetHistory::origin($root, join('/', @seg), $rel, reads => $reads);
}

# seals_judge($task) -> the version seals judge it at, or 0 (Task 326 D9): the
# working-tree headers when they read 2.2, else 2.2 history (first_v22 from the
# origin) dies a 'format' Refusal; a history read error dies 'history'. With no
# origin (not committed yet, or its plan file moved away) the history is read by
# the task's number, so moving the file cannot hide it (Task 333).
sub seals_judge {
    my ($task) = @_;
    require CWF::TaskState;
    my $version = CWF::TaskPath::detect_format($task->{full_path});
    return $version if CWF::TaskState::shared_rounds($version);
    my ($root, $rel) = locate($task) or return 0;
    my $o = _origin($root, $rel);
    my $f = $o ? CWF::PhaseSetHistory::first_v22($root, $o)
          : defined CWF::Common::head_commit($root) ? _number_first_v22($root, $task->{num}, 'HEAD') : {};
    _refuse('history', "the task's history cannot be read (git failed)")
        if ($f->{why} // '') eq 'git-failed';
    _refuse('format', "the task's history is format v2.2 but its headers read v$version",
            'restore the 2.2 headers') if defined $f->{sha};
    return 0;
}

# first_v22 up to $tip over every a-task-plan.md path its history holds in a
# directory for task $num; {} when there is none.
sub _number_first_v22 {
    my ($root, $num, $tip) = @_;
    my %plan;
    for my $p (grep { length } map { s/\A\n+//r } split /\0/, _git($root, 'log', '--full-history', '--no-renames',
                   '--name-only', '-z', '--format=', $tip, '--', ':(top,glob)**/a-task-plan.md')) {
        my ($dir) = $p =~ m{([^/]+)/a-task-plan\.md\z} or next;
        my ($n) = CWF::TaskPath::parse_dirname($dir);
        $plan{$p} = 1 if defined $n && $n eq $num;
    }
    return {} unless %plan;    # an empty path list would be the whole history to git
    require CWF::PhaseSetHistory;
    return CWF::PhaseSetHistory::first_v22($root, { paths => [sort keys %plan] }, $tip);
}

# The task's context (Task 326 D3): {root, rel, num, dir, version, origin,
# lower|rootless, end, entries, baseline}. `entries` is the one history read,
# every seal over origin^..HEAD; `baseline` is the derived start (start_of),
# skipped with start => 0. reads => \%reads (as origin's) keeps the context, for
# start => 0 only: a kept one has no baseline for a caller that needs it.
sub task_context {
    my ($task, %o) = @_;
    my $derive = !exists $o{start} || $o{start};
    my $kept = $derive ? {} : (($o{reads} // {})->{context} //= {});
    my $key = $task->{full_path};
    return $kept->{$key} if $kept->{$key};
    my ($root, $rel) = locate($task) or die "the task directory is not in a git work tree\n";
    # Seals review v2.2 tasks only (owner, Task 324): a v2.1 task is not judged as one.
    my $version = seals_judge($task) or die "the task is format v"
        . CWF::TaskPath::detect_format($task->{full_path}) . ", and seals review v2.2 tasks only:"
        . " migrate it with .cwf/scripts/migrations/migrate-v2.1-to-v2.2\n";
    my $origin = _origin($root, $rel, $o{reads})
        // _refuse('uncommitted', 'the task is not committed yet', 'commit a-task-plan.md first');
    my $ctx = { root => $root, rel => $rel, num => $task->{num}, dir => $task->{full_path},
                version => $version, origin => $origin->{commit}, end => 'HEAD' };
    if (defined $origin->{parent}) { $ctx->{lower} = $origin->{parent} } else { $ctx->{rootless} = 1 }
    $ctx->{entries} = _read_seals($ctx);
    $ctx->{baseline} = start_of($ctx) if $derive;
    return $kept->{$key} = $ctx;
}

# The context of a task as committed at $sha, its chain started at $start (D1):
# no derivation, so verifying a squash never recurses. %bound: where the seals
# are read from (lower or rootless), when not $start.
sub task_context_at {
    my ($root, $rel, $sha, $start, %bound) = @_;
    my $plan = blob_at($root, $sha, "$rel/a-task-plan.md") // die "no a-task-plan.md at $sha\n";
    require CWF::WorkflowFiles;
    my ($num) = CWF::TaskPath::parse_dirname((split m{/}, $rel)[-1]);
    my $ctx = { root => $root, rel => $rel, num => $num, dir => "$root/$rel", end => $sha,
                version => CWF::WorkflowFiles::template_version_of_text($plan) // '2.1',
                lower => $start, baseline => $start, %bound };
    $ctx->{entries} = _read_seals($ctx);
    return $ctx;
}

# Every seal commit over lower..end (end alone when the task's first commit is
# the root): [sha, \@parents, message, [[status, path], ..]], newest first.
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
    my $paths = _changed_paths($ctx->{root}, map { $_->[0] } @out);
    push @$_, $paths->{ $_->[0] } for @out;
    return \@out;
}

# Commit ids given to one `diff-tree --stdin`. It answers while it still reads,
# and capture_cmd writes all its input before reading: the ids must fit the
# smallest pipe (16 KiB), or both sides wait for ever.
our $IDS_PER_CALL = 256;

# {sha => [[status, path], ..]} for @shas. Git says nothing about a commit it
# cannot read, and a waiver passes only when it changes no file, so the answer
# must name exactly the commits asked about (--always lists one with no
# changes). Read by position: a path may look like a commit id.
sub _changed_paths {
    my ($root, @shas) = @_;
    my @left = @shas;
    my @f;
    while (my @some = splice @left, 0, $IDS_PER_CALL) {
        push @f, split /\0/, _git({ stdin => join('', map { "$_\n" } @some) }, $root, 'diff-tree', '--stdin',
                                  '--always', '-r', '-z', '--no-renames', '--name-status');
    }
    my (%paths, $sha);
    while (@f) {
        my $f = shift @f;
        if ($f =~ /\A[A-Z]\z/ && defined $sha && @f) { push @{ $paths{$sha} }, [$f, shift @f]; next }
        die "git diff-tree output unreadable\n" unless $f =~ /\A[0-9a-f]{40}\z/ && !$paths{$f};
        $paths{ $sha = $f } = [];
    }
    die "git diff-tree did not answer for every seal\n"
        unless join(' ', sort keys %paths) eq join(' ', sort @shas);
    return \%paths;
}

# Every seal of $chain in the context's range, newest first, each judged (c- D2,
# D8); a start seal belongs to both chains. Memoised on the context, unless git
# failed to read one ({unread}): that seal does not pass, and is asked again.
sub records {
    my ($ctx, $chain, $level) = @_;
    return $ctx->{judged}{$chain}{$level} if $ctx->{judged}{$chain}{$level};
    my %letters = map { $_ => 1 } _letters($chain);
    my @out;
    for my $e (@{ $ctx->{entries} }) {
        my ($sha, $parents, $msg, $paths) = @$e;
        my $s = parse({ sha => $sha, parents => $parents, message => $msg, paths => $paths }, $ctx->{rel});
        next unless defined $s->{phase} && ($letters{ $s->{phase} } || ($s->{kind} // '') eq 'start');
        $s->{problem} //= _round_problem($ctx, $s, $paths) if $s->{kind} eq 'review';
        # A j seal signs off bookkeeping only (c- D4); a failure fails this seal alone.
        if ($s->{kind} eq 'review' && $s->{phase} eq 'j' && !defined $s->{problem}) {
            my @off;
            if (eval { @off = bookkeeping_offenders($ctx, $s->{start}, $s->{end}); 1 }) {
                $s->{problem} = 'a j seal covers what it cannot sign off (code, a config change beyond'
                    . ' the version, or a file that is not plain text): ' . _show(\@off) if @off;
            }
            else {
                my $err = $@;
                @$s{qw(problem unread)} = ('the j range cannot be read: ' . ($err =~ s/\s+\z//r), 1);
            }
        }
        if ($level eq 'required' && !defined $s->{problem} && (my $code = _verify_code($ctx->{root}, $sha))) {
            $s->{problem} = 'signature does not verify';
            $s->{unread} = 1 if $code != 1;
        }
        $s->{pass} = !defined $s->{problem};
        push @out, $s;
    }
    $ctx->{judged}{$chain}{$level} = \@out unless List::Util::any { $_->{unread} } @out;
    return \@out;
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
        my $why = verify_squash($ctx->{root}, $cand, $level, past => 1);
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

# The D2 mark of a candidate: ($num, $task_dir_rel) or (undef, $why). $rel: take
# only that directory, which a subtask's is inside its parent's. A review's start
# passes none: only a top-level task's squash starts the next task.
sub _squash_mark {
    my ($root, $sha, $rel) = @_;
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
            my $dir = join('/', @seg[0 .. $i]);
            next if defined $rel && $dir ne $rel;
            last if !defined $rel && $n ne $num;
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

# The refs of task $num's local checkpoints branches.
sub _checkpoints_branches {
    my ($root, $num) = @_;
    return grep {
        my $n = s{\Arefs/heads/}{}r;
        $n =~ s/-checkpoints\z// && do { my ($bn) = CWF::TaskPath::parse_branch($n); defined $bn && $bn eq $num };
    } grep { /-checkpoints\z/ } map { s/\n\z//r } split /^/,
        _git($root, 'for-each-ref', '--format=%(refname)', 'refs/heads/');
}

# verify_squash($root, $sha, $level, past => 1) -> undef when $sha is a verified
# closure of the previous task, else the cause (c- D2 steps 1-6). past: as closure's,
# for the closure of its tip.
sub verify_squash {
    my ($root, $sha, $level, %o) = @_;
    $level //= level($root);
    my ($num, $rel) = _squash_mark($root, $sha);
    return "it looks like a squash commit but is not one ($rel)" unless defined $num;
    my @cp = _checkpoints_branches($root, $num);
    return "task $num has " . (@cp ? 'several checkpoints branches' : 'no local checkpoints branch')
        unless @cp == 1;
    chomp(my $tip = _git($root, 'rev-parse', '--verify', "$cp[0]^{commit}"));
    chomp(my $st = _git($root, 'rev-parse', "$sha^{tree}"));
    chomp(my $tt = _git($root, 'rev-parse', "$tip^{tree}"));
    # The ledger even for a past squash: this is the last place that sees an entry
    # added in one, as every later window starts after it.
    return 'its tree differs from its checkpoints branch: was this task branched before the'
         . " previous task was squashed, or does it add an acceptance that the owner's ledger does not hold,"
         . ' or is that ledger not trusted here (the owner enables the sandbox and runs cwf-claude-settings-merge)'
         . ' or not readable (cwf-privacy-accept names the fault)?'
        unless $st eq $tt || _only_accepts($root, _paths_between($root, $tip, $sha), $tip, [$sha], ledger => 1);
    my ($base) = $rel =~ m{\A(.*)/[^/]+\z};
    my @dirs = grep { my ($n) = CWF::TaskPath::parse_dirname($_); defined $n && $n eq $num }
               map { s{\A.*/}{}r } grep { length }
               split /\0/, _git($root, 'ls-tree', '-d', '-z', '--name-only', $tip, defined $base ? "$base/" : '.');
    return "the checkpoints tip holds " . scalar(@dirs) . " directories for task $num, not 1" unless @dirs == 1;
    chomp(my $parent = _git($root, 'rev-parse', "$sha^"));
    # Any failure reading the tip is this squash's cause, so the start refuses with a route.
    my $cause;
    return $cause if eval { $cause = _verify_tip($root, $rel, $tip, $parent, $level, %o); 1 };
    my $e = $@ || 'unknown error';
    return 'its checkpoints branch cannot be read: ' . (is_refusal($e) ? $e->message : $e =~ s/\s+\z//r);
}

# Steps 5 and 6: the tip's seals start at the squash's parent and close there.
sub _verify_tip {
    my ($root, $rel, $tip, $parent, $level, %o) = @_;
    my $ctx = task_context_at($root, $rel, $tip, $parent);
    my ($rec) = _recorded_start($ctx, $level);
    return 'its checkpoints branch has no seal (made before seals)' unless defined $rec;
    return "its checkpoints branch starts at $rec, not at the squash's parent" unless $rec eq $parent;
    my ($cause) = closure(undef, 'j', squash => 1, ctx => $ctx, end => $tip, level => $level, %o);
    return defined $cause ? "its checkpoints branch does not close: $cause" : undef;
}

# D8 from the seal's own commit: the round file verifies (round_record_parse,
# kept on the seal as {record}), every expected lens is recorded, none error or
# missing, and each findings lens's report is in the seal.
sub _round_problem {
    my ($ctx, $s, $paths) = @_;
    my $octets = eval { _git($ctx->{root}, 'cat-file', 'blob', "$s->{sha}:$s->{dir}/round") };
    if (!defined $octets) { $s->{unread} = 1; return 'the round file cannot be read' }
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
    push @off, $cfg if CWF::Versioning::differs_beyond_version(map { blob_at($root, $_, $cfg) } $from, $to);
    @off = grep { !_only_accepts($root, [$_], $from, [$to]) } @off;
    my %seen;
    return sort grep { !$seen{$_}++ } @off;
}

# ---- the owner's added acceptances (Task 347) --------------------------------
# An entry the owner adds to the acceptance record is not work to review: they
# made it. Everything else that changes that file is, so the exception is exact.

my $ACCEPTS = '.privgrep-allow';

# The record's [mode, octets] at a commit, in the index ('index', or 'hook' for
# a commit hook's own) or on disk ('disk'); ['', undef] where there is none.
sub _accepts_at {
    my ($root, $where) = @_;
    if ($where eq 'disk') {
        my @st = lstat "$root/$ACCEPTS" or return ['', undef];
        return ['other', undef] unless -f _ && !($st[2] & 0111);
        require CWF::IO;
        my ($octets) = CWF::IO::read_bytes("$root/$ACCEPTS");
        return [defined $octets ? '100644' : 'other', $octets];
    }
    my $staged = $where eq 'index' || $where eq 'hook';
    my $o = { index => $where eq 'hook' };
    my @e = split /\0/, $staged ? _git($o, $root, 'ls-files', '-s', '-z', '--', ":(top,literal)$ACCEPTS")
                                : _git($root, 'ls-tree', '-z', '--full-tree', $where, '--', $ACCEPTS);
    return ['', undef] unless @e;
    my ($mode, $sha) = $e[0] =~ /\A([0-7]{6}) (?:blob )?([0-9a-f]{40})(?: 0)?\t\Q$ACCEPTS\E\z/ or return ['other', undef];
    return [$mode, _git($o, $root, 'cat-file', 'blob', $sha)];
}

# The lines $now has after all of $then, or undef when it is anything but $then
# with whole, new entries after it.
sub _added_accepts {
    my ($then, $now) = @_;
    my ($was, $is) = ($then->[1] // '', $now->[1]);
    return undef if $now->[0] ne '100644' || ($then->[0] ne '' && $then->[0] ne '100644');
    $was .= "\n" if length $was && $was !~ /\n\z/;
    return undef unless index($is, $was) == 0;
    require CWF::Privacy;
    my %seen = map { (s/\n\z//r => 1) } split /^/, $was;
    my @added = split /^/, substr $is, length $was;
    for my $l (@added) {
        return undef unless $l =~ s/\n\z// && $l =~ $CWF::Privacy::ACCEPTANCE_LINE_RE && !$seen{$l}++;
    }
    return \@added;
}

# Whether the acceptance record is the only one of @$paths, and in each state of
# @$now differs from commit $then only by entries the owner added. ledger => 1:
# their ledger must hold each, reason and all, as no reviewer reads it.
sub _only_accepts {
    my ($root, $paths, $then, $now, %o) = @_;
    return 0 unless @$paths == 1 && $paths->[0] eq $ACCEPTS;
    my $was = _accepts_at($root, $then);
    for my $where (@$now) {
        my $is = _accepts_at($root, $where);
        next if $is->[0] eq $was->[0] && ($is->[1] // '') eq ($was->[1] // '');
        my $added = _added_accepts($was, $is) // return 0;
        next unless $o{ledger};
        my ($v) = CWF::Privacy::acceptance_vouch($root, $added, whole => 1);
        return 0 if !$v || @{ $v->{unvouched} };
    }
    return 1;
}

# The entries of the record in the states @$now, which $then lacks, that the
# owner's ledger does not hold: their ids. A j seal takes an entry by its form,
# so that it reads the same on any machine; the j closure asks the ledger here.
sub _unheld_accepts {
    my ($root, $then, $now) = @_;
    require CWF::Privacy;
    # A record that does not parse there means no entry counts as already there.
    my ($had) = CWF::Privacy::acceptance_lines(_accepts_at($root, $then)->[1]);
    my %seen = map { $_ => 1 } @{ $had || [] };
    my @new;
    for my $where (@$now) {
        my ($lines, $bad) = CWF::Privacy::acceptance_lines(_accepts_at($root, $where)->[1]);
        die "$ACCEPTS cannot be read: $bad\n" unless $lines;
        push @new, grep { !$seen{$_}++ } @$lines;
    }
    return () unless @new;
    my ($v, $why) = CWF::Privacy::acceptance_vouch($root, \@new, whole => 1);
    die "$why\n" unless $v;
    return map { /\A([0-9a-f]{16})/ } @{ $v->{unvouched} };
}

# [paths] changed between two commits under @specs.
sub _paths_between {
    my ($root, $from, $to, @specs) = @_;
    return [grep { length } split /\0/, _git($root, 'diff', '--name-only', '-z', '--no-renames',
                                              $from, $to, '--', @specs)];
}

# The octets of $path at $commit, or undef when the commit has no such file.
sub blob_at {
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
# (c- D5).
sub phase_closed { return (phase_close_state(@_))[0] }

# phase_close_state($task, $file) -> ($sha, undef), (undef, $cause) when its
# newest checkpoint commit does not close it, or (undef, undef) with none (Task
# 333). Always two values. Takes the task: task_context dies for v2.1. A
# reviewed v2.2 phase is closed only where the closure gate accepts that commit,
# so a hand-made subject closes nothing the gate refuses, and a later seal of
# the phase reopens it. A git failure dies.
sub phase_close_state {
    my ($task, $file) = @_;
    require CWF::WorkflowFiles;
    my ($letter, $stem) = (CWF::WorkflowFiles::phase_letter_of($file), CWF::WorkflowFiles::phase_stem_of($file));
    die "not a phase file name\n" unless defined $letter && defined $stem;
    my ($root, $rel) = locate($task) or return (undef, undef);
    my $chain = chain_of($letter);
    my ($ctx, %own);
    if (seals_judge($task)) {
        $ctx = eval { task_context($task, start => 0) };
        if (my $e = $@) { return (undef, undef) if is_refusal($e) && $e->kind eq 'uncommitted'; die $e }
        %own = map { $_->{phase} eq $letter && $_->{pass} ? ($_->{sha} => 1) : () }
               @{ records($ctx, $chain, level($root)) }
            if $chain;
    }
    else {
        my $o = _origin($root, $rel) // return (undef, undef);
        $ctx = { origin => $o->{commit}, defined $o->{parent} ? (lower => $o->{parent}) : (rootless => 1) };
        $chain = undef;
    }
    require CWF::TaskLayout;
    my @log = split /\0/, _git($root, 'log', '--first-parent', '-z', '--format=%H%x00%s',
                               $ctx->{rootless} ? 'HEAD' : "$ctx->{lower}..HEAD");
    my ($num, @c) = ($task->{num});
    push @c, [splice @log, 0, 2] while @log >= 2;
    return ($ctx->{origin}, undef) if _closed_by_squash($root, $rel, $num, $ctx->{origin}, \@c);
    my $reopened;
    for my $sha_subject (@c) {
        my ($sha, $subject) = @$sha_subject;
        $reopened //= $sha if $own{$sha};
        next if (CWF::TaskLayout::checkpoint_stem($num, $subject) // '') ne $stem;
        return (undef, 'a later review or waiver (' . substr($reopened, 0, 7) . ') reopened it') if $reopened;
        my ($cause) = $chain ? commit_closed_refusal($task, $letter, $sha, $ctx, past => 1) : ();
        return defined $cause ? (undef, $cause) : ($sha, undef);
    }
    return (undef, undef);
}

# commit_closed_refusal($task, $letter, $sha, $ctx) -> () when the closure gate
# accepts $sha as the commit that closes $letter, else ($cause, $route) (Task
# 333): the work as $sha holds it, the records as they stand on disk. $ctx is
# the caller's HEAD context; its start is filled in when absent. The one
# judgement of the commit hook (on the commit about to be made) and of the
# closed reading, so the two agree, but for past => 1, which only the closed
# reading passes (closure's).
sub commit_closed_refusal {
    my ($task, $letter, $sha, $ctx, %o) = @_;
    my @r = eval {
        $ctx->{baseline} //= start_of($ctx);
        my $at = task_context_at($ctx->{root}, $ctx->{rel}, $sha, $ctx->{baseline},
                                 map { $_ => $ctx->{$_} } qw(lower rootless));
        closure($task, $letter, ctx => $at, end => $sha, findings => 1, %o);
    };
    if (my $e = $@) {
        die $e unless is_refusal($e);
        return ($e->message, $e->route // 'see the cause');
    }
    return @r;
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
    return 0 unless ((_squash_mark($root, $origin, $rel))[0] // '') eq $num;
    my $j = blob_at($root, $origin, "$rel/j-retrospective.md") // return 0;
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
    return ([sort keys %p], [_untracked({}, $root, @specs)]);
}

# Why the caller must stop: a submodule under @specs that staging left out of the
# index (the caller's own: GIT_INDEX_FILE is kept), or a check that could not
# run; '' to go on. A git that honours ignore=all when staging says nothing about
# it (Task 335). $outcome says what was not done. Only the new side has to be a
# submodule: git leaves out one that replaces a file too. Changes inside one are
# not counted.
sub submodule_refusal {
    my ($root, $outcome, @specs) = @_;
    my @left;
    eval {
        my @f = split /\0/, _git({ index => 1 }, $root, 'diff', '--ignore-submodules=dirty', '--raw', '-z',
                                 '--no-renames', '--', @specs);
        while (my ($meta, $path) = splice @f, 0, 2) {
            my ($new) = $meta =~ m{\A:[0-7]{6} ([0-7]{6}) }a or die "git diff --raw output unreadable\n";
            push @left, $path if $new eq '160000';
        }
        1;
    } or return ($@ =~ s{\s+\z}{}r) . "; $outcome\n";
    return '' unless @left;
    return 'git did not stage the new commit of a submodule ('
         . join(', ', map { CWF::Common::printable($_) } @left) . "); $outcome; "
         . submodule_advice($root, @left) . "run this again\n";
}

# What to do first about any submodule among @paths, for a refusal to put before
# its own last step; '' when there is none.
sub submodule_advice {
    my ($root, @paths) = @_;
    return '' unless List::Util::any { !-l "$root/$_" && -e "$root/$_/.git" } @paths;
    return 'for a submodule, commit or put away the changes inside it, and if git still leaves its new'
         . ' commit unstaged, run git add -f -- <path>; then ';
}

# The untracked rule above; %$o goes to _git (index => 1 in a commit hook).
sub _untracked {
    my ($o, $root, @specs) = @_;
    return sort grep { m{/} && (-l "$root/$_" || (-f _ && -s _)) } grep { length } split /\0/,
        _git({ %$o, xdg => 1 }, $root, 'ls-files', '--others', '--exclude-standard', '-z', '--', @specs);
}
sub _untracked_refusal {
    my ($untracked) = @_;
    return ('untracked files under review (' . _show($untracked) . ')',
            'commit each with cwf-seal work --add=<path> and run a review round, or remove'
            . ' or ignore it');
}

# closure($task, $letter, squash => 1) -> () when the phase may close, else
# ($cause, $route). At HEAD by default; with end => $sha, the chain as committed
# at $sha, no working tree read and no finding checks (D1) unless findings => 1
# asks for them, on the records as they stand on disk (Task 333, owner); ctx and
# findings are accepted only with end. past => 1 is for a closure that was made
# earlier: it is judged without the rules of Task 340 (deferred_refusal, and
# finding_resolution_refusal's), so what was closed stays closed. A caller that
# forgets it is refused, not let through. A start Refusal is returned as (message, route); any other
# failure dies (callers refuse).
sub closure {
    my ($task, $letter, %o) = @_;
    for (qw(ctx findings)) { die "closure: $_ without end\n" if $o{$_} && !defined $o{end} }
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
    my ($tip, $seal, $walk, $recs) = tip($ctx, $chain, $level);
    my $waive = waive_line($ctx->{num}, $letter, CWF::Common::head_commit($ctx->{root}));
    my $is_j = $o{squash} || $letter eq 'j';
    # Before the changed files, so that no waiver clears it.
    if ($is_j && !$o{past} && (my @r = deferred_refusal($ctx, $at))) { return @r }
    # Only this phase's own review seal: another phase's tip resolved its
    # findings at its own closure. The squash asks for j, the last phase, so a
    # j round's findings hold it too. Not at a commit by default: the phase files
    # describe the current task.
    if ((!defined $at || $o{findings}) && $seal && $seal->{kind} eq 'review' && $seal->{phase} eq $letter
        && CWF::TaskState::resolves_findings($letter, $task->{full_path})) {
        my $family = CWF::TaskState::letter_family($letter);
        my ($wf, $why) = CWF::TaskState::review_wf_file($ctx->{dir}, family => $family,
            phase => CWF::TaskState::round_phase($family, $letter));
        die "the phase file of $letter cannot be found ($why)\n" unless defined $wf;
        # The limit decision answers first, as control does (c- D6, FR8).
        # At a commit, the rounds and BACKLOG.md as of that commit: a later
        # phase's waiver, or a retired entry, does not reopen this one.
        my @as_of = defined $at ? (commit => $at) : ();
        my ($ans, $d) = CWF::TaskState::limit_decision($ctx->{dir}, $family, $letter, $wf, seals => $recs, @as_of);
        my $also = defined $at ? 'commit BACKLOG.md if a finding was deferred to it; otherwise ' : '';
        # The decision reads the newest round, passing or not: it may close only
        # when that round is the tip's.
        my $newest = List::Util::first { $_->{kind} eq 'review' && $_->{phase} eq $letter } @$recs;
        $ans = 'not-at-limit' if $ans eq 'agent-close' && $newest->{sha} ne $seal->{sha};
        if ($ans eq 'owner') {
            my $q = CWF::TaskState::owner_question(undef, undef, undef, [$ans, $d]);
            return ("the round limit is reached: $q->[1]", "${also}the owner runs: $waive");
        }
        return ('the last round has unflagged findings at the round limit',
                'record a flag for each finding (cwf-record-finding-resolution)')
            if $ans eq 'flags-pending';
        my @r = $ans eq 'agent-close' ? ()
              : CWF::TaskState::finding_resolution_refusal($wf, $letter, seal => $seal, root => $ctx->{root},
                                                           past => $o{past}, @as_of);
        return ('a security finding was deferred to a backlog entry with no security impact',
                CWF::TaskState::rate_text(@{ $r[1]{uids} }) . (defined $at ? ', and stage BACKLOG.md' : ''))
            if @r && ref $r[1] && ($r[1]{route} // '') eq 'rate';
        my $fix = ref $r[1] && ($r[1]{route} // '') eq 'fix' && !($d && $d->{labels});    # as owner_question
        return ("the last round has unresolved findings ($r[0]"
                . (ref $r[1] && $r[1]{route} ? ", route $r[1]{route}" : '')
                . ($d && defined $d->{why} ? ": $d->{why}" : '') . ')',
                $also . ($fix ? 'apply the fixes, commit them (cwf-seal work) and run a review round'
                              : 'record a flag for each finding (cwf-record-finding-resolution)')
                . ", or the owner waives: $waive") if @r;
    }
    my $j_tip = $is_j && $seal && $seal->{phase} eq 'j';
    my ($changed, $untracked);
    my $since = sub {
        my @specs = ref $_[0] ? @{ $_[0] } : chain_specs($ctx->{rel}, $_[0]);
        return changed_since($ctx, $tip, \@specs) unless defined $at;
        return (_paths_between($ctx->{root}, $tip, $at, @specs), []);
    };
    if ($j_tip) {
        # After the j seal (c- D5): every tracked path, less the j round's own
        # directory.
        ($changed, $untracked) = $since->([':(top)',
            $seal->{kind} eq 'review' ? (":(top,glob,exclude)$seal->{dir}/**") : ()]);
    }
    else {
        # With no j seal, j's bookkeeping is unread too (c- D3), whichever skill ran.
        ($changed, $untracked) = $since->($is_j ? 'all' : $chain);
    }
    # The closing phase's own file passes when only its masked lines (Status, the
    # records) moved. Not a j file no j seal read.
    $changed = [grep { !_masked_same($ctx, $tip, $_, $at, $letter) } @$changed] if $j_tip || !$is_j;
    my @now = defined $at ? $at : qw(index disk);
    $changed = [grep { !_only_accepts($ctx->{root}, [$_], $tip, \@now, ledger => !$o{past}) } @$changed];
    if ($is_j && !$o{past}) {
        # Back to the newest seal under which someone read the record, or waived it.
        my $read = List::Util::first { !($_->{kind} eq 'review' && $_->{phase} eq 'j') } reverse @$walk;
        my @ids = _unheld_accepts($ctx->{root}, $read ? $read->{sha} : $ctx->{baseline}, \@now);
        return ("the acceptance record holds an entry that is not in the owner's acceptance ledger (id "
                . join(', id ', @ids) . '), or that ledger is not trusted here',
                'the owner removes its line from .privgrep-allow and stages the file, or enables the sandbox and runs'
                . " cwf-claude-settings-merge if the ledger is not trusted, or runs: $waive") if @ids;
    }
    # Untracked first: no waiver clears it, as the file still differs from HEAD.
    return _untracked_refusal($untracked) if @$untracked;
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
    return ($cause, submodule_advice($ctx->{root}, @$changed)
            . "commit it (cwf-seal work) and run a review round, or the owner runs: $waive");
}

# deferred_refusal($ctx, $at) -> () when every security finding the task deferred,
# in any round of any phase, its subtasks' included, still has its entry as a
# security issue, or a retired block that says whether it was fixed; else
# ($cause, $route) (Task 340). Judged at commit $at, or on disk when undef.
#
# The rounds come from history, not from what is left: a flag record any commit of
# the task held must still be there and verify.
sub deferred_refusal {
    my ($ctx, $at) = @_;
    my ($root, $rel) = @$ctx{qw(root rel)};
    require CWF::TaskState;
    require CWF::IO;
    my $read = sub {    # ($octets) or (undef, $why)
        my ($path) = @_;
        return CWF::IO::read_bytes("$root/$path") unless defined $at;
        return (blob_at($root, $at, $path), 'absent');
    };
    my %paths = map { $_ => 1 } grep { m{/(?:changeset|plan)-reviews/} } map { s/\A\n+//r }
        split /\0/, _git($root, 'log', '-z', '--name-only', '--format=', '--full-history',
                         '--diff-merges=separate', '--no-renames', '--diff-filter=AM',
                         $ctx->{rootless} ? $ctx->{end} : "$ctx->{lower}..$ctx->{end}",
                         '--', ":(top,glob)$rel/**/resolutions");
    my (@deferred, %version, @absent, %seen);
    for my $path (sort keys %paths) {
        my $broken = sub {
            return ('the record of a review round\'s flags ' . $_[0] . ' (' . CWF::Common::printable($path) . ')',
                    'restore it and its round file from git, then try again');
        };
        my ($task_rel, $family, $phase, $key) =
            $path =~ m{\A(.+)/(changeset|plan)-reviews/([a-z-]+)/($CWF::Common::RUN_KEY_ATOM)/resolutions\z}s
            or return $broken->('is not in a round\'s directory');
        # The identity, as CWF::Privacy::_recorded_bound takes it from a path.
        my ($num)   = CWF::TaskPath::parse_dirname((split m{/}, $task_rel)[-1]);
        my $letter  = CWF::TaskState::round_phase_letter($family, $phase);
        return $broken->('names no task or phase') unless defined $num && defined $letter;
        # What a round is known by when its subtask's directory is renamed: a record gone
        # from the old path is judged at the new one, and refused below if there is none.
        my $round = "$num $family $phase $key";
        my %octets;
        for my $name (qw(resolutions round)) {
            my ($o, $why) = $read->($path =~ s{resolutions\z}{$name}r);
            my $refuse = sub { $broken->("cannot be used: $name is " . ($why // 'unreadable')) };
            if (!defined $o && $name eq 'resolutions' && ($why // '') eq 'absent') {
                push @absent, [$round, $refuse];
                last;
            }
            return $refuse->() unless defined $o;
            $octets{$name} = $o;
        }
        next unless defined $octets{resolutions};
        $seen{$round} = 1;
        my ($res, $why) = CWF::TaskState::resolutions_parse($octets{resolutions}, num => $num,
                                                            letter => $letter, key => $key);
        return $broken->("does not verify ($why)") unless $res;
        next unless grep { $_->{resolution} eq 'backlog' } @{ $res->{flags} };
        $version{$task_rel} //= do {
            my ($plan) = $read->("$task_rel/a-task-plan.md");
            require CWF::WorkflowFiles;
            defined $plan && CWF::WorkflowFiles::template_version_of_text($plan) || '2.1';
        };
        (my $rec, $why) = CWF::TaskState::round_record_parse($octets{round}, family => $family, num => $num,
            letter => $letter, key => $key, version => $version{$task_rel});
        return $broken->("has a round file that does not verify ($why)") unless $rec;
        push @deferred, map { ["$_->[0] of $task_rel/$family-reviews/$phase/$key", $_->[1]] }
                        CWF::TaskState::deferred_security_flags($rec, $res);
    }
    for my $gone (@absent) { return $gone->[1]->() unless $seen{ $gone->[0] } }
    return () unless @deferred;

    require CWF::Backlog;
    my %settled;
    for my $f (['BACKLOG.md', \&CWF::Backlog::security_issues], ['CHANGELOG.md', \&CWF::Backlog::retired_issues]) {
        my ($octets, $why) = $read->($f->[0]);
        die "$f->[0] cannot be read ($why)\n" if !defined $octets && $why ne 'absent';
        (my $issues, $why) = $f->[1]->($octets // '');
        return ("$f->[0] records a security impact and cannot be read: " . CWF::Common::printable($why),
                'run backlog-manager validate --all and correct it') unless $issues;
        $settled{$_} = 1 for keys %$issues;
    }
    my @open = grep { !$settled{ $_->[1] } } @deferred or return ();
    return ('a deferred security finding has no security issue in the backlog, and none retired: '
            . join('; ', map { CWF::Common::printable($_->[0]) . ", UID $_->[1]" } @open),
            'restore the entry if it was deleted, and rate it (backlog-manager modify --uid=UID'
            . ' --security-impact=LEVEL), or retire it with --fixed or --not-fixed; one already retired'
            . ' without an impact needs the line ' . CWF::Backlog::retired_impact_line('LEVEL', 'fixed') . ' (or not fixed)'
            . ' directly below its UID line in CHANGELOG.md; then commit BACKLOG.md and CHANGELOG.md');
}

# Whether $path is $letter's own phase file and, in the working tree and the
# index (or at commit $at), differs from the seal's end in masked lines only.
sub _masked_same {
    my ($ctx, $end, $path, $at, $letter) = @_;
    my ($name) = $path =~ m{\A\Q$ctx->{rel}\E/([^/]+)\z} or return 0;
    return 0 unless (CWF::WorkflowFiles::phase_letter_of($name) // '') eq $letter;
    my $then = blob_at($ctx->{root}, $end, $path) // return 0;
    require CWF::IO;
    my ($now) = defined $at ? blob_at($ctx->{root}, $at, $path) : CWF::IO::read_bytes("$ctx->{root}/$path");
    my $staged = defined $at ? $now : eval { _git($ctx->{root}, 'cat-file', 'blob', ":$path") };
    return 0 unless defined $now && defined $staged;
    my @k = ($letter, $ctx->{num}, $ctx->{version});
    my $want = CWF::TaskState::review_record_masked_hash($then, @k);
    return $want eq CWF::TaskState::review_record_masked_hash($now, @k)
        && $want eq CWF::TaskState::review_record_masked_hash($staged, @k);
}

# ---- the commit judgement (Task 333) ----------------------------------------
# Called by CwF's commit-msg hook part, before git writes the commit.

my $RETRY = 'fix the cause, then commit again';

# commit_refusal($root, $octets) -> () when the commit being made may go ahead,
# else ($what, $cause, $route): $what completes "refusing ...". $octets is the
# raw message. Three shapes are judged, and one commit may have several: a
# squash of a top-level task, a format change that ends a v2.2 task's review,
# and a checkpoint commit of a reviewed phase; any other commit passes. A
# failure in the check refuses.
sub commit_refusal {
    my ($root, $octets) = @_;
    my $what = 'this commit';
    my @r;
    return @r ? ($what, @r) : () if eval { @r = _commit_refusal($root, $octets, \$what); 1 };
    my $e = $@ || 'unknown error';
    return ($what, $e->message, $e->route // 'see the cause') if is_refusal($e);
    return ($what, 'the check could not run: ' . ($e =~ s/\s+\z//r), $RETRY);
}

sub _commit_refusal {
    my ($root, $octets, $what) = @_;
    require CWF::TaskState;
    require CWF::TaskLayout;
    my $head = CWF::Common::head_commit($root);
    my $strip = sub { _git({ stdin => $_[0] }, $root, 'stripspace', '--strip-comments') };
    # `git commit -v` adds a diff below its scissors line, and cuts it only after
    # this hook. For the would-be commit only: other modes do not cut there.
    my $c = { root => $root, head => $head,
              stripped => $strip->($octets =~ s/^\S+ -{24} >8 -{24}\n.*\z//msr) };
    # The directory the tasks live in, as a path in the repository.
    my $guide = "$root/implementation-guide";
    my $base = CWF::TaskPath::resolve_task_root($guide) // $guide;
    return ('implementation-guide on disk is a link, but this commit holds a directory of that name',
            'put the directory back, then commit again')
        if $base ne $guide
            && length _git({ index => 1 }, $root, 'ls-files', '-z', '--', ':(top,glob)implementation-guide/**');
    return () unless index($base, "$root/") == 0;
    $c->{base} = substr $base, length($root) + 1;
    my @f = split /\0/, _git({ index => 1 }, $root, 'diff', '--cached', '--no-renames', '--raw', '--no-abbrev',
                             '-z', '--');    # against HEAD, or nothing when it is unborn
    while (my ($meta, $path) = splice @f, 0, 2) {
        my ($mode, $sha, $status) = $meta =~ /\A:[0-7]{6} ([0-7]{6}) [0-9a-f]+ ([0-9a-f]+) ([A-Z])/a
            or die "git diff --raw output unreadable\n";
        push @{ $c->{staged} }, { mode => $mode, sha => $sha, status => $status, path => $path };
    }
    my @r = _squash_refusal($c, $what);
    @r = _format_refusal($c, $what) unless @r;
    return @r if @r;
    my ($first) = $octets =~ /\A\s*^([^\n]*[^\s])/m;
    my %seen;
    for my $subject (grep { !$seen{$_}++ } map { _subjects($_) } $octets, $strip->($octets)) {
        my ($cause, $route) = _checkpoint_refusal($c, $what, $subject) or next;
        $route = "if the message only quotes that subject, reword the line; otherwise $route"
            if index($subject, $first) != 0;
        return ($cause, $route);
    }
    return ();
}

# Every checkpoint subject the message could end up with. Git's (%s) is the first
# paragraph's lines joined by a space, but which lines git will still strip, above
# or below, depends on options a hook cannot see. So each run of lines that starts
# with a line whose first word is "Task" counts, wherever it stands.
sub _subjects {
    my ($octets) = @_;
    my (@found, @open);
    for my $l (split /^/, $octets) {
        $l =~ s/\s+\z//a;
        @open = length $l ? map { "$_ $l" } grep { length $_ < 1000 } @open : ();    # no checkpoint subject is longer
        push @open, $l if $l =~ /\ATask(?: |\z)/;
        push @found, @open;
    }
    return @found;
}

# The commit git is about to write, as an unreferenced object: the hook's index,
# every parent the commit will have, and the message.
sub _would_be {
    my ($c) = @_;
    return $c->{new} //= do {
        require CWF::ArtefactHelpers;
        my ($rc, $tree) = CWF::ArtefactHelpers::git_with_lock_retry(
            { chdir => $c->{root}, unset => _unset({ index => 1 }) }, 'write-tree');
        # Its output mixes in stderr, so anything but one object id is a failure.
        ($tree // '') =~ /\A([0-9a-f]{40})\n\z/ && defined $rc && $rc == 0
            or die 'git write-tree failed: ' . CWF::Common::printable(($tree // '') =~ s/\s+\z//r) . "\n";
        my $id = $1;
        # Its own identity: the commit's may come from a -c this call does not see.
        chomp(my $new = _git({ loud => 1, stdin => $c->{stripped} }, $c->{root}, '-c', 'user.name=cwf',
                             '-c', 'user.email=cwf@localhost', '-c', 'commit.gpgSign=false', 'commit-tree',
                             (map { ('-p', $_) } _parents($c)), $id));
        $new;
    };
}

# HEAD, and what is being merged into it.
sub _parents {
    my ($c) = @_;
    return @{ $c->{parents} //= do {
        chomp(my $file = _git($c->{root}, 'rev-parse', '--path-format=absolute', '--git-path', 'MERGE_HEAD'));
        require CWF::IO;
        my ($octets, $why) = CWF::IO::read_bytes($file);
        die "MERGE_HEAD cannot be read ($why)\n" unless defined $octets || $why eq 'absent';
        [$c->{head} // (), ($octets // '') =~ /^([0-9a-f]{40})$/mg];
    } };
}

# A squash commit adds a top-level task's directory, which no parent holds at
# that path, with its retrospective Finished: what _closed_by_squash reads. A
# directory for the same number elsewhere exempts nothing.
sub _squash_refusal {
    my ($c, $what) = @_;
    my $root = $c->{root};
    for my $f (grep { $_->{status} eq 'A' } @{ $c->{staged} }) {
        my ($name) = $f->{path} =~ m{\A\Q$c->{base}\E/([^/]+)/j-retrospective\.md\z} or next;
        my ($num) = CWF::TaskPath::parse_dirname($name);
        next if !defined $num || $num =~ /\./;
        my $j = _git($root, 'cat-file', 'blob', $f->{sha});
        next unless CWF::TaskState::status_of_lines([split /^/m, $j]) eq 'Finished';
        next if List::Util::any { length _git($root, 'ls-tree', '-d', '-z', '--name-only', $_, '--',
                                               "$c->{base}/$name") } _parents($c);
        next if _before_v22($c, $num);
        $$what = "to squash task $num";
        my $cause = verify_squash($root, _would_be($c)) // next;
        return ($cause, 'if only the message is at fault, correct it and commit again; otherwise put the branch'
            . " back on the task's last checkpoint commit (`git reflog` shows it), fix the cause there, and redo"
            . " the retrospective's Step 10");
    }
    return ();
}

# Whether the commit is shown to be the squash of a task from before v2.2, which
# has no seals to verify: its tree is its one checkpoints branch's, but for
# acceptances the owner added, and no plan file in that branch's history ever
# read 2.2. Anything less is not shown.
sub _before_v22 {
    my ($c, $num) = @_;
    my $root = $c->{root};
    my @cp = _checkpoints_branches($root, $num);
    return 0 unless @cp == 1;
    chomp(my $tip = _git($root, 'rev-parse', '--verify', "$cp[0]^{commit}"));
    my @differ = grep { length } split /\0/,
        _git({ index => 1 }, $root, 'diff', '--cached', '--name-only', '-z', '--no-renames', $tip, '--');
    return 0 if @differ && !_only_accepts($root, \@differ, $tip, ['hook'], ledger => 1);
    return (_number_first_v22($root, $num, $tip)->{why} // '') eq 'not-the-migration-commit' ? 1 : 0;
}

# A staged phase file of a task that is v2.2 in HEAD must keep a version whose
# phases keep every review round 2.2 does.
sub _format_refusal {
    my ($c, $what) = @_;
    my ($root, $head) = @$c{qw(root head)};
    return () unless defined $head;
    my %v22;
    for my $f (grep { $_->{status} ne 'D' } @{ $c->{staged} }) {
        my ($dir, $task, $name) = $f->{path} =~ m{\A(\Q$c->{base}\E/(?:.+/)?([^/]+))/([^/]+)\z} or next;
        my ($num) = CWF::TaskPath::parse_dirname($task);
        next unless defined $num && defined CWF::WorkflowFiles::phase_letter_of($name);
        $$what = "the format change of task $num";
        my $version_at = sub {    # (whether HEAD holds it, its version)
            my $blob = blob_at($root, $head, $_[0]) // return (0, '');
            return (1, CWF::WorkflowFiles::template_version_of_text($blob) // '');
        };
        next unless $v22{$dir} //= ($version_at->("$dir/a-task-plan.md"))[1] eq '2.2' ? 1 : 0;
        my $shown = CWF::Common::printable($f->{path});
        my $route = 'restore the 2.2 headers, then commit again';
        return ("$shown is not a regular file in this commit", $route) unless $f->{mode} =~ /\A100/;
        my $now = CWF::WorkflowFiles::template_version_of_text(_git($root, 'cat-file', 'blob', $f->{sha}));
        my ($held, $was) = $version_at->($f->{path});
        next if $held && $was eq ($now // '');
        my $why = '';
        if (defined $now) {
            next if eval { !grep { CWF::TaskState::keeps_rounds('2.2', $_)
                                   && !CWF::TaskState::keeps_rounds($now, $_) } 'a' .. 'j' };
            # A version it does not know; any other failure is rethrown.
            $why = ' (' . CWF::TaskPath::trap_format_version($@) . ')' if $@;
        }
        return ("$shown has Template Version " . CWF::Common::printable($now // '(none)')
                . ", which keeps no review rounds as 2.2 does$why", $route);
    }
    $$what = 'this commit';
    return ();
}

# A checkpoint commit for a reviewed phase of a v2.2 task.
sub _checkpoint_refusal {
    my ($c, $what, $subject) = @_;
    my $root = $c->{root};
    my ($num) = $subject =~ /\ATask ($CWF::TaskPath::TASK_NUM_RE): / or return ();
    my $stem = CWF::TaskLayout::checkpoint_stem($num, $subject) // return ();
    # The step's own letter, never a file's: any letter goes with any name, so an
    # extra, renamed or missing file must not decide which phase this is.
    my $token = CWF::TaskLayout::review_token_of($stem) // return ();
    my ($letter) = grep { defined } map { $_->{$token} } values %{ CWF::WorkflowFiles::round_table() };
    my $chain = chain_of($letter) // return ();
    my @index = split /\0/, _git({ index => 1 }, $root, 'ls-files', '-z');
    my (%dirs, @wf);
    for my $p (@index) {
        my ($below) = $p =~ m{\A\Q$c->{base}\E/(.+)\z}s or next;
        my @seg = split m{/}, $below;
        for my $i (0 .. $#seg - 1) {
            my ($n) = CWF::TaskPath::parse_dirname($seg[$i]) or last;
            next unless $n eq $num;
            $dirs{ join '/', $c->{base}, @seg[0 .. $i] } = 1;
            push @wf, $p if $i == $#seg - 1 && (CWF::WorkflowFiles::phase_stem_of($seg[-1]) // '') eq $stem;
        }
    }
    return () unless %dirs;    # no such task
    $$what = "to close '$letter'";
    my ($rel, @more) = sort keys %dirs;
    return ('the commit holds ' . (1 + @more) . " directories for task $num ("
            . join(', ', map { CWF::Common::printable($_) } $rel, @more) . ')',
            'keep one directory for the task, then commit again') if @more;
    my $task = CWF::TaskPath::resolve_num($num, "$root/$c->{base}");
    return ("task $num on disk is not the directory being committed (" . CWF::Common::printable($rel) . ')', $RETRY)
        unless $task && $task->{full_path} eq "$root/$rel";
    unless (seals_judge($task)) {
        return () unless List::Util::any { $_ eq "$rel/a-task-plan.md" } @index;
        my $plan = _git({ index => 1 }, $root, 'cat-file', 'blob', ":$rel/a-task-plan.md");
        return () if (CWF::WorkflowFiles::template_version_of_text($plan) // '') ne '2.2';
        return ("$rel/a-task-plan.md reads 2.2 in this commit but not on disk", $RETRY);
    }
    my $wf = "$rel/$letter-$stem.md";
    return ("the commit must hold $letter-$stem.md alone for this step; it holds "
            . (join(', ', map { CWF::Common::printable($_) } @wf) || 'none'),
            "put it back as $wf, and remove any other, then commit again")
        unless @wf == 1 && $wf[0] eq $wf;

    # What the gate reads on disk must be what is committed. By name and by bytes:
    # an index flag (assume-unchanged, skip-worktree) mutes a `git diff`, and a
    # `git add -N` file is in the index, so not untracked, but not in the commit.
    my $new = _would_be($c);
    my %held = map { $_ => 1 } split /\0/, _git($root, 'ls-tree', '-r', '-z', '--full-tree', '--name-only', $new);
    my $family = CWF::TaskState::letter_family($letter);
    my $rounds = "$rel/" . CWF::Common::preserved_rel(family => $family,
                                                      phase => CWF::TaskState::round_phase($family, $letter));
    my $is_record = sub { $_[0] eq $wf || index($_[0], "$rounds/") == 0 };
    my @records = grep { $is_record->($_) } keys %held;
    my ($differs, $why) = CWF::Common::paths_differing_from_head($root, ['--no-replace-objects'], \@records, $new);
    die "$why\n" unless $differs;
    my @specs = map { ":(top,literal)$_" } $wf, $rounds;
    $differs->{$_} = 1 for grep { !(lstat "$root/$_" && (-c _ || -b _)) }    # the sandbox's placeholders
        split /\0/, _git({ index => 1 }, $root, 'ls-files', '--others', '-z', '--', @specs);
    $differs->{$_} = 1 for grep { $is_record->($_) && !$held{$_} } @index;
    return ('the phase file or its review records differ between this commit and the disk ('
            . _show([sort keys %$differs]) . ')', 'stage them (git add), put them back, or remove a file that is'
            . ' not a review record, then commit again; git must not convert their line endings')
        if %$differs;

    my @work = chain_specs($rel, $letter eq 'j' ? 'all' : $chain);
    my %u = map { $_ => 1 } _untracked({ index => 1 }, $root, @work),
        grep { !$held{$_} } split /\0/, _git({ index => 1 }, $root, 'ls-files', '-z', '--', @work);
    return _untracked_refusal([sort keys %u]) if %u;
    return commit_closed_refusal($task, $letter, $new, task_context($task, start => 0));
}

sub _show {
    my ($p) = @_;
    my @show = @$p > 5 ? (@$p[0 .. 4], '...') : @$p;
    return scalar(@$p) . ' paths: ' . join(', ', map { CWF::Common::printable($_) } @show);
}

sub _message {
    my ($ctx, $letter, $kind, $start, $end, $tap) = @_;
    return "Task $ctx->{num}: $letter $kind seal\n\nCwF-Seal: $kind\nCwF-Phase: $letter\n"
         . "CwF-Start: $start\nCwF-End: $end\n"
         # Not a CwF- trailer: a reader that does not know one rejects the seal.
         . ($tap ? "\nGiven by the owner's tap on a question.\n" : '');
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
        tap => $o{tap}, specs => [chain_specs($ctx->{rel}, $letter eq 'j' ? 'all' : $chain)],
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
                   '-m', _message($ctx, $o{letter}, $o{kind}, $start, $end, $o{tap}), "$end^{tree}");
    chomp $new;
    _git({ loud => 1 }, $root, 'update-ref', '-m', "cwf-seal waive $o{kind}", 'HEAD', $new, $end);
    return wantarray ? ($new, $range) : $new;
}

1;
