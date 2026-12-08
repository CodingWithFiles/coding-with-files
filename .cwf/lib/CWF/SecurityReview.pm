package CWF::SecurityReview;
#
# CWF::SecurityReview - Shared verdict-classification for the exec-phase review
# subagents (CWF Task 234).
#
# Wraps the deterministic classifier `security-review-classify` behind a single
# in-process entry point, `classify_message($text) -> $token`, so both hook
# consumers — the SubagentStop security re-emit guard and the PostToolUse
# changeset-review interceptor — invoke one copy of the security-critical
# fork/pipe/exec plumbing instead of two hand-maintained duplicates. The message
# is fed on the classifier's stdin via a self-managed pipe (no shell, no
# message-derived path), exactly as the guard hook did inline before extraction.
#
# The classifier is resolved relative to THIS module's own location
# (`__FILE__`), NOT the caller's `$FindBin::Bin`, so the entry point returns the
# same verdict wherever it is called from.
#
# Return contract:
#   - a canonical token ('no findings' | 'findings' | 'error') on a clean run;
#   - `undef` as the FAIL-OPEN SENTINEL when the classifier is unreachable or the
#     pipe/fork machinery fails. `undef` is distinct from the 'error' token: a
#     caller decides whether an unreachable classifier means "allow the stop"
#     (the guard) or "record error" (the interceptor, which is itself the
#     classification authority on its happy path).
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename ();
use CWF::IO qw(capture_cmd read_bytes decode_text display encode_text);
use CWF::Common qw(run_marker_family_for_phase read_run_marker run_ledger_path
                   read_ledger capture_record_admits
                   preserved_report_path review_report_path);
use CWF::ReportPreserve qw(preserved_run_dir preserved_state);

our @EXPORT_OK = qw(classify_message classify_text classify_dir
                    run_attribution ledger_state overwrite_licensed verdict_summary
                    verdict_detail);

# The classifier, resolved from this module's directory: .cwf/lib/CWF/ -> ../../
# is .cwf/, then scripts/command-helpers/security-review-classify. Caller-
# location independent (does not read $FindBin::Bin). Package-scoped and
# overridable so a test can `local`-point it at a missing path to exercise the
# fail-open sentinel (mirrors CWF::Common::$SCRATCH_BASE).
our $CLASSIFIER = File::Basename::dirname(__FILE__)
    . '/../../scripts/command-helpers/security-review-classify';

# Run the deterministic classifier as a subprocess, feeding $msg on its stdin
# (no shell, no message-derived path). Returns the canonical token, or undef if
# the classifier is unreachable, exits non-zero or is killed (the fail-open
# sentinel): an answer from a classifier that failed is not a classification.
sub classify_message {
    my ($msg) = @_;
    $msg = '' unless defined $msg;
    return undef unless -f $CLASSIFIER && -x $CLASSIFIER;
    my $bytes = eval { encode_text($msg, 'review report') };
    return undef unless defined $bytes;
    my ($out, $code) = capture_cmd({ stdin => $bytes }, $CLASSIFIER);
    return undef unless $code == 0;
    my $token = eval { decode_text($out, 'classifier output') };
    return undef unless defined $token;
    $token =~ s/\s+\z//;
    return $token;
}

# =============================================================================
# Discovery-mode classification (CWF Task 274)
#
# Everything below moved here VERBATIM from the `security-review-classify`
# script body. It moved because a second consumer arrived:
# `review-report-preserve` must know each lens's state to decide what to
# preserve, and it must reach that decision the same way the reconcile does.
#
# WHAT MOVED IS THE LOOP, NOT JUST ITS CALLEES. The design named the three leaf
# subs; the per-lens states a caller actually consumes are produced by the
# enumeration around them — the name match, the age demotion, the O_NOFOLLOW
# read, the --expect reconciliation. Moving only the leaves would have left the
# preserve helper to re-implement the enumeration, which is the second
# enumerator this extraction exists to prevent.
#
# `context_state` deliberately did NOT move: it answers a question only the
# reconcile asks (did the changeset carry its disclosure block), and the
# preserve helper takes the over-cap fact from the docs artefact directly.
# =============================================================================

my %VALID = map { $_ => 1 } @CWF::Common::REVIEW_STATES;

