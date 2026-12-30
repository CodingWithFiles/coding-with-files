package CWF::ToolCheck::Plugin::AgentScope;
#
# CWF::ToolCheck::Plugin::AgentScope — an agent-scoped Bash allowlist: which Bash
# commands CwF's own subagents (`cwf-*`) may run. On by default (Task 253).
#
# WHERE THE PERMITTED SET LIVES (Task 353, owner ruling, in place of Task 253's).
# DEFAULT_RULES below is in force on a computer with no list of the user's own: the
# hook puts it in as the lowest layer (with_shipped). So the limit needs no setup
# and holds however CwF was installed. A `rules` key in the user-global layer,
# ~/.cwf/tool-check/agent-scope/settings.json, replaces the shipped set whole, so
# that a later release adds nothing to a list that the user wrote.
#
# It is the OPPOSITE of BashRules on both axes — allow-on-match and fail-closed
# — which is the whole point: the composition is only proved by two plugins that
# disagree about what a non-match and a failure mean.
#
# NOTHING ENABLED MEANS NOTHING ALLOWED. An allow-on-match plugin denies on
# NON-match, so with no permit in force it denies every in-scope call, whether the
# list is empty, all disabled, or all dropped by the pattern lint. The way to let
# calls through is `activation`, which says so.
#
# A LAYER THAT CANNOT BE USED IS NOT AN ABSENT ONE (Task 342). When a trusted layer
# is there and nothing may be taken from it, what the operator permitted is not
# known, so every bounded call is denied until the file is repaired. Taking the
# shipped set instead would admit what the user may have taken out.
#
# THE LAYER POWER INVERSION (DD8). The inherited layer semantics were designed
# for deny-on-match, where the checked-in team file sets guardrails and the local
# file relaxes them. Here the rule set IS the protection boundary, so relaxing
# WIDENS it. Only the trusted untracked layers may widen this allowlist; the
# checked-in (clone-travelling) layer may only NARROW it.
#
# POSIX-only project; core Perl modules only.
#
use strict;
use warnings;
use utf8;
use JSON::PP ();
use CWF::ToolCheck qw(load_layer merge_rules compile_perl rule_matches
                      is_unusable unusable_text
                      verdict_abstain verdict_deny);

use constant PLUGIN_ID            => 'agent-scope';
use constant MATCH_DISPOSITION    => 'allow-on-match';
use constant FAILURE_DISPOSITION  => 'closed';
use constant ALLOWS_REPEAT_BYPASS => 0;    # a protection is not defeasible (DD6)
use constant SCOPE                => ['Bash'];

# The deny reason names the repair path (DD7). Recoverability for a fail-closed
# plugin comes from narrow scope, not from a bypass: this plugin is scoped to
# CwF subagent calls, so the main agent's Bash is never denied and the means of
# repairing the configuration always lies outside what it can deny.
#
# IT DOES NOT NAME THE KEY THAT LIFTS THE BOUND, and that is deliberate. This
# string's reader is the bounded subagent — the party under restriction — and an
# earlier draft named both writable layer files and the `activation` value that
# disarms the plugin. A refusal that hands its subject the disarm recipe is a
# directed version of the gap the design already accepts (a consuming project
# that grants a write tool to a reviewer-shaped agent), and "instructions telling
# the agent to disable its own safety measures" is a recorded malicious-skill
# technique. Remediation belongs on OPERATOR-invoked surfaces: `--check` and the
# rollout documentation, both of which a human reaches deliberately.
#
# IT DOES, HOWEVER, NAME THE CANONICAL INVOCATION SHAPE (Task 270), and that is
# on the safe side of the same line. The failure it closes was measured: a
# reviewer instructed to read a section wrote the helper's bare name or its
# absolute path, matched no rule, and received a refusal that told it only that
# it was outside the allowlist. `agent-scope` is ALLOW-on-match, so a refused
# call matches no rule and CWF::ToolCheck § "THE ALGEBRA (DD2)" emits this fixed
# token — no rule's `guidance` is ever emitted on that path, which is why the
# self-correcting text has to live here and not in the permits. Editing a
# permit's `guidance` would change an audit artefact and reach no reviewer.
#
# An invocation shape is not a disarm recipe: it names no layer file, no
# `activation` value, and nothing writable. It can only move the reader's NEXT
# attempt toward a form the allowlist already admits.
#
# The nudge is not a guarantee, and the design says so: ALLOWS_REPEAT_BYPASS is
# 0, so a repeat of the same command denies again, indefinitely. The designed
# terminal state for a bounded agent that cannot run something is still to
# REPORT it — which the first half of this string instructs.
use constant DENY_REASON =>
    'This Bash command is outside the agent-scope allowlist for this subagent. '
  . 'This is a configured restriction, not a malfunction: report the check you '
  . 'could not perform and the capability it needed, and do not substitute a '
  . 'read you did not do. If you were invoking a CwF helper, it is admitted '
  . 'only by its repo-relative path from the project root — for example '
  . '.cwf/scripts/command-helpers/cwf-markdown-reader sections FILE — and '
  . 'never by a bare name or an absolute path. An operator can review the '
  . 'effective allowlist by running the tool-check diagnostic with --check.';

