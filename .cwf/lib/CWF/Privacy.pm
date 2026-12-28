package CWF::Privacy;
#
# CWF::Privacy - the privacy scanner's settings, its runs, and the fixes CwF
# makes for it (Task 317, c- C1).
#
# Clear findings (a private location, a listed term as a whole token) are fixed
# by code; ambiguous ones are returned for the owner to judge. Nothing here
# prints a term: a finding is re-rendered from parsed fields, each through
# CWF::IO::display.
#
# THE SETTINGS are read from two layers, and only the `privacy` keys:
#   user     ~/.cwf/settings.json (from the user database, never $HOME), an
#            owned regular file that is not group- or other-writable
#   project  the `privacy` block of implementation-guide/cwf-project.json, read
#            AT HEAD through CWF::CommittedStore (replace refs and grafts
#            ignored), so neither an unstaged edit nor a `git replace` can
#            switch the scanner off
# The project layer wins, but may not select `external` (a tracked file must
# never choose which program runs), and nothing goes below `required`.
#
# A refused layer fails CLOSED here (the scanner reads as broken), which is why
# the ownership rule is safe in this reader and not in the tool-check hook's. So
# does a git failure: only an unborn HEAD or a file absent at HEAD is an absent
# layer.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(croak);
use Digest::SHA ();
use File::Basename ();
use File::Spec ();
use JSON::PP ();
use CWF::Common qw(pinned_git owned_and_private);
use CWF::CommittedStore ();
use CWF::Credentials ();
use CWF::DirWalk qw(in_dir);
use CWF::IO qw(read_bytes read_json decode_text encode_text display write_bytes write_json capture_cmd
               is_json_bool);
use CWF::ReportPreserve qw(private_locations normalise_paths author_response_region);
use CWF::Versioning ();

our @EXPORT_OK = qw(settings scanner_state scan fix_clear fix_report fix_file fix_region
                    intact_preserved_report verify_running acceptance_ledger_read
                    acceptance_ledger_trusted finding_line locations @ACCEPTANCE_LEDGER_DENIES
                    @TRUST_FILE_DENIES @TRANSCRIPT_DENIES @OWNER_SCRIPT_DENIES denies_trusted record_acceptance acceptance_lines project_privacy
                    committed_blob $ACCEPTANCE_LINE_RE acceptance_additions acceptance_shown
                    privacy_step preserved_report_parts discard_plan discard_apply
                    private_findings run_record_denies run_report_files
                    ledger_slug revoke_acceptance foreign_scanner scanner_probe
                    acceptance_vouch unvouched_why leave_note read_note note_findings
                    note_wording note_entries ask_lines);

# The one shape of an acceptance line, the scanner's: id TAB scope TAB
# reason, no other TAB, no line break.
our $ACCEPTANCE_LINE_RE = qr/\A[0-9a-f]{16}\t[^\t\n\r]+\t[^\t\n\r]*\S[^\t\n\r]*\z/;

# The core rules that match a location's shape. A match is clear only when it is
# one of the user's own locations (cwf-privgrep), so a caller fixing a different
# set (the history rewrite fixes ORIGIN's) judges these findings by that set.
our @LOCATION_RULES = qw(core/home-path core/windows-home core/dashed-home core/agent-scratch);

# The scanner contract's major version this code speaks (c- "Scanner contract").
our $CONTRACT_MAJOR = 3;
# Seconds for the unattended calls (the capture hook runs redact and version).
our $UNATTENDED_TIMEOUT = 5;
# The privgrep configuration directory to name, or undef for the scanner's own
# default. Tests set it, so no case reads the owner's terms.
our $PRIVGREP_CONFIG;

our $PRIVGREP_REL = '.cwf/scripts/command-helpers/cwf-privgrep';
our $RULES_REL    = '.cwf/privgrep/rules';

# The file-tool denies on the privacy trust files (D-O6): the acceptance
# ledger, the user settings (they can select an external scanner) and the
# acceptance record. cwf-claude-settings-merge writes exactly these; the file
# tools are not sandboxed, so they are written whether or not the sandbox is on.
# No Read deny on the ledger (owner decision, f- round 3): Claude Code makes it
# a sandbox read deny, so a commit made from a session could not vouch for a
# line the owner accepted; with one ledger per repository, reading it tells a
# session only what the owner accepted in that repository.
our @TRUST_FILE_DENIES = map { ("Edit($_)", "Write($_)") }
    '~/.cwf/privacy/**', '~/.cwf/settings.json', '**/.privgrep-allow';
# The two of them that, with the sandbox on, keep a session from writing the
# acceptance ledger.
our @ACCEPTANCE_LEDGER_DENIES = @TRUST_FILE_DENIES[0, 1];

# Task 319: the session transcripts an owner's dialog decision is verified from,
# and the owner-route scripts the recorder stages. Same reasoning: the file tools
# are not sandboxed, so these keep Edit and Write off them; sandboxed Bash cannot
# write ~/.claude/projects either way.
our @TRANSCRIPT_DENIES   = map { ("Edit($_)", "Write($_)") } '~/.claude/projects/**/*.jsonl';
our @OWNER_SCRIPT_DENIES = map { ("Edit($_)", "Write($_)") } '//tmp/claude-*/**/owner-route-*.sh';
# Task 322 (D6): the phase-level run records, each gate-relevant and sealed only
# by an unkeyed digest, scoped to the review layout so a same-named file
# elsewhere in a project stays writable. A function, so the scanner's unattended
# callers do not compile CWF::TaskState for a list only the settings merge reads.
# Edit only (Task 329): Claude Code applies Edit rules to every file-editing tool
# and matches no path-scoped Write(...) rule, warning on each one it reads.
sub run_record_denies {
    require CWF::TaskState;
    return map { my $n = $_; map { "Edit($_)" }
                     "**/plan-reviews/*/$n", "**/changeset-reviews/*/$n" }
           CWF::TaskState::run_record_names();
}

my %SCANNERS = map { $_ => 1 } qw(none cwf external);
my $HEX16 = qr/[0-9a-f]{16}/;
# The most of a scanner's standard error a fault reason carries.
my $STDERR_SHOWN = 300;

sub _home { return $CWF::ReportPreserve::HOME_OF->() }

# ---- Settings ----------------------------------------------------------------

# The `privacy` object of one layer's decoded data, checked: (\%p, undef) or
# (undef, $why). Unknown keys are refused, so a misspelt `requried` cannot read
# as not required.
sub _privacy_block {
    my ($data, $where) = @_;
    return ({}, undef) unless exists $data->{privacy};
    my $p = $data->{privacy};
    return (undef, "$where: privacy is not a JSON object") unless ref $p eq 'HASH';
    for my $k (sort keys %$p) {
        return (undef, "$where: privacy." . display($k) . ' is not a known key')
            unless $k =~ /\A(?:scanner|scanner_path|required|history_scrub)\z/;
    }
    return (undef, "$where: privacy.scanner must be none, cwf or external")
        if exists $p->{scanner} && !(defined $p->{scanner} && !ref $p->{scanner}
                                     && $SCANNERS{ $p->{scanner} });
    return (undef, "$where: privacy.required must be true or false")
        if exists $p->{required} && !is_json_bool($p->{required});
    if (exists $p->{scanner_path}) {
        my $sp = $p->{scanner_path};
        my $list_ok = ref $sp eq 'ARRAY' && @$sp && !grep { !defined $_ || ref $_ } @$sp;
        return (undef, "$where: privacy.scanner_path must be a list of strings, the first an "
                     . 'absolute path')
            unless $list_ok && $sp->[0] =~ m{\A/};
    }
    if (exists $p->{history_scrub}) {
        my $h = $p->{history_scrub};
        return (undef, "$where: privacy.history_scrub must be {\"enabled\": true|false}")
            unless ref $h eq 'HASH' && keys %$h == 1 && is_json_bool($h->{enabled});
    }
    return ($p, undef);
}

# The user layer: ({privacy}, undef), ({}, undef) when absent, or (undef, $why).
sub _user_layer {
    my $home = _home();
    return (undef, 'the home directory could not be read from the user database')
        unless defined $home && $home =~ m{\A/};
    my $path  = "$home/.cwf/settings.json";
    my $shown = '~/.cwf/settings.json';
    my @st = lstat $path;
    return ({}, undef) if !@st && $!{ENOENT};
    return (undef, "$shown cannot be examined ($!)") unless @st;
    return (undef, "$shown is not a regular file") unless -f _;
    return (undef, "$shown is not owned by you") unless $st[4] == $>;
    return (undef, "$shown is group- or other-writable; chmod go-w it") if $st[2] & 022;
    my ($data, $why, undef, $detail) = read_json($path);
    return (undef, "$shown " . CWF::Versioning::config_problem_phrase(
                $why eq 'not-container' ? 'not-object' : $why)
                 . (defined $detail ? ' (' . display($detail) . ')' : ''))
        unless defined $data;
    return (undef, "$shown is not a JSON object") unless ref $data eq 'HASH';
    return _privacy_block($data, $shown);
}

# The project layer at HEAD: ({privacy}, undef), ({}, undef) when there is no
# HEAD or no file there, or (undef, $why) for anything else, a git failure
# included.
sub _project_layer {
    my ($root) = @_;
    my $rel = CWF::Versioning::config_shown();
    my $res = CWF::CommittedStore::load($root, $rel, \&_parse_config);
    return ({}, undef) if $res->{state} eq 'none';
    return (undef, "$rel at HEAD cannot be read ($res->{why})") unless $res->{state} eq 'ok';
    return _privacy_block($res->{entries}[0], "$rel at HEAD");
}