# classify_text($input, $last_wins) -> one canonical token. The single parse
# authority (Task 162): both modes call it, so there is one parser and no drift.
# $last_wins is set by file mode only (Task 243) and changes nothing about which
# blocks are VALID — only which of several valid ones is returned.
sub classify_text {
    my ($input, $last_wins) = @_;
    my @valid = _valid_verdicts($input);
    return 'error' unless @valid;
    return $valid[-1]{state} if $last_wins;
    return (@valid == 1) ? $valid[0]{state} : 'error';
}

# verdict_summary($input) -> the `summary:` line of the block whose state file
# mode classifies (the last valid one), whitespace-collapsed, or undef when that
# block has no single summary (Task 302.6). The same walk classify_text makes,
# so a summary is never taken from a block other than the verdict's.
sub verdict_summary {
    my ($input) = @_;
    my @valid = _valid_verdicts($input);
    return @valid ? $valid[-1]{summary} : undef;
}

# verdict_detail($input) -> { state, count, security => [..], cause } for the
# block file mode classifies (Task 305, c- D4), or undef when there is none.
#
# `count` is undef when it is absent (`no findings`) or UNREADABLE; `cause`
# names the second. An unreadable count leaves `state` as it is: it matters only
# at the round limit, where it sends the phase to the owner.
#
# For `state: findings` the count must match the report's own numbered list:
# the top-level `<n>. **...**` lines of its `## Findings` section, exactly 1..n.
# A numbered line elsewhere does not count, so a correct report stays readable.
sub verdict_detail {
    my ($input) = @_;
    my @valid = _valid_verdicts($input);
    return undef unless @valid;
    my $v = $valid[-1];
    my %d = (state => $v->{state}, count => undef, security => [], cause => undef);
    my @c = @{ $v->{counts} };
    my @s = @{ $v->{secs} };
    my $bad = sub { $d{cause} = $_[0]; $d{security} = []; $d{count} = undef; \%d };

    if ($v->{state} ne 'findings') {
        return $bad->("'$v->{state}' carries a findings or security key") if @c || @s;
        return \%d;
    }
    return $bad->('no findings: key') unless @c;
    return $bad->('more than one findings: key') if @c > 1;
    return $bad->('findings: is not a positive number') unless $c[0] =~ /\A[1-9][0-9]{0,3}\z/a;
    my $n = $c[0] + 0;
    return $bad->('more than one security: key') if @s > 1;
    if (@s) {
        my %seen;
        for my $i (split /\s*,\s*/, $s[0], -1) {
            return $bad->('security: holds a non-number') unless $i =~ /\A[1-9][0-9]{0,3}\z/a;
            return $bad->("security: index $i is above the count $n") if $i > $n;
            return $bad->("security: index $i is duplicated") if $seen{$i}++;
            push @{ $d{security} }, $i + 0;
        }
    }
    my ($nums, $why) = _findings_numbers($input);
    return $bad->($why) unless $nums;
    return $bad->("the Findings list is not numbered 1 to $n")
        unless "@$nums" eq join(' ', 1 .. $n);
    $d{count} = $n;
    return \%d;
}

