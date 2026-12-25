package CWF::ToolCheck::Plugin::BashRules;
#
# CWF::ToolCheck::Plugin::BashRules — the Bash guidance rules, expressed as a
# plugin (Task 241).
#
# This is a THIN WRAPPER, deliberately. Every judgement still lives in
# CWF::ToolCheck with its signatures unchanged, so t/tool-check.t and
# t/pretooluse-bash-tool-check.t are unaffected (FR6). What this file adds is
# only the plugin contract: the four disposition constants, the scope, and the
# load/verdict pair the composed hook calls.
#
# Dispositions (DD1) are `use constant` values HERE, in code, and are readable
# from no configuration file. That closes the disposition threat outright rather
# than bounding it: if no layer can express a disposition, a hostile checked-in
# layer cannot configure allow-on-match + fail-closed.
#
# POSIX-only project; core Perl modules only. `use utf8` is unconditional by
# project convention, not gated on current file content.
#
use strict;
use warnings;
use utf8;
use CWF::ToolCheck qw(load_layer merge_rules compile_perl rule_matches
                      resolve_active trusted_layers
                      verdict_abstain verdict_deny);

use constant PLUGIN_ID            => 'bash-rules';
use constant MATCH_DISPOSITION    => 'deny-on-match';
use constant FAILURE_DISPOSITION  => 'open';      # a tool-check must NEVER brick Bash
use constant ALLOWS_REPEAT_BYPASS => 1;           # the "we're not always right" hatch
use constant SCOPE                => ['Bash'];

# Activation defaults ON, unlike a fail-closed or allow-on-match plugin. This is
# DD4's "no new activation mechanism": the hook stays unconditionally registered
# and this plugin keeps its existing, already-shipped governance — inert when no
# rules are present, plus the `active` kill-switch. Introducing an off-defaulting
# enable gate would have silently disarmed every existing install whose rules
# live in .cwf/tool-check/bash/settings.json, with no new config key.
use constant ACTIVATION_DEFAULT => 'enforce';

# load(\@layers) -> $state
#
# @layers are { provenance, path, decoded, state } in low -> high precedence
# order, as the hook's single read pass produced them. An unusable layer has no
# `decoded`, so it contributes nothing while every other layer applies; --check
# reports it.
sub load {
    my ($layers) = @_;
    my (@loaded, @decoded);
    for my $l (@{ $layers || [] }) {
        my $prov = $l->{provenance};
        push @decoded, { provenance => $prov, decoded => $l->{decoded} };
        push @loaded,  load_layer($l->{decoded}, $prov);   # undef decoded -> []
    }
    # The kill-switch is resolved over the TRUSTED layers only (project-local >
    # user-global; checked-in excluded), single-sourced in CWF::ToolCheck so the
    # hook, the seed helper and this plugin cannot drift.
    my $merged = merge_rules(\@loaded);
    # The user's own rules are matched first. The plugin has one time limit for all
    # its rules, and a slow rule in the checked-in layer would otherwise use it up
    # before a rule of the user's could deny.
    my @rules = ((grep { $_->{provenance} ne 'checked-in' } @$merged),
                 (grep { $_->{provenance} eq 'checked-in' } @$merged));
    my $active = resolve_active(trusted_layers(\@decoded));
    # `inert` is the hook's signal that this plugin has nothing to judge, so the
    # composed hook can skip ALL state I/O — preserving today's strict no-op when
    # no rule files exist anywhere (NFR1, and t/pretooluse-bash-tool-check.t's
    # "identical to the hook being absent").
    return { rules  => \@rules,
             active => $active,
             inert  => (@rules && $active) ? 0 : 1 };
}

# verdict($state, $payload, $ctx) -> verdict hash.
#
# First-match-wins over the merged rules. The reason is the matched rule's
# `guidance` VERBATIM — never a reflected tool_input value.
#
# The caller MUST invoke this in a child it can kill: compile_perl runs BEGIN{}
# blocks at compile time, and that hazard is contained by the kill, not by
# anything here.
sub verdict {
    my ($state, $payload, $ctx) = @_;
    my $rules = ($state && ref $state->{rules} eq 'ARRAY') ? $state->{rules} : [];
    return verdict_abstain(PLUGIN_ID) unless @$rules;          # inert: strict no-op
    return verdict_abstain(PLUGIN_ID) unless $state->{active}; # kill-switch

    my $ti  = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    my $cmd = (ref $ti eq 'HASH') ? $ti->{command} : undef;
    return verdict_abstain(PLUGIN_ID) unless defined $cmd && !ref $cmd && length $cmd;

    for my $rule (@$rules) {
        my $cref = defined $rule->{perl} ? compile_perl($rule->{perl}) : undef;
        next unless rule_matches($rule, $cmd, $cref, $ctx || {});
        return verdict_deny(PLUGIN_ID, $rule->{guidance}, $rule->{provenance});
    }
    return verdict_abstain(PLUGIN_ID);
}

1;
