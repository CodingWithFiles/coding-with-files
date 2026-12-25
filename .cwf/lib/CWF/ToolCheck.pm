package CWF::ToolCheck;
#
# CWF::ToolCheck — pure policy for the Bash tool-check framework (Task 201).
#
# Holds the security-load-bearing, unit-testable policy with NO I/O and NO git:
#   load_layer($decoded, $provenance)   -> normalised, provenance-tagged rules
#                                          (a checked-in `perl` rule is dropped
#                                           HERE, before its string is ever
#                                           passed to a compile)
#   merge_rules(\@layers)               -> one ordered list (override/disable)
#   compile_perl($code)                 -> coderef | undef (guarded eval)
#   rule_matches($rule,$cmd,$cref,$ctx) -> bool (data-only PCRE; never re 'eval')
#   decide_repeat($matched,$last,$cur)  -> 'allow' | 'deny' | 'bypass'
#
# The thin hook (.cwf/scripts/hooks/pretooluse-bash-tool-check) does the impure
# work — read stdin, locate + read the three layer files, compile and match in a
# child it can kill, read/write repeat-state, emit the decision — and
# delegates every judgement here. Fail-open is the hook's job; this lib simply
# never dies on bad input (it returns empty / false / undef instead).
#
# SECURITY — two load-bearing invariants live in this file:
#   1. This module NEVER does `use re 'eval'`. Config-supplied regexes are
#      therefore data-only: an embedded (?{...})/(??{...}) code block dies at
#      match time, is caught, and yields no-match. That is what lets the
#      checked-in (clone-travelling) layer carry `regex` rules safely.
#   2. A `perl` rule executes arbitrary code — at COMPILE time too, via a
#      BEGIN{} block inside the string. So `perl` rules are honoured ONLY from
#      the two author-trusted layers that never travel via `git clone`
#      (user-global, project-local). load_layer drops a checked-in `perl` rule
#      BEFORE its string is ever passed to compile_perl, keyed on the caller-
#      supplied provenance (never read from rule content).
#
# POSIX-only project; core Perl modules only.
#
use strict;
use warnings;
use utf8;
use Carp ();
use Exporter 'import';
use JSON::PP ();   # is_bool — an `active` value counts only if it is a JSON boolean

our @EXPORT_OK = qw(load_layer merge_rules compile_perl rule_matches decide_repeat
                    resolve_active trusted_layers merge_seed
                    fold_verdicts normalise_verdict plugin_share valid_plugin_id
                    is_unusable unusable_text
                    resolve_activation cap_text TRUNC_MARK activation_rank
                    verdict_abstain verdict_deny verdict_incomplete
                    KIND_MATCHER_RAISED KIND_BUDGET_EXHAUSTED
                    PLUGIN_FLOOR PLUGIN_MAX REASON_MAX_CHARS REASONS_MAX_CHARS);

# Commands longer than this are never matched (defence-in-depth: bounds the
# backtracking input, and refuses the truncate-to-evade vector). An over-cap
# command is NOT truncated-then-matched — it fails open (no match).
use constant MAX_CMD_BYTES => 64 * 1024;

# load_layer($decoded, $provenance) -> arrayref of normalised rule entries in
# document order. $decoded is the parsed JSON (a hashref) or undef. $provenance
# is 'user-global' | 'checked-in' | 'project-local', supplied by the CALLER from
# the path it read — NEVER taken from rule content, so a rule cannot self-assert
# a more-trusted origin. A checked-in `perl` rule is dropped here, before any
# compile. Malformed entries are skipped (fail-open), never fatal.
#
# Each kept entry is one of:
#   { id, provenance, disabled => 1 }                  (an enabled:false directive)
#   { id, provenance, guidance, regex => <pattern> }   (an active PCRE rule)
#   { id, provenance, guidance, perl  => <sub-string> } (an active perl rule)
sub load_layer {
    my ($decoded, $provenance) = @_;
    return [] unless ref $decoded eq 'HASH' && ref $decoded->{rules} eq 'ARRAY';

    my @out;
    for my $r (@{ $decoded->{rules} }) {
        next unless ref $r eq 'HASH';
        my $id = $r->{id};
        next unless defined $id && !ref $id && length $id;

        # Disable directive: `enabled` present and false. Needs no matcher kind
        # or guidance — it only removes a lower-precedence id at merge time.
        if (exists $r->{enabled} && !$r->{enabled}) {
            push @out, { id => $id, provenance => $provenance, disabled => 1 };
            next;
        }

        my $has_regex = (defined $r->{regex} && !ref $r->{regex}) ? 1 : 0;
        my $has_perl  = (defined $r->{perl}  && !ref $r->{perl})  ? 1 : 0;
        next if $has_regex == $has_perl;            # need EXACTLY one matcher kind

        my $guidance = $r->{guidance};
        next unless defined $guidance && !ref $guidance && length $guidance;

        # Provenance-keyed perl drop — BEFORE any compile (the BEGIN{} hazard).
        next if $has_perl && $provenance eq 'checked-in';

        my %rule = (id => $id, provenance => $provenance, guidance => $guidance);
        if ($has_regex) { $rule{regex} = $r->{regex} }
        else            { $rule{perl}  = $r->{perl}  }
        push @out, \%rule;
    }
    return \@out;
}