# A project config's bytes: ([\%data]) or (undef, $why), the why a plain
# phrase (CWF::CommittedStore's contract).
sub _parse_config {
    my $text = eval { decode_text($_[0], 'the project config') };
    return (undef, 'is not valid utf8') unless defined $text;
    my $data;
    return (undef, 'is not valid json')
        unless eval { $data = JSON::PP->new->allow_nonref->decode($text); 1 };
    return (undef, 'is not a json object') unless ref $data eq 'HASH';
    return ([$data]);
}

# project_privacy($octets, $where) -> (\%privacy, undef) or (undef, $why): a
# project config's privacy block, checked as the settings reader checks it;
# ({}, undef) for no bytes or no block.
sub project_privacy {
    my ($octets, $where) = @_;
    return ({}, undef) unless defined $octets;
    my ($parsed, $why) = _parse_config($octets);
    return (undef, "$where $why") unless $parsed;
    return _privacy_block($parsed->[0], $where);
}

# committed_blob($root, $where, $rel) -> ($octets, undef), (undef, undef) when
# absent there, or (undef, $why) on a git failure. $where is 'index' or 'HEAD';
# an unborn HEAD has nothing. Pinned reads: no replace refs, no grafts.
sub committed_blob {
    my ($root, $where, $rel) = @_;
    if ($where eq 'HEAD') {
        my $res = CWF::CommittedStore::load($root, $rel, sub { [$_[0]] });
        return (undef, undef) if $res->{state} eq 'none';
        return ($res->{entries}[0], undef) if $res->{state} eq 'ok';
        return (undef, display($rel) . " at HEAD cannot be read ($res->{why})");
    }
    croak "committed_blob: where must be index or HEAD" unless $where eq 'index';
    my ($out, $c) = pinned_git($root, 'ls-files', '-s', '-z', '--', $rel);
    return (undef, 'git ls-files failed') if $c;
    my ($sha) = $out =~ /\A100[0-9]{3} ([0-9a-f]{40,64}) 0\t/ or return (undef, undef);
    my ($bytes, $bc) = pinned_git($root, 'cat-file', 'blob', $sha);
    return (undef, 'git cat-file failed') if $bc;
    return ($bytes, undef);
}

