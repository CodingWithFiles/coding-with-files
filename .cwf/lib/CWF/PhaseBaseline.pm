package CWF::PhaseBaseline;
#
# CWF::PhaseBaseline - the phase baseline (Task 287, widened by Task 307): the
# owner's committed acknowledgement of validate's known reported warnings, so a
# plain `cwf-manage validate` stops repeating them. Specific to validate: which
# kinds can be baselined, how validate's rows become records, the store file,
# when an entry may be called stale, and the update-phase-baseline body. The
# matching itself is CWF::WarningBaseline; the HEAD-only store is
# CWF::CommittedStore.
#
# This module returns data and renders no validate line: every format string
# for validate's output stays in cwf-manage.
#
# Loaded by cwf-manage with `require`, inside an eval in both validate and
# update-phase-baseline: in validate a fault degrades to today's unfiltered
# output, never to hidden warnings.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::IO qw(write_json);
use CWF::CommittedStore ();
use CWF::TaskLayout ();
use CWF::WarningBaseline ();

our @EXPORT_OK = qw(baselinable_kinds store_file record_for records sources source_gaps report update);

# THE ALLOWLIST, and the only one: validate's filter and the update command
# both read it. Reported, non-violation warnings, each naming a task or a file.
# `source` says which validator produces the kind, and so which completeness
# rule decides whether its entries may be stale.
#
# NEVER add: a SECURITY line; either store's own integrity line (unreadable,
# uncommitted, stale, naming no task); the repo-wide "history not checked"
# lines; not-committed (transient); an internal-error or "baseline not applied"
# line; SECTION_REFS SKIPPED; an unscanned file outside the repository, a
# symlink or not a regular file; a citation or skill link resolving outside the
# repository; any row whose names were withheld. None of these may be squelched,
# whatever the store holds: a store naming another kind is malformed, and
# nothing in it is applied.
#
# REMOVING a kind: mark it `retired => 1` (its entries still parse, are stale,
# and the update drops them). Deleting it outright makes every committed store
# naming it unparseable, so that ships only with a store migration.
my %KINDS = (
    'off-set'                  => { subject => 'task', item => 'item', source => 'workflow' },
    'unrecorded'               => { subject => 'task', item => 'none', source => 'workflow' },
    'malformed-header'         => { subject => 'task', item => 'none', source => 'workflow' },
    'unmigrated'               => { subject => 'task', item => 'none', source => 'workflow' },
    'unsupported'              => { subject => 'task', item => 'none', source => 'workflow' },
    'no-templates'             => { subject => 'task', item => 'none', source => 'history' },
    'root-commit'              => { subject => 'task', item => 'none', source => 'history' },
    'approved'                 => { subject => 'task', item => 'item', source => 'history' },
    'config-retired'           => { subject => 'file', item => 'item', source => 'config' },
    'config-renamed'           => { subject => 'file', item => 'item', source => 'config' },
    'unresolved-citation'      => { subject => 'file', item => 'item', source => 'section_refs' },
    'unscanned-absent'         => { subject => 'file', item => 'none', source => 'section_refs' },
    'unscanned-unreadable'     => { subject => 'file', item => 'none', source => 'section_refs' },
    'unscanned-undecodable'    => { subject => 'file', item => 'none', source => 'section_refs' },
    'unscanned-unclosed-fence' => { subject => 'file', item => 'none', source => 'section_refs' },
    'unscanned-skill-link'     => { subject => 'file', item => 'none', source => 'section_refs' },
);
my %HISTORY_KIND = map { $_ => 1 } qw(no-templates root-commit);

# Kinds a test retires with `local`. It can only take coverage away — a kind
# not in %KINDS stays undeclared — so it is no way to widen the allowlist.
our %TEST_RETIRED;
sub _retired { my $k = $KINDS{ $_[0] }; return $k && ($k->{retired} || $TEST_RETIRED{ $_[0] }) }

my $FILE = 'phase-baseline.json';

# The declaration WarningBaseline reads: subject and item only.
my %DECL = map { $_ => { subject => $KINDS{$_}{subject}, item => $KINDS{$_}{item} } } keys %KINDS;

sub baselinable_kinds { return { map { $_ => { %{ $KINDS{$_} } } } keys %KINDS } }
sub store_file        { return $FILE }

sub _parse { return CWF::WarningBaseline::parse($_[0], \%DECL) }