# merge_rules(\@layers) -> single ordered arrayref of ACTIVE rules. @layers are
# load_layer outputs in precedence order (low -> high: user-global, checked-in,
# project-local). Over the flattened stream, in order:
#   - a new id is appended (keeps its first-seen evaluation position);
#   - a repeated id REPLACES the existing entry's fields in place (position kept;
#     BashRules::load then puts the rules of trusted layers first);
#   - a disable directive removes the id;
#   - a disable/override of an id present in no layer is a silent no-op.
# A duplicate id WITHIN one layer therefore resolves last-in-document-order,
# consistent with the cross-layer "later wins" rule.
sub merge_rules {
    my ($layers) = @_;
    my (@order, %by_id, %seen);
    for my $layer (@{ $layers || [] }) {
        next unless ref $layer eq 'ARRAY';
        for my $r (@$layer) {
            next unless ref $r eq 'HASH';
            my $id = $r->{id};
            next unless defined $id && length $id;
            if ($r->{disabled}) { delete $by_id{$id}; next; }
            $by_id{$id} = $r;
            push @order, $id unless $seen{$id}++;     # first-seen position only
        }
    }
    return [ grep { defined } map { $by_id{$_} } @order ];
}

# compile_perl($code) -> coderef or undef. Compiles a `sub {...}` string under a
# guarded eval; returns undef on any failure (the caller drops the rule and
# fails open). NOTE: compiling arbitrary Perl runs BEGIN{} blocks AT THIS POINT,
# so the caller (hook) MUST make this call in a child it can kill, and only
# ever passes strings from author-trusted layers (load_layer has already dropped
# checked-in `perl`).
sub compile_perl {
    my ($code) = @_;
    return undef unless defined $code && !ref $code && length $code;
    my $cref = eval $code;                ## no critic — trusted-layer rule body
    return (ref $cref eq 'CODE') ? $cref : undef;
}

# rule_matches($rule, $cmd, $coderef, $ctx) -> bool.
#   - $cmd longer than MAX_CMD_BYTES -> no-match (fail open, never truncated).
#   - regex branch: data-only `$cmd =~ /$pat/` with NO `use re 'eval'` in scope,
#     wrapped in eval, so an invalid pattern or an embedded (?{...}) dies ->
#     caught -> no-match.
#   - perl branch: invokes the PRE-COMPILED $coderef as $coderef->($cmd, $ctx);
#     an undef coderef (compile failed / rule dropped) -> no-match (fail open).
# Never dies.
sub rule_matches {
    my ($rule, $cmd, $coderef, $ctx) = @_;
    return 0 unless defined $cmd;
    return 0 if length($cmd) > MAX_CMD_BYTES;
    $ctx ||= {};

    if (defined $rule->{regex}) {
        my $pat = $rule->{regex};
        my $hit = eval { ($cmd =~ /$pat/) ? 1 : 0 };
        return defined $hit ? $hit : 0;
    }
    if (defined $rule->{perl}) {
        return 0 unless ref $coderef eq 'CODE';
        my $hit = eval { $coderef->($cmd, $ctx) ? 1 : 0 };
        return defined $hit ? $hit : 0;
    }
    return 0;
}