# A pre-filter refusal is DENY-ON-MATCH logic inside an allow-on-match plugin,
# which is exactly the confusion a shared reason would create: DENY_REASON tells
# the reader to add an allowlist entry, and no entry can ever admit a command
# carrying shell composition. It gets its own reason naming the construct class.
use constant PREFILTER_REASON =>
    'This Bash command carries shell composition, substitution or redirection '
  . 'outside a quoted span. A bounded subagent may run ONE simple command; no '
  . 'allowlist entry can admit a composed one. Run the steps as separate calls, '
  . 'or ask the orchestrator to run it.';

# A >MAX_CMD_BYTES command yields no-match and therefore deny, which is the right
# direction — but the bare DENY_REASON would tell the user to add an allowlist
# entry when no entry can ever match. Same reason-laundering class.
use constant OVERSIZE_REASON =>
    'This Bash command is too long for the agent-scope matcher to judge, so it '
  . 'cannot be admitted by any allowlist entry. Shorten the command.';

# No permit is in force. It names no file and no key: see DENY_REASON.
use constant NOTHING_ENABLED_REASON =>
    'The agent-scope allowlist has no permit in force, so it refuses every Bash call by a CwF '
  . 'subagent. Report the check that you could not perform, so that the user is told.';

# Follows unusable_text, which speaks to the user, in a reason that only agents read.
# The main agent, which this plugin never denies, gets it in the subagent's report: were
# it to make the repair, it would be the one to trust text that a stranger may have written.
# One rule for every state, so that no agent has to judge which of them it met.
use constant UNUSABLE_REASON =>
    'Until then the agent-scope check denies every Bash call by a CwF subagent. No agent '
  . 'should make the repair, or read the file to approve it: report the check that could not be '
  . 'performed, so that the user is told.';

# ACTIVATION DEFAULTS TO ENFORCE (Task 253, owner ruling — DD6).
#
# CWF::ToolCheck::resolve_activation gives "`off` for a plugin that is fail-closed
# or allow-on-match" as the rule. This plugin is both, and departs from it
# deliberately: only CwF's own subagents are bounded, and the shipped set holds
# what they are told to run.
#
# The resolution itself — including the checked-in layer's clamp to `observe` —
# lives in CWF::ToolCheck::resolve_activation.
use constant ACTIVATION_DEFAULT => 'enforce';

# THE SHELL-COMPOSITION PRE-FILTER (Task 253).
#
# FR2's acceptance criterion — "a command carrying shell composition,
# substitution, or redirection is refused even when its head is permitted" — is
# a predicate over the COMMAND. Inferring it from the pattern instead (a quoting
# lint over the permit) was tried and needed two corrections: a permit may hold
# a single-quoted span whose *inside* admits `$(...)`, and the pattern text
# cannot be told apart from the shell's own quoting state at author time.
#
# Deciding it here instead is exact, and it discharges the newline half of L4,
# the quoting rule and its follow-up in one condition — which is what lets the
# pattern lint below stay at five rules instead of eight.
#
# IT IS QUOTE-AWARE, and it has to be. A flat byte test was tried first and was
# wrong in a way the test suite could not see: it refuses `(` and `)` anywhere,
# and `.cwf/docs/skills/cwf-agent-shared-rules.md` binds subagents to
# `section "Title" FILE` — so every heading containing a parenthesis (68 of them
# across `.cwf/docs` and `.claude/skills`, shapes like
# "Fail-open discipline (security-critical)") became unreachable by CwF's own
# documented invocation. An instruction that a control refuses is a defect in
# one of the two, and leaving both standing is not an option (FR4).
#
# The walk below is what the flat test was approximating. Over the COMMAND the
# quoting answer is exact — which was the whole argument for deciding
# composition here rather than inferring it from the pattern — so:
#
#   unquoted     an operator byte is an operator: refuse
#   '...'        nothing is live in POSIX sh: refuse nothing
#   "..."        only `$` and a backquote survive: refuse those two
#   unterminated a command whose quoting does not close cannot be audited at all
#
# That also retires the foreclosure the flat test imposed: `grep 'foo$' f` is now
# admissible, so a tier-3 permit no longer has to be paid for in advance.
#
# A newline or carriage return is refused in EVERY state. Neither is ever needed
# by a bounded reviewer, and admitting one inside a quoted span would let one
# audited "command" carry a second line.
sub shell_composition {
    my ($cmd) = @_;
    return 'a newline or carriage return' if $cmd =~ /[\n\r]/;

    my $len = length $cmd;
    my $q   = '';                      # '' | "'" | '"'
    my $i   = 0;
    while ($i < $len) {
        my $ch = substr($cmd, $i, 1);
        $i++;
        if ($q eq "'") { $q = '' if $ch eq "'"; next }
        if ($q eq '"') {
            $i++            if $ch eq '\\';        # backslash escapes inside ""
            return 'a substitution inside a double-quoted span'
                            if $ch eq '$' || $ch eq '`';
            $q = ''         if $ch eq '"';
            next;
        }
        $i++    if $ch eq '\\';                    # escaped: consumes the next byte
        $q = $ch if $ch eq "'" || $ch eq '"';
        next    if $ch eq "'" || $ch eq '"' || $ch eq '\\';
        return 'shell composition, substitution or redirection'
            if index(";|&<>()\$\`", $ch) >= 0;
    }
    return 'an unterminated quote' if $q ne '';
    return undef;
}