# record_for($kind, $row) -> the record, or undef when the kind is not declared
# (or retired), the row lacks its kind's subject, or its subject or item fails
# the clamp it would be printed through. undef means never covered, so the row
# always prints.
#
# THE one record builder, and the one adapter from a validator's own row:
# records() and cwf-manage's coverage lookup both pass the rows the validators
# return, unchanged, so a row is keyed the same way wherever it is seen.
#   off-set                     { task, item }  (one per name)
#   workflow and history kinds  { task } — a history row as check() returns it
#   approved                    the history row; its item is approved_row's
#   config-*                    Config's row { file (absolute), key, both }
#   unresolved-citation         SectionRefs' { file, target, why }
#   unscanned                   SectionRefs' { file, why }; the kind is
#                               unscanned-<why>, undeclared for a P6 reason
sub record_for {
    my ($kind, $row) = @_;
    return undef unless defined $kind && ref $row eq 'HASH';
    $row = _adapt($kind, $row) // return undef;
    $kind = "unscanned-$row->{why}" if $kind eq 'unscanned';
    my $k = $KINDS{$kind};
    return undef unless $k && !_retired($kind);
    my $subj = $row->{ $k->{subject} };
    return undef unless defined $subj && length $subj && defined CWF::TaskLayout::clamp_task_path($subj);
    my $r = { kind => $kind, $k->{subject} => $subj };
    if ($k->{item} eq 'item') {
        # Never cover what could not be shown.
        return undef unless defined $row->{item} && length $row->{item}
                            && defined render_item($kind, $row->{item});
        $r->{item} = $row->{item};
    }
    return $r;
}