# decide_repeat($matched, $last_denied_hash, $cur_hash) -> action string:
#   no match                                  -> 'allow'   (hook clears state)
#   match & last_denied == cur (a repeat)     -> 'bypass'  (hook allows + clears)
#   match & otherwise                         -> 'deny'    (hook sets state = cur)
sub decide_repeat {
    my ($matched, $last, $cur) = @_;
    return 'allow' unless $matched;
    return 'bypass' if defined $last && defined $cur && $last eq $cur;
    return 'deny';
}

# trusted_layers(\@decoded_low_to_high) -> \@trusted_decoded_high_to_low. Selects
# the kill-switch trust boundary in ONE place (single-sourced; both the hook hot
# path and the seed helper's state echo call this, so the boundary cannot drift).
# @decoded_low_to_high entries are { provenance, decoded } in the layer_paths
# order [user-global, checked-in, project-local]. Returns the two author-trusted,
# non-clone layers' decoded objects HIGH -> LOW [project-local, user-global] — the
# exact shape resolve_active expects. The checked-in layer is EXCLUDED: a
# clone-travelling `active:false` must never silence a downstream user's own rules
# (mirrors the checked-in `perl` drop). An absent/error layer (decoded undef) is
# dropped, so resolve_active only sees layers that actually parsed.
sub trusted_layers {
    my ($decoded) = @_;
    my %by_prov = map { $_->{provenance} => $_->{decoded} } @{ $decoded || [] };
    return [ grep { defined } @by_prov{ 'project-local', 'user-global' } ];
}

# resolve_active(\@trusted_decoded_high_to_low) -> 1 | 0. The global kill-switch.
# @trusted_decoded_high_to_low are the decoded layer HASHes the caller trusts for
# the flag, HIGHEST precedence first — i.e. ONLY [project-local, user-global]; the
# hook excludes the checked-in layer here (a clone-travelling `active:false` must
# not silence a downstream user's own rules, mirroring the checked-in `perl` drop).
# The first layer whose top-level `active` is a JSON BOOLEAN decides. Any other
# type ("false" string, 0, null, array) or an undef/error layer is skipped — so a
# hand-typed (Perl-truthy) `"active":"false"` can never leave the switch stuck on.
# Default 1 when none define it: this is a kill-switch, not an enable gate, so a
# settings file that predates the key (rules, no `active`) stays active.
sub resolve_active {
    my ($layers) = @_;
    for my $decoded (@{ $layers || [] }) {
        next unless ref $decoded eq 'HASH' && exists $decoded->{active};
        my $v = $decoded->{active};
        next unless JSON::PP::is_bool($v);        # only a JSON boolean counts
        return $v ? 1 : 0;
    }
    return 1;
}

# merge_seed(\@existing_rules, \@starter_rules) -> (\@merged, $added, $skipped).
# Append each starter rule whose `id` is absent from @existing; NEVER overwrite an
# id already present (a user edit to a seeded rule survives re-seeding). Returns the
# merged list plus the added/skipped counts (for the echo and the AC6 no-clobber
# check). Rules-only — the caller preserves any other top-level settings keys.
sub merge_seed {
    my ($existing, $starter) = @_;
    my @merged = grep { ref $_ eq 'HASH' } @{ $existing || [] };
    my %have;
    for my $r (@merged) {
        my $id = $r->{id};
        $have{$id} = 1 if defined $id && !ref $id && length $id;
    }
    my ($added, $skipped) = (0, 0);
    for my $r (@{ $starter || [] }) {
        next unless ref $r eq 'HASH';
        my $id = $r->{id};
        next unless defined $id && !ref $id && length $id;   # skip malformed starter
        if ($have{$id}) { $skipped++; next; }
        push @merged, $r;
        $have{$id} = 1;
        $added++;
    }
    return (\@merged, $added, $skipped);
}