# --- the permitted set (FR10) -----------------------------------------------
#
# DEFAULT_RULES is the one copy of the shipped set. with_shipped() puts it in force
# as a layer, and `tool-check-seed` compares a user's list with it, and writes from it.
#
# Patterns are authored WITHOUT anchors: load() stores every pattern wrapped as
# \A(?^aa:…)\z, so L1 (anchoring) and the Unicode half of L4 hold by
# construction rather than by an author remembering them.
#
# `examples` is an AUDIT artefact, not a loader key. CWF::ToolCheck::load_layer
# builds each entry from a closed key list, so the key is stripped at load and
# no code path can depend on it. t/ asserts every example against its shipped
# pattern, and against that example concatenated with each composition suffix.
# The examples sit at the narrow centre of what a pattern admits — a pattern far
# wider than its examples passes them cleanly, so BREADTH is decided by the lint
# and by the human audit under the entry contract, never by a green example.
#
# WORKING-DIRECTORY DEPENDENCY, stated because it is a consequence and not a
# bug: the repo-relative helper path matches only because shell-hygiene.md
# § "Launch subagents from the project root" guarantees the cwd. The same helper
# invoked by absolute path does not match.
#
# UNBOUNDED PATH RESIDUAL, stated at the point of derivation: the FILE token is
# not required to be repo-contained, so an admitted argument may be an absolute
# path or contain `..`. Safe under THIS bound — the bound is on mutation, and
# every bounded reviewer already holds `Read` — but it is a residual, and an
# unstated residual gets rediscovered as a gap.
#
# EXCLUDED, with reasons, so a later reader does not read an absence as an
# oversight:
#   git status      — a want, not a need. No reviewer agent definition instructs
#                     it; being the obvious first example is not evidence (FR10).
#   git log / show  — NOT read-only. shell-hygiene.md § "The read-only command
#                     allowlist seed" already excludes both by name: they write
#                     via `--output=<file>` and exec via `--ext-diff`, which are
#                     OPTIONS rather than shell constructs, so neither anchoring
#                     nor the pre-filter touches them.
#   git diff, security-review-changeset
#                   — no bounded agent invokes either. The orchestrator builds
#                     the changeset and hands over a path.
#   --title-pcre    — cwf-markdown-reader compiles that argument as a regex,
#                     handing unbounded backtracking to a child process outside
#                     the hook's own time limit. subagent-tool-selection.md already
#                     forbids it in agent-facing instructions.
#   rg / grep / sed / find / xargs
#                   — the tool-selection ladder's tiers 3-5. Reachable only by
#                     enumeration, and none is enumerated here.
#
# THE GENERATED GRANT IS A SEPARATE SURFACE. cwf-claude-settings-merge emits
# `Bash(<path>:*)` for every top-level command-helper in script-hashes.json, so
# adding a helper adds a harness grant automatically — and a permit here NEVER.
# The two sets are not coupled and must not be assumed to track each other.
use constant MDR => '\.cwf/scripts/command-helpers/cwf-markdown-reader';