# A validator's row in record_for's { task | file, item } shape, or undef when
# the row is not one of its kind's (an `outside` citation is never baselined).
sub _adapt {
    my ($kind, $row) = @_;
    return approved_row($row) if $kind eq 'approved' && !exists $row->{item};
    if ($kind =~ /\Aconfig-/ && exists $row->{key}) {
        return { file => _config_rel($row->{file}), item => $row->{key} . ($row->{both} ? ';both' : '') };
    }
    if ($kind eq 'unresolved-citation' && exists $row->{target}) {
        return undef unless ($row->{why} // '') eq 'absent';
        return { file => $row->{file}, item => $row->{target} };
    }
    if ($kind eq 'unscanned') {
        return defined $row->{why} && !ref $row->{why} ? { file => $row->{file}, why => $row->{why} } : undef;
    }
    return $row;
}

# Config's rows carry its one file absolute; the subject is its repo-relative
# path, read from Config's own definition.
sub _config_rel {
    my ($file) = @_;
    require CWF::Validate::Config;
    my $cp = CWF::Validate::Config::config_rel();
    return defined $file && ($file eq $cp || $file =~ m{/\Q$cp\E\z}) ? $cp : undef;
}

# render_item($kind, $item) -> the clamped text, or undef when any part fails.
# Path-shaped items through clamp_task_path; an approval component by
# component; a config key through clamp_name with its literal ';both'.
sub render_item {
    my ($kind, $item) = @_;
    return undef unless defined $item;
    if ($kind eq 'approved') {
        my ($set, $from) = $item =~ /\A([^;]*)(?:;from=(.*))?\z/s or return undef;
        my @n = split /,/, $set, -1;
        return undef if !@n || grep { !defined CWF::TaskLayout::clamp_name($_) } @n;
        return undef if defined $from && !defined CWF::TaskLayout::clamp_name($from);
        return $item;
    }
    if ($kind =~ /\Aconfig-/) {
        my ($key, $both) = $item =~ /\A(.*?)(;both)?\z/s;
        my $k = CWF::TaskLayout::clamp_name($key);
        return defined $k ? $k . ($both // '') : undef;
    }
    return $kind eq 'off-set' ? CWF::TaskLayout::clamp_name($item) : CWF::TaskLayout::clamp_task_path($item);
}

# sources(workflow_ok => 0|1, history => $h | undef,
#         config_ok => 0|1, config_violations => \@v,
#         section_refs_ok => 0|1, section_refs_violations => \@v,
#         section_refs_why => $why) -> the source map
# THE one builder of the map from the validators' accessors, for validate and
# the update alike. Each source is undef when its validator did not run to
# completion; `complete` says whether it saw all of its input. Rows are kept
# as the validators return them; record_for adapts them.
sub sources {
    my (%a) = @_;
    my %s = (history => $a{history}, section_refs_why => $a{section_refs_why});
    if ($a{workflow_ok}) {
        require CWF::Validate::Workflow;
        $s{workflow} = {
            off_set    => [ CWF::Validate::Workflow::off_set_files() ],
            scan       => CWF::Validate::Workflow::off_set_scan(),
            unrecorded => [ CWF::Validate::Workflow::unrecorded_tasks() ],
            malformed  => [ CWF::Validate::Workflow::malformed_type_header_tasks() ],
            unmigrated => [ CWF::Validate::Workflow::unmigrated_tasks() ],
            unsupported => [ CWF::Validate::Workflow::unsupported_tasks() ],
            pool_read  => CWF::Validate::Workflow::pool_read(),
            undetected => [ CWF::Validate::Workflow::undetected_format_tasks() ],
        };
    }
    if ($a{config_ok}) {
        require CWF::Validate::Config;
        $s{config} = {
            complete  => !grep({ ($_->{field} // '') =~ /\A(?:json|file)\z/ } @{ $a{config_violations} // [] }),
            retired   => [ CWF::Validate::Config::obsolete_keys() ],
            renamed   => [ CWF::Validate::Config::deprecated_keys() ],
            file      => CWF::Validate::Config::config_rel(),
        };
    }
    if ($a{section_refs_ok}) {
        require CWF::Validate::SectionRefs;
        $s{section_refs} = {
            complete   => !grep({ ($_->{field} // '') =~ /\(checker unavailable\)/ }
                                @{ $a{section_refs_violations} // [] }),
            unresolved => [ CWF::Validate::SectionRefs::unresolved_citations() ],
            unscanned  => [ CWF::Validate::SectionRefs::unscanned_detail() ],
            scanned    => [ CWF::Validate::SectionRefs::scanned_files() ],
        };
    }
    return \%s;
}

# The rows of each kind, for record_for: the validators' own rows, as the
# cwf-manage lines pass them. Dies on a kind it does not know, so a kind added
# to %KINDS without its rows is a fault (fail-open), never silently empty.
sub rows_of {
    my ($s, $kind) = @_;
    my $w = $s->{workflow};
    my $h = $s->{history};
    my $c = $s->{config};
    my $r = $s->{section_refs};
    if ($kind eq 'off-set') {
        return () unless $w;
        return map { my $p = $_->{path}; defined $p ? (map { { task => $p, item => $_ } } @{ $_->{names} }) : () }
               @{ $w->{off_set} };
    }
    return $w ? map { { task => $_ } } @{ $w->{unrecorded} } : () if $kind eq 'unrecorded';
    return $w ? map { { task => $_ } } @{ $w->{malformed} }  : () if $kind eq 'malformed-header';
    return $w ? map { { task => $_ } } @{ $w->{unmigrated} } : () if $kind eq 'unmigrated';
    return $w ? map { { task => $_ } } @{ $w->{unsupported} } : () if $kind eq 'unsupported';
    if ($HISTORY_KIND{$kind}) {
        return () unless $h;
        return grep { ($_->{class} // '') eq 'unverifiable' && ($_->{token} // '') eq $kind } @{ $h->{tasks} };
    }
    if ($kind eq 'approved') {
        return () unless $h;
        return grep { ($_->{class} // '') eq 'approved' } @{ $h->{tasks} };
    }
    return $c ? @{ $c->{retired} } : () if $kind eq 'config-retired';
    return $c ? @{ $c->{renamed} } : () if $kind eq 'config-renamed';
    return $r ? @{ $r->{unresolved} } : () if $kind eq 'unresolved-citation';
    return $r ? @{ $r->{unscanned} } : () if $kind eq 'unscanned';
    die "rows_of: no rows for kind '$kind'\n";
}

# An approval's item: the approved set (an approval applies only when it equals
# the record), plus the historical type when the type changed. A re-approval to
# another set or type is a new item, so it prints again.
sub approved_row {
    my ($row) = @_;
    my $item = join ',', sort @{ $row->{record} // [] };
    $item .= ";from=$row->{from_type}" if ($row->{token} // '') eq 'type-changed' && defined $row->{from_type};
    return { task => $row->{task}, item => $item };
}

# records(\%sources) -> every baselinable record the live sources produce.
sub records {
    my ($s) = @_;
    my @r;
    # The unscanned-* kinds share one row list; record_for picks each row's kind.
    for my $kind ('unscanned', grep { !/\Aunscanned-/ } sort keys %KINDS) {
        push @r, grep { defined } map { record_for($kind, $_) } rows_of($s, $kind);
    }
    return \@r;
}

# report($git_root, base_rel => ..., sources => \%sources) ->
#   { covered_list => [ records ],
#     stale        => { named => [ { kind, subject } ], withheld => n },
#     store        => { state, uncommitted, why, path } }
sub report {
    my ($git_root, %a) = @_;
    my $rel = "$a{base_rel}/$FILE";
    my $st  = CWF::CommittedStore::load($git_root, $rel, \&_parse);
    my $res = { covered_list => [],
                stale => { named => [], withheld => 0 },
                store => { state => $st->{state}, uncommitted => $st->{uncommitted},
                           why => $st->{why}, path => $rel } };
    return $res unless $st->{state} eq 'ok';

    my $s = $a{sources};
    my $g = _gaps($s);
    my $ap = CWF::WarningBaseline::apply(records($s), $st->{entries}, sub { _complete($g, $_[0]) });
    $res->{covered_list} = CWF::WarningBaseline::compute($ap->{covered}, \%DECL);   # sorted
    $res->{stale} = _name($ap->{stale_candidates}, _known($s));
    return $res;
}

# THE completeness primitive: where each source saw less than all of its
# input. _complete reads it per entry (may that entry be stale?), and
# source_gaps renders it (why the update refuses). One rule, two readers.
sub _gaps {
    my ($s) = @_;
    my $w = $s->{workflow};
    my $h = $s->{history};
    my %g;
    if (!$w)                       { $g{workflow} = 'the Workflow validator did not run' }
    elsif (!$w->{scan}{listed})    { $g{workflow} = 'the task tree could not be listed' }
    $g{pool} = 'the template pool version could not be read' if $w && !$w->{pool_read};
    $g{unchecked}  = { $w ? %{ $w->{scan}{unchecked} } : () };
    $g{undetected} = { map { $_ => 1 } @{ $w ? $w->{undetected} : [] } };
    if (!$h)                       { $g{history} = 'the phase-set history check did not run' }
    elsif (@{ $h->{repo_wide} })   { $g{history} = "the phase-set history check could not run ($h->{repo_wide}[0]{token})" }
    $g{failed} = { map { $_->{task} => 1 } grep { ($_->{class} // '') eq 'failed' } @{ $h ? $h->{tasks} : [] } };
    # An unreadable approvals file applies no approval, so no `approved` entry
    # may be called stale: the update would drop acknowledgements it never saw.
    $g{approvals} = 'the phase-set approvals file could not be read'
        if $h && ($h->{approvals}{state} // '') eq 'unreadable';
    if (!$s->{config})                     { $g{config} = 'the Config validator did not run' }
    elsif (!$s->{config}{complete})        { $g{config} = 'the config file could not be read or parsed' }
    if (!$s->{section_refs}) {
        $g{section_refs} = 'section citations were not checked'
                         . (defined $s->{section_refs_why} ? " ($s->{section_refs_why})" : '');
    }
    elsif (!$s->{section_refs}{complete})  { $g{section_refs} = 'the section-citation check could not complete' }
    return \%g;
}

sub _complete {
    my ($g, $e) = @_;
    my $k = $KINDS{ $e->{kind} } // return 0;
    return 1 if _retired($e->{kind});                # complete, with no items
    my $src = $k->{source};
    if ($src eq 'workflow') {
        return 0 if $g->{workflow} || $g->{unchecked}{ $e->{task} };
        return !($g->{pool} || $g->{undetected}{ $e->{task} }) if $e->{kind} eq 'unmigrated';
        return !$g->{undetected}{ $e->{task} } if $e->{kind} eq 'unsupported';
        return 1;
    }
    if ($src eq 'history') {
        return 0 if $e->{kind} eq 'approved' && $g->{approvals};
        return !($g->{history} || $g->{failed}{ $e->{task} });
    }
    return !$g->{$src};
}

# source_gaps(\%sources) -> the printable reasons the sources are incomplete,
# in the order the update reports them; empty when every kind is complete.
sub source_gaps {
    my ($s) = @_;
    my $g = _gaps($s);
    my @r;
    push @r, $g->{history} if $g->{history};
    push @r, $g->{workflow} if $g->{workflow};
    push @r, _named_tasks('task director(ies) could not be checked for off-set files', $g->{unchecked});
    if (my $n = keys %{ $g->{failed} }) { push @r, "git failed while checking $n task(s) against history" }
    push @r, $g->{approvals} if $g->{approvals};
    push @r, $g->{pool} if $g->{pool};
    push @r, _named_tasks('task tree(s) whose format could not be detected', $g->{undetected});
    push @r, $g->{config} if $g->{config};
    push @r, $g->{section_refs} if $g->{section_refs};
    return @r;
}

# Named, so the owner can find them: the refusal lasts until they do.
sub _named_tasks {
    my ($what, $set) = @_;
    my @u = sort keys %$set or return ();
    my @named = grep { defined } map { CWF::TaskLayout::clamp_task_path($_) } @u;
    my $withheld = @u - @named;
    return sprintf "%d %s: %s%s", scalar @u, $what, join(', ', @named),
        $withheld ? sprintf('%s%d withheld as unprintable', (@named ? '; ' : ''), $withheld) : '';
}

# Whether an entry's subject is one its source computed this run, so it may be
# named. Exact lookup: the store's text is never parsed or resolved against
# the filesystem.
sub _known {
    my ($s) = @_;
    my $w = $s->{workflow};
    my $h = $s->{history};
    my %hist = ($h && !@{ $h->{repo_wide} }) ? (map { $_->{task} => 1 } @{ $h->{tasks} }) : ();
    my %sr = $s->{section_refs}
        ? (map { $_ => 1 } @{ $s->{section_refs}{scanned} }, map { $_->{file} } @{ $s->{section_refs}{unscanned} })
        : ();
    return sub {
        my ($e) = @_;
        my $k = $KINDS{ $e->{kind} } // return 0;
        return 0 if _retired($e->{kind});            # FR13: counted, never named
        my $src = $k->{source};
        return $w && $w->{scan}{dirs}{ $e->{task} } if $src eq 'workflow';
        return $hist{ $e->{task} }                   if $src eq 'history';
        return $s->{config} && $e->{file} eq $s->{config}{file} if $src eq 'config';
        return $sr{ $e->{file} };
    };
}

# Named by kind and clamped subject when its subject is known; otherwise
# counted. An entry's item is never named.
sub _name {
    my ($entries, $known) = @_;
    my $out = { named => [], withheld => 0 };
    for my $e (@$entries) {
        my $subj = CWF::WarningBaseline::subject($e);
        my $name = $known->($e) ? CWF::TaskLayout::clamp_task_path($subj) : undef;
        if (defined $name) { push @{ $out->{named} }, { kind => $e->{kind}, subject => $name } }
        else               { $out->{withheld}++ }
    }
    return $out;
}

# update($git_root, $out, section_refs_allowed => 0|1, section_refs_why => $why) - the
# update-phase-baseline body: runs every source, refuses on any gap, lists the
# adds and drops on $out, then writes. Returns when written or unchanged; dies
# with the reason when it refuses or fails, having written nothing. The
# terminal guard, the integrity gate and the error report are cwf-manage's.
sub update {
    my ($git_root, $out, %o) = @_;
    require CWF::Validate::Workflow;
    require CWF::Validate::Config;
    require CWF::PhaseSetHistory;
    my $base_rel = 'implementation-guide';

    # FR10, FR12: a partial source must never drop an entry, so any gap refuses.
    CWF::Validate::Workflow::validate($git_root);
    my @cv = CWF::Validate::Config::validate($git_root);
    my @sv;
    if ($o{section_refs_allowed}) {
        require CWF::Validate::SectionRefs;
        @sv = CWF::Validate::SectionRefs::validate($git_root);
    }
    my $h = CWF::PhaseSetHistory::check($git_root, base => "$git_root/$base_rel");
    my $s = sources(workflow_ok => 1, history => $h,
                    config_ok => 1, config_violations => \@cv,
                    section_refs_ok => $o{section_refs_allowed} ? 1 : 0, section_refs_violations => \@sv,
                    section_refs_why => $o{section_refs_why});
    if (my ($why) = source_gaps($s)) { die "$why\n" }

    my $new  = CWF::WarningBaseline::compute(records($s), \%DECL);
    my $path = "$git_root/$base_rel/$FILE";
    my $old  = CWF::CommittedStore::load_worktree($path, \&_parse);
    my $d    = CWF::WarningBaseline::diff($old, $new);

    # Adds render from the live records, which record_for admitted only when
    # printable; drops come from the store, so they follow the stale naming rule.
    for my $e (@{ $d->{added} }) {
        printf {$out} "adding: %s %s%s\n", $e->{kind},
            CWF::TaskLayout::clamp_task_path(CWF::WarningBaseline::subject($e)),
            defined $e->{item} ? ' (' . render_item($e->{kind}, $e->{item}) . ')' : '';
    }
    my $dropped = _name($d->{dropped}, _known($s));
    printf {$out} "dropping: %s %s\n", $_->{kind}, $_->{subject} for @{ $dropped->{named} };
    printf {$out} "dropping: %d entr%s naming no task (withheld)\n",
        $dropped->{withheld}, $dropped->{withheld} == 1 ? 'y' : 'ies'
        if $dropped->{withheld};

    unless (@{ $d->{added} } || @{ $d->{dropped} }) {
        print {$out} "phase baseline unchanged; nothing written\n";
        return;
    }
    write_json($path, { baseline => $new }, mode => 'preserve');
    print {$out} "Written to $base_rel/$FILE. It applies only once committed.\n";
    return;
}

1;