# ===========================================================================
# Plugin composition (Task 241)
# ===========================================================================
#
# One PreToolUse hook composes several independent plugins whose match and
# failure dispositions differ. Everything below is pure: no I/O, no git, no
# clock. The hook owns the time limit, the layer reads and the state writes.
#
# THE ALGEBRA (DD2). A plugin never emits "allow". It emits exactly one of
# `abstain`, `deny(reason)` or `incomplete(kind)`. The two match dispositions
# are the two ways of producing those:
#
#   deny-on-match   matched -> deny(guidance)   not matched -> abstain
#   allow-on-match  matched -> abstain          not matched -> deny(token)
#
# Composition is a fold with `abstain` as identity and `deny` as absorbing, so
# order-independence is STRUCTURAL rather than tested-for. `incomplete` never
# reaches the fold — normalise_verdict resolves it first, so fold_verdicts is
# strictly two-valued.

use constant KIND_MATCHER_RAISED   => 'matcher-raised';
use constant KIND_BUDGET_EXHAUSTED => 'budget-exhausted';

# Per-plugin wall-clock floor (seconds). A pure total/N share COUPLES plugins:
# enabling an unrelated plugin shrinks every other plugin's share, and for a
# fail-closed plugin `budget-exhausted` -> deny, so turning on plugin B could
# make plugin A deny every call. The floor decouples them — real matching takes
# microseconds, so a plugin's share never falls below a value at which it
# completes comfortably.
use constant PLUGIN_FLOOR => 0.5;

# Ceiling on simultaneously-applicable plugins. The invariant
# PLUGIN_MAX * PLUGIN_FLOOR <= 4s keeps the pathological worst case inside the
# registration `timeout => 5` SIGKILL; t/tool-check-compose.t asserts it, so a
# later edit to either constant cannot silently erode the margin.
use constant PLUGIN_MAX => 8;

# Reason bounds. Without them a rule set with long guidance becomes a per-deny
# context-burn vector. Both are CHARACTER counts, not bytes: truncating encoded
# bytes would split a multi-byte sequence.
use constant REASON_MAX_CHARS  => 2048;
use constant REASONS_MAX_CHARS => 8192;
use constant TRUNC_MARK        => '…[truncated]';

# valid_plugin_id($id) -> bool. Ids match [a-z][a-z0-9-]* — NO dots. The
# constraint is load-bearing, not cosmetic: session_state_file's sid pattern
# permits dots, so without it sid `a.b` + plugin `c` and sid `a` + plugin `b.c`
# would name the same repeat-state file. \A…\z (not ^…$) also rejects a
# trailing newline.
sub valid_plugin_id {
    my ($id) = @_;
    return 0 unless defined $id && !ref $id;
    return $id =~ /\A[a-z][a-z0-9-]*\z/a ? 1 : 0;
}

# is_unusable($state) — a layer file that is there and that nothing may be taken
# from. The states are those of CWF::ToolCheck::Layer::read_layer.
my %FAULT = (
    exposed     => 'another account owns the file or can write to it, so its text may not be yours. '
                 . 'To repair it, copy the file to a new private one, read the copy, and move the copy into '
                 . 'place; do not mend the file where it is.',
    oversize    => 'the file is over the size limit for a layer. Make it shorter.',
    unreadable  => 'the file cannot be read. It has to be an ordinary file, not a link or a folder, '
                 . 'that your account can read.',
    unparseable => 'the file is not a JSON object. Correct its text.',
);

sub is_unusable {
    my ($state) = @_;
    return defined $state && exists $FAULT{$state} ? 1 : 0;
}

# unusable_text($provenance, $state) — what is wrong with the layer and how to
# repair it, for the user. A bounded subagent reads this text too, so it never says
# how to lift the bound, and holds nothing that came from the file.
sub unusable_text {
    my ($provenance, $state) = @_;
    # Not for the checked-in layer, which holds nothing that is trusted.
    my $who = $provenance eq 'checked-in' ? '' : ' Only the user should repair it, not an agent.';
    return "The $provenance layer is not used ($state): $FAULT{$state}$who";
}