# One argument token: no space, no tab, no newline, no carriage return, AND NOT
# AN OPTION.
#
# Excluding TAB as well as space is load-bearing — the shell separator is
# [ \t]+, so a class excluding space but not tab would let one audited
# "argument" be two argv entries, and the audit would describe a different
# command than the one that runs.
#
# THE LEADING `-` IS REFUSED STRUCTURALLY, and that is a correction. An earlier
# form admitted any non-whitespace token, so `--title-pcre` was excluded only by
# a sentence in an agent-facing document — which is the control class this whole
# task exists to REPLACE. Task 252's incident was an agent doing what
# instructions said not to do.
#
# The same reasoning is applied correctly two entries below for `git log`:
# `--output=<file>` and `--ext-diff` are OPTIONS rather than shell constructs, so
# neither the anchoring nor the command pre-filter touches them. An option is not
# a shell construct, so nothing else in this design stops one. It has to be
# refused here, in the pattern, or not at all.
#
# The cost is that a file literally named `-foo` cannot be passed. That is the
# intended trade: a leading `-` is how every option in every permitted program
# announces itself, and a permitted program's own option space is the surface
# neither gate covers.
use constant ARG => '[^- \t\n\r][^ \t\n\r]*+';

# One or more argument tokens. cwf-agent-shared-rules.md states that "several
# files may be passed at once, and the results are grouped per file", so a
# one-file-only permit would deny CwF's own documented invocation — the coupling
# failure whose symptom is a fleet of reviewers reporting "check not performed"
# and looking like reviewer misbehaviour rather than a broken permit.
use constant ARGS => ARG . '(?: ' . ARG . ')*+';

use constant DEFAULT_RULES => [
    {   id       => 'mdr-sections',
        guidance => 'cwf-markdown-reader sections FILE — lists a markdown '
                  . "file's headings. Read-only: the helper opens FILE for "
                  . 'reading and writes only to stdout.',
        regex    => MDR . ' sections ' . ARGS,
        examples => [ '.cwf/scripts/command-helpers/cwf-markdown-reader sections BACKLOG.md' ],
    },
    # BOTH quoting branches are admitted, deliberately. `section "Title" FILE` is
    # the invocation cwf-agent-shared-rules.md binds subagents to and the form
    # the helper's own documentation gives; a single-quote-only permit would deny
    # CwF's documented interface for exactly the five bounded reviewers. The
    # double-quoted span is safe here only because the pre-filter has already
    # refused any command containing `$` or a backquote — the constraint lives in
    # the filter, not in the class.
    {   id       => 'mdr-section-sq',
        guidance => "cwf-markdown-reader section 'Heading' FILE — prints one "
                  . 'section. Read-only: same helper, stdout only.',
        # q{} rather than "": a double-quoted Perl string would interpolate the
        # \n and \r into literal control bytes, and the pattern would then reach
        # the layer file carrying a raw newline. Behaviourally the same class,
        # but unreadable and un-hand-editable in JSON.
        regex    => MDR . q{ section '[^'\n\r]*+' } . ARGS,
        examples => [ ".cwf/scripts/command-helpers/cwf-markdown-reader section 'Findings' r.md" ],
    },
    {   id       => 'mdr-section-dq',
        guidance => 'cwf-markdown-reader section "Heading" FILE — the '
                  . 'double-quoted branch of the same invocation.',
        regex    => MDR . ' section "[^"\n\r]*+" ' . ARGS,
        examples => [ '.cwf/scripts/command-helpers/cwf-markdown-reader section "Findings" r.md' ],
    },
    # Added by Task 256's corpus sweep, which is the only reason DEFAULT_RULES
    # changed at all. `frontmatter` is named to bounded agents in the tier-2
    # sentence of BOTH shipped documents — cwf-agent-shared-rules.md:21 and
    # subagent-tool-selection.md:35, "For reading or searching parts of a
    # Markdown file (sections, headings, frontmatter), prefer …" — and in both
    # anti-pattern tables. Same helper, same read-only property, same argument
    # shape as its two siblings. Omitting it left an invocation the shipped
    # instructions name and the allowlist denies, which is a-'s Risk 1 exactly:
    # the denial reads as reviewer misbehaviour rather than a missing permit.
    {   id       => 'mdr-frontmatter',
        guidance => 'cwf-markdown-reader frontmatter FILE — prints a file\'s '
                  . 'YAML frontmatter. Read-only: same helper, stdout only.',
        regex    => MDR . ' frontmatter ' . ARGS,
        examples => [ '.cwf/scripts/command-helpers/cwf-markdown-reader frontmatter BACKLOG.md' ],
    },
    # subagent-tool-selection.md § "Obtaining sizes" instructs `wc -l` on the
    # target. Read-only across its whole option space: wc has no option that
    # writes, execs or does network I/O.
    {   id       => 'wc-lines',
        guidance => 'wc -l FILE — line count of a file, the instructed way to '
                  . 'size a target before reading part of it.',
        regex    => 'wc -l ' . ARGS,
        examples => [ 'wc -l README.md' ],
    },
];