# settings($root) -> (\%s, undef) or (undef, $why). %s maps each key to
# { value, layer }: scanner, scanner_path, required, history_scrub.
sub settings {
    my ($root) = @_;
    my ($user, $uwhy) = _user_layer();
    return (undef, $uwhy) unless $user;
    my ($proj, $pwhy) = _project_layer($root);
    return (undef, $pwhy) unless $proj;
    return (undef, CWF::Versioning::config_shown() . ' may not select an external scanner, or '
                 . 'name one; set privacy.scanner there to cwf or none, and choose an external '
                 . 'scanner in ~/.cwf/settings.json')
        if ($proj->{scanner} // '') eq 'external' || exists $proj->{scanner_path};
    my %s;
    for my $k (qw(scanner scanner_path history_scrub)) {
        for my $l ([user => $user], [project => $proj]) {
            $s{$k} = { value => $l->[1]{$k}, layer => $l->[0] } if exists $l->[1]{$k};
        }
    }
    # Never below required: true in either layer is true.
    for my $l ([user => $user], [project => $proj]) {
        $s{required} = { value => 1, layer => $l->[0] } if $l->[1]{required};
    }
    return (\%s, undef);
}

# Run the scanner with its standard error kept: ($out, $code, $detail, $err),
# $err the first of it, through display, for a fault's reason.
sub _run {
    my ($opt, @argv) = @_;
    my ($out, $code, $detail, $err) = capture_cmd({ %$opt, stderr => 'capture' }, @argv);
    # display decodes leniently: a fault's cause is shown whatever its bytes.
    $err = display(($err // '') =~ s/\s+\z//r);
    $err = substr($err, 0, $STDERR_SHOWN) . '...' if length $err > $STDERR_SHOWN;
    return ($out, $code, $detail, $err);
}

sub _fault {
    my ($what, $code, $detail, $err) = @_;
    my $s = $code == -2 && ($detail // '') eq 'timeout' ? "$what timed out" : "$what failed (exit $code)";
    return length $err ? "$s: $err" : $s;
}

# foreign_scanner($root, $install) -> undef, or why the scanner $root selects
# would run unverified: it is cwf-privgrep, run from $root's tree, and $root is
# not $install, the tree verify_running checked (f- round 3, security-2). Called
# before scanner_state, which runs the scanner. With no scanner, or an external
# one (the owner's own program), nothing of $root's tree runs.
sub foreign_scanner {
    my ($root, $install) = @_;
    my ($s) = settings($root);
    return undef unless $s && $s->{scanner} && $s->{scanner}{value} eq 'cwf';
    require Cwd;
    return undef if (Cwd::realpath($root) // '') eq ($install // '');
    return 'this privacy tool belongs to another repository\'s install, so the scanner it would '
         . 'run is unverified; run the one in the repository being checked';
}

# scanner_state($root) -> { state => not-configured|configured|broken, why,
# argv, required }. `configured` has run the scanner's `version`, read a
# contract major this code speaks, and, for cwf-privgrep, loaded its key,
# terms, rules and acceptance record (`rules`), so a configuration that would
# fault every scan reads as broken here, with its cause.
sub scanner_state {
    my ($root) = @_;
    my ($s, $why) = settings($root);
    return { state => 'broken', why => $why } unless $s;
    my $scanner  = $s->{scanner} ? $s->{scanner}{value} : 'none';
    my $required = $s->{required} ? 1 : 0;
    my %base = (required => $required);
    if ($scanner eq 'none') {
        return { %base, state => 'broken', why => 'this project requires a privacy scanner; set '
                                               . 'privacy.scanner' } if $required;
        return { %base, state => 'not-configured' };
    }
    my @argv;
    if ($scanner eq 'cwf') {
        @argv = ("$root/$PRIVGREP_REL", (defined $PRIVGREP_CONFIG ? ('--config', $PRIVGREP_CONFIG) : ()));
    } else {
        return { %base, state => 'broken', why => 'privacy.scanner is external but '
                 . '~/.cwf/settings.json names no privacy.scanner_path' }
            unless $s->{scanner_path} && $s->{scanner_path}{layer} eq 'user';
        @argv = @{ $s->{scanner_path}{value} };
    }
    return { %base, %{ scanner_probe(\@argv, $root, cwf => $scanner eq 'cwf') } };
}

# scanner_probe(\@argv, $root, cwf => 1|0) -> { state => configured|broken, why,
# argv }: runs the scanner's `version` (a contract major this code speaks) and,
# for cwf-privgrep, `rules` (its key, terms and rules load), in $root. Split
# from scanner_state so cwf-history-scrub can probe the install's own,
# verified, scanner against a clone whose settings it does not read.
sub scanner_probe {
    my ($argv, $root, %o) = @_;
    my @argv = @$argv;
    return { state => 'broken', why => 'the privacy scanner ' . display($argv[0])
                                     . ' is not an executable file' }
        unless -f $argv[0] && -x _;
    my %opt = (chdir => $root, timeout => $UNATTENDED_TIMEOUT);
    my ($out, $code, $detail, $err) = _run(\%opt, @argv, 'version');
    return { state => 'broken',
             why => _fault('the privacy scanner\'s version check', $code, $detail, $err) } if $code;
    my ($major) = $out =~ /\A\S+ ([0-9]+)\.[0-9]+\.[0-9]+\n?\z/;
    return { state => 'broken', why => 'the privacy scanner speaks contract version '
             . display($out =~ s/\s+\z//r) . ", not $CONTRACT_MAJOR.x" }
        unless defined $major && $major == $CONTRACT_MAJOR;
    if ($o{cwf}) {
        (undef, $code, $detail, $err) = _run(\%opt, @argv, 'rules');
        return { state => 'broken',
                 why => _fault('the privacy scanner\'s configuration check', $code, $detail, $err) }
            if $code;
    }
    return { state => 'configured', argv => \@argv };
}

# ---- Scanning ------------------------------------------------------------------

my %MODE_ARGS = (
    staged  => sub { ('--json', 'staged') },
    message => sub { ('--json', 'message', $_[0]{file}) },
    files   => sub { ('--json', 'files') },
    places  => sub { ('--json', 'places') },
    tree    => sub { ('--json', 'tree', (defined $_[0]{rev} ? $_[0]{rev} : ())) },
    history => sub { ('--json', 'history', (defined $_[0]{allow_rev}
                                            ? ('--allow-rev', $_[0]{allow_rev}) : ())) },
    redact  => sub { ('redact') },
);

# scan($root, $state, $mode, %o) -> { ran => 1, findings => [...] } (or
# `output` for redact), { ran => 0 } when not configured, or { ran => 0,
# broken => $why }. %o: file (message), paths (files, places), rev (tree), allow_rev
# (history), input (redact), timeout (tree, history: the caller's limit).
# Only unattended calls are time-limited: staged, message and files run where
# the owner or an agent's own timeout sees them, and a hang never reads clean.
sub scan {
    my ($root, $state, $mode, %o) = @_;
    croak "scan: unknown mode '$mode'" unless $MODE_ARGS{$mode};
    return { ran => 0, broken => $state->{why} } if $state->{state} eq 'broken';
    return { ran => 0 } unless $state->{state} eq 'configured';
    my %opt = (chdir => $root);
    $opt{timeout} = $UNATTENDED_TIMEOUT if $mode eq 'redact';
    $opt{timeout} = $o{timeout} if ($mode eq 'tree' || $mode eq 'history') && $o{timeout};
    $opt{stdin} = join '', map { "$_\0" } @{ $o{paths} || [] } if $mode eq 'files' || $mode eq 'places';
    $opt{stdin} = $o{input} if $mode eq 'redact';
    my ($out, $code, $detail, $err) = _run(\%opt, @{ $state->{argv} }, $MODE_ARGS{$mode}->(\%o));
    my $broken = sub { return +{ ran => 0, broken => "the privacy scanner $_[0]" } };
    my $fault  = sub { return +{ ran => 0, broken => _fault('the privacy scanner', $code, $detail, $err) } };
    return $fault->() if $code == -2 && ($detail // '') eq 'timeout';
    if ($mode eq 'redact') {
        return $code == 0 ? { ran => 1, output => $out } : $fault->();
    }
    return { ran => 1, findings => [] } if $code == 0;
    return $fault->() unless $code == 1;
    my @f;
    for my $line (split /^/, $out) {
        my $j = eval { JSON::PP->new->decode(decode_text($line, 'scanner output')) };
        return $broken->('printed a line that is not a JSON object') unless ref $j eq 'HASH';
        return $broken->('printed a finding with no 16-hex id')
            unless defined $j->{id} && !ref $j->{id} && $j->{id} =~ /\A[0-9a-f]{16}\z/;
        # An answer is recorded by these two, so a scope wider than the finding is never taken.
        return $broken->('printed a finding that does not say where it is')
            unless defined $j->{place} && !ref $j->{place} && length $j->{place};
        return $broken->('printed a finding whose own scope is missing or is not for it alone')
            unless exists $j->{once} && !ref $j->{once}
                && (!defined $j->{once} || $j->{once} =~ /\A:message:$HEX16\z/ && !defined $j->{path}
                    || $j->{once} eq ($j->{path} // '') && $j->{once} !~ /[*?]/ && $j->{once} !~ /\A:message/);
        push @f, {
            (map { $_ => (defined $j->{$_} && !ref $j->{$_} ? display($j->{$_}) : undef) }
                 qw(path rule label fix where place once)),
            line => (defined $j->{line} && $j->{line} =~ /\A[0-9]+\z/ ? $j->{line} + 0 : 0),
            id   => $j->{id},
            # A finding without a kind (an external scanner) is for the owner.
            kind => (($j->{kind} // '') eq 'clear' ? 'clear' : 'ambiguous'),
        };
    }
    return $broken->('exited 1 but listed no finding') unless @f;
    return { ran => 1, findings => \@f };
}

# One finding as a line for a person: where, rule, label and id; never a term.
sub finding_line {
    my ($f) = @_;
    return ($f->{where} // $f->{path} // 'commit message') . ":$f->{line}: "
         . ($f->{rule} // 'unknown rule') . (defined $f->{label} ? " ($f->{label})" : '')
         . " [id $f->{id}]" . (defined $f->{fix} ? "; fix: $f->{fix}" : '');
}

# ---- Asking the owner (Task 347) -------------------------------------------------
#
# An ask leaves a note of its findings in the repository's git directory, and an
# answer is given only for a finding in the note, by its id and one of the
# choices below. A session can write that file, so the owner is shown CwF's own
# words for what it holds, every value in it is checked for form, and what the
# scanner can still read is scanned again before anything is recorded
# (cwf-privacy-accept).

our ($ALWAYS, $ONCE, $NO) = ('Always fine', 'Just this once', 'No');
# How many places a question names before it counts the rest.
my $PLACES_SHOWN = 3;

# The note's absolute path, or undef. Each work tree has its own.
sub _note_path {
    my ($root) = @_;
    my ($p, $c) = CWF::Common::capture_git({ chdir => $root, stderr => 'discard' },
        'rev-parse', '--path-format=absolute', '--git-path', 'cwf-privacy-findings');
    chomp $p;
    return $c || !length $p ? undef : $p;
}

# note_findings(\@findings) -> \@noted: scan()'s findings, one for each id:
# { id, rule, kind, places => [{ place, once }] }, places sorted, each once. A
# finding that is clear in any place is clear.
sub note_findings {
    my ($findings) = @_;
    my (%by, @ids);
    for my $f (@$findings) {
        my $n = $by{ $f->{id} } //= do {
            push @ids, $f->{id};
            { id => $f->{id}, rule => $f->{rule}, kind => $f->{kind}, at => {} };
        };
        $n->{kind} = 'clear' if $f->{kind} eq 'clear';
        $n->{at}{ $f->{place} // '' } = $f->{once};
    }
    return [map { my $n = $by{$_};
                  my $at = delete $n->{at};
                  +{ %$n, places => [map { +{ place => $_, once => $at->{$_} } } sort keys %$at] } } @ids];
}

# Whether $once is a scope for $place alone: undef, the message's own hash, or
# the path the place names, bare or as history names it.
sub _once_fits {
    my ($place, $once) = @_;
    return !defined $once || $once eq ":message:$1" if $place =~ /\Amessage ($HEX16)\z/;
    return 1 unless defined $once;
    return 1 if $place =~ /\A(?:commit|tag) [0-9a-f]{40,64} message\z/ && $once =~ /\A:message:$HEX16\z/;
    return 0 if $once =~ /[*?]/ || $once =~ /\A:message/ || "0123456789abcdef\t$once\tx" !~ $ACCEPTANCE_LINE_RE;
    return $place =~ /\A(?:[^:]+:)?\Q$once\E(?: \([0-9a-f]{40,64}\))?\z/ ? 1 : 0;
}

# Why $n is not a noted finding, or undef.
sub _noted_why {
    my ($n) = @_;
    my $only = sub { my ($h, @k) = @_; return ref $h eq 'HASH' && join("\0", sort keys %$h) eq join("\0", sort @k) };
    return 'a finding has a missing or unknown field' unless $only->($n, qw(id kind places rule));
    my $str = sub { return defined $_[0] && !ref $_[0] };
    return 'an id is not 16 hex digits' unless $str->($n->{id}) && $n->{id} =~ /\A$HEX16\z/;
    return "id $n->{id} has no rule name"
        unless $str->($n->{rule}) && $n->{rule} =~ m{\A[A-Za-z0-9_.\-]+/[A-Za-z0-9_.\-]+\z};
    return "id $n->{id} has no kind" unless $str->($n->{kind}) && $n->{kind} =~ /\A(?:clear|ambiguous)\z/;
    return "id $n->{id} has no places" unless ref $n->{places} eq 'ARRAY' && @{ $n->{places} };
    my $last = '';
    for my $p (@{ $n->{places} }) {
        return "a place of id $n->{id} cannot be shown as it is"
            unless $only->($p, qw(once place)) && $str->($p->{place}) && $p->{place} gt $last
                && $p->{place} !~ $CWF::IO::LINE_BREAKING && $p->{place} !~ $CWF::IO::INVISIBLE_OR_UNASSIGNED
                && !ref $p->{once} && _once_fits(@$p{qw(place once)});
        $last = $p->{place};
    }
    return undef;
}

# leave_note($root, \@noted) -> undef, or why there is none. The old note goes
# first, so a failed write cannot leave an earlier ask's findings to be answered.
sub leave_note {
    my ($root, $noted) = @_;
    my $path = _note_path($root) // return 'the repository\'s git directory cannot be found';
    return "the last note cannot be removed ($!)" if !unlink($path) && !$!{ENOENT};
    for my $n (@$noted) { my $why = _noted_why($n); return $why if defined $why }
    my $ok = eval {
        write_json($path, { findings => $noted }, mode => 0600);
        1;
    };
    return $ok ? undef : display($@ =~ s/\s+\z//r);
}

# read_note($root) -> (\@noted, undef) or (undef, $why).
sub read_note {
    my ($root) = @_;
    my $again = '; run the stopped step again, then answer';
    my $path = _note_path($root) // return (undef, 'the repository\'s git directory cannot be found');
    my ($data, $why) = read_json($path);
    return (undef, ($why eq 'absent' ? 'no privacy finding is waiting for an answer'
                                     : "the note of the last privacy findings cannot be read ($why)") . $again)
        unless defined $data;
    return (undef, "the note of the last privacy findings is malformed$again")
        unless ref $data eq 'HASH' && join('', keys %$data) eq 'findings' && ref $data->{findings} eq 'ARRAY'
            && @{ $data->{findings} };
    my %seen;
    for my $n (@{ $data->{findings} }) {
        my $bad = _noted_why($n) // ($seen{ $n->{id} }++ ? "id $n->{id} is there twice" : undef);
        return (undef, "the note of the last privacy findings is malformed ($bad)$again") if defined $bad;
    }
    return ($data->{findings}, undef);
}

# note_wording($noted) -> { fixed => the fixed part of its question, choices =>
# [[label, description], ...] }. The one source of these words: the ask, the
# question, the check after the answer and the terminal's list all use it. The
# last line is a digest of the whole finding, places not shown included.
sub note_wording {
    my ($n) = @_;
    my @places = @{ $n->{places} };
    my @shown  = map { $_->{place} } @places > $PLACES_SHOWN ? @places[0 .. $PLACES_SHOWN - 1] : @places;
    my $where  = join('; ', @shown) . (@places > @shown ? '; and ' . (@places - @shown) . ' more' : '');
    my $unkept = grep { $_->{place} =~ /\Amessage $HEX16\z/ } @places;
    my $always = 'never raised again, in any file or commit message.';
    my $what   = @places > 1                                  ? 'only these ' . @places . ' places.'
               : $places[0]{place} =~ /\Atag \S+ message\z/   ? 'only this tag message.'
               : ($places[0]{once} // '') =~ /\A:message:/    ? 'only this commit message.'
               :                                                'only this file.';
    $what .= ' It is asked again if the message is changed.' if grep { ($_->{once} // '') =~ /\A:message:/ } @places;
    my $once = !grep { !defined $_->{once} } @places;
    my $fixed = "Privacy finding $n->{id}: $n->{rule}\nWhere: $where\n"
        . ($unkept ? "The rule and id are as noted when the commit was refused. CwF cannot check them "
                   . "again, as the message is not kept.\n" : '')
        . "$ALWAYS: $always\n"
        . ($once ? "$ONCE: $what\n"
                 : "$ONCE is not offered: no entry can name " . (@places > 1 ? 'each of these places' : 'this place')
                 . " alone.\n")
        . 'Ask: ' . substr(Digest::SHA::sha256_hex(encode_text(JSON::PP->new->canonical->encode($n))), 0, 16);
    return { fixed => $fixed, choices => [
        [$ALWAYS, ucfirst $always], ($once ? [$ONCE, ucfirst $what] : ()),
        [$NO, 'Nothing is recorded: it is to be fixed.'] ] };
}

# note_entries($noted, $choice, $reason) -> the acceptance lines, as bytes, that
# answer adds; none for No. $reason is characters.
sub note_entries {
    my ($n, $choice, $reason) = @_;
    my %seen;
    my @scopes = $choice eq $ALWAYS ? '**'
               : $choice eq $ONCE   ? grep { !$seen{$_}++ } map { $_->{once} } @{ $n->{places} }
               :                      ();
    return map { encode_text("$n->{id}\t$_\t$reason") } @scopes;
}

# ask_lines($root, \@findings, %o) -> the lines that put the findings needing the
# owner's judgement to them, with the note left for the answer; () when there
# are none. A step stops the same whether or not the note could be written.
# rewrite => 1: the ask is cwf-history-scrub's.
sub ask_lines {
    my ($root, $findings, %o) = @_;
    my $noted = note_findings($findings);
    my @open = grep { $_->{kind} ne 'clear' } @$noted or return ();
    my $why = leave_note($root, $noted);
    return ("The owner cannot answer yet, as the findings could not be noted: $why. "
          . 'Put that right, then run the stopped step again.') if defined $why;
    my @places = map { $_->{place} } map { @{ $_->{places} } } @open;
    my @out;
    if (grep { / message\z|\Amessage $HEX16\z/ } @places) {
        push @out, 'For a message, reword it if you can. The ways, by how far back it is, are in '
                 . '.cwf/docs/skills/checkpoint-commit.md, "The privacy check". The owner may accept it instead.';
        push @out, "$ONCE holds for a message only if the rewrite leaves it as it is. If it changes it, "
                 . "as it does a commit id, the check after the rewrite fails: \"$ALWAYS\" or a reworded message "
                 . 'is the way through.' if $o{rewrite};
    }
    push @out, 'The answers are given in ORIGIN, and .privgrep-allow is committed there before the next run.'
        if $o{rewrite};
    push @out, "$ONCE for a preserved report does not cover the next round's report."
        if grep { preserved_report_parts(s/ \([0-9a-f]+\)\z//r) } @places;
    push @out, 'Put each finding below that is generic to the owner with the question tool, as '
             . '.cwf/docs/skills/security-review.md, "Putting a privacy finding to the owner", says. Without the '
             . 'tool, the owner runs cwf-privacy-accept in their own terminal.';
    return (@out, map { "\n" . note_wording($_)->{fixed} } @open);
}

# ---- Fixing --------------------------------------------------------------------

sub _fix_args {
    my ($who, %o) = @_;
    for my $k (sort keys %o) {
        croak "$who: unknown option '$k'" unless $k =~ /\A(?:locs|state|region)\z/;
    }
    croak "$who: locs and state are required" unless ref $o{locs} && ref $o{state} eq 'HASH';
    return %o;
}

# fix_clear($root, $octets, locs => $locs, state => $state) -> ($octets, undef)
# or (undef, $why): the private locations replaced, then, when a scanner is
# configured, its `redact`. Idempotent. A broken scanner refuses.
sub fix_clear {
    my ($root, $octets, %o) = @_;
    %o = _fix_args('fix_clear', %o);
    my $out = normalise_paths($octets, $o{locs});
    return (undef, $o{state}{why}) if $o{state}{state} eq 'broken';
    return ($out, undef) unless $o{state}{state} eq 'configured';
    my $r = scan($root, $o{state}, 'redact', input => $out);
    return (undef, $r->{broken}) unless $r->{ran};
    return ($r->{output}, undef);
}

# fix_report($root, $octets, locs => $locs, state => $state) -> ($octets, undef)
# or (undef, $why): fix_clear for a review report, with its credentials taken out
# as well (Task 341). Apart from fix_clear because the history rewrite calls
# that, and must not alter a credential-shaped fixture. Idempotent, since the
# preserve step runs it again on a kept report and refuses any change.
#
# Paths are shortened first, as a private key is found by distance; credentials
# go before terms, as a term replaced inside a token would hide the rest of it.
my $MAX_REPORT_PASSES = 8;
sub fix_report {
    my ($root, $octets, %o) = @_;
    %o = _fix_args('fix_report', %o);
    my $out = normalise_paths($octets, $o{locs});
    for my $pass (1 .. $MAX_REPORT_PASSES) {
        my $clean = eval { CWF::Credentials::redact_credentials($out) };
        # Never $@ itself, which could hold part of the report.
        return (undef, 'the credential inspection failed') unless defined $clean;
        return ($out, undef) if $pass > 1 && $clean eq $out;
        ($out, my $why) = fix_clear($root, $clean, %o);
        return (undef, $why) unless defined $out;
    }
    return (undef, 'the report did not settle');
}

# fix_region($root, $octets, bound => $bound, locs => …, state => …) ->
# ($octets, undef) or (undef, $why): fix_clear on a preserved report's Author
# Response region only, found from the round record's body bound, so the bound
# bytes never change.
sub fix_region {
    my ($root, $octets, %o) = @_;
    my $bound = delete $o{bound};
    %o = _fix_args('fix_region', %o);
    my ($from, $to, $why) = author_response_region($octets, $bound);
    return (undef, $why) unless defined $from;
    my ($fixed, $fwhy) = fix_clear($root, substr($octets, $from, $to - $from),
                                   locs => $o{locs}, state => $o{state});
    return (undef, $fwhy) unless defined $fixed;
    return (substr($octets, 0, $from) . $fixed . substr($octets, $to), undef);
}

# fix_file($root, $rel, locs => …, state => …, region => $bound) ->
# ('changed'|'unchanged', undef) or (undef, $why). Only a regular file inside
# the root, reached through real directories (CWF::DirWalk, no symlinked
# component), holding text, and not hash-tracked (a fix would raise the signal
# tampering raises), is rewritten, in place and keeping its mode. `region`
# fixes only a preserved report's Author Response region. Every failure,
# a write fault included, is returned, never thrown.
sub fix_file {
    my ($root, $rel, %o) = @_;
    %o = _fix_args('fix_file', %o);
    return (undef, display($rel) . ' is not a path inside the repository')
        if !length $rel || $rel =~ m{\A/} || grep { $_ eq '..' || $_ eq '.' || $_ eq '' } split m{/}, $rel, -1;
    # No manifest at all (a repository without CwF's own files) tracks nothing;
    # one that is there but unusable refuses.
    if (lstat("$root/.cwf/security/script-hashes.json") || !$!{ENOENT}) {
        require CWF::GitHooks;
        my ($hashes, $hwhy) = CWF::GitHooks::load_template_hashes($root);
        return (undef, "the hash manifest cannot be used ($hwhy)") unless $hashes;
        return (undef, display($rel) . ' is hash-tracked: fix it by hand and update its entry')
            if exists $hashes->{$rel};
    }
    my ($dir, $name) = $rel =~ m{\A(?:(.*)/)?([^/]+)\z};
    my @r;
    my ($walked, $wwhy) = in_dir($root, $dir // '', sub {
        @r = eval { _fix_here($root, $rel, $name, %o) };
        @r = (undef, display($rel) . ' could not be written (' . display($@ =~ s/\s+\z//r) . ')')
            unless @r;
        return 1;
    });
    return (undef, display($rel) . " cannot be reached: $wwhy") unless $walked;
    return @r;
}

# fix_file's body, with the cwd at the file's directory.
sub _fix_here {
    my ($root, $rel, $name, %o) = @_;
    my ($octets, $why) = read_bytes($name);
    return (undef, display($rel) . " cannot be fixed ($why)") unless defined $octets;
    return (undef, display($rel) . ' is not text') if $octets =~ /\0/ || !eval { decode_text($octets); 1 };
    my ($fixed, $fwhy) = exists $o{region}
        ? fix_region($root, $octets, bound => $o{region}, locs => $o{locs}, state => $o{state})
        : fix_clear($root, $octets, locs => $o{locs}, state => $o{state});
    return (undef, display($rel) . ": $fwhy") unless defined $fixed;
    return ('unchanged', undef) if $fixed eq $octets;
    write_bytes($name, $fixed, mode => 'preserve');
    return ('changed', undef);
}

# ---- Preserved reports -----------------------------------------------------------

# The parts of a preserved report's path: {task_rel, family, phase, key, lens,
# round} (round: its round record's path), or undef for any other path.
sub preserved_report_parts {
    my ($rel) = @_;
    my $atom = $CWF::Common::RUN_KEY_ATOM;
    my %p;
    @p{qw(task_rel family phase key lens)} =
        $rel =~ m{\A(.+)/(changeset|plan)-reviews/([a-z-]+)/($atom)/([a-z-]+)\.md\z};
    return undef unless defined $p{lens} && $rel =~ $CWF::Common::REPORT_TAIL_RE;
    ($p{round} = $rel) =~ s{/[a-z-]+\.md\z}{/round};
    return \%p;
}

# The body bound a round record's octets give one preserved report:
# ([$len, $sha12], undef) or (undef, $why). CWF::TaskState's own reader, so the
# record must parse, verify and name this task and phase.
sub _recorded_bound {
    my ($root, $p, $record) = @_;
    require CWF::TaskPath;
    require CWF::TaskState;
    my ($num) = CWF::TaskPath::parse_dirname(File::Basename::basename($p->{task_rel}));
    my $letter = CWF::TaskState::round_phase_letter($p->{family}, $p->{phase});
    my $version = eval { CWF::TaskPath::detect_format("$root/$p->{task_rel}") };
    return (undef, 'the task or phase of the report cannot be determined')
        unless defined $num && defined $letter && defined $version;
    my ($rec, $why) = CWF::TaskState::round_record_parse($record, family => $p->{family},
        num => $num, letter => $letter, key => $p->{key}, version => $version);
    return (undef, "the round record does not verify ($why)") unless $rec;
    my $want = ($rec->{lens_detail}{ $p->{lens} } // {})->{body};
    return (undef, 'the round record gives the report no body bound') unless $want;
    return ($want, undef);
}

# intact_preserved_report($root, $rel, $source, %o) -> (1) or (0, $why).
# True only when the report's blob in $source ('worktree' or 'index') and its
# round record's are each a blob already reachable from HEAD (and %o's refs,
# e.g. the checkpoints branch), the record parses, verifies and names this task
# and phase (CWF::TaskState's own reader), and the report's sealed tail (its
# last octets, by the record's body bound) verifies; a filled Author Response
# before that tail is allowed. Survives a squash and a task-directory rename; a
# new or changed report never qualifies, and an object that merely exists never
# counts. Every git read is pinned (no replace refs, no grafts).
sub intact_preserved_report {
    my ($root, $rel, $source, %o) = @_;
    my $p = preserved_report_parts($rel) or return (0, 'not a preserved report path');
    my $round = $p->{round};
    my %blob;
    if ($source eq 'worktree') {
        for my $p ($rel, $round) {
            return (0, display($p) . ' is not a regular file') unless lstat("$root/$p") && -f _;
        }
        my ($out, $c) = pinned_git($root, 'hash-object', '--no-filters', '--', $rel, $round);
        return (0, 'git hash-object failed') if $c;
        @blob{$rel, $round} = $out =~ /^([0-9a-f]{40,64})$/mg;
    } elsif ($source eq 'index') {
        my ($out, $c) = pinned_git($root, 'ls-files', '-s', '-z', '--', $rel, $round);
        return (0, 'git ls-files failed') if $c;
        for my $r (split /\0/, $out) {
            $blob{$2} = $1 if $r =~ /\A100[0-9]{3} ([0-9a-f]+) 0\t(.+)\z/s;
        }
    } else {
        croak "intact_preserved_report: source must be worktree or index";
    }
    return (0, 'the report or its round record is not in ' . $source)
        unless defined $blob{$rel} && defined $blob{$round};
    my ($top) = $rel =~ m{\A([^/]+)/};
    my %reachable;
    for my $ref ('HEAD', @{ $o{refs} || [] }) {
        my ($out, $c) = pinned_git($root, 'ls-tree', '-r', '-z', $ref, '--', $top // $rel);
        next if $c;
        for my $r (split /\0/, $out) {
            $reachable{$1} = 1 if $r =~ /\A[0-9]+ blob ([0-9a-f]+)\t/;
        }
    }
    return (0, 'the report or its round record is new or changed since it was committed')
        unless $reachable{ $blob{$rel} } && $reachable{ $blob{$round} };
    my ($report, $rc) = pinned_git($root, 'cat-file', 'blob', $blob{$rel});
    my ($record, $dc) = pinned_git($root, 'cat-file', 'blob', $blob{$round});
    return (0, 'git cat-file failed') if $rc || $dc;
    my ($want, $why) = _recorded_bound($root, $p, $record);
    return (0, $why) unless $want;
    # The sealed body is the report's last $want->[0] octets; an Author Response
    # the author filled in sits before it, so the whole-report bound would differ.
    my (undef, undef, $rwhy) = author_response_region($report, $want);
    return (0, "the report's body bound does not verify ($rwhy)") if defined $rwhy;
    return (1);
}

# ---- The privacy step (C2) -------------------------------------------------------

# privacy_step($root, paths => [...]) -> { exit => 0|5|6, lines => [...],
# fixed => [...], notes => [...], ask => [...] }: ask holds the findings for the
# caller to put to the owner (ask_lines). The privacy step a review round runs before
# it captures its end tree (c- C2). $paths are the round window's files,
# repo-relative. A preserved report unchanged since it was committed
# (intact_preserved_report) is never fixed: any finding in it, clear or
# ambiguous, is a line in notes, left for the history rewrite, and neither
# stops the round nor goes to the owner. The other preserved reports are fixed
# only in their Author Response region, found from their round record's body
# bound. In order:
#   - a broken scanner, or locations that cannot be determined: exit 6;
#   - private locations replaced in every text file; when a scanner is
#     configured, each clear finding fixed by its `redact`; then the files are
#     scanned again;
#   - left over: a clear finding no fix could reach (a hash-tracked or binary
#     file, a file name, a preserved report's sealed body: D-O8) stops the
#     round (exit 6); an ambiguous one, or an acceptance line added in the
#     working tree or the index that the owner's ledger does not vouch for, is
#     put to the owner (exit 5).
# Only regular files are read or written; a symlink is never followed. No line
# holds a term.
sub privacy_step {
    my ($root, %o) = @_;
    my (@stop, @ask, @fixed, @note, @open);
    my $done = sub {
        my $exit = @stop ? 6 : @ask ? 5 : 0;
        return { exit => $exit, lines => [@stop, @ask], fixed => \@fixed, notes => \@note, ask => \@open };
    };
    my $state = scanner_state($root);
    if ($state->{state} eq 'broken') {
        push @stop, "the privacy scanner is broken: $state->{why}";
        return $done->();
    }
    my ($locs, $lwhy) = locations($root);
    unless ($locs) {
        push @stop, "the private locations could not be determined ($lwhy)";
        return $done->();
    }
    my @files = sort grep { lstat("$root/$_") && -f _ } @{ $o{paths} || [] };
    # A preserved report unchanged since it was committed is left for the
    # history rewrite and reported, as the commit-time check does (FR1d): a rule
    # change can make text it already holds a clear finding, and its round is
    # long closed. Only a new or changed report stops the round.
    my %intact = map { $_ => 1 }
                 grep { preserved_report_parts($_) && (intact_preserved_report($root, $_, 'worktree'))[0] }
                 @files;
    my %noted;
    my $note = sub {
        my ($rel) = @_;
        push @note, display($rel) . ': a committed preserved report holds private text; '
                  . 'left for the history rewrite' unless $noted{$rel}++;
    };
    my (%bound, %why);
    for my $rel (@files) {
        next if $intact{$rel};
        my $p = preserved_report_parts($rel) or next;
        my ($record) = read_bytes("$root/$p->{round}");
        my ($want, $bwhy) = defined $record ? _recorded_bound($root, $p, $record)
                                            : (undef, 'its round record cannot be read');
        if ($want) { $bound{$rel} = $want } else { $why{$rel} = $bwhy }
    }
    # Locations, in every file, whether or not a scanner is configured.
    my $locations_only = { state => 'not-configured' };
    my $fix = sub {
        my ($rel, $st) = @_;
        my ($r, $fwhy) = fix_file($root, $rel, locs => $locs, state => $st,
                                  (exists $bound{$rel} ? (region => $bound{$rel}) : ()));
        push @fixed, $rel if defined $r && $r eq 'changed' && !grep { $_ eq $rel } @fixed;
        $why{$rel} //= $fwhy unless defined $r;
    };
    for my $rel (@files) {
        next if exists $why{$rel};
        my ($octets) = read_bytes("$root/$rel");
        next unless defined $octets && $octets !~ /\0/ && eval { decode_text($octets); 1 };
        if ($intact{$rel}) {
            $note->($rel) if normalise_paths($octets, $locs) ne $octets;
            next;
        }
        my $body = $octets;
        if (exists $bound{$rel}) {
            my ($from, $to, $rwhy) = author_response_region($octets, $bound{$rel});
            unless (defined $from) {
                # No region to fix: the whole file is checked below.
                $why{$rel} = $rwhy;
                next;
            }
            # Everything outside the region is sealed: a location there is
            # fixed at preservation (C7), and one there now cannot be fixed.
            my $sealed = substr($octets, 0, $from) . substr($octets, $to);
            if (normalise_paths($sealed, $locs) ne $sealed) {
                push @stop, display($rel) . ': a private location in a preserved report\'s '
                          . 'sealed body; the owner discards the round with '
                          . '`! cwf-review-round-discard` and it is redone (D-O8)';
                next;
            }
            $body = substr($octets, $from, $to - $from);
        }
        $fix->($rel, $locations_only) if normalise_paths($body, $locs) ne $body;
    }
    for my $rel (grep { exists $why{$_} } @files) {
        my ($o) = read_bytes("$root/$rel");
        next unless defined $o && normalise_paths($o, $locs) ne $o;
        push @stop, display($rel) . ": a private location could not be fixed ($why{$rel})";
    }
    if ($state->{state} eq 'configured' && @files) {
        my $r = scan($root, $state, 'files', paths => \@files);
        if (!$r->{ran}) { push @stop, $r->{broken}; return $done->() }
        my %clear = map { $_->{path} => 1 } grep { $_->{kind} eq 'clear' && defined $_->{path} }
                                            @{ $r->{findings} };
        $fix->($_, $state) for grep { !exists $why{$_} && !$intact{$_} } sort keys %clear;
        my $again = scan($root, $state, 'files', paths => \@files);
        if (!$again->{ran}) { push @stop, $again->{broken}; return $done->() }
        for my $f (@{ $again->{findings} }) {
            my $line = finding_line($f);
            my $rel = $f->{path};
            if (defined $rel && $intact{$rel}) {
                $note->($rel);
            } elsif ($f->{kind} eq 'clear' && defined $rel && preserved_report_parts($rel)) {
                push @stop, "$line; a preserved report holds it, so the owner discards the round "
                          . "with `! cwf-review-round-discard` and it is redone (D-O8)";
            } elsif ($f->{kind} eq 'clear') {
                push @stop, "$line; it could not be fixed by code"
                          . (defined $rel && $why{$rel} ? " ($why{$rel})" : '');
            } else {
                push @ask, $line;
                push @open, $f;
            }
        }
    }
    # Acceptance lines added in the window, in the working tree or the index.
    my %seen;
    for my $where ('worktree', 'index') {
        my ($octets, $owhy);
        if ($where eq 'index') { ($octets, $owhy) = committed_blob($root, 'index', '.privgrep-allow') }
        else {
            ($octets, $owhy) = read_bytes("$root/.privgrep-allow");
            ($octets, $owhy) = (undef, undef) if !defined $octets && $owhy eq 'absent';
        }
        if (defined $owhy) { push @stop, ".privgrep-allow ($where) cannot be read: $owhy"; next }
        my ($add, $awhy) = acceptance_additions($root, $octets);
        if (!$add) { push @stop, $awhy; next }
        if ($add->{malformed}) { push @stop, ".privgrep-allow ($where): $add->{malformed}"; next }
        for my $l (grep { !$seen{$_}++ } @{ $add->{unvouched} }) {
            push @ask, '.privgrep-allow: the added entry ' . acceptance_shown($l) . unvouched_why($add);
        }
    }
    return $done->();
}

# ---- Discarding a round (D-O8) ---------------------------------------------------
#
# A round whose preserved reports hold a private term cannot be used: CwF never
# rewrites, waives or exempts a preserved report. The privacy check refuses to
# seal it (Task 324), so it is never committed; the owner discards the unsealed
# round and it is redone.

# discard_plan($root, %a) -> (\%plan, undef) or (undef, $why). %a: task_dir,
# task_num, family, phase, key. %plan: dir (the run directory, repo-relative),
# letter, reports ([finding lines]). Refuses a forged key, a symlinked or
# missing run directory, a sealed (committed) round, and a round whose reports
# the scanner finds no private text in.
sub discard_plan {
    my ($root, %a) = @_;
    require CWF::TaskState;
    my $rel = CWF::Common::preserved_rel(family => $a{family}, phase => $a{phase}, key => $a{key});
    return (undef, 'the family, phase or run key is not valid') unless defined $rel;
    my $letter = CWF::TaskState::round_phase_letter($a{family}, $a{phase});
    return (undef, display("$a{family}/$a{phase}") . ' is not a review phase') unless defined $letter;
    my $task_rel = File::Spec->abs2rel($a{task_dir}, $root);
    my %plan = (dir => "$task_rel/$rel", letter => $letter);
    my $abs = "$a{task_dir}/$rel";
    if (!lstat $abs) {
        return (undef, "the run directory $plan{dir} cannot be read ($!)") unless $!{ENOENT};
        return (undef, "there is no round $a{key} in $a{family}/$a{phase}");
    }
    return (undef, "$plan{dir} is not a directory (a symlink is never followed)") unless -d _ && !-l _;
    # Task 324: only an unsealed round is discarded; a sealed one is history.
    # rev-parse tells absent (exit 1) from failure; a failure refuses.
    my (undef, $in_head) = pinned_git($root, 'rev-parse', '--verify', '-q', "HEAD:$plan{dir}");
    return (undef, "round $a{key} is sealed (committed); it stays in history: run a new round")
        if $in_head == 0;
    return (undef, "whether round $a{key} is committed cannot be read (git exit $in_head)")
        unless $in_head == 1;
    my ($reports, $lwhy) = run_report_files($root, $plan{dir});
    return (undef, $lwhy) unless $reports;
    my ($private, $pwhy) = private_findings($root, $reports);
    return (undef, $pwhy) unless $private;
    return (undef, "no private text is found in round $a{key}'s reports; it is kept")
        unless @$private;
    $plan{reports} = $private;
    return (\%plan, undef);
}

# run_report_files($root, $rel_dir) -> (\@rels, undef) or (undef, $why): the
# preserved reports of one run directory, repo-relative and sorted. A report
# name that is not a regular file (a symlink is never followed) refuses, so it
# can never be passed over as clean.
sub run_report_files {
    my ($root, $dir) = @_;
    opendir my $dh, "$root/$dir" or return (undef, display($dir) . " cannot be listed ($!)");
    my @names = sort grep { /\A[a-z-]+\.md\z/ } readdir $dh;
    closedir $dh;
    for my $n (@names) {
        lstat "$root/$dir/$n";
        return (undef, display("$dir/$n") . ' is not a regular file') unless -f _ && !-l _;
    }
    return ([map { "$dir/$_" } @names], undef);
}

# private_findings($root, \@rels) -> (\@lines, undef) or (undef, $why): check
# only, nothing is written. One line per private location or clear scanner
# finding in each repo-relative file, judged whole. A file that cannot be read,
# a broken scanner or an unreadable location set refuses; none reads as clean.
sub private_findings {
    my ($root, $rels) = @_;
    # A private location needs no scanner to be seen.
    my ($locs, $lwhy) = locations($root);
    return (undef, "the private locations could not be determined ($lwhy)") unless $locs;
    my $state = scanner_state($root);
    return (undef, "the privacy scanner is broken: $state->{why}") if $state->{state} eq 'broken';
    my @private;
    for my $rel (@$rels) {
        my ($octets, $rwhy) = read_bytes("$root/$rel");
        return (undef, display($rel) . " cannot be read ($rwhy)") unless defined $octets;
        push @private, display($rel) . ': a private location'
            if normalise_paths($octets, $locs) ne $octets;
    }
    if (@$rels && $state->{state} eq 'configured') {
        my $r = scan($root, $state, 'files', paths => $rels);
        return (undef, $r->{broken}) unless $r->{ran};
        push @private, map { finding_line($_) } grep { $_->{kind} eq 'clear' } @{ $r->{findings} };
    }
    return (\@private, undef);
}

# discard_apply($root, \%plan, %a) -> (1) or (undef, $why): delete its
# keepalive ref, remove the run directory, stage the change. A failure names
# what is left to do by hand. %a as discard_plan.
sub discard_apply {
    my ($root, $plan, %a) = @_;
    require CWF::TaskState;
    require CWF::TaskPath;
    my $phase_rel = CWF::Common::preserved_rel(family => $a{family}, phase => $a{phase});
    my $ref = CWF::TaskPath::cwf_ref($a{task_num}, $a{key});
    my ($oid, $rc) = pinned_git($root, 'rev-parse', '--verify', '--quiet', $ref);
    chomp $oid;
    if (!$rc && length $oid) {
        my (undef, $dc) = CWF::Common::capture_git({ chdir => $root, stderr => 'discard' },
            '-c', 'core.hooksPath=/dev/null', 'update-ref', '--no-deref', '-d', $ref, $oid);
        return (undef, "the keepalive ref $ref cannot be deleted") if $dc;
    }
    my ($ok, $why) = eval { in_dir($a{task_dir}, $phase_rel, sub {
        my ($in, $iwhy) = in_dir('.', $a{key}, sub {
            opendir my $dh, '.' or die "cannot list the run directory ($!)\n";
            my @n = grep { $_ ne '.' && $_ ne '..' } readdir $dh;
            closedir $dh;
            for my $n (@n) {
                lstat $n;
                die "the run directory holds a directory, $n; remove it by hand\n" if -d _ && !-l _;
                unlink $n or die "cannot remove $n ($!)\n";
            }
            return 1;
        });
        die "$iwhy\n" unless $in;
        rmdir $a{key} or die "cannot remove the run directory ($!)\n";
        return 1;
    }) };
    $why = $@ =~ s/\s+\z//r if !$ok && length $@;
    my $stage_rel = File::Spec->abs2rel("$a{task_dir}/$phase_rel", $root);
    # The keepalive ref is gone and the directory may be part-removed, so a re-run
    # may not find the round: name the finish. A path, never a command to paste:
    # the task directory's name is free text.
    return (undef, display(($why // 'the run directory cannot be removed')
                 . "; finish by hand: remove $stage_rel/$a{key} and stage its removal")) unless $ok;
    my (undef, $ac) = CWF::Common::capture_git({ chdir => $root, stderr => 'discard' },
        'add', '-A', '--', $stage_rel);
    return (undef, 'the round is removed, but staging it failed: stage the removal under '
                 . display($stage_rel)) if $ac;
    return (1);
}

# ---- Integrity of what runs ------------------------------------------------------

my $INC_HOOKED;

# The files the scanner loads from its rules directory: *.rules and set.conf,
# at any depth. Anything else there (an editor backup) is not loaded, so not
# checked.
sub _rule_files {
    my ($root, $rel) = @_;
    opendir my $dh, "$root/$rel" or return (undef, display($rel) . " cannot be listed ($!)");
    my @out;
    for my $n (sort grep { $_ ne '.' && $_ ne '..' } readdir $dh) {
        my $p = "$rel/$n";
        lstat "$root/$p";
        if (-d _) {
            my ($sub, $why) = _rule_files($root, $p);
            return (undef, $why) unless $sub;
            push @out, @$sub;
        } elsif ($n =~ /\.rules\z/ || $n eq 'set.conf') {
            push @out, $p;
        }
    }
    closedir $dh;
    return (\@out);
}

# verify_running($root, %o) -> (1) or (0, $why). Hashes, against the recorded
# hashes: the scanner, %o's scripts (repo-relative: the caller's own), every
# rule file the scanner will load, and every loaded module whose file lies under
# .cwf/lib, whatever its namespace (an untracked .cwf/lib/JSON/PP.pm would
# shadow the core module). A file with no recorded hash refuses. Then, once, a
# hook at the front of @INC refuses any module that would load from .cwf/lib
# unverified, so nothing unverified loads later.
#
# LIMIT: code that ran before this call (the caller's own compile phase) is
# trusted as loaded; this check catches what is on disk now and what loads
# later, not a module that has already subverted it.
# %o: modules => [names] to load first (the caller's lazy requires).
sub verify_running {
    my ($root, %o) = @_;
    my ($ok, $why) = _verify_files($root, %o);
    return (0, $why) unless $ok;
    unless ($INC_HOOKED) {
        require Cwd;
        my $lib = Cwd::realpath("$root/.cwf/lib");
        unshift @INC, sub {
            my (undef, $file) = @_;
            return if exists $INC{$file};
            die "refused to load $file: it was not verified before the privacy check\n"
                if defined $lib && -e "$lib/$file";
            return;
        };
        $INC_HOOKED = 1;
    }
    return (1);
}

# The hashing half of verify_running, without the @INC hook (a test calls it).
sub _verify_files {
    my ($root, %o) = @_;
    for my $m (@{ $o{modules} || [] }) {
        (my $file = "$m.pm") =~ s{::}{/}g;
        eval { require $file; 1 } or return (0, "cannot load $m");
    }
    require CWF::GitHooks;
    my ($hashes, $why) = CWF::GitHooks::load_template_hashes($root);
    return (0, $why) unless $hashes;
    my ($rules, $rwhy) = _rule_files($root, $RULES_REL);
    return (0, $rwhy) unless $rules;
    my @check = ($PRIVGREP_REL, @{ $o{scripts} || [] }, @$rules);
    require Cwd;
    my $lib = Cwd::realpath("$root/.cwf/lib");
    return (0, '.cwf/lib cannot be resolved') unless defined $lib;
    for my $m (sort grep { defined $INC{$_} && !ref $INC{$_} } keys %INC) {
        my $real = Cwd::realpath($INC{$m});
        my $under = defined $real && index($real, "$lib/") == 0;
        return (0, "the module $m was not loaded from this install")
            if $m =~ m{\ACWF/} && !$under;
        push @check, '.cwf/lib/' . substr($real, length($lib) + 1) if $under;
    }
    for my $rel (@check) {
        my $refusal = CWF::GitHooks::template_refusal($hashes, $rel, "$root/$rel");
        return (0, display($rel) . " $refusal") if defined $refusal;
    }
    return (1);
}

# ---- The acceptance ledger -----------------------------------------------------
#
# Not the review "launch ledger": this is the owner's own record of the
# acceptance lines they confirmed with cwf-privacy-accept (D-O6).

# Each repository has its own ledger (owner decision, f- round 3: one shared
# ledger let an acceptance made in one repository vouch for the same line in
# another, since a finding's id depends only on the rule, the text and the
# owner's key). It is ~/.cwf/privacy/<slug>/accepted, the slug formed as Claude
# Code forms its ~/.claude/projects directories (CWF::Common::encode_project_dir)
# from the real path of the repository's main checkout, so every linked worktree
# shares it (f- round 4). That encoding is lossy (a/b, a-b and a.b share a slug),
# so the directory also holds `repository`, the real path it was made for; a
# ledger whose `repository` names another path is broken, never shared. A moved
# repository starts with an empty ledger, the safe direction. Messages never
# print the slug or the path: they hold the owner's home path.
my $LEDGER_SHOWN = 'your acceptance ledger for this repository';
my $LEDGER_REPAIR = 'to start it again, move aside the ~/.cwf/privacy directory named after '
                  . 'this repository\'s path, take out of .privgrep-allow the lines the new ledger '
                  . 'lacks (one there hides its finding) and stage it; then `cwf-privacy-accept '
                  . '--baseline` restores the entries for one file, and the others are answered as '
                  . 'their findings are raised';

# _ledger_repo($root) -> $real or undef: the real path of $root's main
# checkout, which every worktree shares (CWF::Common::find_git_root).
sub _ledger_repo {
    my ($root) = @_;
    require Cwd;
    my $main = CWF::Common::find_git_root($root);
    my $real = defined $main ? Cwd::realpath($main) : undef;
    return defined $real && length $real ? $real : undef;
}

# ledger_slug($root) -> $slug, or undef when $root cannot be resolved.
sub ledger_slug {
    my ($root) = @_;
    my $real = _ledger_repo($root);
    return defined $real ? CWF::Common::encode_project_dir($real) : undef;
}

# The ledger's directories, file and binding: ([$privacy_dir, $dir], $file,
# undef, $binding, $real) or (undef, undef, $why).
sub _ledger_paths {
    my ($root) = @_;
    my $home = _home();
    return (undef, undef, 'the home directory could not be read from the user database')
        unless defined $home && $home =~ m{\A/};
    my $real = _ledger_repo($root);
    return (undef, undef, 'the repository\'s real path cannot be resolved') unless defined $real;
    my $dir = "$home/.cwf/privacy/" . CWF::Common::encode_project_dir($real);
    return (["$home/.cwf/privacy", $dir], "$dir/accepted", undef, "$dir/repository", $real);
}

# _ledger_bound($binding, $real) -> (1) when the ledger directory was made for
# $real, (0) when it holds no binding yet, or (undef, $why).
sub _ledger_bound {
    my ($binding, $real) = @_;
    my ($octets, $why) = read_bytes($binding);
    return (0) if !defined $octets && $why eq 'absent';
    return (undef, "the repository record of $LEDGER_SHOWN cannot be read ($why)")
        unless defined $octets;
    return (undef, "the repository record of $LEDGER_SHOWN is not a private file you own (0600)")
        unless owned_and_private($binding, 0);
    return (undef, "$LEDGER_SHOWN was made for another repository whose path encodes to the "
                 . "same name under ~/.cwf/privacy, so nothing in it is trusted here; $LEDGER_REPAIR "
                 . '(if both repositories need acceptances, move one of them to a path that '
                 . 'encodes differently)')
        unless $octets eq "$real\n";
    return (1);
}

# acceptance_ledger_read($root) -> (\%lines, undef) or (undef, $why): the
# repository's ledger, one record line per line. No directory is an empty
# ledger; anything unreadable, malformed or symlinked is broken, never empty.
sub acceptance_ledger_read {
    my ($root) = @_;
    my ($dirs, $file, $pwhy, $binding, $real) = _ledger_paths($root);
    return (undef, $pwhy) unless $dirs;
    for my $d (@$dirs) {
        return ({}, undef) if !lstat($d) && $!{ENOENT};
        return (undef, "a directory of $LEDGER_SHOWN is not a private directory you own (0700)")
            unless owned_and_private($d, 1);
    }
    my ($bound, $bwhy) = _ledger_bound($binding, $real);
    return (undef, $bwhy) unless defined $bound;
    my ($octets, $why) = read_bytes($file);
    return ({}, undef) if !defined $octets && $why eq 'absent';
    return (undef, "$LEDGER_SHOWN records no repository, so nothing in it is trusted; $LEDGER_REPAIR") unless $bound;
    return (undef, "$LEDGER_SHOWN cannot be read ($why)") unless defined $octets;
    return (undef, "$LEDGER_SHOWN is not a private file you own (0600)")
        unless owned_and_private($file, 0);
    my %lines;
    my $n = 0;
    for my $l (split /^/, $octets) {
        $n++;
        return (undef, "$LEDGER_SHOWN: line $n is malformed")
            unless $l =~ s/\n\z// && $l =~ $ACCEPTANCE_LINE_RE;
        $lines{$l} = 1;
    }
    return (\%lines, undef);
}

# The ledger's file, its directories made 0700 when absent and checked:
# ($file) or dies.
sub _ledger_for_write {
    my ($root) = @_;
    my ($dirs, $file, $pwhy, $binding, $real) = _ledger_paths($root);
    die "$pwhy\n" unless $dirs;
    (my $cwf = $dirs->[0]) =~ s{/privacy\z}{};
    for my $d ($cwf, @$dirs) {
        next if lstat($d) && -d _ && !-l _;
        mkdir $d, 0700 or die 'cannot create a directory of ' . "$LEDGER_SHOWN ($!)\n";
    }
    for my $d (@$dirs) {
        die "a directory of $LEDGER_SHOWN is not a private directory you own (0700)\n"
            unless owned_and_private($d, 1);
    }
    my ($bound, $bwhy) = _ledger_bound($binding, $real);
    die "$bwhy\n" unless defined $bound;
    unless ($bound) {
        # A ledger with lines but no binding is refused rather than claimed.
        die "$LEDGER_SHOWN records no repository, so nothing in it is trusted; $LEDGER_REPAIR\n"
            if lstat($file);
        write_bytes($binding, "$real\n", mode => 0600);
    }
    return $file;
}

# revoke_acceptance($root, $id) -> ($removed, undef) or (undef, $why): drop
# every line with id $id from the repository's ledger (cwf-privacy-accept
# --revoke). The line is then no longer vouched for, so a session that adds it
# back to the acceptance record is refused. The record itself is the owner's to
# edit.
sub revoke_acceptance {
    my ($root, $id) = @_;
    return (undef, 'an id is 16 hex digits') unless defined $id && $id =~ /\A[0-9a-f]{16}\z/;
    my ($lines, $why) = acceptance_ledger_read($root);
    return (undef, $why) unless $lines;
    my @keep = sort grep { (split /\t/)[0] ne $id } keys %$lines;
    my $removed = keys(%$lines) - @keep;
    return (0, undef) unless $removed;
    my $ok = eval {
        my $file = _ledger_for_write($root);
        write_bytes($file, join('', map { "$_\n" } @keep), mode => 0600);
        1;
    };
    return $ok ? ($removed, undef) : (undef, display($@ =~ s/\s+\z//r));
}

# acceptance_lines($octets) -> (\@lines, undef) or (undef, $why): the
# acceptance lines of an acceptance record's bytes, line breaks removed. Blank
# (whitespace-only) and `#` comment lines are dropped; any other line not of
# $ACCEPTANCE_LINE_RE refuses. The one reader of the record's grammar;
# CWF::Seal::_added_accepts alone is stricter, and lets no blank or comment line
# past a review.
sub acceptance_lines {
    my ($octets) = @_;
    return ([], undef) unless defined $octets;
    my (@out, $n);
    for my $l (split /^/, $octets) {
        $n++;
        $l =~ s/\r?\n\z//;
        next if $l =~ /\A\s*(?:#|\z)/;
        return (undef, "line $n is not `id<TAB>scope<TAB>reason`") unless $l =~ $ACCEPTANCE_LINE_RE;
        push @out, $l;
    }
    return (\@out, undef);
}

# record_acceptance($root, \@lines) -> (1) or (undef, $why).
# The owner's answer: each line that is not there, byte for byte, is appended to
# the repository's ledger (made 0700/0600 if absent), then to the acceptance
# record at $root, which is staged. No line is moved or removed, so every
# acceptance is an addition, which the review checks pass over. The ledger comes
# first: a write cut short leaves no line in the record that hides a finding or
# holds up a review, and answering again completes it.
sub record_acceptance {
    my ($root, $lines) = @_;
    for my $l (@$lines) {
        return (undef, 'an acceptance line is not `id<TAB>scope<TAB>reason`')
            unless defined $l && $l =~ $ACCEPTANCE_LINE_RE;
    }
    my $ok = eval {
        my (undef, $lwhy) = acceptance_ledger_read($root);
        die "$lwhy\n" if defined $lwhy;
        my $ledger = _ledger_for_write($root);
        my ($new) = _with_lines($ledger, $LEDGER_SHOWN, $lines);
        write_bytes($ledger, $new, mode => 0600) if defined $new;
        my $record = "$root/.privgrep-allow";
        ($new, my $had) = _with_lines($record, 'the acceptance record', $lines);
        write_bytes($record, $new, mode => ($had ? 'preserve' : 0644)) if defined $new;
        my (undef, $c) = CWF::Common::capture_git({ chdir => $root, stderr => 'discard' },
                                                  'add', '--', '.privgrep-allow');
        die "git add of the acceptance record failed\n" if $c;
        1;
    };
    return $ok ? (1) : (undef, display($@ =~ s/\s+\z//r));
}

# ($path's bytes with each distinct line it does not hold added, whether the
# file is there); the bytes are undef when nothing is to be added.
sub _with_lines {
    my ($path, $shown, $lines) = @_;
    my ($old, $why) = read_bytes($path);
    die "$shown cannot be read ($why)\n" unless defined $old || $why eq 'absent';
    my $had = defined $old;
    $old //= '';
    my %have = map { (s/\n\z//r => 1) } split /^/, $old;
    my @add = grep { !$have{$_}++ } @$lines or return (undef, $had);
    $old .= "\n" if length $old && $old !~ /\n\z/;
    return ($old . join('', map { "$_\n" } @add), $had);
}

# acceptance_additions($root, $octets) -> (\%r, undef) or (undef, $why): the
# lines $octets (a copy of the acceptance record: staged, or in the working
# tree) adds to the committed one, split by what the owner's ledger vouches
# for. %r: vouched, unvouched (each [lines]), untrusted (1 when the ledger is
# not trusted, so nothing is vouched for: a session could have written it),
# malformed (why $octets does not parse). Matched as acceptance_vouch says.
# The one rule the commit check and the privacy step share.
sub acceptance_additions {
    my ($root, $octets) = @_;
    my ($was, $wwhy) = committed_blob($root, 'HEAD', '.privgrep-allow');
    return (undef, $wwhy) if defined $wwhy;
    my ($now, $nwhy) = acceptance_lines($octets);
    return ({ malformed => $nwhy, vouched => [], unvouched => [] }) unless $now;
    # A malformed committed record is the scanner's to report; here it only
    # means no line counts as already there.
    my ($had) = acceptance_lines($was);
    my %had = map { $_ => 1 } @{ $had || [] };
    my @added = grep { !$had{$_} } @$now;
    return acceptance_vouch($root, \@added);
}

# acceptance_vouch($root, \@lines, whole => 1) -> (\%r, undef) or (undef, $why):
# @lines split by what $root's ledger vouches for. %r: vouched, unvouched (each
# [lines]), untrusted (1 when the ledger is not trusted, so nothing is
# vouched for). Lines match the ledger on id and scope, so the owner may edit a
# reason; with `whole` the reason must match too, as no reviewer reads the line.
# The one vouching rule: the commit check, the privacy step and
# cwf-history-scrub use it, and CWF::Seal with `whole`.
sub acceptance_vouch {
    my ($root, $lines, %o) = @_;
    my %r = (vouched => [], unvouched => [], untrusted => 0);
    return (\%r) unless @$lines;
    unless (acceptance_ledger_trusted($root)) {
        @r{qw(unvouched untrusted)} = ([@$lines], 1);
        return (\%r);
    }
    my ($ledger, $lwhy) = acceptance_ledger_read($root);
    return (undef, "the acceptance ledger is broken: $lwhy") unless $ledger;
    my $key  = $o{whole} ? sub { $_[0] } : \&_id_and_scope;
    my %held = map { $key->($_) => 1 } keys %$ledger;
    for my $line (@$lines) {
        my $bucket = $held{ $key->($line) } ? 'vouched' : 'unvouched';
        push @{ $r{$bucket} }, $line;
    }
    return (\%r);
}

# An acceptance line's id and scope, the part the ledger matches on.
sub _id_and_scope {
    my ($line) = @_;
    return join "\t", (split /\t/, $line)[0, 1];
}

# unvouched_why(\%r, $save) -> what follows an unvouched entry's name in a
# message: why it is not vouched for, and the way through. $save: what the owner
# does with the record once the line is out ('stages', or 'commits').
sub unvouched_why {
    my ($r, $save) = @_;
    return ' cannot be vouched for, as the acceptance ledger is not trusted here (the sandbox is off, '
         . 'or the file-tool denies are missing): the owner enables the sandbox and runs '
         . 'cwf-claude-settings-merge, then this is run again' if $r->{untrusted};
    return ' is not in the owner\'s acceptance ledger: the owner removes its line from .privgrep-allow and '
         . ($save // 'stages') . ' the file; if its finding is then raised, the owner answers that';
}

# One acceptance line for a person: its id and scope, never its reason.
sub acceptance_shown {
    my ($id, $scope) = split /\t/, $_[0];
    return 'id ' . display($id) . ' for ' . display($scope // '');
}

# acceptance_ledger_trusted($root) -> 1 or 0: the ledger can be believed when
# the file-tool denies are in the project's Claude settings and the sandbox is
# on: enabled in the personal .claude/settings.local.json, which takes
# precedence (any value there but true is untrusted), or, when that sets none,
# in the project's settings. A session could otherwise have written it, so cwf-privacy-check
# refuses every staged acceptance addition outright (owner decision, f- round
# 2: a terminal prompt is no control, since a session can make a terminal of
# its own). The route is to make the ledger trusted: enable the sandbox and run
# cwf-claude-settings-merge.
#
# What it cannot see: managed policy, the user layer and command-line flags.
# A sandbox enabled only there reads as untrusted, the safe direction; one
# disabled only there is not seen.
sub acceptance_ledger_trusted {
    my ($root) = @_;
    my ($ok) = denies_trusted($root, @ACCEPTANCE_LEDGER_DENIES);
    return $ok;
}

# denies_trusted($root, @denies) -> (1) or (0, $kind, $detail): the rule
# acceptance_ledger_trusted states, for any set of file-tool denies (Task 319
# reuses it for the transcript). $kind is one of
#   settings-unreadable  $detail names the file and what is wrong with it
#   sandbox-off          the effective project/local layer does not enable it
#   deny-missing         $detail is the first deny not present
sub denies_trusted {
    my ($root, @denies) = @_;
    my ($s) = read_json("$root/.claude/settings.json");
    return (0, 'settings-unreadable', '.claude/settings.json is unreadable or not an object')
        unless ref $s eq 'HASH';
    my $on = sub { my ($v) = @_; return JSON::PP::is_bool($v) && $v ? 1 : 0 };
    # The effective setting: the local layer's sandbox.enabled when it sets
    # one (it takes precedence, and a sandboxed session cannot write it), else
    # the project's (Task 317 g-, owner decision: an owner who enables the
    # sandbox only in settings.local.json is trusted too).
    my $enabled = ref $s->{sandbox} eq 'HASH' ? $on->($s->{sandbox}{enabled}) : 0;
    my ($local, $lwhy) = read_json("$root/.claude/settings.local.json");
    if (defined $local) {
        return (0, 'settings-unreadable', '.claude/settings.local.json is not an object')
            unless ref $local eq 'HASH';
        if (exists $local->{sandbox}) {
            my $ls = $local->{sandbox};
            return (0, 'settings-unreadable', '.claude/settings.local.json has a sandbox that is not an object')
                unless ref $ls eq 'HASH';
            $enabled = $on->($ls->{enabled}) if exists $ls->{enabled};
        }
    } elsif ($lwhy ne 'absent') {
        return (0, 'settings-unreadable', '.claude/settings.local.json is unreadable or malformed');
    }
    return (0, 'sandbox-off', 'the sandbox is not enabled') unless $enabled;
    my $deny = ref $s->{permissions} eq 'HASH' ? $s->{permissions}{deny} : undef;
    my %have = ref $deny eq 'ARRAY' ? (map { $_ => 1 } grep { defined && !ref } @$deny) : ();
    my ($missing) = grep { !$have{$_} } @denies;
    return (0, 'deny-missing', $missing) if defined $missing;
    return (1);
}

# The locations every fix uses, or (undef, $why): a set that cannot be
# determined refuses, as preservation does.
sub locations {
    my ($root) = @_;
    my ($locs, undef, $detail) = private_locations($root);
    return $locs ? ($locs, undef) : (undef, $detail);
}

1;
