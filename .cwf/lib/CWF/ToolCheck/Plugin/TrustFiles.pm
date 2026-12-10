package CWF::ToolCheck::Plugin::TrustFiles;
#
# CWF::ToolCheck::Plugin::TrustFiles - denies an agent's Bash call that names
# one of the privacy trust files (Task 317):
#   ~/.cwf/privacy/          the owner's acceptance ledger
#   ~/.cwf/settings.json     can select an external scanner
#   .privgrep-allow          the acceptance record, as a path component anywhere
# and one that passes cwf-history-scrub's --reseal-broken, which seals records
# whose seals were broken: an acknowledgement only the owner may give. Task 319
# adds the session transcripts (~/.claude/projects) and the disposition
# recorder's owner route (--owner-route and its staged owner-route-*.sh scripts).
# Task 322 adds the review run records (migrated, discarded, blank).
# Any Bash call may ask for the sandbox to be bypassed, which a classifier can
# approve, so the sandbox alone does not keep a session out of these files.
#
# NOT BashRules: a repeated identical command bypasses its denies, and a layer's
# `active: false` disarms it. Here, as AgentScope: ALLOWS_REPEAT_BYPASS is 0; the
# rules are fixed in code, so the plugin is never inert; it reads no layer, so no
# layer rule replaces it; and ALWAYS_ON makes the hook skip activation, so no
# layer's `activation` turns it off.
#
# LIMITS, stated in .cwf/docs/skills/security-review.md: the hook fails open
# (killed, unregistered, or erroring, it allows); it matches the protected name
# as written, so any other way to reach the file evades it (a shell expansion
# beyond plain quoting, a relative or dot-segment path, a parent directory, a
# script file); and its script lives in the repository a session can edit
# (hash-checked by validate, not at call time). Beyond it, the
# owner accepted relying on model guardrails, pending evidence (Task 317).
# The owner's own `!` commands are not tool calls, so owner routes are unaffected.
#
use strict;
use warnings;
use utf8;
use CWF::ToolCheck qw(verdict_abstain verdict_deny);

use constant PLUGIN_ID            => 'trust-files';
use constant MATCH_DISPOSITION    => 'deny-on-match';
use constant FAILURE_DISPOSITION  => 'closed';
use constant ALLOWS_REPEAT_BYPASS => 0;
use constant ALWAYS_ON            => 1;
use constant SCOPE                => ['Bash'];

# A fixed text: it names no file that would lift the rule.
use constant DENY_REASON =>
    'This command names a privacy trust file (the acceptance ledger under ~/.cwf/privacy, '
  . '~/.cwf/settings.json, or .privgrep-allow). Only the owner changes these, with '
  . 'cwf-privacy-accept in their own terminal. If the name only appears in text (a commit '
  . 'message, a note), reword it or pass the text in a file (e.g. --message-file). '
  . 'Otherwise, report what you needed instead.';

# A path component character: what may not sit right before or after a name.
my $COMP = '[A-Za-z0-9._-]';

# The home spellings: ~, $HOME, ${HOME} (each optionally quoted), and the literal
# home directories (the user database's and $HOME's).
sub _home_alt {
    my @lit = grep { defined && m{\A/} && length > 1 }
              ((getpwuid $>)[7], $ENV{HOME});
    my %seen;
    my $lit = join '|', map { quotemeta(s{/+\z}{}r) } grep { !$seen{$_}++ } @lit;
    return '(?:~|\$HOME|\$\{HOME\}' . (length $lit ? "|$lit" : '') . ')';
}