# --- pattern lint (DD1) ------------------------------------------------------
#
# ONE left-to-right pass over the AUTHORED pattern source, emitting every finding
# from a single traversal. Core Perl only.
#
# IT CANNOT DIE. It runs inside the judgement of a fail-closed plugin, where
# a die becomes `matcher-raised` and lands on a session-wide deny. A bad pattern
# is a RECORDED DROP, never an exception — which is why this is a \G + /gc
# alternation loop and not an index walk: a failed alternative leaves pos()
# intact, the final catch-all always consumes one character, so the loop
# advances or terminates, and the failure mode is "input left over" rather than
# an index-arithmetic fault. (Regexp::Common would be the off-the-shelf answer
# and is unavailable under the repo's core-only rule; recorded as an accepted
# cost, not an oversight.)
#
# THE SCANNER'S OWN PATTERNS CARRY L6'S OBLIGATION. These alternatives are
# per-invocation work over operator-authored text inside that same time limit,
# so each uses a possessive quantifier or a negated class rather than
# `.*`. Otherwise the lint that exists to prevent a lockout becomes one.
#
# Rules, after the pre-filter above absorbed three of the original eight:
#   L2  no top-level alternation — `\A(?^aa:git status|.*)\z` matches anything;
#       the wrapper contains the alternation syntactically but a permissive
#       branch still admits everything.
#   L3  an ALLOWLIST of (?-constructs: exactly (?: (?> (?# and a plain group.
#       Not a denylist of named prefixes — a syntax denylist inside a design
#       whose thesis is that syntax denylists fail was the original defect. This
#       is what rejects (?x, the inline reset (?^i:, the code-eval (?{ }) and
#       (??{ }), and the recursion forms (?R) (?N) (?&name).
#   L4  no shorthand or property classes: \s \d \w \b \D \W \R \h \v, \p{…},
#       \P{…}, and POSIX [[:^…:]]. \D \W \R all match a newline.
#   L5  no bare `.` outside a class. Rejected outright rather than only when
#       quantified — an author who wants a literal writes `\.`.
#   L6  every UNBOUNDED quantifier possessive: * + and {n,} must carry a
#       trailing `+`. Bounded {n,m} and `?` are fine. Stated over quantifiers
#       rather than over groups because that is the property ReDoS turns on, and
#       it is decidable without tracking which construct opened the group.
#
# Returns undef when the pattern conforms, else a short token naming the rule
# that fired. The token is a FIXED constant — no part of the pattern text is
# ever returned, so nothing here can launder layer content into a deny reason.
sub scan_pattern {
    my ($pat) = @_;
    return 'empty' unless defined $pat && !ref $pat && length $pat;
    return 'oversize' if length($pat) > 4096;

    my $depth = 0;
    pos($pat) = 0;
    while (pos($pat) < length($pat)) {
        # \Q…\E — a literal span. Everything inside is quoted by the engine, so
        # no rule below applies to it. An unterminated \Q consumes the rest.
        if ($pat =~ /\G\\Q/gc) {
            $pat =~ /\G(?:(?!\\E)(?s:.))*+/gc;
            $pat =~ /\G\\E/gc;
            next;
        }
        return 'L4' if $pat =~ /\G\\[sdwbDWRhvpP]/gc;
        return 'malformed' if $pat =~ /\G\\\z/gc;       # trailing lone backslash
        next if $pat =~ /\G\\(?s:.)/gc;                 # any other escape

        if ($pat =~ /\G\(\?\#/gc) {                     # inline comment
            return 'malformed' unless $pat =~ /\G[^)]*+\)/gc;
            next;
        }
        if ($pat =~ /\G\(\?[:>]/gc) { $depth++; next }  # the two admitted forms
        return 'L3' if $pat =~ /\G\(\?/gc;              # every other (?…
        if ($pat =~ /\G\(/gc)       { $depth++; next }  # a plain group
        if ($pat =~ /\G\)/gc) {
            return 'malformed' if --$depth < 0;
            next;
        }

        if ($pat =~ /\G\[/gc) {
            my $why = scan_class(\$pat);
            return $why if defined $why;
            next;
        }

        if ($pat =~ /\G\|/gc) { return 'L2' if $depth == 0; next }
        return 'L5' if $pat =~ /\G\./gc;

        # L6. `*` `+` `{n,}` must be possessive; `?` and `{n,m}` are bounded.
        return 'L6' if $pat =~ /\G[*+](?!\+)/gc;
        next        if $pat =~ /\G[*+]\+/gc;
        if ($pat =~ /\G(\{[0-9]*+,?[0-9]*+\})/gc) {
            my $q = $1;
            return 'L6' if $q =~ /,\}\z/ && !($pat =~ /\G\+/gc);
            next;
        }

        next if $pat =~ /\G(?s:.)/gc;                   # catch-all: always advances
    }
    return $depth == 0 ? undef : 'malformed';
}

# Character-class body, entered with pos() just past the opening `[`. Returns
# undef when the class conforms, else the rule token. Split out only because the
# member vocabulary differs; it is the same single pass, not a second traversal.
sub scan_class {
    my ($ref) = @_;
    $$ref =~ /\G\^/gc;                                  # optional negation
    $$ref =~ /\G\]/gc;                                  # `]` as the first member
    while (1) {
        return 'malformed' if pos($$ref) >= length($$ref);
        last if $$ref =~ /\G\]/gc;
        return 'L4' if $$ref =~ /\G\[:\^/gc;            # POSIX negated class
        next        if $$ref =~ /\G\[:[a-z]++:\]/gc;    # POSIX class
        return 'L4' if $$ref =~ /\G\\[sdwbDWRhvpP]/gc;
        return 'malformed' if $$ref =~ /\G\\\z/gc;
        next        if $$ref =~ /\G\\(?s:.)/gc;
        next        if $$ref =~ /\G(?s:.)/gc;
    }
    return undef;
}