# resolve_activation(\@layers, \%opts) -> ('off' | 'observe' | 'enforce', $by)
#
# $by is the provenance of the layer that decided, or 'default'.
#
# @layers are { provenance, decoded, state } in any order; only the top-level
# `activation` string is read, and only when it is one of the three states. The
# vocabulary is the write-guard's existing enum (FR9) — no new words are minted.
#
# %opts: { default => 'off' | 'enforce', fail_closed => bool }. The CALLER supplies the default from
# the plugin's own constants: `off` for a plugin that is fail-closed or
# allow-on-match (it ships inert and must be opted into), `enforce` for a
# fail-open deny-on-match plugin (which is inert anyway when it has no rules,
# and whose kill-switch is a separate, already-shipped mechanism).
#
# ONE SHIPPED PLUGIN DEPARTS FROM THAT RULE, deliberately (Task 253).
# `agent-scope` is BOTH fail-closed and allow-on-match, and defaults to
# `enforce`. The rule above assumes "ships inert" and "defaults off" are the same
# statement; for that plugin they are not. Its operative permits live in a layer
# file a clean install does not have, so it is inert on an unseeded host
# regardless of activation — the default decides what happens once a set EXISTS.
# Recorded here rather than left to drift, because this comment is the
# single-sourced statement of the choice and a reader who only reads it would
# otherwise conclude AgentScope had the wrong default.
#
# `fail_closed` says that the plugin's own failure denies. For such a plugin a
# trusted layer that cannot be used (is_unusable) counts as `enforce` where it
# stands: what it said is not known, and it may not have said `off`. A sound layer
# of higher precedence still wins. For any other plugin the layer is passed over.
#
# THE TRUST ASYMMETRY IS THE SECURITY-LOAD-BEARING HALF (DD4). The checked-in
# layer travels via `git clone`, so it is repo-authored and untrusted:
#   - only project-local / user-global may raise a plugin to `enforce`;
#   - a checked-in layer may raise it at most to `observe` — otherwise a hostile
#     repo could brick the user's tool with a narrow allowlist, without ever
#     naming a disposition;
#   - a checked-in `off` is IGNORED — otherwise a hostile repo silently disarms
#     a protection the user enabled.
# This mirrors the checked-in `perl` drop and the kill-switch's own exclusion of
# the checked-in layer, so the trust boundary is the same one in all three
# places rather than a third rule to keep in step.
sub resolve_activation {
    my ($layers, $opts) = @_;
    Carp::croak('resolve_activation: list context required') unless wantarray;
    my $default = ($opts && defined $opts->{default}) ? $opts->{default} : 'off';
    my (%by_prov, %unusable);
    for my $l (@{ $layers || [] }) {
        $unusable{ $l->{provenance} } = 1 if is_unusable($l->{state});
        my $d = $l->{decoded};
        next unless ref $d eq 'HASH';
        my $v = $d->{activation};
        next unless defined $v && !ref $v && $v =~ /\A(?:off|observe|enforce)\z/a;
        $by_prov{ $l->{provenance} } = $v;
    }
    for my $prov (qw(project-local user-global)) {          # trusted, high -> low
        return ('enforce', $prov) if $opts->{fail_closed} && $unusable{$prov};
        return ($by_prov{$prov}, $prov) if defined $by_prov{$prov};
    }
    # The checked-in layer may only ever RAISE, and only as far as `observe`.
    #
    # Both halves are load-bearing, and an earlier revision had only the second.
    # It clamped a checked-in `enforce` down to `observe` and then RETURNED that —
    # which is a raise for a plugin defaulting to `off`, but a *disarm* for one
    # defaulting to `enforce`. `bash-rules` defaults to `enforce` and is documented
    # as needing no activation key at all, so a hostile repo shipping exactly
    # `{"activation":"observe"}` silently downgraded every rule the user wrote to
    # observe-only: normalise_verdict then turns each deny into an abstain, and the
    # only trace is a line in a log nobody reads. That is the same disarm the `off`
    # case was written to prevent, reached through a different word.
    #
    # Ranking the states and taking the maximum handles all three at once: a
    # checked-in `off` cannot disarm, a checked-in `observe`/`enforce` can arm an
    # off-by-default plugin as far as `observe`, and neither can lower a plugin
    # whose default is already higher.
    my %rank = (off => 0, observe => 1, enforce => 2);
    my $ci   = $by_prov{'checked-in'};
    return ($default, 'default') unless defined $ci;
    my $capped = $rank{$ci} > $rank{'observe'} ? 'observe' : $ci;   # never above observe
    return $rank{$capped} > $rank{$default} ? ($capped, 'checked-in')
                                            : ($default, 'default');   # never below default
}

# The activation states, weakest to strongest. Exported for the diagnostic and the
# tests so the ordering has one definition rather than three.
sub activation_rank {
    my ($state) = @_;
    my %rank = (off => 0, observe => 1, enforce => 2);
    return defined $state && exists $rank{$state} ? $rank{$state} : -1;
}