# The numbers of the top-level `<n>. **` lines of the `## Findings` section, or
# (undef, cause). The section runs from that heading to the next heading of
# level 2 or above. Every fenced block is skipped, backtick or tilde: the same
# independent length rule as _valid_verdicts, for the same reason.
sub _findings_numbers {
    my ($input) = @_;
    my ($in, $found, $fch, $flen, @n) = (0, 0, '', 0);
    for my $line (split /\n/, defined $input ? $input : '', -1) {
        if ($flen) {
            $flen = 0 if $line =~ /^\s*(\Q$fch\E{3,})\s*$/ && length($1) >= $flen;
            next;
        }
        if ($line =~ /^\s*((`{3,})|(~{3,}))/) {
            ($fch, $flen) = (defined $2 ? '`' : '~', length $1);
            next;
        }
        if ($line =~ /^(#{1,6})\s+(.*?)\s*#*\s*$/) {
            my ($lvl, $text) = (length $1, $2);
            if ($in && $lvl <= 2) { $in = 0; next }
            if ($lvl == 2 && lc $text eq 'findings') {
                return (undef, 'more than one ## Findings section') if $found++;
                $in = 1;
            }
            next;
        }
        push @n, $1 + 0 if $in && $line =~ /^([0-9]{1,4})\.\s+\*\*/a;
    }
    return (undef, 'no ## Findings section') unless $found;
    return \@n;
}

# The closed cwf-review blocks with exactly one valid state, in order, as
# { state, summary, counts, secs } (summary undef unless the block has exactly
# one; counts/secs the raw `findings:`/`security:` values, verdict_detail's).
sub _valid_verdicts {
    my ($input) = @_;
    $input = '' unless defined $input;

    # Walk lines, extracting closed cwf-review fenced blocks. A block opens with
    # a line of >=3 backticks followed by the `cwf-review` info string, and
    # closes with a line of at least as many backticks (and nothing else). This
    # length rule means a shorter nested fence inside the block does not close it
    # early.
    #
    # DELIBERATELY INDEPENDENT of CWF::MarkdownParser::fence_map, and of the
    # `split /^/` line model with it. This is a verifier at a trust boundary, and
    # a verifier that shares an implementation with the thing it verifies stops
    # being independent evidence. See
    # `.cwf/docs/reference/cwf-markdown-reader.md#the-fence-rule-roster`.
    my @valid_states;
    my @lines = split /\n/, $input, -1;
    my $in_block   = 0;
    my $fence_len  = 0;
    my @block_body;

    for my $line (@lines) {
        if (!$in_block) {
            if ($line =~ /^\s*(`{3,})\s*cwf-review\s*$/i) {
                $in_block  = 1;
                $fence_len = length $1;
                @block_body = ();
            }
            next;
        }

        # In a block: a run of >= $fence_len backticks (only) closes it.
        if ($line =~ /^\s*(`{3,})\s*$/ && length($1) >= $fence_len) {
            # Block closed: extract its single valid state, if any.
            my (@states, @summaries, @counts, @secs);
            for my $bl (@block_body) {
                if ($bl =~ /^\s*state\s*:\s*(.*?)\s*$/i) {
                    my $val = $1;
                    $val =~ s/\s+/ /g;
                    $val =~ s/^\s+|\s+$//g;
                    push @states, lc $val;
                }
                elsif ($bl =~ /^\s*summary\s*:\s*(.*?)\s*$/i) {
                    push @summaries, $1 =~ s/\s+/ /gr;
                }
                elsif ($bl =~ /^\s*findings\s*:\s*(.*?)\s*$/i) {
                    push @counts, $1;
                }
                elsif ($bl =~ /^\s*security\s*:\s*(.*?)\s*$/i) {
                    push @secs, $1;
                }
            }
            # The count keys (Task 305) never decide validity: a block from a
            # reviewer whose cached definition predates them still classifies.
            if (@states == 1 && $VALID{ $states[0] }) {
                push @valid_states, { state => $states[0],
                    summary => (@summaries == 1 && length $summaries[0]) ? $summaries[0] : undef,
                    counts => \@counts, secs => \@secs };
            }
            $in_block = 0;
            next;
        }

        push @block_body, $line;
    }
    # An unterminated block (opened, never closed) contributes nothing.
    return @valid_states;
}

# ---- Run attribution (Task 273) ---------------------------------------------
#
# Answers one question: are the reports in this directory the ones THIS review
# run produced? Before this, the answer was assumed — a report left by the
# previous round, or written under a marker naming a different task, classified
# exactly like a fresh one. Since Task 277 removed the run-boundary sweep, this
# is the ONLY thing that answers it.
#
# Returns ($epoch, $reason) — VALUE FIRST, reason second, the same shape as
# every sub CWF::Common added for this feature:
#   ($epoch, undef, \%info)  attribution is available; $epoch is the run's start
#                    time and a report older than it did not come from this run.
#                    %info is the validated marker (Task 281).
#   (undef, $reason) attribution is NOT available, for a NAMED reason.
#
# The order is not cosmetic. The two orders have opposite scalar-context
# behaviour under the comma operator, which is exactly why run_marker_text needed
# a `wantarray` guard; a reader who has learned the library's convention would
# otherwise read this one backwards.
#
# EVERY unavailable condition keeps its own reason string, because they mean
# different things to whoever reads the log: `unmapped-phase` is a caller using
# a phase no reviewer MAP runs under, `task-mismatch` is a marker from another
# task's round still in the parent, `marker-expired` is an abandoned run,
# `marker-malformed` is corruption or tampering. Collapsing them would leave the
# reader with "something was wrong" and no way to tell a migration from an
# attack.
#
# Attribution being unavailable is NOT a reason to discard the round. Every
# verdict still prints exactly as it would have; the caller simply learns that
# the dating could not be done.
# May an existing report be DESTROYED because it belongs to a previous run?
#
# One caller (the SubagentStop capture hook) and it stays here anyway, for two
# reasons that are about this predicate specifically rather than about reuse:
#
#   1. IT IS REACHABLE. Inside the hook the arm is only exercisable by running a
#      subprocess and making its fstat fail, which nothing portable can do — so
#      the branch that licenses destroying a real reviewer's report had no test
#      that fails when it is inverted. Here it has one.
#   2. IT IS NAMED FOR ITS DIRECTION. `classify_dir` above answers the same
#      question with the OPPOSITE fail-safe (`!@st || $st[9] <= $run_epoch`),
#      because a wrong "stale" there costs a loud `missing:` line while a wrong
#      "stale" here destroys a real report. The two sitting in one file under
#      names that state their directions is what makes a later "tidy-up" that
#      unifies them visibly wrong. Task 277 removed the run-boundary sweep,
#      which promoted both from one guard among several to the only guard.
#
# So: an undeterminable mtime is NOT a licence. Absence of evidence never
# licenses a destructive write.
sub overwrite_licensed {
    my ($mtime, $run_epoch) = @_;
    return 0 unless defined $mtime && defined $run_epoch;
    return $mtime < $run_epoch ? 1 : 0;      # strictly older, never `<=`
}

sub run_attribution {
    my ($dir, $phase) = @_;

    my ($family) = run_marker_family_for_phase($phase);
    return (undef, 'unmapped-phase') unless defined $family;

    # The task this directory belongs to. The marker names a task too, and the
    # two must agree: a marker left by ANOTHER task's round in the shared
    # scratch parent would otherwise date this task's reports against a run that
    # never produced them.
    my $leaf = File::Basename::basename($dir);
    return (undef, 'dir-not-task-scoped')
        unless $leaf =~ /\Atask-([0-9]+(?:\.[0-9]+)*)\z/aa;
    my $task = $1;

    # TTL-EXEMPT (Task 318): the classify runs after its reviewers, and a slow
    # round may put it past the join limit; membership is the ledger's.
    my ($info, $merr) = read_run_marker($family, ttl => 'exempt');
    return (undef, "marker-$merr") unless $info;
    return (undef, 'task-mismatch')  unless $info->{task}  eq $task;
    return (undef, 'phase-mismatch') unless $info->{phase} eq $phase;

    # The validated marker rides along third (Task 281): classify_dir keys the
    # capture record by its run id and derives the preserved run from it, so the
    # round is described by ONE marker read.
    return ($info->{epoch}, undef, $info);
}

# What state is the launch ledger in for this run?
#
# WHY A WHOLE-ROUND CHECK RATHER THAN N PER-REVIEWER ONES. This helper never
# sees an `agent_id` — it reads files, not payloads — so it cannot ask whether a
# particular reviewer was ledgered. What it CAN see is the state that matters
# most: no entry for the current run means the SubagentStart hook did not
# record anything, and without a line saying so that regression is
# indistinguishable from an ordinary quiet round.
#
# TWO REFUSAL TOKENS, NOT ONE, and the distinction is the point. Three different
# causes would otherwise arrive as the same word:
#
#   `ledger-absent`      no ledger file exists. The hook never ran — almost
#                        always because it is not registered in
#                        .claude/settings.json. A DEPLOYMENT state.
#   `ledger-unavailable` the file exists but holds nothing for this run. The
#                        hook ran and produced nothing usable — `agent_id`
#                        correlation lapsing in a newer build, or a drifted
#                        matcher. A CORRELATION state.
#
# Collapsing them is the "a clean start looks identical to success"
# anti-pattern: a reader of a green run could not tell "the control ran and
# found nothing" from "the control was never installed", and those call for
# completely different responses.
#
# Returns 'ok', 'ledger-absent' or 'ledger-unavailable'.
sub ledger_state {
    my ($run_epoch) = @_;
    my ($path, $perr) = run_ledger_path();
    return 'ledger-absent' unless defined $path;
    my ($entries, $rerr) = read_ledger($path);
    return 'ledger-absent' unless $entries;
    for my $id (keys %$entries) {
        return 'ok' if $entries->{$id}{epoch} == $run_epoch;
    }
    return 'ledger-unavailable';
}

# classify_dir($dir, $phase, \@expect, %opt) -> \%result
#
# The discovery enumeration: which reports are in $dir, what each says, and
# which expected reviewer produced nothing this round.
#
# %opt:
#   run       => the round, as CWF::ReportPreserve::preserved_run_dir returns it:
#                `epoch` dates reports, `run` keys the capture record (absent:
#                provenance is not checked), and task_dir/family/phase/key locate
#                the round's preserved copies (absent: scratch only). A caller
#                that already holds the round passes it. ABSENT means "resolve
#                it here" — attribution, then preserved_run_dir from the same
#                marker, creating nothing — and the difference matters:
#
#                run_attribution re-reads the marker at the DEFAULT TTL. The
#                preserve helper reads its marker `ttl => 'exempt'`, because it
#                runs after the reviewers it is preserving and a slow round can
#                legitimately put it past the lifetime. Left to re-derive, the
#                two reads would disagree in exactly that case: the helper would
#                proceed while attribution failed `marker-expired`, no report
#                would be dated, and a surviving PREVIOUS round's report would be
#                preserved as this round's committed evidence — the failure the
#                dating exists to stop, arriving silently through the one door
#                the exemption opens.
#   prog      => program name for the warning prefix, so the moved warnings read
#                identically from either caller.
#
# Returns:
#   { states  => [ [ $who, $state ], ... ],  # sorted by FILENAME, print order
#     missing => [ $who, ... ],              # in @expect order
#     run_epoch => $epoch | undef,
#     attribution => 'ok' | 'ledger-absent' | 'ledger-unavailable'
#                    | 'unavailable (<reason>)' | undef,
#     unreadable_dir => 1 | 0,
#     source    => { $who => 'preserved' },  # the verdict came from the copy
#     copy      => { $who => [$path, $octets] },  # ... read from here, as read;
#                                                 # also a trusted scratch report's
#                                                 # octets as judged (Task 318)
#     untrusted => { $who => 1 } }           # scratch report not in the record
#
# `unreadable_dir` is a state, not an exception: it is the one input where
# nothing at all could be read, so it is the input where silence is most
# dangerous. Every expected reviewer is missing, and attribution is undef
# because none was attempted.
sub classify_dir {
    my ($dir, $phase, $expect, %opt) = @_;
    my @expected = @{ $expect || [] };
    my $prog = defined $opt{prog} ? $opt{prog} : 'security-review-classify';
    my %out = (states => [], missing => [], run_epoch => undef,
               attribution => undef, unreadable_dir => 0);

    # Attribution is resolved ONCE for the round, before any report is read, so
    # every report is dated against the same run. Before the opendir as well
    # (Task 281): it needs only the directory's NAME, and the round it names is
    # what locates the preserved copies when the directory itself is gone.
    my ($run, $attr_reason) = ($opt{run});
    unless ($run) {
        my ($epoch, $info);
        ($epoch, $attr_reason, $info) = run_attribution($dir, $phase);
        $run = $info ? _derive_run($info, $prog) : {};
    }
    my ($run_epoch, $run_id) = @{$run}{qw(epoch run)};

    my @pairs;
    if (opendir(my $dh, $dir)) {
        # One pass: capture reviewer + canonical filename from a single match. NO
        # lstat filter (Task 243, D9): a matching symlink or subdir used to be
        # silently skipped, which then produced a `missing:` line — reporting a
        # planted symlink as "this reviewer never wrote a report". It is the
        # opposite: something IS sitting at the report path, and swapping a
        # report for a symlink is the attack this helper is the last reader
        # before. Every matching name is now classified, and an unreadable one
        # classifies `error`. The `-review-output-` infix excludes the larger
        # `-review-changeset-` diffs; the `\Q$phase\E` suffix scopes to this phase.
        @pairs =
            sort { $a->[1] cmp $b->[1] }
            # \A...\z, not ^...$: `$` also matches before a trailing newline, so
            # a file literally named "...-<phase>.out\n" would classify here while
            # the dating below would never reach it — a report invisible to the
            # classifier AND suppressing this reviewer's `missing:` line. Every
            # reader of these names must agree on exactly which names are reports.
            map  { /\A(.+)-review-output-\Q$phase\E\.out\z/ ? [$1, $_] : () }
            readdir $dh;
        closedir $dh;
        warn "[CWF] WARNING: $prog: no *-review-output-$phase.out files in $dir\n"
            unless @pairs;
    }
    elsif ($!{ENOENT} && defined $run->{task_dir}) {
        # A REAPED LEAF (Task 281): the scratch directory is gone, but the round
        # is known and its preserved copies are in the task tree. They are read
        # below; every lens without one is `missing:`, which is the truth.
        warn "[CWF] WARNING: $prog: $dir does not exist — reading this round's "
           . "preserved copies only\n";
    }
    else {
        warn "[CWF] WARNING: $prog: cannot open dir $dir: $!\n";
        # RECONCILE BEFORE EXITING (Task 239). An unreadable dir is the one input
        # where nothing at all could be read, so it is the input where silence is
        # most dangerous — reporting nothing satisfies neither of the caller's two
        # signals and reproduces exactly the silence --expect exists to remove.
        # Every expected reviewer is unreadable here, so every one of them is
        # missing.
        $out{unreadable_dir} = 1;
        $out{missing} = [@expected];
        return \%out;
    }
    $out{run_epoch} = $run_epoch;

    # THE ROUND'S PRESERVED COPIES (Task 281), looked up for every lens this
    # round names — launched or found in scratch. A lens with a copy but no
    # scratch report (the scratch leaf was reaped) still needs a place in the
    # FILENAME order, so it is given its would-be scratch name.
    my %copy;
    if (defined $run->{task_dir}) {
        my %seen;
        for my $who (grep { !$seen{$_}++ } @expected, map { $_->[0] } @pairs) {
            my $path = preserved_report_path(@{$run}{qw(task_dir family phase key)}, $who);
            next unless defined $path;
            my ($octets, $why, undef, $detail) = read_bytes($path);
            next if !defined $octets && $why eq 'absent';
            $copy{$who} = [$path, $octets, $detail];
        }
        my %scratch = map { $_->[0] => 1 } @pairs;
        @pairs = sort { $a->[1] cmp $b->[1] } @pairs,
            map { [$_, File::Basename::basename(review_report_path($dir, $_, $phase)), 1] }
            grep { !$scratch{$_} } keys %copy;
    }

    my (%found, $record_warned);
    for my $p (@pairs) {
        my ($who, $file, $copy_only) = @$p;

        # THE AUTHORITY RULE, step 1: this round's preserved `findings` copy is
        # the lens's source. It was written from the octets the capture path
        # received, so a later substitution in scratch cannot change the verdict,
        # and a reaped scratch leaf cannot lose it. A copy whose body disagrees
        # with its own State line is `error` — never its own verdict and never a
        # fall-through to scratch — so an in-tree edit can only RAISE a lens.
        if (my $c = $copy{$who}) {
            my $verdict = _copy_verdict(@$c, $prog);
            if (defined $verdict) {
                $found{$who} = 1;
                push @{ $out{states} }, [$who, $verdict];
                if ($verdict eq 'findings') {
                    $out{source}{$who} = 'preserved';
                    $out{copy}{$who}   = [@$c[0, 1]];   # [path, octets]
                }
                next;
            }
            # A declared `error` copy is not an authority: scratch decides.
        }
        if ($copy_only) {
            # No scratch report left to decide, so the copy's own declared
            # `error` stands: the REDUCE recorded it, and it is not an absence.
            $found{$who} = 1;
            push @{ $out{states} }, [$who, 'error'];
            next;
        }
        # read_bytes: O_NOFOLLOW, not `-l` then open — an lstat followed by an
        # open is check-then-use, and a same-uid process can swap the file for a
        # symlink in the gap. The kernel refuses the symlink atomically instead
        # (ELOOP), and the refusal lands in the same branch as any other read
        # failure — `error`. A symlinked report is NEVER followed, never read,
        # and never reported as `no findings`; nor is a FIFO waited on.
        #
        # The dating below uses the stat of the descriptor that was read, never
        # a second path lookup.
        my ($raw, undef, $rst, $rdetail) = read_bytes("$dir/$file");
        if (defined $raw) {
            # A report older than the run that is supposed to have produced it
            # did not come from this run — the marker rotated under it, or it is
            # a previous round's. Leaving it out of %found gives it a `missing:`
            # line, which the caller already records as `capture-absent`: this
            # reviewer produced nothing THIS round, which is the truth.
            # Classifying it instead would report a previous round's verdict as
            # though it were current, and that is the failure this dating exists
            # to stop.
            #
            # STALE unless strictly newer than the run. Task 277 removed the
            # run-boundary sweep, so this comparison is now the ONLY thing
            # keeping a previous round's verdict out of the current round's
            # record — it must fail closed. The two directions are not symmetric
            # HERE: a wrongly-skipped report is a loud `missing:` line, a
            # wrongly-accepted one is a silent false verdict. `<=`, not `<`, and
            # deliberately NOT the strict `<` the capture hook's monotonic gate
            # uses, where a wrong "stale" licenses a destructive overwrite
            # instead. Same asymmetry, opposite sides.
            #
            # Only when attribution is available. With no run epoch there is
            # nothing to compare against, and every report is classified exactly
            # as before.
            if (defined $run_epoch && $rst->[9] <= $run_epoch) {
                warn "[CWF] WARNING: $prog: $file predates this review run — not counted\n";
                next;                            # BEFORE %found: it must still be `missing:`
            }
            $found{$who} = 1;                    # AFTER the stale next, never before

            # THE AUTHORITY RULE, steps 2-3 (Task 281): AFTER the dating, so a
            # previous round's leftover is `missing:` and never a false tamper
            # warning. Only a record that was READ and lacks the digest makes a
            # report untrusted; an unreadable record is provenance unknown, and
            # the report is classified as before, with one warning for the round.
            if (defined $run_id) {
                my ($admitted, $why) = capture_record_admits($run_id, $phase, $who, $raw);
                if (defined $admitted && !$admitted) {
                    warn "[CWF] WARNING: $prog: $file is not in this run's capture "
                       . "record — untrusted, recorded as error\n";
                    push @{ $out{states} }, [$who, 'error'];
                    $out{untrusted}{$who} = 1;
                    next;
                }
                if (!defined $admitted && !$record_warned++) {
                    warn "[CWF] WARNING: $prog: the capture record is unavailable "
                       . "($why) — report provenance is not checked this round\n";
                }
            }
            # STRICT (Task 303.1, D5): a report that does not decode has no
            # verdict to read, so it is `error`, never a substituted guess.
            my $text = eval { decode_text($raw, "$dir/$file") };
            push @{ $out{states} }, [$who, defined $text ? classify_text($text, 1) : 'error'];
            # The octets judged, so a caller's summary comes from what was
            # classified THIS round and never from a re-read (Task 318, FR6).
            $out{copy}{$who} = ["$dir/$file", $raw];
        } else {
            # Found, not missing (Task 243 D9): something IS sitting at the
            # report path. A planted symlink must never surface as "this
            # reviewer never wrote a report" — it is a read failure.
            $found{$who} = 1;
            warn "[CWF] WARNING: $prog: cannot read $dir/$file: "
               . "$rdetail\n";
            push @{ $out{states} }, [$who, 'error'];
        }
    }

    # RECONCILIATION (Task 239). Every expected reviewer with no report gets an
    # explicit `missing:` entry. This is the whole point of --expect: an absent
    # report is a positive statement, not an absence the caller has to notice.
    # The caller records each as `capture-absent` — never as `no findings`,
    # which is what silence used to be read as.
    for my $who (@expected) {
        next if $found{$who};
        push @{ $out{missing} }, $who;
    }

    # A caller that supplied its own round did its own dating, so there is no
    # attribution to report and none is invented.
    unless ($opt{run}) {
        $out{attribution} = defined $attr_reason ? "unavailable ($attr_reason)"
                                                 : ledger_state($run_epoch);
    }
    return \%out;
}

# The round for a validated marker: preserved_run_dir, creating nothing. Its
# epoch and run id come from the marker whatever happens, so a failure to derive
# the preserved run costs the copies and never the dating or the provenance
# check. Two failures are ordinary — `no-rev` (a pre-Task-274 marker) and
# `task-unresolved` (no task tree) — and are silent, as at hand-back. Every other
# cause is announced: `allocation-failed` includes a task directory that resolves
# outside the repository, which is a tamper signal, not a state.
sub _derive_run {
    my ($info, $prog) = @_;
    my ($run, $cause, $detail) = eval {
        preserved_run_dir(scalar run_marker_family_for_phase($info->{phase}),
                          marker => $info, create => 0, prog => $prog);
    };
    ($cause, $detail) = ('internal-error', $@) unless $run || defined $cause;
    if (!$run && $cause ne 'no-rev' && $cause ne 'task-unresolved') {
        $detail = defined $detail ? $detail : '';
        chomp $detail;
        warn "[CWF] WARNING: $prog: this round's preserved copies are not read "
           . "($cause: $detail)\n";
    }
    return $run || { epoch => $info->{epoch}, run => $info->{run} };
}

# The verdict a preserved copy supplies (authority step 1): 'findings', 'error',
# or undef for a copy that declares `State: error` — that one is the REDUCE's
# record of a verdict-less capture, not an authority, and scratch decides.
#
# $octets/$detail are read_bytes's (O_NOFOLLOW, O_NONBLOCK, regular file), so a
# symlink or FIFO planted in the task tree is `error`, never followed and never
# waited on — and so is a copy in a run directory that cannot be searched.
sub _copy_verdict {
    my ($path, $octets, $detail, $prog) = @_;
    unless (defined $octets) {
        warn "[CWF] WARNING: $prog: cannot read the preserved copy $path ("
           . (defined $detail ? $detail : 'unreadable') . ") — recorded as error\n";
        return 'error';
    }
    my $declared = preserved_state($octets);
    unless (defined $declared) {
        warn "[CWF] WARNING: $prog: the preserved copy $path has no recognisable State "
           . "line — recorded as error, not read from scratch\n";
        return 'error';
    }
    return undef if $declared eq 'error';
    my $text = eval { decode_text($octets, $path) };
    unless (defined $text) {
        warn "[CWF] WARNING: $prog: the preserved copy @{[display($path)]} is not valid UTF-8 — recorded as error\n";
        return 'error';
    }
    return 'findings' if classify_text($text, 1) eq 'findings';
    warn "[CWF] WARNING: $prog: the preserved copy $path declares State: findings but "
       . "does not classify findings — possible tampering, recorded as error\n";
    return 'error';
}

1;

=encoding utf8

=head1 NAME

CWF::SecurityReview - Shared verdict classification for exec-phase review hooks

=head1 SYNOPSIS

    use CWF::SecurityReview qw(classify_message);

    my $token = classify_message($subagent_output);
    if (!defined $token) {
        # classifier unreachable — fail-open sentinel
    } elsif ($token eq 'error') {
        # no valid verdict block, or more than one
    } else {
        # 'no findings' or 'findings'
    }

=head1 DESCRIPTION

Single in-process wrapper over the C<security-review-classify> helper, shared by
the SubagentStop security re-emit guard and the PostToolUse changeset-review
interceptor so the security-critical fork/pipe/exec plumbing lives in one place.

=head2 classify_message($text)

Feeds C<$text> to the classifier on its stdin (self-managed pipe, no shell) and
returns the single canonical verdict token, or C<undef> when the classifier is
unreachable or the fork/pipe machinery fails.

The C<undef> return is the B<fail-open sentinel> and is deliberately distinct
from the C<'error'> token: C<'error'> is an affirmative "no valid verdict block"
result from a cleanly-run classifier, whereas C<undef> means the classifier
could not be run at all. Callers treat the two differently.

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::Common>, the C<security-review-classify> helper.

=cut