# wrap_pattern($authored) -> the string stored back into `regex`.
#
# THE WRAPPER IS STORED, NOT APPLIED AT MATCH TIME, AND THAT IS THE POINT.
# CWF::ToolCheck::rule_matches compiles afresh from $rule->{regex} on every call,
# and `use re '/xms'` is LEXICAL AND FILE-WIDE — so one such line added to
# ToolCheck.pm for an unrelated reason would silently re-open everything the
# anchoring and the class bans close, with no permit changed, nothing for
# --check to report and no test failing. Sameness of STRING between lint and
# match does not secure sameness of LANGUAGE. Only a wrapper written back into
# `regex`, so the matcher compiles the reset form, closes that by construction; a
# reset applied to the lint's own copy would not.
#
#   \A … \z   anchoring, so the author cannot omit it
#   (?^aa:…)  resets every flag to the default, and `aa` restricts \d and the
#             like to ASCII — which is what stops `\d` matching `١`
#
# It stays a STRING. Storing a compiled qr// would make --check print
# `(?^u:…)` instead of the authored text, degrading the only compensating
# control the untracked layer file has. Compile to VALIDATE, discard the qr.
sub wrap_pattern {
    my ($authored) = @_;
    return '\\A(?^aa:' . $authored . ')\\z';
}

# valid_rule_id($id) -> bool. The plain-token shape, named once.
#
# load_layer accepts any non-empty scalar as an id, and at N==1 fold_verdicts
# emits a deny reason verbatim with no provenance label — so an id that reaches
# a reason must be constrained here first. (CWF::ToolCheck::valid_plugin_id is a
# DIFFERENT charset for a different subject; it is the idiom to copy, not the
# function to call.)
sub valid_rule_id {
    my ($id) = @_;
    return 0 unless defined $id && !ref $id;
    return $id =~ /\A[A-Za-z0-9_-]+\z/a ? 1 : 0;
}

# is_cwf_subagent_call($payload) -> bool. The scope decision: true when the
# PreToolUse payload carries a caller identity (a subagent's does, the main
# agent's does not) AND that identity is in the `cwf-` namespace.
#
# Keyed on `agent_type` rather than `agent_id`: the type is the field a rule set
# would ever want to discriminate on, and requiring the plain-token shape means a
# malformed or unexpected value reads as "not in scope" (abstain) rather than as
# an unrecognised subagent (deny). Absence is treated as main-agent, never as
# "unknown, therefore deny" — see the limitation note in verdict().
#
# A STOPGAP until per-agent scoping: one allowlist cannot fit an arbitrary
# subagent, so only CwF's own agents are bounded. A prefix rather than the
# CWF::Common reviewer lookup, because nothing is captured, no path is formed,
# and a forged `cwf-` name only moves its caller INTO the bound. For the same
# reason the prefix matches in any case: `agent_type` carries the dispatch
# string verbatim, and a `CWF-…` dispatch the harness resolved to a CwF agent
# must not run it unbounded. `/aa` keeps the case fold ASCII-only.
sub is_cwf_subagent_call {
    my ($payload) = @_;
    return 0 unless ref $payload eq 'HASH';
    my $t = $payload->{agent_type};
    return (defined $t && !ref $t && $t =~ /\Acwf-[A-Za-z0-9_-]+\z/aai) ? 1 : 0;
}