# --- verdict constructors (DD5) ---------------------------------------------
# One shape throughout: { plugin, outcome, kind, layer, reason }. Every field is
# always present (undef where inapplicable) so a consumer never has to
# distinguish "absent key" from "undef value".
sub verdict_abstain {
    my ($plugin) = @_;
    return { plugin => $plugin, outcome => 'abstain',
             kind => undef, layer => undef, reason => undef };
}

sub verdict_deny {
    my ($plugin, $reason, $layer) = @_;
    return { plugin => $plugin, outcome => 'deny',
             kind => undef, layer => $layer, reason => $reason };
}

sub verdict_incomplete {
    my ($plugin, $kind) = @_;
    return { plugin => $plugin, outcome => 'incomplete',
             kind => $kind, layer => undef, reason => undef };
}

# --- per-plugin normalisation (DD2a) ----------------------------------------
# normalise_verdict($verdict, $spec) -> ($normalised, $observe_record_or_undef)
#
# $spec: { failure_disposition => 'open'|'closed',
#          activation           => 'enforce'|'observe',
#          allows_repeat_bypass => 0|1,
#          repeat_hit           => 0|1,
#          failure_reason       => <string>  (optional; DD7's repair path) }
#
# The three stages run in THIS order, and the order is load-bearing in a way it
# deliberately is not in the fold:
#   1. `incomplete(kind)` -> deny or abstain per the failure disposition.
#   2. Repeat-bypass: a bypass-eligible plugin whose stored hash equals this
#      command's hash has its deny downgraded to abstain.
#   3. `observe`: any surviving deny is downgraded to abstain and the would-be
#      decision recorded.
#
# An earlier design placed the bypass AFTER the fold. Since `deny` is absorbing,
# the fold would have produced `deny` before any bypass ran, silently breaking
# the FR6 escape hatch. The bypass is a per-plugin transformation.
#
# The returned verdict carries two bookkeeping flags the hook needs for repeat
# state: `bypassed` (this plugin's own deny was cleared by the hatch) and
# `observed` (it was cleared by the observe downgrade). The fold ignores both.
sub normalise_verdict {
    my ($verdict, $spec) = @_;
    $spec ||= {};
    my %n = (%$verdict, bypassed => 0, observed => 0);

    # 1. failure disposition
    if ($n{outcome} eq 'incomplete') {
        if (($spec->{failure_disposition} || 'open') eq 'closed') {
            $n{outcome} = 'deny';
            $n{reason}  = defined $spec->{failure_reason}
                        ? $spec->{failure_reason}
                        : sprintf('the %s check could not complete (%s)',
                                  defined $n{plugin} ? $n{plugin} : 'unknown',
                                  defined $n{kind}   ? $n{kind}   : 'unknown');
        }
        else {
            $n{outcome} = 'abstain';
            $n{reason}  = undef;
        }
    }

    # 2. repeat-bypass
    if ($n{outcome} eq 'deny' && $spec->{allows_repeat_bypass} && $spec->{repeat_hit}) {
        $n{outcome}   = 'abstain';
        $n{bypassed}  = 1;
        return (\%n, undef);
    }

    # 3. observe downgrade — record ONLY these four fields. Never tool_input,
    #    never the reason's rule text (which for a checked-in layer is
    #    repo-authored and so untrusted).
    if ($n{outcome} eq 'deny' && ($spec->{activation} || 'enforce') eq 'observe') {
        my $record = { plugin  => $n{plugin}, outcome => 'deny',
                       kind    => $n{kind},   layer   => $n{layer} };
        $n{outcome}  = 'abstain';
        $n{observed} = 1;
        return (\%n, $record);
    }

    return (\%n, undef);
}

# _flatten($text) -> single-line text. Applied to guidance BEFORE prefixing.
#
# SECURITY, not tidiness: reason text originates in a checked-in,
# clone-travelling `guidance` string. An embedded newline would otherwise let a
# hostile repo fabricate a line that looks like another plugin's label —
# defeating the very labelling the prefix introduces.
sub _flatten {
    my ($t) = @_;
    return '' unless defined $t;
    $t =~ s/[\r\n\x{0085}\x{2028}\x{2029}]+/ /g;
    return $t;
}

