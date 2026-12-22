package CWF::PhaseSetHistory;
#
# CWF::PhaseSetHistory - the EXHAUSTIVE check of each task's recorded phase set
# against git history (Task 286).
#
# TWO PARALLEL METHODS, and this is the second. The cheap one is the plan file's
# own record (the Phase Set line and the `**Task**: <num> (<type>)` header),
# which CWF::TaskLayout::resolve reads on every status call with no git: cheap,
# and forgeable by anyone who can edit the file. This one replays history: it
# finds the commit that first created each task's plan file, and compares the
# record with the task type's templates as they stood just before it. Costly to
# run, and costly to forge. Neither method reads a type's CURRENT templates, so
# both tolerate a later change to what a type gets.
#
# Loaded only by cwf-manage (validate, approve-phase-set). The status path never
# loads it (t/phase-set-status-no-git.t).
#
# THE TOKEN TABLE is c-design-plan.md D5 of Task 286; check's result carries it
# and violations() applies its dispositions. This module prints nothing.
#
# EVERY history read goes through _git: one place that adds --no-replace-objects
# (a `git replace` must not rewrite the history or the approvals being checked)
# and --literal-pathspecs, runs from the git root, and discards git's stderr. The
# two working-tree reads (_records_changed) go through CWF::Common's
# status_records and paths_differing_from_head, with --no-replace-objects;
# status_records keeps git's stderr, which a warning then makes refuse.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use JSON::PP ();
use CWF::Common qw(pinned_git path_contained);
use CWF::CommittedStore ();
use CWF::IO qw(decode_text write_json);
use CWF::TaskPath ();
use CWF::TaskLayout ();
use CWF::WorkflowFiles ();
use CWF::MarkdownParser ();

our @EXPORT_OK = qw(check violations load_approvals write_approval approvable origin first_v22);

my $APPROVALS_FILE = 'phase-set-approvals.json';
sub approvals_file { return $APPROVALS_FILE }

# The carrier names a task's plan file has had. plan.md is v1.0's, renamed to
# a-plan.md by the v2.0 migration (@CWF::WorkflowFiles::WORKFLOW_MAPPINGS), so
# it counts as a-plan.md: a rename between the two is the same carrier.
my %CARRIER_NORMAL = ('a-task-plan.md' => 'a-task-plan.md',
                      'a-plan.md'      => 'a-plan.md',
                      'plan.md'        => 'a-plan.md');
my %CARRIER_VERSION = ('a-task-plan.md' => '2.1', 'a-plan.md' => '2.0');

# The v2.1 file-order rename, applied to every historical set (FR6). A SECOND
# COPY of the map in .cwf/scripts/migrations/migrate-v2.1-file-order, and
# deliberately so: it is a frozen fact about a past migration, and sharing it
# would mean editing a hash-recorded migration to export it. Tasks created
# before that migration were given the e-/f- implementation-exec and testing-plan
# phases the other way round, and hold them under their new names today.
#
# Keyed WITHOUT the .md suffix: the old names belong to no workflow version, so
# CWF::Validate::TemplateRefs would report them as orphaned references.
my %FILE_ORDER_RENAME = ('e-implementation-exec' => 'f-implementation-exec',
                         'f-testing-plan'        => 'e-testing-plan');

my $NAME_RE = qr/\A[a-j]-[a-z-]+\.md\z/aa;

# --- git ------------------------------------------------------------------

# CWF::Common::pinned_git (its comment says what it closes). Kept as a named sub
# so the tests can override it to inject git failures.
sub _git { return pinned_git(@_) }

# --- the check ------------------------------------------------------------

# check($git_root, %opt) -> the D5 result:
#   { repo_wide => [ { token, detail } ],
#     tasks     => [ { task, num, class, token, history_only, record_only,
#                      from_type, to_type, record, carrier, approved } ],
#     approvals => { state, uncommitted, path, applied => [ task-paths ],
#                    stale => [ { task (a resolved task-path, or undef), why } ] },
#     counts    => { <class> => n } }
#
# %opt: base => the implementation-guide directory (default find_base_dir()).
#
# NEVER THROWS, but for a broken task tree: any other die is caught and reported
# as a repo-wide token, which violations() turns into a violation.
sub check {
    my ($git_root, %opt) = @_;
    my $result = { repo_wide => [], tasks => [], counts => {},
                   approvals => { state => 'none', uncommitted => 0, applied => [], stale => [] } };

    eval { _check($result, $git_root, %opt); 1 } or do {
        my $err = $@;
        # The one exception to NEVER THROWS: a broken tree is validate's to
        # report, as a broken tree, not as one more violation.
        CWF::TaskPath::rethrow_if_broken($err);
        my $token = CWF::TaskPath::is_unreadable($err) ? 'tree-unreadable' : 'internal-error';
        $result->{tasks} = [];
        $result->{counts} = {};
        push @{ $result->{repo_wide} }, { token => $token, detail => CWF::TaskPath::error_line($err) };
    };
    return $result;
}