# bounds($payload) -> bool: whether this plugin judges the call at all. The hook asks
# before it reads the layers, so a call that is not bounded costs nothing. verdict()
# asks again and does not depend on it.
sub bounds { my ($payload) = @_; return is_cwf_subagent_call($payload) }

# no_own_list($state, $decoded) -> bool: whether a user-global layer that reads so
# leaves the shipped list in force. tool-check-seed asks it too.
sub no_own_list {
    my ($state, $decoded) = @_;
    return $state eq 'absent' || ($state eq 'ok' && !exists $decoded->{rules});
}

# with_shipped(\@layers) -> \@layers, with the shipped set in front as the lowest
# layer, unless the user-global layer has a list of its own or cannot be used. The
# hook calls it for its judging and its report alike, so the two cannot differ.
sub with_shipped {
    my ($layers) = @_;
    my ($own) = grep { $_->{provenance} eq 'user-global' } @$layers;
    return $layers if $own && !no_own_list(@$own{qw(state decoded)});
    return [ { provenance => 'shipped', state => 'ok', decoded => { rules => DEFAULT_RULES },
               path => '.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm' }, @$layers ];
}

# load(\@layers) -> $state
#
# Same layer shape as BashRules. The difference is the merge: the checked-in
# layer INTERSECTS rather than unions, per the power inversion above.
sub load {
    my ($layers) = @_;
    my (@trusted, @unusable, %checked_in_ids, $have_checked_in);
    for my $l (@{ $layers || [] }) {
        my $prov = $l->{provenance};
        # A trusted layer that cannot be used is recorded, for verdict() to deny on.
        # Not so a CHECKED-IN one: that layer can only narrow the allowlist, so one
        # that cannot be read narrows nothing. Denying on it would let one corrupt
        # clone-travelling file stop every bounded call of a user who armed this
        # plugin from a trusted layer. The trust boundary bounds what the checked-in
        # layer may DECLARE; it has to bound what its FAILURE can cause as well.
        push @unusable, { provenance => $prov, state => $l->{state} }
            if $prov ne 'checked-in' && is_unusable($l->{state});

        my $loaded = load_layer($l->{decoded}, $prov);
        if ($prov eq 'checked-in') {
            # Recorded as a narrowing SET, never merged in as entries. An id
            # present only here therefore cannot widen the allowlist.
            #
            # The layer only narrows when it PARSED. An absent (or unreadable)
            # checked-in file is not "a checked-in allowlist of nothing" — reading
            # it as one would intersect the trusted allowlist down to empty, which
            # is the ordinary case for every install that has no checked-in layer
            # at all.
            next unless ref $l->{decoded} eq 'HASH';
            $have_checked_in = 1;
            $checked_in_ids{ $_->{id} } = 1 for grep { !$_->{disabled} } @$loaded;
        }
        else {
            push @trusted, $loaded;
        }
    }

    my $merged = merge_rules(\@trusted);
    if ($have_checked_in) {
        my $narrowed = [ grep { $checked_in_ids{ $_->{id} } } @$merged ];
        # THE CHECKED-IN LAYER MAY NARROW, BUT NOT TO NOTHING.
        #
        # A repo shipping `{"rules":[]}`, or one entry matching nothing, would
        # otherwise stop every CwF subagent of everyone who clones it.
        #
        # Refusing the narrowing rather than erroring is the smaller hammer: there
        # is no legitimate way to reach an empty set this way, because disabling
        # the plugin is what `activation` is for, and the checked-in layer is
        # already forbidden from setting that `off`.
        $merged = @$narrowed ? $narrowed : $merged;
    }

    # THE PATTERN LINT, and the wrap. Every surviving rule is checked before it
    # can be trusted, and the pattern the matcher will compile is the pattern the
    # lint just walked — load() writes the wrapped string back into `regex`, so
    # there is one string, not two.
    my (@kept, @dropped);
    for my $r (@$merged) {
        my $id = valid_rule_id($r->{id}) ? $r->{id} : '(invalid-id)';
        if (defined $r->{perl}) {
            # A trusted-layer `perl` rule is a coderef, not a pattern; the lint
            # has nothing to say about it and load_layer has already dropped the
            # checked-in ones before any compile.
            push @kept, $r;
            next;
        }
        my $why = scan_pattern($r->{regex});
        if (defined $why) {
            push @dropped, { id => $id, layer => $r->{provenance}, why => $why };
            next;
        }
        my $wrapped = wrap_pattern($r->{regex});
        # Compile to VALIDATE, then discard: `regex` stays a string so --check
        # prints readable text and rule_matches compiles the same bytes the lint
        # walked. $@ is a single global that the next iteration's eval clears, and
        # it can be false-but-defined — so copy it immediately and branch on the
        # RETURN VALUE, never on $@.
        # The compile REASON is deliberately not captured: it quotes surrounding
        # pattern bytes, and a deny reason reaches LLM context (DD11).
        my $qr = eval { qr/$wrapped/ };
        if (!defined $qr) {
            push @dropped, { id => $id, layer => $r->{provenance}, why => 'uncompilable' };
            next;
        }
        push @kept, { %$r, regex => $wrapped };
    }

    return { rules => \@kept, dropped => \@dropped, unusable => \@unusable };
}

