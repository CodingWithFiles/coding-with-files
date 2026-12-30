package CWF::ToolCheck::Plugin::TrustFiles;
#
# CWF::ToolCheck::Plugin::TrustFiles - denies an agent's Bash call that names
# one of the privacy trust files (Task 317):
#   ~/.cwf/privacy/          the owner's acceptance ledger
#   ~/.cwf/settings.json     can select an external scanner
#   .privgrep-allow          the acceptance record, as a path component anywhere
# and one that passes cwf-history-scrub's --reseal-broken, which seals records
# whose seals were broken: an acknowledgement only the owner may give. Task 319
# adds the session transcripts (~/.claude/projects).
# Task 322 adds the review run records (migrated, discarded, blank), Task 324 the
# waiver seal, Task 339 the hook that runs a command on the owner's Yes, Task
# 340 `git push --no-verify`, which skips the release check, Task 347
# cwf-privacy-accept, which records the owner's answer to a privacy finding, and
# Task 353 the merge that widens the user's list of commands for CwF's subagents.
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
  . '~/.cwf/settings.json, or .privgrep-allow). Only the owner changes these, by answering '
  . 'a question about a privacy finding or in their own terminal. If the name only appears in text (a commit '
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

# Task 324 (c- D5): the waiver seal is the owner's. At the default signing level
# this is a convention, not a control: plain git can write the same commit.
my $SEAL_WAIVE_RE = qr{cwf-seal\s+waive(?!$COMP)};
use constant SEAL_WAIVE_REASON =>
    'cwf-seal waive is the owner\'s. For a range, ask them as .cwf/docs/skills/security-review.md, '
  . '"Putting an owner choice", says: a Yes runs it. Otherwise, or if that fails, print the line for '
  . 'them to type in their own terminal (! .cwf/scripts/command-helpers/cwf-seal waive <num> <letter> --end=<sha>, or for a '
  . 'task\'s start: waive <num> start --start=<sha> --end=<sha>). '
  . 'If the name only appears in text, reword it or pass the text in a file.';

# Task 339: the hook takes its word for the owner's answer from its input, so an
# agent that starts it can make one up. Its test, <name>.t, stays usable.
my $TAP_RE = qr{(?<!$COMP)posttooluse-owner-tap(?!$COMP)};
use constant TAP_REASON =>
    'This command names the hook that acts on the owner\'s answer to a question. Only Claude Code '
  . 'starts it, after the owner has answered. To work on the file, name its directory instead, or use '
  . 'the Read and Edit tools. If the name only appears in text, reword it or pass the text in a file.';

# Task 347: --tap takes the owner's answers from its input, so an agent that runs
# it can make them up.
my $ACCEPT_RE = qr{(?<!$COMP)cwf-privacy-accept(?!$COMP)};
use constant ACCEPT_REASON =>
    'This command names cwf-privacy-accept, which records the owner\'s answer to a privacy finding. Put the '
  . 'finding to them as .cwf/docs/skills/security-review.md, "Putting a privacy finding to the owner", says: '
  . 'their answer runs it. Otherwise they type it in their own terminal. To work on the file, name its '
  . 'directory instead, or use the Read and Edit tools. If the name only appears in text, reword it or pass '
  . 'the text in a file.';

# Task 353: the merge changes which commands CwF's subagents may run.
my $MERGE_RE = qr{(?<!$COMP)merge-agent-scope(?!$COMP)};
use constant MERGE_REASON =>
    'This command names merge-agent-scope, which changes the user\'s own list of Bash commands for CwF\'s '
  . 'reviewers. Only the user runs it. Print the line for them to type in their own terminal '
  . '(! .cwf/scripts/command-helpers/tool-check-seed merge-agent-scope). If the name only appears in text, '
  . 'reword it or pass the text in a file.';

# Task 340: whether a command has a `git push` that skips the release check. One
# walk over its words, not a pattern, so that a long command stays cheap. Git
# takes a shortened long option, so --no-veri counts too.
sub _skips_release_check {
    my ($cmd) = @_;
    for my $one (split /[;|\n]|(?<!>)&(?!>)/, $cmd) {
        my $at = '';    # '', 'git', 'option' (the next word may be its value) or 'push'
        for my $w (split /[\s()`]+/, $one) {
            if ($at eq 'push') { return 1 if $w =~ /\A--no-veri(?:f|fy)?\z/ }
            elsif ($at && $w eq 'push') { $at = 'push' }
            elsif ($at && $w =~ /\A-/)  { $at = 'option' }
            elsif ($w =~ m{(?:\A|/)git\z}) { $at = 'git' }
            else { $at = $at eq 'option' ? 'git' : '' }
        }
    }
    return 0;
}
use constant PUSH_REASON =>
    'git push --no-verify skips the release check (.cwf/docs/glossary.md#release-check), which only the '
  . 'owner may do, in their own terminal. Push without the flag; if a hook refuses, report what it said. '
  . 'If the text only appears in a message, reword it or pass it in a file.';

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
  . 'They are the owner\'s record of the session, so no tool call may read or change them '
  . 'by Bash. If the path only appears in text, reword it or pass the text in a file. '
  . 'Otherwise, report what you needed instead.';

# The shell rejoins quoted or escaped pieces (--reseal-"broken", .privgrep-'allow',
# $'…'), so every rule also matches the command with its quotes, backslashes and
# a `$` before a quote removed. Any other expansion (a variable, an escape inside
# $'…', a command substitution, a script file) still evades it: see the
# TrustFiles limits in security-review.md.
sub _unquoted { my ($cmd) = @_; return ($cmd =~ s/\$(?=['"])//gr) =~ tr/'"\\//dr }

# No layer is read: the rules are the code below, so the plugin is never inert.
sub load { return { inert => 0 } }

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
        return verdict_deny(PLUGIN_ID, SEAL_WAIVE_REASON, 'plugin') if $c =~ $SEAL_WAIVE_RE;
        return verdict_deny(PLUGIN_ID, TAP_REASON, 'plugin') if $c =~ $TAP_RE;
        return verdict_deny(PLUGIN_ID, ACCEPT_REASON, 'plugin') if $c =~ $ACCEPT_RE;
        return verdict_deny(PLUGIN_ID, MERGE_REASON, 'plugin') if $c =~ $MERGE_RE;
        return verdict_deny(PLUGIN_ID, RUN_RECORD_REASON, 'plugin') if $c =~ $RUN_RECORD_RE;
    }
    # The shell joins a continued line before it reads quotes.
    my $joined = $cmd =~ s/\\\n//gr;
    return verdict_deny(PLUGIN_ID, PUSH_REASON, 'plugin')
        if _skips_release_check($joined) || _skips_release_check(_unquoted($joined));
    return verdict_abstain(PLUGIN_ID);
}

1;