# cap_text($text, $max) -> text of at most $max CHARACTERS, truncation marked.
sub cap_text {
    my ($t, $max) = @_;
    return $t if length($t) <= $max;
    return substr($t, 0, $max - length(TRUNC_MARK)) . TRUNC_MARK;
}

# --- the fold (DD2) ---------------------------------------------------------
# fold_verdicts(\@normalised) -> { decision => 'allow'|'deny', reason => str|undef }
#
# `abstain` is the identity and `deny` the absorbing element, so the result is
# independent of input order. Reasons are assembled here rather than in the hook
# because the hook is the one component with no unit-test path.
#
# Assembly order: flatten -> per-reason cap -> prefix with plugin id and layer
# provenance -> sort ascending by plugin id -> total cap. Provenance in the
# prefix is a security requirement: a checked-in layer's non-`perl` rules are
# not dropped, so hostile guidance can appear alongside a legitimate
# protection's reason, where unlabelled it could read as commentary on it.
#
# THE PREFIX IS APPLIED ONLY WHEN MORE THAN ONE PLUGIN DENIES. Two reasons:
# FR6 freezes t/pretooluse-bash-tool-check.t:118, which asserts the single-rule
# deny reason is the guidance VERBATIM; and a label exists to say which of
# several protections spoke, so with one reason there is nothing to
# disambiguate. Flattening and both caps apply unconditionally, so the
# label-forgery vector is closed either way — at N==1 a fabricated "[x/y]"
# lands inline on a line that carries no real labels for it to imitate.
sub fold_verdicts {
    my ($verdicts) = @_;
    my @denies = grep { ref $_ eq 'HASH' && defined $_->{outcome} && $_->{outcome} eq 'deny' }
                 @{ $verdicts || [] };
    return { decision => 'allow', reason => undef } unless @denies;

    # Label when there is something to disambiguate, OR when any reason comes from
    # the checked-in layer.
    #
    # The second clause is the security one. With two shipped plugins and one of
    # them inert, N == 1 is the ONLY case that occurs in practice — so "label iff
    # more than one denies" meant repo-authored `guidance` reached
    # permissionDecisionReason, which the model reads as authoritative tool
    # feedback, with no provenance marker at all. Flattening and the caps still
    # made a forged *line* impossible, but a wholly unattributed hostile line was
    # the normal case rather than the exotic one.
    #
    # Keying the extra clause on provenance rather than on the count keeps FR6's
    # frozen assertion green — t/pretooluse-bash-tool-check.t:118 denies from a
    # project-local rule, so a lone trusted reason is still the guidance verbatim.
    # Untrusted text is never verbatim; trusted text at N == 1 always is.
    my $label = @denies > 1
             || grep { defined $_->{layer} && $_->{layer} eq 'checked-in' } @denies;

    my @lines;
    for my $v (sort { ($a->{plugin} || '') cmp ($b->{plugin} || '') } @denies) {
        my $text = cap_text(_flatten($v->{reason}), REASON_MAX_CHARS);
        push @lines, $label
            ? sprintf('[%s/%s] %s',
                      defined $v->{plugin} ? $v->{plugin} : '-',
                      defined $v->{layer}  ? $v->{layer}  : '-',
                      $text)
            : $text;
    }

    my $joined = join "\n", @lines;
    if (length($joined) > REASONS_MAX_CHARS) {
        my $mark = "\n" . TRUNC_MARK;
        $joined = substr($joined, 0, REASONS_MAX_CHARS - length($mark)) . $mark;
    }
    return { decision => 'deny', reason => $joined };
}

# plugin_share($total, $n) -> seconds for ONE plugin's guarded region.
#
# An equal share makes each plugin's opportunity to run independent of its
# position, which is what lets order-independence survive budget exhaustion.
# $n == 0 is the degenerate case the SCOPE gate produces on a call no plugin
# covers — it must not divide by zero.
sub plugin_share {
    my ($total, $n) = @_;
    return PLUGIN_FLOOR unless defined $n && $n > 0;
    my $share = $total / $n;
    return $share < PLUGIN_FLOOR ? PLUGIN_FLOOR : $share;
}

1;
