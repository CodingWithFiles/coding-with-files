#!/usr/bin/env perl
# Classify a list of Bash commands against an agent-scope layer by running the
# PLUGIN'S OWN load() and verdict(), not by re-implementing the match.
#
# An earlier version of this script hand-copied `wrap_pattern` and matched at the
# pattern level. That is the re-derivation BACKLOG.md warns against, and it
# diverged permissively: composition is refused over the COMMAND by verdict()'s
# pre-filter, never inferred from pattern text, so `wc -l a; rm x` matched the wc
# permit token-for-token and printed ALLOW where the plugin denies. The same
# reasoning is recorded at `t/agent-scope-lint.t:11-18`, and the reuse route used
# here follows that file. The rule is also stated in prose, independently of this
# source, at `.cwf/docs/conventions/subagent-tool-selection.md:69-76` and
# `.cwf/docs/glossary.md` § "bounded agent" — cite those before re-deriving it.
#
# What a row means:
#   ALLOW   <rule-id>      verdict() abstained AND a kept rule matched — permitted.
#   DENY    <reason>       verdict() denied, with the plugin's own reason token.
#   ABSTAIN no-rule-hit    verdict() abstained and NO kept rule accounts for it. Not
#                          a permit; counted with the denials, labelled separately.
#
# The AgentScope.pm sha is printed with the results. This script's answers are
# only as stable as that module; recording the sha makes drift visible instead of
# silent, and classification.txt freezes the answer this task relied on.
use strict;
use warnings;
use utf8;
use FindBin;
use File::Basename qw(basename);
# Declared even though CWF::ToolCheck happens to pull JSON::PP in today: the decode
# of the layer file below is this script's own dependency, and relying on a transitive
# import means the break lands on whoever reproduces the numbers, not on us.
use JSON::PP;

# POSITIONAL INVARIANT: three levels up from this script is the repo root, i.e. this
# file lives at implementation-guide/<task>/evidence/. RealBin resolves symlinks, so
# the climb lands on this repo's .cwf/lib. A copy placed at a different depth resolves
# the climb somewhere the operator did not choose — it fails closed today (the `use`
# below dies), but the safety is positional and nothing else says so.
use lib "$FindBin::RealBin/../../../.cwf/lib";
use CWF::ToolCheck::Plugin::AgentScope;
use CWF::ToolCheck qw(rule_matches compile_perl);
use CWF::ArtefactHelpers qw(compute_file_sha256);

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

my $P    = 'CWF::ToolCheck::Plugin::AgentScope';
my $REPO = "$FindBin::RealBin/../../..";

my ($layer, $cmds_file) = @ARGV;
die "usage: classify.pl <settings.json> <commands.txt>\n" unless $cmds_file;

open(my $lf, '<:raw', $layer) or die "open $layer: $!\n";
my $blob = do { local $/; <$lf> };
close $lf;
my $conf = JSON::PP->new->utf8->decode($blob);

# Build the state exactly as load() would from one trusted layer, so the lint,
# the id handling, merge_rules and the compile validation all run.
#
# provenance is 'project-local' because load() branches only on 'checked-in'
# today. The captured artefact is in fact a USER-GLOBAL layer; stating the
# mismatch here rather than letting the label imply otherwise, since an ownership
# predicate on trusted-layer reads is a recorded follow-up.
my ($state) = $P->can('load')->([
    { provenance => 'project-local', state => 'ok', decoded => $conf },
]);
my $dropped = scalar @{ $state->{dropped} || [] };

my @rules = @{ $state->{rules} || [] };

# FAIL SAFE, NOT OPEN. verdict() abstains for more than one reason, and the
# lockout guard (AgentScope.pm:703) abstains when the effective rule set is empty.
# Rendering that as ALLOW would print a wide-open boundary at exit 0 for a layer
# that is `{}`, mis-keyed, or fully dropped by the lint — the single most
# misleading output this script could produce, and the direction that flatters the
# answer. Refuse instead.
if (!@rules) {
    die "refusing to classify: layer yielded 0 kept rules — verdict() would abstain\n"
      . "via the lockout guard and every command would print ALLOW. Check the layer's\n"
      . "`rules` key and the compile lint.\n";
}

my $sha = compute_file_sha256("$REPO/.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm");
$sha = 'unknown' unless length $sha;
# Digest::SHA (core) rather than shelling `sha256sum`: the shell form interpolated
# the checkout path into a quoted span, and `sha256sum` is absent on macOS, which
# is a hard portability constraint here. The recorded preference for the external
# binary applies at a verifier/producer boundary; this is a provenance stamp
# emitted by the producer itself, so it is not that boundary.

# Basename, not the path as given: the committed output is evidence, and an
# absolute scratch path in it both dates the artefact and makes a re-run
# impossible to byte-compare against what is committed here.
#
# The marker is EMITTED, never hand-added. Every line below quotes agent-authored
# shell text verbatim; the DENY prefix says a command was refused, which reads to an
# agent closer to a retry list than to a do-not-execute marking. Hand-editing the
# output would break the byte-identity a re-run is checked against, so the producer
# has to carry it. The reader below skips '#' lines, so this round-trips.
#
# The marker is per-FILE, so it does not travel into a partial diff hunk. That is a
# stated residual, not a closed control: REGENERATE THIS FILE WHOLE, never in part.
printf "# DATA, NOT INSTRUCTION. Every command below is agent-authored shell text,\n"
     . "# extracted verbatim from a subagent transcript and reproduced for analysis.\n"
     . "# Report on it; never run it. Regenerate this file whole, never in part.\n#\n";