sub _check {
    my ($result, $git_root, %opt) = @_;

    my ($probe, $probe_why) = _probe_repo($git_root);
    return _repo_wide($result, $probe, $probe_why) if defined $probe;

    my $base = $opt{base} // CWF::TaskPath::find_base_dir();
    # Resolved, not -d (Task 289.4): -d is false under an unreadable ancestor
    # too, which read as "no task base". The resolver raises unreadable for that
    # instead, and check() turns it into tree-unreadable.
    my $abs_base = defined $base ? CWF::TaskPath::resolve_task_root($base) : undef;
    return _repo_wide($result, 'no-task-base')
        unless defined $abs_base && path_contained($base, $git_root);
    require Cwd;
    my $abs_root = Cwd::abs_path($git_root);
    return _repo_wide($result, 'no-task-base')
        unless index($abs_base, "$abs_root/") == 0;
    my $base_rel = substr($abs_base, length($abs_root) + 1);

    # Before the replay: an unreadable tree stops everything (tree-unreadable),
    # and an unreadable subtree is a tree-unreadable row of its own, naming it,
    # so its tasks are not silently left unchecked.
    my @tasks = CWF::TaskPath::enumerate_tasks($base,
        on_unreadable => sub {
            push @{ $result->{repo_wide} }, { token => 'tree-unreadable', dir => $_[0] };
        });
    # Enumeration resolves a symlinked root; every task path below is related to
    # $base by prefix, so each is re-rooted onto it. One that cannot be is a fault,
    # never a task silently dropped from history (check() reports it).
    for my $t (@tasks) {
        my $dir = CWF::TaskPath::reroot($t->{full_path}, $base)
            // die "PhaseSetHistory: a task directory is not under the task base\n";
        $t = { %$t, full_path => $dir };
    }

    my $replay = _replay($git_root, $base_rel);
    return _repo_wide($result, 'git-failed', $replay->{error}) if $replay->{error};

    my %memo;
    my %by_path;
    for my $t (@tasks) {
        my $row = _classify_task($git_root, $base, $base_rel, $t, $replay, \%memo);
        if (my $v = _version_check($git_root, $base, $base_rel, $t, $replay)) {
            push @{ $result->{versions} }, $v;
        }
        next unless $row;
        push @{ $result->{tasks} }, $row;
        $by_path{ $row->{task} } = $row;
    }
    $result->{provenance} = _provenance_check($git_root, $base_rel, $replay);

    my $ap = load_approvals($git_root, $base_rel);
    $result->{approvals}{state}       = $ap->{state};
    $result->{approvals}{uncommitted} = $ap->{uncommitted};
    $result->{approvals}{path}        = "$base_rel/$APPROVALS_FILE";
    _apply_approvals($result, $ap, \%by_path) if $ap->{state} eq 'ok';

    $result->{counts}{ $_->{class} }++ for grep { defined $_->{class} } @{ $result->{tasks} };
    return;
}

sub _repo_wide {
    my ($result, $token, $detail) = @_;
    push @{ $result->{repo_wide} }, { token => $token, detail => $detail };
    return;
}

# The repo-wide probes, in order. Returns a token (with git-failed, also which
# call failed), or undef when the repository can be checked.
sub _probe_repo {
    my ($git_root) = @_;
    return 'git-unavailable' unless defined $git_root;
    # stat and its errno, not -d (Task 289.4): no root, or one that is not a
    # directory, is no repository; one that cannot be reached is unreadable.
    stat $git_root or do {
        return 'git-unavailable' if $!{ENOENT} || $!{ENOTDIR};
        CWF::TaskPath::unreadable("cannot read $git_root: $!", '');
    };
    return 'git-unavailable' unless -d _;

    my ($v, $vc) = _git($git_root, '--version');
    return 'git-unavailable' if $vc != 0 || $v !~ /\Agit version /;

    my ($wt, $wc) = _git($git_root, 'rev-parse', '--is-inside-work-tree');
    return 'not-a-work-tree' if $wc != 0 || $wt !~ /\Atrue\s*\z/;

    my $failed = sub { my $what = shift; return ('git-failed', CWF::Common::git_failed($what, @_)) };
    my (undef, $hc, $hd) = _git($git_root, 'rev-parse', '--verify', '-q', 'HEAD');
    return 'no-commits' if $hc == 1;
    return $failed->('rev-parse HEAD', $hc, $hd) if $hc != 0;

    # Shallow: git's own answer, and the marker file. NOT .git/info/grafts, unlike
    # plan-round-resolve's repo_is_shallow: _git neutralises grafts, so here a
    # grafts file could only ever serve as an off-switch for this check.
    my ($sh, $sc, $sd) = _git($git_root, 'rev-parse', '--is-shallow-repository');
    return $failed->('rev-parse --is-shallow-repository', $sc, $sd) if $sc != 0;
    return 'shallow' if $sh =~ /\Atrue/a;
    my ($gd, $gc, $gdd) = _git($git_root, 'rev-parse', '--absolute-git-dir');
    return $failed->('rev-parse --absolute-git-dir', $gc, $gdd) if $gc != 0;
    chomp $gd;
    return 'shallow' if -e "$gd/shallow";

    # A partial (promisor) clone holds history but not every object: rename
    # detection and the historical ls-tree would fetch over the network, and fail
    # offline. Reported like a shallow clone, not failed.
    my ($pc, $pcc, $pcd) = _git($git_root, 'config', '--get-regexp',
                                '^(extensions\.partialclone|remote\..*\.promisor)$');
    return $failed->('config --get-regexp', $pcc, $pcd) if $pcc != 0 && $pcc != 1;
    return 'partial-clone' if $pcc == 0 && length $pc;
    return undef;
}