sub _home_re {
    my $home = _home_alt();
    return qr{(?<!$COMP)["']?$home["']?/+\.cwf/+(?:privacy(?!$COMP)|settings\.json(?!$COMP))};
}

# Task 319: the session transcripts, under ~/.claude/projects in every home
# spelling or under $CLAUDE_CONFIG_DIR/projects. A dialog decision is verified
# from them, so a command that names them could forge one.
sub _transcript_re {
    my $home = _home_alt();
    my $cfg  = '(?:\$CLAUDE_CONFIG_DIR|\$\{CLAUDE_CONFIG_DIR\})';
    return qr{(?<!$COMP)["']?(?:$home["']?/+\.claude|$cfg["']?)/+projects(?!$COMP)};
}

use constant RESEAL_REASON =>
    'This command passes --reseal-broken, which seals records whose seals did not verify. '
  . 'Only the owner gives that acknowledgement, by running the command in their own terminal. '
  . 'If the flag only appears in text (a commit message, a note), reword it or pass the text '
  . 'in a file. Otherwise, give the owner the command to run.';

my $ALLOW_RE  = qr{(?<!$COMP)\.privgrep-allow(?!$COMP)};
# The scrub takes no abbreviations (no_auto_abbrev) and only the `--` prefix
# (prefix_pattern), so Getopt::Long reads one spelling of the flag; the `-` and
# `+` prefixes it takes by default are denied too, in case that changes.
my $RESEAL_RE = qr{(?<!$COMP)[-+]+reseal-broken(?!$COMP)};

# Task 319: the owner route of cwf-record-code-review-disposition records an
# owner's choice; the owner runs it with `!`, which is not a tool call. Same
# shape as the reseal flag (the recorder also takes only `--`). The staged
# owner-route scripts are named too; a copy under another name is the residual
# security-review.md states.
my $OWNER_ROUTE_RE  = qr{(?<!$COMP)[-+]+owner-route(?!$COMP)};
my $OWNER_SCRIPT_RE = qr{(?<!$COMP)owner-route-[^\s/'"]*\.sh(?!$COMP)};

# Task 322 (D6): the phase-level run records of the review layout, each sealed
# only by an unkeyed digest. A copy of CWF::TaskState::run_record_names(), kept in
# step by t/trust-files.t: a hook on every Bash call does not load TaskState.
our @RUN_RECORD_NAMES = qw(blank discarded migrated);
my $RUN_RECORD_ALT = join '|', map { quotemeta } @RUN_RECORD_NAMES;
my $RUN_RECORD_RE  = qr{(?<!$COMP)(?:plan|changeset)-reviews/+[^\s/'"]+/+(?:$RUN_RECORD_ALT)(?!$COMP)};

use constant RUN_RECORD_REASON =>
    'This command names a review run record (migrated, discarded or blank under a '
  . 'plan-reviews or changeset-reviews phase directory). Only CwF\'s helpers write '
  . 'these, and the owner\'s route (cwf-review-round-discard) runs in '
  . 'the owner\'s own terminal. Read one with the Read tool; if the path only appears in '
  . 'text, reword it or pass the text in a file. Otherwise, report what you needed instead.';

use constant TRANSCRIPT_REASON =>
    'This command names a Claude Code session transcript (under ~/.claude/projects). '
  . 'CwF verifies the owner\'s answers from these, so no tool call may read or change them '
  . 'by Bash. If the path only appears in text, reword it or pass the text in a file. '
  . 'Otherwise, report what you needed instead.';

use constant OWNER_ROUTE_REASON =>
    'This command takes the owner route (--owner-route, or a staged owner-route script), '
  . 'which records a choice only the owner makes. Put the choice to the owner as a question '
  . '(see "Putting an owner choice" in .cwf/docs/skills/security-review.md), or give them '
  . 'the command to run in their own terminal. If the name only appears in text, reword it '
  . '(for a commit message, use git commit -F <file>). Never run the owner route from a file.';

# The shell rejoins quoted or escaped pieces (--reseal-"broken", .privgrep-'allow',
# $'…'), so every rule also matches the command with its quotes, backslashes and
# a `$` before a quote removed. Any other expansion (a variable, an escape inside
# $'…', a command substitution, a script file) still evades it: see the
# TrustFiles limits in security-review.md.
sub _unquoted { my ($cmd) = @_; return ($cmd =~ s/\$(?=['"])//gr) =~ tr/'"\\//dr }

# No layer is read: the rules are the code below, so the plugin is never inert.
sub load { return ({ inert => 0 }, undef) }

sub verdict {
    my ($state, $payload) = @_;
    my $ti  = ref $payload eq 'HASH' ? $payload->{tool_input} : undef;
    my $cmd = ref $ti eq 'HASH' ? $ti->{command} : undef;
    return verdict_abstain(PLUGIN_ID) unless defined $cmd && !ref $cmd && length $cmd;
    my $home = _home_re();
    for my $c ($cmd, _unquoted($cmd)) {
        return verdict_deny(PLUGIN_ID, DENY_REASON, 'plugin') if $c =~ $home || $c =~ $ALLOW_RE;
    }
    for my $c ($cmd, _unquoted($cmd)) {
        return verdict_deny(PLUGIN_ID, RESEAL_REASON, 'plugin') if $c =~ $RESEAL_RE;
    }
    my $transcript = _transcript_re();
    for my $c ($cmd, _unquoted($cmd)) {
        return verdict_deny(PLUGIN_ID, TRANSCRIPT_REASON, 'plugin') if $c =~ $transcript;
        return verdict_deny(PLUGIN_ID, OWNER_ROUTE_REASON, 'plugin')
            if $c =~ $OWNER_ROUTE_RE || $c =~ $OWNER_SCRIPT_RE;
        return verdict_deny(PLUGIN_ID, RUN_RECORD_REASON, 'plugin') if $c =~ $RUN_RECORD_RE;
    }
    return verdict_abstain(PLUGIN_ID);
}

1;