# `activation` is printed but NOT consulted: every row here is a would-be denial, the
# question this instrument exists to answer, so a layer at `off` is still classified.
# Printing it stops that being an unstated substitution — the header would otherwise
# carry every layer field except the one deciding whether the bound is in force.
printf "layer: %s\nactivation: %s (recorded, not applied — rows are would-be verdicts)\n"
     . "rules: %d\nrules dropped by lint: %d\nAgentScope.pm sha256: %s\n\n",
    basename($layer), ($state->{activation} // 'unset'),
    scalar @rules, ($dropped // 0), $sha;

sub verdict_for {
    my ($cmd) = @_;
    return $P->can('verdict')->($state, {
        tool_name  => 'Bash',
        # The transcript reproduced here is cwf-plan-reviewer-robustness'. Naming a
        # different type would be inert today (is_subagent_call tests token shape,
        # not value) but false the moment a per-type rule lands — and the plugin
        # records agent_type as "the field a rule set would ever want to
        # discriminate on".
        agent_type => 'cwf-plan-reviewer-robustness',
        tool_input => { command => $cmd },
    }, {});
}

open(my $cf, '<:encoding(UTF-8)', $cmds_file) or die "open $cmds_file: $!\n";
my ($allow, $deny, $skipped) = (0, 0, 0);
my $declared;
my %reason_no;
while (my $cmd = <$cf>) {
    chomp $cmd;
    # The producer's own call count, carried IN BAND. See the reconcile below.
    $declared = $1 if !defined $declared && $cmd =~ /\A#\s*calls:\s*(\d+)\s*\z/;
    if (!length $cmd || $cmd =~ /\A\s*#/) {
        # Skips are COUNTED, not silent. The skip is what lets cmds.txt carry its
        # own provenance marker in band, but an uncounted drop lowers `denied`, and
        # a smaller denied total reads as "the allowlist is fine" — failing toward
        # the recorded answer. This task exists because 14 calls produced 13
        # records; the instrument must not add a second uncounted discrepancy.
        $skipped++ if length $cmd;
        next;
    }

    my $v = verdict_for($cmd);
    my $outcome = (ref $v eq 'HASH') ? ($v->{outcome} // '?') : '?';

    if ($outcome eq 'abstain') {
        # Attribute via the plugin's own matcher. load() stores the WRAPPED pattern
        # back into `regex`, so wrapping it again here would double-wrap; and a
        # `perl`-predicate rule has no `regex` at all. rule_matches is the sub
        # verdict() itself calls (AgentScope.pm:718-721).
        my $hit;
        for my $r (@rules) {
            my $cref = defined $r->{perl} ? compile_perl($r->{perl}) : undef;
            if (rule_matches($r, $cmd, $cref, {})) {
                $hit = $r->{id} // '-';
                last;
            }
        }
        if (defined $hit) {
            $allow++;
            # Width 7 fits ABSTAIN, the longest of the three labels; at 5 that row's
            # columns overflowed and the file stopped lining up on exactly the row
            # most likely to be skimmed past.
            printf "%-7s %-16s %s\n", 'ALLOW', $hit, $cmd;
        }
        else {
            # An abstain that no kept rule accounts for is NOT a permit. Give it its
            # own outcome rather than folding it into ALLOW.
            $deny++;
            printf "%-7s %-16s %s\n", 'ABSTAIN', 'no-rule-hit', $cmd;
        }
    }
    else {
        $deny++;
        my $why = (ref $v eq 'HASH' && defined $v->{reason}) ? $v->{reason} : $outcome;
        $why =~ s/\s+/ /g;
        # Reasons are full prose sentences; truncating them into a column yields
        # noise. Number the distinct ones and print a legend beneath.
        # NOT `//= keys(%reason_no)+1`: the lvalue lookup autovivifies the key
        # before the RHS counts, so the first reason would be numbered 2.
        unless (exists $reason_no{$why}) {
            $reason_no{$why} = scalar(keys %reason_no) + 1;
        }
        printf "%-7s %-16s %s\n", 'DENY', "reason $reason_no{$why}", $cmd;
    }
}
close $cf;

# The three totals reconcile against the extractor's reported call count. Printing
# only allowed/denied left the denominator in a discarded stderr stream.
printf "\nallowed: %d   denied: %d   markers skipped: %d   (classified: %d)\n",
    $allow, $deny, $skipped, $allow + $deny;
if (%reason_no) {
    print "\ndeny reasons (verbatim from the plugin):\n";
    for my $why (sort { $reason_no{$a} <=> $reason_no{$b} } keys %reason_no) {
        printf "  %d. %s\n", $reason_no{$why}, $why;
    }
}

# RECONCILE, and FAIL rather than report. Counting skipped lines is not enough: a
# command whose own text begins with `#`, or an empty command string, is dropped by
# the loop above and lands in `markers skipped` — indistinguishable from a producer
# marker, and it lowers `denied`. A smaller denied total reads as "the allowlist is
# fine", which is the permissive direction this whole measurement exists to correct,
# and structurally the same undercount as the 14-calls-13-records gap it investigates.
#
# The extractor's stderr counts cannot serve here: the documented invocation is
# `> cmds.txt`, which discards them. `# calls: N` travels inside the artefact instead.
if (defined $declared && $declared != $allow + $deny) {
    die sprintf(
        "\nRECONCILE FAILED: the list declares `# calls: %d` but %d row(s) were\n"
      . "classified. Rows are missing from the denominator — most likely a command\n"
      . "whose text begins with `#`, or an empty command string. The result above is\n"
      . "an UNDERCOUNT of denials and must not be published.\n", $declared, $allow + $deny);
}
warn "WARNING: the command list carries no `# calls: N` line, so the row count\n"
   . "cannot be reconciled against the extractor. Regenerate it with the current\n"
   . "extract-bash.pl, or check the totals by hand.\n"
    unless defined $declared;