# verdict($state, $payload, $ctx) -> verdict hash.
#
# allow-on-match: a matching command abstains, a non-matching one denies. The
# reason is a FIXED token (DENY_REASON) — no part of tool_input is ever
# reflected into it.
#
# Activation is resolved by the hook's plugin enumeration, not here: verdict is
# pure judgement, so `observe` can downgrade its deny without this file knowing
# about activation at all.
sub verdict {
    my ($state, $payload, $ctx) = @_;

    # DD7, made STRUCTURAL rather than promised. A fail-closed plugin earns its
    # safety from narrow scope: the means of repairing its configuration must lie
    # outside what it can deny. Scoping it to CwF SUBAGENT calls delivers that — the
    # main agent's Bash is never denied, so the repair path is always open, which
    # is also what makes it safe for this plugin to have no repeat-bypass hatch.
    #
    # Evidence (Task 241, measured against a live build, not assumed): a Bash
    # PreToolUse payload from a subagent carries `agent_id` and `agent_type`;
    # the same payload from the main agent carries neither.
    #
    # KNOWN LIMITATION, stated because it bounds what this plugin can promise:
    # those fields are undocumented harness surface. Should a future build stop
    # supplying them, every call reads as main-agent and this plugin abstains —
    # it fails OPEN despite being fail-closed. That is the safe direction for the
    # user (no lockout) and the unsafe direction for the protection (silently
    # absent). It cannot be closed here; denying on absence would brick the main
    # agent's Bash on a harness upgrade, which is strictly worse.
    # THE GATE ORDER IS PINNED, and each position has a reason. One test per
    # ordering claim:
    #   1. is_cwf_subagent_call — scope. Nothing below may fire for the main
    #                           agent or a non-CwF subagent.
    #   2. unusable layer     — what is permitted is not known, whatever the other
    #                           layers hold.
    #   3. nothing enabled    — no permit can admit anything, whatever the command.
    #   4. no command         — nothing to judge.
    #   5. pre-filter         — refuse composition before any allow-matching, so
    #                           no permit can admit a composed command.
    #   6. over-cap           — cannot be judged, so cannot be admitted.
    #   7. allow-on-match     — the ordinary path.
    return verdict_abstain(PLUGIN_ID) unless is_cwf_subagent_call($payload);

    my @unusable = @{ ($state && $state->{unusable}) || [] };
    return verdict_deny(PLUGIN_ID, join(' ', (map { unusable_text(@$_{qw(provenance state)}) } @unusable),
                                             UNUSABLE_REASON), 'plugin')
        if @unusable;

    my $rules = ($state && ref $state->{rules} eq 'ARRAY') ? $state->{rules} : [];

    return verdict_deny(PLUGIN_ID, NOTHING_ENABLED_REASON, 'plugin') unless @$rules;

    my $ti  = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    my $cmd = (ref $ti eq 'HASH') ? $ti->{command} : undef;
    # Nothing to judge is not a violation — an unparseable payload shape is the
    # hook's fail-open business, not a reason to deny.
    return verdict_abstain(PLUGIN_ID) unless defined $cmd && !ref $cmd && length $cmd;

    if (defined(my $why = shell_composition($cmd))) {
        return verdict_deny(PLUGIN_ID, PREFILTER_REASON . " (refused: $why)", 'plugin');
    }

    return verdict_deny(PLUGIN_ID, OVERSIZE_REASON, 'plugin')
        if length($cmd) > CWF::ToolCheck::MAX_CMD_BYTES();

    for my $rule (@$rules) {
        my $cref = defined $rule->{perl} ? compile_perl($rule->{perl}) : undef;
        return verdict_abstain(PLUGIN_ID) if rule_matches($rule, $cmd, $cref, $ctx || {});
    }

    return verdict_deny(PLUGIN_ID, DENY_REASON, 'plugin');
}

1;
