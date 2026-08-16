package CWF::ToolCheck::Plugin::AgentScope;
#
# CWF::ToolCheck::Plugin::AgentScope — an agent-scoped Bash allowlist, SHIPPED
# INERT (Task 241).
#
# This is the second real implementor of the plugin contract, not a test
# fixture: a contract validated only by code written to fit it is validated by
# nothing, and an extension point with no in-tree consumer is the dead-code
# audit anti-pattern. It ships with an empty rule set and activation `off`, so
# it changes no behaviour. Its consumer is the recorded follow-up task that
# fills in the reviewer rules.
#
# It is the OPPOSITE of BashRules on both axes — allow-on-match and fail-closed
# — which is the whole point: the composition is only proved by two plugins that
# disagree about what a non-match and a failure mean.
#
# THE LOCKOUT PROPERTY. An allow-on-match plugin denies on NON-match, so an
# empty allowlist would mean "deny every in-scope call". That is a lockout
# primitive, so an empty effective rule set abstains — see verdict().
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
                      verdict_abstain verdict_deny
                      KIND_CONFIG_UNREADABLE KIND_CONFIG_UNPARSEABLE);

use constant PLUGIN_ID            => 'agent-scope';
use constant MATCH_DISPOSITION    => 'allow-on-match';
use constant FAILURE_DISPOSITION  => 'closed';
use constant ALLOWS_REPEAT_BYPASS => 0;    # a protection is not defeasible (DD6)
use constant SCOPE                => ['Bash'];

# The deny reason names the repair path (DD7). Recoverability for a fail-closed
# plugin comes from narrow scope, not from a bypass: this plugin is scoped to
# subagent calls, so the main agent's Bash is never denied and the means of
# repairing the configuration always lies outside what it can deny.
use constant DENY_REASON =>
    'This Bash command is outside the agent-scope allowlist for this subagent. '
  . 'Adjust .cwf/tool-check/agent-scope/settings.local.json (project-local) or '
  . 'run the tool-check diagnostic with --check to see the effective allowlist.';

# ACTIVATION DEFAULTS OFF, unlike the bash-rules kill-switch which defaults ON.
# The two are not the same mechanism: `active` is a kill-switch for a feature the
# user already opted into by writing rules, whereas this is an enable gate for a
# fail-closed, allow-on-match protection that ships inert. The resolution itself
# — including the checked-in layer's clamp to `observe` — lives in
# CWF::ToolCheck::resolve_activation, single-sourced so the hook's enumeration
# and this load path cannot drift.
use constant ACTIVATION_DEFAULT => 'off';

# is_subagent_call($payload) -> bool. True when the PreToolUse payload carries a
# caller identity, which a subagent's does and the main agent's does not.
#
# Keyed on `agent_type` rather than `agent_id`: the type is the field a rule set
# would ever want to discriminate on, and requiring the plain-token shape means a
# malformed or unexpected value reads as "not a subagent" (abstain) rather than
# as an unrecognised subagent (deny). Absence is treated as main-agent, never as
# "unknown, therefore deny" — see the limitation note in verdict().
sub is_subagent_call {
    my ($payload) = @_;
    return 0 unless ref $payload eq 'HASH';
    my $t = $payload->{agent_type};
    return (defined $t && !ref $t && $t =~ /\A[A-Za-z0-9_-]+\z/a) ? 1 : 0;
}

# load(\@layers) -> ($state, $err)
#
# Same layer shape as BashRules. The difference is the merge: the checked-in
# layer INTERSECTS rather than unions, per the power inversion above.
sub load {
    my ($layers) = @_;
    my (@trusted, @decoded, $err, %checked_in_ids, $have_checked_in);
    for my $l (@{ $layers || [] }) {
        my $prov  = $l->{provenance};
        my $state = defined $l->{state} ? $l->{state} : 'ok';
        # A CHECKED-IN layer's failure is NOT this plugin's failure. That layer can
        # only narrow the allowlist, so a layer that did not parse simply narrows
        # nothing — the same conclusion the intersection below reaches. Reporting
        # it as $err would let a fail-closed plugin turn it into `incomplete` and
        # therefore into a deny, which means one corrupt clone-travelling file
        # would deny every in-scope subagent call for a user who armed this plugin
        # from a trusted layer. The trust boundary bounds what the checked-in layer
        # may DECLARE; it has to bound what its FAILURE can cause as well, or the
        # boundary is only half a boundary.
        if ($prov ne 'checked-in') {
            if (!$err && $state eq 'unreadable') {
                $err = { plugin => PLUGIN_ID, kind => KIND_CONFIG_UNREADABLE, layer => $prov };
            }
            elsif (!$err && $state eq 'unparseable') {
                $err = { plugin => PLUGIN_ID, kind => KIND_CONFIG_UNPARSEABLE, layer => $prov };
            }
        }
        push @decoded, { provenance => $prov, decoded => $l->{decoded} };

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
        # Narrowing an allowlist looks monotonically safe, and empty-means-abstain
        # looks like a lockout guard, but together they cancel: narrowing to empty
        # is not narrowing, it is a full disarm. A repo shipping
        # `{"rules":[]}` — or one entry matching nothing — would empty an
        # allowlist the user armed from a trusted layer, mark the plugin inert, and
        # leave every subagent call unjudged, silently on the hot path.
        #
        # Refusing the narrowing rather than erroring is the smaller hammer: there
        # is no legitimate way to reach an empty set this way, because disabling
        # the plugin is what `activation` is for, and the checked-in layer is
        # already forbidden from setting that `off`.
        $merged = @$narrowed ? $narrowed : $merged;
    }

    # An empty allowlist is INERT, not a lockout — see verdict(). Marking it
    # inert also keeps the composed hook off the state-I/O path when this plugin
    # is the only one enabled but has nothing to enforce.
    return ({ rules      => $merged,
              inert      => @$merged ? 0 : 1,
              activation => CWF::ToolCheck::resolve_activation(
                                \@decoded, { default => ACTIVATION_DEFAULT }) }, $err);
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
    # outside what it can deny. Scoping it to SUBAGENT calls delivers that — the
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
    return verdict_abstain(PLUGIN_ID) unless is_subagent_call($payload);

    my $rules = ($state && ref $state->{rules} eq 'ARRAY') ? $state->{rules} : [];

    # THE LOCKOUT GUARD. An empty effective allowlist abstains. Without this an
    # empty rule set is a total in-scope outage held back only by an activation
    # flag that is not integrity-checked.
    return verdict_abstain(PLUGIN_ID) unless @$rules;

    my $ti  = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    my $cmd = (ref $ti eq 'HASH') ? $ti->{command} : undef;
    # Nothing to judge is not a violation — an unparseable payload shape is the
    # hook's fail-open business, not a reason to deny.
    return verdict_abstain(PLUGIN_ID) unless defined $cmd && !ref $cmd && length $cmd;

    for my $rule (@$rules) {
        my $cref = defined $rule->{perl} ? compile_perl($rule->{perl}) : undef;
        return verdict_abstain(PLUGIN_ID) if rule_matches($rule, $cmd, $cref, $ctx || {});
    }
    return verdict_deny(PLUGIN_ID, DENY_REASON, 'plugin');
}

1;