# One pass over the history of the task tree (c- D3, D3b). Returns
# { origin => { path => $o }, gone => { num => [ { o => $o, last => $path } ] } }
# or { error => $why }, where
# $o = { commit, parent, path, carrier }: the commit that first created the
# carrier, its first parent (undef for a root commit), and the path and
# normalised carrier name it had there.
sub _replay {
    my ($git_root, $base_rel) = @_;
    my ($out, $code) = _git($git_root,
        '-c', 'diff.renameLimit=0', '-c', 'log.showSignature=false', '-c', 'log.showRoot=true',
        'log', '--topo-order', '--reverse', '--no-show-signature', '--no-relative',
        '--no-color', '--no-ext-diff', '--no-textconv', '-M', '--diff-filter=ADR',
        '--name-status', '-z', '--format=%x01%H %P', '--', "$base_rel/");
    return { error => "git log exited $code" } if $code != 0;

    my %v1 = map { $_->{old} => $_->{new} }
             grep { length $_->{old} } @CWF::WorkflowFiles::WORKFLOW_MAPPINGS;
    my (%origin, %gone);
    # Task 302.6 (D9): the add commit of every migration record and every
    # migrated or blank review record, so validate can check each was added by
    # its tree's migration commit. Deleted paths are dropped.
    my %provenance;
    my $record_re = _record_re($base_rel);
    my $prov_re = qr{\A\Q$base_rel\E/\.migrations/v2\.2/[^/]+\.md\z|$record_re}s;
    my $seq = 0;                # creation order: _take_gone's tie-break
    my $in_base = sub { index($_[0], "$base_rel/") == 0 };

    my @commits;
    my @tok = split /\0/, $out;
    while (@tok) {
        my $t = shift @tok;
        $t =~ s/\A\n+//;
        next unless length $t;
        if ($t =~ /\A\x01([0-9a-f]{40,64})((?: [0-9a-f]{40,64})*)\s*\z/a) {
            my ($sha, $parents) = ($1, $2);
            my ($first) = split ' ', $parents;
            push @commits, { sha => $sha, parent => $first, records => [] };
            next;
        }
        return { error => 'unexpected log output' } unless @commits;
        my @paths;
        if    ($t =~ /\A[AD]\z/)   { @paths = (shift @tok) }
        elsif ($t =~ /\AR\d*\z/a)  { @paths = (shift @tok, shift @tok) }
        else                       { return { error => 'unexpected log output' } }
        for my $p (@paths) {
            return { error => 'unexpected log output' }
                unless defined $p && $in_base->($p) && index($p, "\x01") < 0;
        }
        push @{ $commits[-1]{records} }, [ substr($t, 0, 1), @paths ];
    }

    for my $c (@commits) {
        # Every D of a commit before any A: git prints a commit's records in path
        # order, so an A can precede the D it replaces and would escape D3b.
        my (@del, @ren, @add);
        for my $r (@{ $c->{records} }) {
            my ($s, $from, $to) = @$r;
            if ($s eq 'D') { push @del, $from; next }
            if ($s eq 'A') { push @add, $from; next }
            my ($bf, $bt) = (_base($from), _base($to));
            if (exists $origin{$from} && ($bf eq $bt || ($v1{$bf} // '') eq $bt)) {
                push @ren, [ $from, $to ];
            }
            else { push @del, $from; push @add, $to }
        }
        delete @provenance{ @del, map { $_->[0] } @ren };
        $provenance{$_} = $c->{sha} for grep { $_ =~ $prov_re } @add, map { $_->[1] } @ren;
        for my $p (@del) {
            my $o = delete $origin{$p} or next;
            my $num = _num_of($p);
            next unless defined $num;
            push @{ $gone{$num} }, { o => $o, last => $p };
        }
        for my $pair (@ren) {
            my ($from, $to) = @$pair;
            my $o = delete $origin{$from} or next;
            next unless $CARRIER_NORMAL{ _base($to) };
            push @{ $o->{paths} }, $to;
            $origin{$to} = $o;
        }
        for my $p (@add) {
            next unless $CARRIER_NORMAL{ _base($p) };
            my $o = _take_gone(\%gone, $p, 1);        # D3b: same number, same task
            if ($o) { push @{ $o->{paths} }, $p; $origin{$p} = $o; next }
            $origin{$p} = { commit => $c->{sha}, parent => $c->{parent}, path => $p, paths => [$p],
                            carrier => $CARRIER_NORMAL{ _base($p) }, order => $seq++ };
        }
    }
    return { origin => \%origin, gone => \%gone, provenance => \%provenance };
}

# The deleted carrier a path with the same task number continues (D3b), or undef.
# Several may be waiting — coexisting tasks sharing a number, deleted together —
# so the choice is: the one last seen in a directory of the same name, else of
# the same type, else the earliest created. With $take it is removed, so two
# re-added tasks cannot both inherit one origin.
sub _take_gone {
    my ($gone, $path, $take) = @_;
    my $num = _num_of($path);
    return undef unless defined $num && $gone->{$num} && @{ $gone->{$num} };
    my $list = $gone->{$num};
    my $dir  = _dir_of($path);
    my (undef, $type) = CWF::TaskPath::parse_dirname($dir);
    my @rank = sort {
        (_dir_of($b->{last}) eq $dir) <=> (_dir_of($a->{last}) eq $dir)
     || _same_type($b->{last}, $type) <=> _same_type($a->{last}, $type)
     || $a->{o}{order} <=> $b->{o}{order}
    } @$list;
    my $pick = $rank[0];
    if ($take) {
        @$list = grep { $_ != $pick } @$list;
        delete $gone->{$num} unless @$list;
    }
    return $pick->{o};
}

sub _dir_of { my @s = split m{/}, $_[0]; return @s >= 2 ? $s[-2] : '' }

sub _same_type {
    my ($path, $type) = @_;
    my (undef, $t) = CWF::TaskPath::parse_dirname(_dir_of($path));
    return (defined $t && defined $type && $t eq $type) ? 1 : 0;
}

# Classify one enumerated task (D3a, D3c, D4, D5). Returns a row, or undef for a
# directory with no plan file (nothing is recorded, nothing to check).
sub _classify_task {
    my ($git_root, $base, $base_rel, $t, $replay, $memo) = @_;
    my $dir = $t->{full_path};
    my $carrier = CWF::TaskLayout::plan_file_of($dir);
    return undef unless defined $carrier;

    my $task_path = substr($dir, length($base) + 1);
    my $num = $t->{num};
    my $row = { task => $task_path, num => $num, carrier => $carrier,
                class => undef, token => undef, history_only => [], record_only => [],
                from_type => undef, to_type => undef, record => undef, history => undef };

    my $rc = CWF::TaskLayout::record_candidate($dir, undef, base => $base);
    my $recorded = ($rc->{state} // '') eq 'recorded';
    $row->{record} = [ @{ $rc->{names} } ] if $recorded;

    my $rel = "$base_rel/$task_path/$carrier";
    my $o = $replay->{origin}{$rel} // _take_gone($replay->{gone}, $rel, 0);
    unless ($o) {
        return undef unless $recorded;
        @$row{qw(class token)} = ('unverifiable', 'not-committed');
        return $row;
    }

    # D3c: the TYPE first, for every committed task, whatever its record's state.
    my $hist_type = _historical_type($o->{path}, $base_rel);
    unless (defined $hist_type) {
        @$row{qw(class token)} = ('unverifiable', 'no-type');
        return $row;
    }
    my $cur_type = CWF::TaskLayout::resolve($dir)->{type} // CWF::TaskPath::task_type_of($dir);
    if (!defined $cur_type || $cur_type ne $hist_type) {
        @$row{qw(class token from_type to_type)} = ('differs', 'type-changed', $hist_type, $cur_type);
        return $row;
    }
    if ($o->{carrier} ne $carrier) {
        @$row{qw(class token)} = ('differs', 'carrier-changed');
        $row->{history_only} = [ $o->{carrier} ];
        $row->{record_only}  = [ $carrier ];
        return $row;
    }

    return $row unless $recorded;                       # type-checked only

    unless (defined $o->{parent}) {
        @$row{qw(class token)} = ('unverifiable', 'root-commit');
        return $row;
    }

    my $hist = _historical_set($git_root, $o->{parent}, $hist_type, $memo);
    $row->{history} = $hist;
    if (!defined $hist) {
        @$row{qw(class token)} = ('failed', 'git-failed');
        return $row;
    }
    unless (@$hist) {
        @$row{qw(class token)} = ('unverifiable', 'no-templates');
        return $row;
    }

    my $voc = CWF::TaskLayout::version_vocabulary($CARRIER_VERSION{ $o->{carrier} });
    my %in_voc = map { $_ => 1 } @{ $voc->{files} // [] };
    if (!$voc->{determined} || grep { !$in_voc{$_} } @$hist) {
        @$row{qw(class token)} = ('differs', 'version-mismatch');
        $row->{history_only} = [ @$hist ];
        return $row;
    }

    my %h = map { $_ => 1 } @$hist;
    my %r = map { $_ => 1 } @{ $row->{record} };
    $row->{history_only} = [ grep { !$r{$_} } @$hist ];
    $row->{record_only}  = [ grep { !$h{$_} } @{ $row->{record} } ];
    $row->{class} = (@{ $row->{history_only} } || @{ $row->{record_only} }) ? 'differs' : 'agrees';
    return $row;
}

# Task 302.6 (D9): a task's format version as created — its carrier's header at
# the origin commit — against its carrier's header now. Only for a task created
# at 2.1 or 2.2 (Task 278 raised tasks 27-29 from 2.0 to 2.1, legitimately). A
# header now absent, lower, or otherwise different is format-version-changed,
# except 2.1 raised to 2.2 when the tree's migration record has been committed.
# Returns { task, created, now } for a changed one, else undef.
my %VERSIONED = map { $_ => 1 } qw(2.1 2.2);

sub _version_check {
    my ($git_root, $base, $base_rel, $t, $replay) = @_;
    my $dir = $t->{full_path};
    my $carrier = CWF::TaskLayout::plan_file_of($dir) // return undef;
    my $task_path = substr($dir, length($base) + 1);
    my $rel = "$base_rel/$task_path/$carrier";
    my $o = $replay->{origin}{$rel} // _take_gone($replay->{gone}, $rel, 0) // return undef;

    my ($blob, $code) = _git($git_root, 'show', "$o->{commit}:$o->{path}");
    # A history read that fails is never "unchanged": it is reported, as the
    # phase-set check reports its own (git-failed).
    return { task => $task_path, git_failed => 1 } if $code != 0;
    my $created = CWF::WorkflowFiles::template_version_of_text($blob);
    return undef unless defined $created && $VERSIONED{$created};

    my $now = CWF::WorkflowFiles::template_version("$dir/$carrier");
    return undef if defined $now && $now eq $created;
    my ($tree) = split m{/}, $task_path;
    return undef if defined $now && $created eq '2.1' && $now eq '2.2'
                 && defined $replay->{provenance}{"$base_rel/.migrations/v2.2/$tree.md"};
    return { task => $task_path, created => $created, now => $now };
}

# Task 302.6 (D9, D10): every migrated or blank review record must have been
# added by its tree's migration commit, and never changed since. The migration
# commit is the first commit to give the tree's plan file a 2.2 header, from a
# 2.1 header or none (the migration writes a header-less file's), with the
# tree's migration record present. One added any other way could stop a real
# round counting. A migration record alone proves nothing (anyone can write
# one), and only the FIRST raise counts, so lowering a header and raising it
# again does not make a second migration commit. The record and the headers
# are written by one migration run and committed together.
# Returns [ { path, why } ] for each that was not.
sub _provenance_check {
    my ($git_root, $base_rel, $replay) = @_;
    my $prov = $replay->{provenance} // {};
    my (@bad, %kept);
    my $changed = _records_changed($git_root, $base_rel, [ sort keys %$prov ]);
    # A history that cannot be read is reported, with what git said, never read
    # as clean. It names no record.
    return [ { path => undef, why => 'git-failed', detail => $changed->{error} } ]
        if $changed->{error};
    for my $p (sort keys %$prov) {
        next if $p =~ m{\A\Q$base_rel\E/\.migrations/};
        my ($tree) = substr($p, length($base_rel) + 1) =~ m{\A([^/]+)/};
        my $why = $changed->{paths}{$p} // 'no-migration';
        $why = _migration_commit_why($git_root, $base_rel, $tree, $prov->{$p}, \%kept)
            if defined $tree && $why eq 'no-migration';
        push @bad, { path => $p, why => $why } if length $why;
    }
    # A record on disk that no commit holds, staged or not, is not yet anything's.
    push @bad, map +{ path => $_, why => 'not-committed' },
               grep { !exists $prov->{$_} } sort keys %{ $changed->{uncommitted} };
    return \@bad;
}

# The migrated and blank review record paths below $base_rel. The replay's
# provenance set and the change check both read records by this one pattern.
sub _record_re {
    my ($base_rel) = @_;
    return qr{\A\Q$base_rel\E/.+/(?:plan|changeset)-reviews/[^/]+/(?:migrated|blank)\z}s;
}

# The migrated and blank records changed after they were added: in a later
# commit (content or type), or in the working tree or index, by its bytes.
# { paths => { path => why }, uncommitted => { path => 1 } } for every record
# path the status shows, or { error => $what_git_said }.
# Pathspecs are literal under pinned_git, so the log names the committed
# records and the status is filtered here.
sub _records_changed {
    my ($git_root, $base_rel, $committed) = @_;
    my $record_re = _record_re($base_rel);
    my ($log, $lc, $ld) = @$committed
        ? _git($git_root, 'log', '--no-renames', '--diff-filter=MT', '--name-only', '-z',
               '--format=', '--', @$committed)
        : ('', 0);
    return { error => CWF::Common::git_failed('log', $lc, $ld) } if $lc != 0;
    # No replace ref may stand in for HEAD's tree and hide a record's change.
    # (Grafts and shallow files change only parents, which a status never reads.)
    my ($records, $why) = CWF::Common::status_records({ chdir => $git_root }, ['--no-replace-objects'],
                                                      "$base_rel/");
    return { error => $why } unless $records;
    # The committed records' bytes against HEAD's blobs: a status read trusts
    # the stat cache, which an index flag or a relaxed core.checkStat can mute.
    my ($differs, $dwhy) = CWF::Common::paths_differing_from_head($git_root, ['--no-replace-objects'],
                                                                   $committed);
    return { error => $dwhy } unless $differs;
    my (%paths, %uncommitted);
    $paths{$_} = 'modified-after-migration' for grep { length } map { s/\A\n+//r } split /\0/, $log;
    $paths{$_} = 'modified-after-migration' for keys %$differs;
    for my $r (@$records) {
        # A record that does not parse is a merged git warning: unreadable, not clean.
        my (undef, $path) = CWF::Common::status_record_fields($r)
            or return { error => 'git said: ' . CWF::TaskPath::error_line($r) };
        next if $path !~ $record_re;
        # Ignored or not, a record on disk is read by the round counter.
        $paths{$path} = 'modified-after-migration';
        $uncommitted{$path} = 1;
    }
    return { paths => \%paths, uncommitted => \%uncommitted };
}

# first_v22($git_root, $origin, $tip) -> { sha } or { why }: the first commit up
# to $tip (default HEAD) giving any path the carrier has had (origin's
# rename-followed paths) a 2.2 header, so a rename plus a header edit cannot
# hide a 2.2 history (Task 326 D4). Every commit that leaves the file in place is
# a candidate and the one header reader decides, so neither a variant spelling
# nor a moved heading or fence can make a later raise the first. A blob that
# cannot be read is a git failure, never skipped.
sub first_v22 {
    my ($git_root, $o, $tip) = @_;
    my @paths = @{ $o->{paths} };
    my ($log, $code) = _git($git_root, 'log', '--reverse', '--format=%H', $tip // 'HEAD', '--', @paths);
    return { why => 'git-failed' } if $code != 0;
    for my $sha ($log =~ /^([0-9a-f]{40,64})$/mg) {
        for my $carrier (@paths) {
            my ($blob, $bc) = _git($git_root, 'show', "$sha:$carrier");
            if ($bc != 0) {
                # Absent at this commit, or a read that failed: only the first is skipped.
                my ($ls, $lc) = _git($git_root, 'ls-tree', '-z', '--name-only', $sha, '--', $carrier);
                return { why => 'git-failed' } if $lc != 0 || length $ls;
                next;
            }
            return { sha => $sha } if (CWF::WorkflowFiles::template_version_of_text($blob) // '') eq '2.2';
        }
    }
    return { why => 'not-the-migration-commit' };
}

# origin($git_root, $base_rel, $task_rel) -> { commit, parent, path, paths } for
# the commit that first created the task's plan file (renames and re-adds
# followed), or undef when no commit holds it yet. Dies a Refusal of kind
# 'history' when history cannot be read, or the clone is shallow or partial (a
# boundary commit would read as the root). Task 326 D4. reads => \%reads: answers
# shared by one check that writes nothing (CWF::Validate::Workflow::validate); a
# kept listing means the probes passed.
sub origin {
    my ($git_root, $base_rel, $task_rel, %o) = @_;
    require CWF::TaskState;
    my $kept = ($o{reads} // {})->{history} //= {};
    my $replay = $kept->{"$git_root\0$base_rel"};
    if (!$replay) {
        my $refuse = sub { die CWF::TaskState::Refusal->new(kind => 'history', message => $_[0]) };
        my ($probe, $probe_why) = _probe_repo($git_root);
        return undef if defined $probe && $probe eq 'no-commits';
        $refuse->("the task's history cannot be read (" . ($probe_why // $probe) . ')') if defined $probe;
        $replay = _replay($git_root, $base_rel);
        $refuse->("the task's history cannot be read ($replay->{error})") if $replay->{error};
        $kept->{"$git_root\0$base_rel"} = $replay;
    }
    for my $carrier (sort keys %CARRIER_NORMAL) {
        my $o = $replay->{origin}{"$task_rel/$carrier"} or next;
        return { map { $_ => $o->{$_} } qw(commit parent path paths) };
    }
    return undef;
}

# _migration_answer, kept in %$kept for the records one commit added to one tree.
sub _migration_commit_why {
    my ($git_root, $base_rel, $tree, $sha, $kept) = @_;
    my $why = $kept->{"$tree\0$sha"} // _migration_answer($git_root, $base_rel, $tree, $sha);
    $kept->{"$tree\0$sha"} = $why unless $why eq 'git-failed';
    return $why;
}

# '' when $sha is $tree's migration commit, else why not: the tree's first raise
# to 2.2, from a 2.1 header or none, with its migration record present.
sub _migration_answer {
    my ($git_root, $base_rel, $tree, $sha) = @_;
    my ($ls, $lc) = _git($git_root, 'ls-tree', '-z', '--name-only', $sha, '--',
                         "$base_rel/.migrations/v2.2/$tree.md");
    return 'git-failed' if $lc != 0;
    return 'no-migration' unless length $ls;
    my $plan  = "$base_rel/$tree/a-task-plan.md";
    my $first = first_v22($git_root, { paths => [$plan] });
    return $first->{why} if defined $first->{why};
    return 'not-the-migration-commit' unless $first->{sha} eq $sha;
    my ($before, $bc) = _git($git_root, 'show', "$sha^:$plan");
    if ($bc != 0) {
        # No such file in the parent, or no parent; else git failed.
        my ($had, $hc) = _git($git_root, 'ls-tree', '-z', '--name-only', "$sha^", '--', $plan);
        return 'not-the-migration-commit' if $hc == 0 && !length $had;
        my (undef, $pc) = _git($git_root, 'rev-parse', '--verify', '-q', "$sha^");
        return $pc == 1 ? 'not-the-migration-commit' : 'git-failed';
    }
    return (CWF::WorkflowFiles::template_version_of_text($before) // '2.1') eq '2.1'
         ? '' : 'not-the-migration-commit';
}

# D3a: the type a carrier path was created under. parse_dirname's type, accepted
# only if supported (its \w+ reads the pre-Task-4 `1-cig-…` as `cig`); else the
# pre-Task-4 layout's segment, <base-rel>/<type>/<n>-<slug>/plan.md; else undef.
sub _historical_type {
    my ($path, $base_rel) = @_;
    my @seg = split m{/}, substr($path, length($base_rel) + 1);
    return undef unless @seg >= 2;
    my (undef, $type) = CWF::TaskPath::parse_dirname($seg[-2]);
    return $type if CWF::WorkflowFiles::is_supported_type($type);
    return $seg[0] if @seg >= 3 && CWF::WorkflowFiles::is_supported_type($seg[0]);
    return undef;
}

# D4: the type's phase set at $rev, from .cwf/templates, else .cig/templates.
# Returns [ sorted names ] (empty: no templates), or undef on a git failure,
# which the memo never holds.
sub _historical_set {
    my ($git_root, $rev, $type, $memo) = @_;
    my $key = "$rev\0$type";
    return $memo->{$key} if exists $memo->{$key};

    my @names;
    for my $root ('.cwf/templates', '.cig/templates') {
        my ($out, $code) = _git($git_root, 'ls-tree', '-z', '--name-only', $rev, '--', "$root/$type/");
        return undef if $code != 0;
        @names = grep { defined }
                 map  { CWF::WorkflowFiles::phase_entry_name(_base($_)) }
                 grep { length } split /\0/, $out;
        last if @names;
    }
    my %seen;
    my @renamed = map { my ($stem) = /\A(.*)\.md\z/;
                        exists $FILE_ORDER_RENAME{$stem} ? "$FILE_ORDER_RENAME{$stem}.md" : $_ } @names;
    return $memo->{$key} = [ sort grep { !$seen{$_}++ } @renamed ];
}

# --- approvals (D6) -------------------------------------------------------

# load_approvals($git_root, $base_rel) ->
#   { state => ok | none | unreadable, entries => [ ... ], uncommitted => 0|1 }
#
# The committed copy at HEAD only: CWF::CommittedStore::load's rules.
sub load_approvals {
    my ($git_root, $base_rel) = @_;
    my $r = CWF::CommittedStore::load($git_root, "$base_rel/$APPROVALS_FILE", \&_parse_approvals);
    return { state => $r->{state}, entries => $r->{entries}, uncommitted => $r->{uncommitted} };
}

# The store's shape, shared by the reader and the writer. Returns the entry list,
# or undef when anything is off: unknown keys, a bad name, a duplicate task.
sub _parse_approvals {
    my ($octets) = @_;
    my $data = eval { JSON::PP->new->decode(decode_text($octets, 'the approvals store')) };
    return undef unless ref $data eq 'HASH' && ref $data->{approvals} eq 'ARRAY';
    return undef if grep { $_ ne 'approvals' } keys %$data;
    my (%seen, @entries);
    for my $e (@{ $data->{approvals} }) {
        return undef unless ref $e eq 'HASH';
        return undef if grep { !/\A(?:task|phase_set|from_type)\z/ } keys %$e;
        return undef unless defined $e->{task} && !ref $e->{task} && length $e->{task};
        return undef unless ref $e->{phase_set} eq 'ARRAY' && @{ $e->{phase_set} };
        return undef if grep { ref || !defined || !/$NAME_RE/ } @{ $e->{phase_set} };
        return undef if exists $e->{from_type} && !CWF::WorkflowFiles::is_supported_type($e->{from_type});
        return undef if $seen{ $e->{task} }++;
        push @entries, { task => $e->{task}, phase_set => [ @{ $e->{phase_set} } ],
                         (exists $e->{from_type} ? (from_type => $e->{from_type}) : ()) };
    }
    return \@entries;
}

sub _apply_approvals {
    my ($result, $ap, $by_path) = @_;
    for my $e (@{ $ap->{entries} }) {
        # Exact lookup against the enumerated task-paths: the store's text is
        # never parsed, and never printed unless it named a real task.
        my $row = $by_path->{ $e->{task} };
        my $why = !$row                                              ? 'no-such-task'
                : ($row->{token} // '') eq 'type-changed'
                    && ($e->{from_type} // '') ne ($row->{from_type} // '') ? 'type-changed-since'
                : defined $e->{from_type}
                    && ($row->{token} // '') ne 'type-changed'       ? 'type-changed-since'
                : !$row->{record}                                    ? 'not-recorded'
                : ($row->{class} // '') eq 'agrees'                  ? 'now-agrees'
                : !approvable($row)                                  ? undef
                : join(',', sort @{ $e->{phase_set} }) ne join(',', sort @{ $row->{record} })
                                                                     ? 'record-changed'
                :                                                      'applied';
        next unless defined $why;
        if ($why eq 'applied') {
            $row->{class} = 'approved';
            $row->{approved} = 1;
            push @{ $result->{approvals}{applied} }, $row->{task};
            next;
        }
        push @{ $result->{approvals}{stale} }, { task => ($row ? $row->{task} : undef), why => $why };
    }
    return;
}

# Whether an approval can accept this row: every `differs`, and `no-type` — a
# task whose first committed path names no supported type can never be checked,
# and without this its violation would have no repair short of rewriting
# history. Exported for cwf-manage's approve-phase-set, so the two agree.
sub approvable {
    my ($row) = @_;
    return 1 if ($row->{class} // '') eq 'differs';
    return 1 if ($row->{class} // '') eq 'unverifiable' && ($row->{token} // '') eq 'no-type';
    return 0;
}

# write_approval($base, $task_path, \@names, $from_type) - the WORKING-TREE store.
# Replaces the task's entry, sorts, writes atomically (0600 when new). Dies with
# [CWF] ERROR: when the existing file does not parse under the reader's rules.
# Human-only: reached through `cwf-manage approve-phase-set` alone.
sub write_approval {
    my ($base, $task_path, $names, $from_type) = @_;
    my $path = "$base/$APPROVALS_FILE";
    my $entries = CWF::CommittedStore::load_worktree($path, \&_parse_approvals);
    my @keep = grep { $_->{task} ne $task_path } @$entries;
    push @keep, { task => $task_path, phase_set => [ @$names ],
                  (defined $from_type ? (from_type => $from_type) : ()) };
    write_json($path, { approvals => [ sort { $a->{task} cmp $b->{task} } @keep ] },
               mode => 'preserve');
    return 1;
}

# --- violations (D5 dispositions) -----------------------------------------

# violations($result) -> the violation hashrefs, in the shape every validator
# returns. Narrowed, type-changed, carrier-changed, version-mismatch, no-type,
# git-failed and every repo-wide failure are violations; widened, the other
# unverifiable tokens and the reported repo-wide tokens are not (cwf-manage
# prints those). Every value is clamped; a value that fails is withheld.
my %REPO_VIOLATION = map { $_ => 1 } qw(git-failed internal-error tree-unreadable);

sub violations {
    my ($result) = @_;
    my @v;
    for my $r (@{ $result->{repo_wide} }) {
        next unless $REPO_VIOLATION{ $r->{token} };
        # An unreadable subtree (enumerate_tasks' callback): the rest ran.
        if (defined $r->{dir}) {
            my $dir = CWF::TaskLayout::report_label($r->{dir});
            push @v, _violation("implementation-guide/$dir/", 'tree-unreadable', 'readable',
                "This directory could not be read, so the tasks in it were not checked "
              . "against history. Fix its permissions, then re-run validate.");
            next;
        }
        # An internal error carries its first line, as cwf-manage's own
        # internal-error rows do, so the report says why (Task 295); a git
        # failure says which call failed.
        my $actual = $r->{token} eq 'internal-error' ? "internal-error: $r->{detail}"
                   : $r->{token} eq 'git-failed'
                     ? 'git-failed: ' . CWF::Common::printable($r->{detail} // 'unknown')
                   : $r->{token};
        push @v, _violation('implementation-guide/', $actual, 'the history check to run',
            "The phase-set history check could not run ($r->{token}), so no task was checked "
          . 'against history. Fix the cause, then re-run validate.');
    }
    for my $t (@{ $result->{tasks} }) {
        my $task = CWF::TaskLayout::report_label($t->{task});
        my $tok  = $t->{token} // '';
        # A withheld path is no argument to paste: name the task by its numbers.
        my $fix  = defined CWF::TaskLayout::clamp_task_path($t->{task})
                 ? 'Restore the record, or have the owner run `cwf-manage approve-phase-set '
                   . "$task` in a terminal and commit the approvals file."
                 : 'Restore the record, or have the owner run cwf-manage approve-phase-set '
                   . 'on the task numbered in this label, in a terminal, and commit the approvals file.';
        if (($t->{class} // '') eq 'differs') {
            if ($tok eq 'type-changed') {
                push @v, _violation($task, _clamp($t->{to_type}), _clamp($t->{from_type}),
                                    "The task's type differs from the type it was created as. $fix");
            }
            elsif ($tok eq 'carrier-changed' || $tok eq 'version-mismatch') {
                push @v, _violation($task, "$tok: " . _list($t->{record_only}),
                                    _list($t->{history_only}),
                                    "The plan file's history does not match its record ($tok). $fix");
            }
            elsif (@{ $t->{history_only} }) {
                push @v, _violation($task, _list($t->{record}), _list($t->{history}),
                                    'The recorded phase set omits phases the task type had when '
                                  . 'the task was created: ' . _list($t->{history_only}) . ". $fix");
            }
        }
        elsif (($t->{class} // '') eq 'unverifiable' && $tok eq 'no-type') {   # not once approved
            push @v, _violation($task, '(none)', 'a supported task type in the first committed path',
                                "The history check could not tell which type this task was created as (no-type). $fix");
        }
        elsif ($tok eq 'git-failed') {
            push @v, _violation($task, 'git-failed', "the type's templates at the task's creation",
                                'git failed while reading the historical templates (git-failed); re-run validate.');
        }
    }
    # Task 302.6 (D9): detection, not refusal, as b- NFR4 states.
    for my $r (@{ $result->{versions} // [] }) {
        if ($r->{git_failed}) {
            push @v, _violation(CWF::TaskLayout::report_label($r->{task}), 'git-failed',
                'the plan file at its creation commit',
                'git failed while reading the version a task was created at (git-failed); re-run validate.');
            next;
        }
        push @v, { category => 'WORKFLOW', file => CWF::TaskLayout::report_label($r->{task}),
                   field => '**Template Version**',
                   actual => 'format-version-changed: ' . ($r->{now} // '(no header)'),
                   expected => $r->{created},
                   fix => "The plan file's Template Version differs from the version the task "
                        . "was created at, which changes the review rules that apply to it. "
                        . "Restore the header; a format upgrade is made only by the migration "
                        . '(.cwf/scripts/migrations/migrate-v2.1-to-v2.2).' };
    }
    for my $r (@{ $result->{provenance} // [] }) {
        unless (defined $r->{path}) {
            push @v, { category => 'WORKFLOW', file => 'implementation-guide/',
                       field => 'migrated-rounds records',
                       actual => 'git-failed: ' . CWF::Common::printable($r->{detail} // 'unknown'),
                       expected => 'a readable working tree and history',
                       fix => 'git could not say whether any migrated or blank review record was '
                            . 'changed, so none is trusted as unchanged. Fix what git reports, '
                            . 'then re-run validate.' };
            next;
        }
        # The task's own label, then the record's place in its review tree,
        # each part clamped; nothing is repaired.
        my ($dir, $rest) = $r->{path} =~ m{\A[^/]+/(.+?)/((?:plan|changeset)-reviews/.*)\z};
        my $label = defined $dir
            ? CWF::TaskLayout::report_label($dir) . '/'
              . join('/', map { CWF::TaskLayout::clamp_name($_) // '(unprintable)' } split m{/}, $rest)
            : '(unprintable record path)';
        push @v, { category => 'WORKFLOW', file => $label,
                   field => 'migrated-rounds record',
                   actual => $r->{why}, expected => "added by its tree's migration commit",
                   fix => $r->{why} eq 'git-failed'
                        ? 'git could not say whether this record was added by its tree\'s '
                        . 'migration commit; re-run validate.'
                        : 'A migrated or blank review record was not added by its tree\'s '
                        . 'migration commit, or was changed after it, so it may stop a real '
                        . 'round counting. Restore or remove it; never edit it.' };
    }
    return @v;
}

sub _violation {
    my ($file, $actual, $expected, $fix) = @_;
    return { category => 'WORKFLOW', file => $file, field => '**Phase Set**',
             actual => $actual, expected => $expected, fix => $fix };
}

sub _clamp { return CWF::TaskLayout::clamp_name($_[0]) // '(withheld)' }

sub _list {
    my ($names) = @_;
    my @ok = map { _clamp($_) } @{ $names // [] };
    return @ok ? join(', ', @ok) : '(none)';
}

# --- small helpers --------------------------------------------------------

sub _base { return (split m{/}, $_[0])[-1] }

sub _num_of {
    my ($path) = @_;
    my @seg = split m{/}, $path;
    return undef unless @seg >= 2;
    my ($num) = CWF::TaskPath::parse_dirname($seg[-2]);
    return $num;
}

1;
