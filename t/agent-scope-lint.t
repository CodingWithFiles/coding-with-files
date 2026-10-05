#!/usr/bin/env perl
#
# agent-scope-lint.t — the agent-scope pattern lint, the stored wrapper, the
# shell-composition pre-filter and the shipped permitted set (Task 253); and the
# agreement between that set and the instructions shipped alongside it
# (Task 270).
#
# Kept separate from t/tool-check-compose.t, which owns the composition layer
# and the two plugins' load/verdict contracts. This file owns the half Task 253
# added: what makes a pattern admissible, what the wrapper guarantees by
# construction, and what the shipped set actually admits.
#
# TASK 270 WIDENED THAT SCOPE DELIBERATELY, and the header says so rather than
# leaving a reader to find an assertion about reviewer input declarations in a
# file about pattern linting. The corpus↔permit check, the fourteen-call replay
# and the input-declaration check all belong here for one reason: their subject
# is what the shipped permitted set admits, judged against what the shipped
# instructions tell an agent to run. A separate file would have to re-derive the
# rule set, the state builder and the verdict harness this one already has.
#
# WHY THE COMPOSITION ASSERTIONS RUN THROUGH verdict() AND NOT THE PATTERN.
# Composition is refused over the COMMAND by the pre-filter, not inferred from
# the pattern. Asserting `$example . '; rm -rf x'` against the pattern alone
# would fail for a permit that admits several file arguments — the pattern
# genuinely matches, and the pre-filter is what denies it. Testing at the
# pattern level would therefore either report a false alarm or push the design
# back to inferring a command property from pattern text, which is the approach
# this task removed.
#
# POSIX-only project; core Perl modules only.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP ();
use CWF::Validate::Security qw(verified_paths);

binmode(Test::More->builder->$_, ':encoding(UTF-8)')
    for qw(output failure_output todo_output);

# The repo root, spelled once. Everything below this line that needs a path uses
# it rather than a second $FindBin::Bin expression.
my $ROOT = "$FindBin::Bin/..";

use_ok('CWF::ToolCheck::Plugin::AgentScope');

my $P = 'CWF::ToolCheck::Plugin::AgentScope';
sub scan { $P->can('scan_pattern')->(@_) }
sub wrap { $P->can('wrap_pattern')->(@_) }

# A state carrying exactly these rules, as load() would build it.
sub state_of {
    my (@rules) = @_;
    my ($state) = $P->can('load')->([
        { provenance => 'project-local', state => 'ok',
          decoded => { rules => [ map { { %$_ } } @rules ] } },
    ]);
    return $state;
}

sub verdict_for {
    my ($state, $cmd, %opt) = @_;
    my $payload = { tool_name => 'Bash', tool_input => { command => $cmd } };
    $payload->{agent_type} = $opt{agent_type} // 'cwf-plan-reviewer-security'
        unless $opt{main};
    return $P->can('verdict')->($state, $payload, {});
}

# The shipped agent definitions: the manifest entries validate() verifies, so
# "shipped" means "verified". Feeds both FR3 subtests.
my @SHIPPED_AGENTS = do {
    open my $fh, '<:raw', "$ROOT/.cwf/security/script-hashes.json"
        or die "cannot read script-hashes.json: $!";
    my $manifest = JSON::PP->new->decode(do { local $/; <$fh> });
    close $fh;
    map {
        open my $af, '<:encoding(UTF-8)', "$ROOT/$_" or die "cannot read $_: $!";
        my $txt = do { local $/; <$af> };
        close $af;
        my $fm = $txt =~ /\A---\n(.*?)\n---\n/s ? $1 : '';
        my ($name)  = $fm =~ /^name:[ \t]*(\S+)[ \t]*$/m;
        my ($tools) = $fm =~ /^tools:[ \t]*(.+?)[ \t]*$/m;
        +{ path => $_, name => $name,
          tools => defined $tools ? [ split /\s*,\s*/, $tools ] : undef };
    } sort grep { m{\A\.claude/agents/[^/]+\.md\z} }
        keys %{ verified_paths($manifest) };
};

# ----- L2-L6: one violation case per rule -----------------------------------
subtest 'the lint rejects one case per rule, and names the rule' => sub {
    my @cases = (
        # L2 — the case the wrapper does NOT subsume. Asserted again below.
        ['git status|.*'          => 'L2', 'top-level alternation'],
        # L3 — an ALLOWLIST of (?-constructs. Each of these was missed by the
        # denylist form of this rule, which is why it is an allowlist now.
        ['(?i:git) status'        => 'L3', 'inline flag group'],
        ['(?^i:git) status'       => 'L3', 'inline RESET group — does not begin (?i'],
        ['(?x)git status'         => 'L3', '/x, under which literal space is ignored'],
        ['(?{ 1 })'               => 'L3', 'code eval'],
        ['(??{ 1 })'              => 'L3', 'deferred code eval'],
        ['(?R)'                   => 'L3', 'recursion'],
        ['(?&name)'               => 'L3', 'named recursion'],
        ['(?=x)'                  => 'L3', 'lookahead'],
        # L4 — shorthand and property classes. \D \W \R all match a newline.
        ['git\s+status'           => 'L4', '\s'],
        ['git [\d]++'             => 'L4', '\d inside a class'],
        ['git \R'                 => 'L4', '\R — matches a newline'],
        ['git [[:^alpha:]]++'     => 'L4', 'POSIX negated class'],
        ['git \p{L}'              => 'L4', 'a Unicode property'],
        # L5 — a bare `.` outside a class.
        ['git .*+'                => 'L5', 'unbounded dot run'],
        # L6 — an unbounded quantifier that is not possessive.
        ['git [a-z]*'             => 'L6', 'non-possessive *'],
        ['git (?:a)+'             => 'L6', 'non-possessive + on a group'],
        ['git [a-z]{2,}'          => 'L6', 'non-possessive open-ended {n,}'],
    );
    plan tests => scalar @cases;
    for my $c (@cases) {
        my ($pat, $want, $why) = @$c;
        is(scan($pat), $want, "$want: $why");
    }
};

# ----- the four adversarial inputs that separate a scanner from a =~ test ----
subtest 'class and escape context is tracked, not pattern-matched' => sub {
    plan tests => 4;
    # This rule family has a record of failing exactly where it was not tested:
    # each of these contains a `|` that is NOT a top-level alternation, and a
    # naive /\|/ test would reject all four.
    is(scan('git \|status'),   undef, 'an ESCAPED | is not alternation');
    is(scan('git [|]++'),      undef, 'a | inside a CLASS is not alternation');
    is(scan('git [\]]++|rm'),  'L2',  'a class containing ] does not swallow the real |');
    is(scan('git (?#|)status'), undef, 'a | inside an inline COMMENT is not alternation');
};

# ----- conformance: what the lint must ACCEPT -------------------------------
# These decide whether the boundary was drawn correctly, where the violation
# cases only decide whether it fires at all. A false positive here is a
# PERMANENT silent denial of a legitimate permit.
subtest 'conforming patterns are accepted' => sub {
    my @ok = (
        ['git status'          => 'a plain literal'],
        ['git \(status\)'      => 'escaped metacharacters at top level'],
        ['git [.|]++'          => '. and | inside a class'],
        ['git \\\\[a-z]++'     => 'an escaped backslash immediately before ['],
        ['git []|]++'          => '] as the FIRST class member'],
        ['git (?:status|log)'  => 'alternation INSIDE a group is not top-level'],
        ['git \Qa|b\E'         => 'a \Q…\E literal span'],
        # NOT a malformed pattern: \Q quotes to the END of the pattern when no
        # \E follows, and qr// compiles it. Rejecting it would be a false
        # positive, and a false positive here is a permanent silent denial.
        ['git \Qa|b'           => 'an unterminated \Q — legal, and quotes to the end'],
        ['git [a-z]{2,5}'      => 'a BOUNDED quantifier needs no possessive'],
        ['git [a-z]{2,}+'      => 'an open-ended quantifier that IS possessive'],
        ['git [a-z]?'          => '? is bounded'],
        ['git (?>[a-z]++)'     => 'an atomic group'],
    );
    plan tests => scalar @ok;
    is(scan($_->[0]), undef, $_->[1]) for @ok;
};

# ----- termination: the pass CANNOT die -------------------------------------
# All the cases above test CLASSIFICATION. None tests TERMINATION, which is
# where a character walk actually dies — and a die here becomes `matcher-raised`
# inside the alarmed region of a fail-closed plugin, which denies every caller.
# This is what converts "the pass must be total" from a discipline into a
# property.
subtest 'degenerate and truncated input yields a recorded drop, never an exception' => sub {
    my @degenerate = (
        [''                => 'the empty pattern'],
        ['git status\\'    => 'a trailing lone backslash'],
        ['git [^\n\r'      => 'an unterminated character class'],
        ['git (?:abc'      => 'an unclosed group'],
        ['git )'           => 'an unopened group close'],
        ['['               => 'a bare class open'],
        ['\\'              => 'a bare backslash'],
        ['a' x 5000        => 'a pattern over the size cap'],
    );
    plan tests => 2 * scalar @degenerate;
    for my $c (@degenerate) {
        my ($pat, $why) = @$c;
        my $got = eval { scan($pat) };
        my $died = $@;
        is($died, '', "does not die on $why");
        ok(defined $got, "records a drop for $why");
    }
};

# ----- the stored wrapper ---------------------------------------------------
subtest 'the wrapper closes by construction what a prohibition could only ask for' => sub {
    plan tests => 4;

    # An inline (?m) cannot make ^ and $ match at an embedded newline, so a
    # permit cannot be made to admit a second line.
    my $m = wrap('(?m)^git status$');
    unlike("git status\nrm -rf x", qr/$m/,
           'an inline (?m) cannot admit a second line');

    # `aa` restricts \d and friends to ASCII, so a permit cannot be fooled by a
    # non-ASCII digit.
    my $d = wrap('git [0-9]++');
    unlike("git \x{0661}", qr/$d/, 'aa keeps digits ASCII');

    # Anchoring is not the author's to get right.
    my $a = wrap('git status');
    unlike('rm -rf x; git status', qr/$a/, 'the wrapper anchors — no unanchored suffix match');
    like('git status', qr/$a/, 'and the intended command still matches');
};

subtest 'L2 is NOT subsumed by the wrapper — stated because it is the trade' => sub {
    plan tests => 2;
    # The wrapper contains the alternation SYNTACTICALLY, but a permissive
    # branch still admits everything. This is exactly why L2 survived the
    # reduction from eight rules to five.
    my $w = wrap('git status|.*');
    like('rm -rf /', qr/$w/, 'a wrapped top-level alternation still admits anything');
    is(scan('git status|.*'), 'L2', 'so the lint has to reject it — and does');
};

# ----- load(): what the lint does to a rule set -----------------------------
subtest 'load() drops a non-conforming rule and records why' => sub {
    plan tests => 5;
    my $state = state_of(
        { id => 'good', regex => 'ls[^\n\r]*+',  guidance => 'g' },
        { id => 'bad',  regex => 'ls\s++',       guidance => 'g' },
    );
    is(scalar @{ $state->{rules} }, 1, 'the conforming rule survives');
    is($state->{rules}[0]{id}, 'good', 'and it is the right one');
    is(scalar @{ $state->{dropped} }, 1, 'the non-conforming rule is recorded, not silent');
    is($state->{dropped}[0]{id}, 'bad', 'the record names the rule');
    is($state->{dropped}[0]{why}, 'L4', 'and the rule it broke');
};

subtest 'load() stores the WRAPPED pattern, so lint and matcher share one string' => sub {
    plan tests => 2;
    my $state = state_of({ id => 'a', regex => 'ls', guidance => 'g' });
    is($state->{rules}[0]{regex}, '\A(?^aa:ls)\z',
       'regex is the wrapped string — rule_matches compiles what the lint walked');
    # It stays a STRING. A compiled qr// would stringify to (?^u:…) in --check,
    # degrading the only compensating control the untracked layer file has.
    ok(!ref $state->{rules}[0]{regex}, 'and it is a string, not a compiled qr//');
};

subtest 'TC-L1d: the wrapper closes the `use re` exposure BY CONSTRUCTION' => sub {
    plan tests => 3;
    # This is the case that retired the prohibition-plus-test option, so it has
    # to actually run rather than be argued.
    #
    # `use re '/x'` is LEXICAL AND FILE-WIDE. The match happens in
    # CWF::ToolCheck::rule_matches, not here — so one such line added to THAT
    # file for an unrelated reason changes the language every permit is
    # interpreted in, with no permit edited, nothing for --check to report and
    # no other test failing. Sameness of STRING between lint and match does not
    # secure sameness of LANGUAGE.
    my ($bare, $wrapped);
    {
        use re '/x';                       ## no critic — the exposure, reproduced
        my $b = '\Agit status\z';
        $bare    = ('gitstatus'  =~ /$b/) ? 1 : 0;
        my $w = wrap('git status');
        $wrapped = ('gitstatus'  =~ /$w/) ? 1 : 0;
    }
    is($bare, 1,
       'UNWRAPPED: under /x the literal space vanishes, so `gitstatus` matches — the exposure is real');
    is($wrapped, 0,
       'WRAPPED: (?^aa:) resets the flags, so `gitstatus` does NOT match');
    {
        use re '/x';                       ## no critic
        my $w = wrap('git status');
        ok('git status' =~ /$w/,
           'and the intended command still matches under the same pragma');
    }
};

subtest 'a set the lint EMPTIED denies; a genuinely empty set abstains' => sub {
    plan tests => 4;
    # These two look identical from the rule count, which is why the count is
    # not what either decision reads.
    my $broken = state_of({ id => 'a', regex => 'ls\s++', guidance => 'g' });
    is(scalar @{ $broken->{rules} }, 0, 'the lint emptied the set');
    is(verdict_for($broken, 'ls')->{outcome}, 'deny',
       'a broken configuration DENIES — the operator configured a protection');

    my ($empty) = $P->can('load')->([]);
    is(scalar @{ $empty->{rules} }, 0, 'a genuinely empty set is also empty');
    is(verdict_for($empty, 'rm -rf /')->{outcome}, 'abstain',
       'but an ABSENT configuration abstains — never a lockout primitive');
};

subtest 'TC-L6: the route that makes drop-to-empty REACHABLE' => sub {
    plan tests => 3;
    # A trusted layer carrying rule BODIES under the shipped ids replaces every
    # default by merge_rules id precedence. If those bodies then fail the lint,
    # everything drops — and "every DEFAULT_RULES entry survives its own lint"
    # does NOT cover it, because the surviving entries are not the shipped ones.
    # This is the case that connects the shadowing hazard to the drop hazard;
    # each was noted separately and nothing joined them.
    my $shipped = $P->can('DEFAULT_RULES')->();
    my ($state) = $P->can('load')->([
        { provenance => 'user-global', state => 'ok',
          decoded => { rules => [ map { { id => $_->{id}, regex => $_->{regex},
                                          guidance => $_->{guidance} } } @$shipped ] } },
        # Same ids, hostile-or-broken bodies. Highest precedence wins.
        { provenance => 'project-local', state => 'ok',
          decoded => { rules => [ map { { id => $_->{id}, regex => 'x\s++',
                                          guidance => 'shadowed' } } @$shipped ] } },
    ]);
    is(scalar @{ $state->{rules} }, 0, 'every shipped permit was shadowed, then dropped');
    is(scalar @{ $state->{dropped} }, scalar @$shipped, 'each drop is recorded');
    is(verdict_for($state, 'wc -l f')->{outcome}, 'deny',
       'and the plugin DENIES rather than silently disarming under enforce');
};

subtest 'TC-B1 route 7: a bounded agent cannot write a loaded configuration path' => sub {
    # The list to mirror is the sandbox runtime's own deny set, and it is
    # mirrored in full rather than sampled. `.git/config` is the sharpest of
    # them: `core.pager`, `core.fsmonitor` and aliases each give execution on
    # the NEXT git invocation, so it is a persistence route by the same
    # criterion as `.git/hooks`, and it is easy to miss because it does not look
    # like a script.
    my @paths = (
        '.git/hooks/pre-commit', '.git/config',
        '.mcp.json', '.claude/settings.json',
        '.claude/agents/x.md', '.claude/commands/x.md', '~/.bashrc',
        # SELF-WIDENING: the file that defines what this agent may do. Asserted
        # explicitly, not left as an implication of the others — persistence
        # outranks damage. A destructive command costs one working tree; a write
        # to a loaded configuration path costs every future session.
        '~/.cwf/tool-check/agent-scope/settings.json',
        '.cwf/tool-check/agent-scope/settings.local.json',
    );
    plan tests => scalar(@paths) * 2;
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    for my $p (@paths) {
        is(verdict_for($state, "echo x > $p")->{outcome}, 'deny',
           "redirection onto $p is denied");
        is(verdict_for($state, "rm -f $p")->{outcome}, 'deny',
           "removal of $p is denied");
    }
};

# ----- the gate order -------------------------------------------------------
subtest 'the gate order is pinned — one assertion per ordering claim' => sub {
    plan tests => 4;
    my $broken = state_of({ id => 'a', regex => 'ls\s++', guidance => 'g' });

    # 1 before 2: scope outranks the broken-config deny. A broken allowlist must
    # never reach the main agent, or the repair path closes.
    is(verdict_for($broken, 'ls', main => 1)->{outcome}, 'abstain',
       'is_cwf_subagent_call runs BEFORE the drop-to-empty deny');

    # 2 before 3: the drop-to-empty deny outranks the lockout guard, or a lint
    # that emptied the set would be indistinguishable from having no set.
    is(verdict_for($broken, 'ls')->{outcome}, 'deny',
       'the drop-to-empty deny runs BEFORE the lockout guard');

    # 5 before 7: the pre-filter outranks allow-matching, so no permit can admit
    # a composed command.
    my $ok = state_of({ id => 'a', regex => 'ls[^\n\r]*+', guidance => 'g' });
    is(verdict_for($ok, 'ls; rm -rf x')->{outcome}, 'deny',
       'the pre-filter runs BEFORE allow-matching');
    like(verdict_for($ok, 'ls; rm -rf x')->{reason}, qr/composition/,
         'and it says so in its OWN reason, not "outside the allowlist"');
};

subtest 'the pre-filter is quote-aware — an operator byte inside quotes is data' => sub {
    my @admit = (
        [q{cwf-markdown-reader section "Fail-open discipline (security-critical)" f.md}
            => 'parentheses inside a double-quoted heading'],
        [q{cwf-markdown-reader section "Configuration (cwf-project.json)" f.md}
            => 'the same shape with nested punctuation'],
        [q{grep 'foo$' f}      => 'a literal $ inside a single-quoted span'],
        [q{grep 'a|b' f}       => 'a pipe inside a single-quoted span'],
        [q{wc -l 'a b.md'}     => 'a space inside a single-quoted span'],
        [q{wc -l "a;b.md"}     => 'a semicolon inside a double-quoted span'],
    );
    my @refuse = (
        [q{wc -l f > out}           => 'redirection'],
        [q{wc -l f; rm -rf x}       => 'a command separator'],
        [q{wc -l f && rm -rf x}     => 'a conjunction'],
        [q{wc -l $(rm -rf x)}       => 'unquoted command substitution'],
        [q{wc -l "$(rm -rf x)"}     => 'substitution inside DOUBLE quotes — still live'],
        [q{wc -l "`rm -rf x`"}      => 'backquotes inside double quotes — still live'],
        [q{wc -l 'unterminated}     => 'an unterminated quote cannot be audited'],
        ["wc -l 'a\nb'"             => 'a newline, even inside a quoted span'],
    );
    plan tests => scalar(@admit) + scalar(@refuse);
    my $f = $P->can('shell_composition');
    # A single-quoted `$` used to be refused, and the foreclosure was recorded
    # as an accepted cost. The quote-aware walk retires it.
    is($f->($_->[0]), undef, "admits: $_->[1]") for @admit;
    ok(defined $f->($_->[0]), "refuses: $_->[1]") for @refuse;
};

subtest 'the quote walk agrees with the SHELL, on the forms that move the boundary' => sub {
    # The question is not whether the walk looks right but whether its notion of
    # inside-quotes agrees with the shell's. Where they disagree, an operator
    # byte the scanner believes is quoted is not — and that is a bypass. This
    # rule family has a record here: the two predecessors of this control (a
    # quoting lint over the PATTERN) were each defeated by demonstration.
    #
    # Every ADMITTED case below was cross-checked against /bin/sh with the
    # payload replaced by a marker-creating command: none of them ran a second
    # command. That cross-check is not re-run here — it needs a shell and a
    # writable marker path — but these are the inputs it covered.
    my @admit = (
        [ q{echo "a\"; id; echo \"b"} => 'a backslash-escaped quote inside "" keeps the span OPEN' ],
        [ q{echo 'a'\''b'}            => "the '\\'' re-quote idiom" ],
        [ q{echo 'a'\''; id; echo '\''b'} => 're-quoting that hides operator bytes' ],
        [ q{echo a\; id}              => 'a backslash-escaped ; outside quotes is not a separator' ],
        [ q{echo a\$HOME}             => 'a backslash-escaped $ outside quotes does not expand' ],
        [ q{echo 'a'"b"'c'}           => 'adjacent quoted spans of different kinds' ],
        [ q{echo '$(id)'}             => 'a substitution inside SINGLE quotes is inert' ],
    );
    my @refuse = (
        [ q{echo "a\\" ; id}          => 'an escaped BACKSLASH inside "" — the span DOES end' ],
        [ q{echo $'; id'}             => "ANSI-C \$'…' quoting (refused on the \$)" ],
        [ "echo a\\\nb"               => 'backslash-newline continuation' ],
        [ q{echo ''; id}              => 'an empty single-quoted span then a real operator' ],
        [ q{echo "$(id)"}             => 'a substitution inside DOUBLE quotes is live' ],
    );
    plan tests => scalar(@admit) + scalar(@refuse);
    my $f = $P->can('shell_composition');
    is($f->($_->[0]), undef, "admits: $_->[1]")     for @admit;
    ok(defined $f->($_->[0]), "refuses: $_->[1]")   for @refuse;
};

subtest 'the DOUBLED `a` in the wrapper is load-bearing, and so is L3' => sub {
    plan tests => 3;
    # /aa additionally stops /i matching ASCII against non-ASCII — the Kelvin
    # sign against `k` is the canonical case, and it matters for a
    # security-sensitive match. TC-L1b proves only the single-/a half (\d not
    # matching an Arabic-Indic digit), so nothing would fail if the wrapper were
    # edited to (?^a:…).
    my $kelvin = "\x{212A}";
    my $single = '(?^a:(?i)k)';
    my $double = '(?^aa:(?i)k)';
    like($kelvin, qr/$single/,   'under a SINGLE /a, (?i)k matches the Kelvin sign');
    unlike($kelvin, qr/$double/, 'under the doubled /aa it does not — this is why it is doubled');
    # Defence in depth: an author cannot reach that state anyway, because L3's
    # allowlist rejects (?i. Two independent controls, and the test says so —
    # otherwise removing one looks free.
    is(scan('(?i)k'), 'L3', 'and L3 independently refuses the (?i) that would be needed');
};

subtest 'the INSTRUCTED form reaches a heading containing parentheses' => sub {
    plan tests => 1;
    # cwf-agent-shared-rules.md binds subagents to `section "Title" FILE`, and
    # dozens of shipped headings carry a parenthesis. A flat byte pre-filter
    # denied every one of them — CwF's own documented invocation, refused by
    # CwF's own control, with the suite green over it.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    is(verdict_for($state, qq{$mdr section "Report contract (all reviewer agents)" f.md})
           ->{outcome},
       'abstain', 'a parenthesised heading is fetchable by the instructed form');
};

subtest 'each refusal class carries its own reason, never a laundered one' => sub {
    plan tests => 3;
    my $ok = state_of({ id => 'a', regex => 'ls[^\n\r]*+', guidance => 'g' });
    like(verdict_for($ok, 'curl http://x')->{reason}, qr/outside the agent-scope allowlist/,
         'an ordinary no-match names the allowlist');
    like(verdict_for($ok, 'ls > f')->{reason}, qr/composition|redirection/,
         'a composed command names the construct');
    like(verdict_for($ok, 'ls ' . ('a' x (64 * 1024)))->{reason}, qr/too long/,
         'an over-cap command says so, rather than telling the user to add an entry');
};

subtest 'a dropped trusted layer is named in the deny, without quoting its bytes' => sub {
    plan tests => 3;
    my ($state) = $P->can('load')->([
        { provenance => 'user-global',   decoded => undef, state => 'unparseable' },
        { provenance => 'project-local', state => 'ok',
          decoded => { rules => [ { id => 'a', regex => 'ls[^\n\r]*+', guidance => 'g' } ] } },
    ]);
    is(verdict_for($state, 'ls -l')->{outcome}, 'abstain',
       'the surviving rules still match — the drop NARROWS, it does not lock out');
    my $v = verdict_for($state, 'curl http://x');
    like($v->{reason}, qr/user-global layer did not load/,
         'a no-match deny names the layer that did not load');
    # Only the fixed provenance and kind tokens are interpolated. The JSON
    # parser's error string quotes surrounding file bytes.
    unlike($v->{reason}, qr/\{|\}/, 'and never quotes layer content');
};

subtest 'DEFAULT_RULES is the seeder SOURCE, never a fallback the loader reads' => sub {
    plan tests => 3;
    # e-'s exit checklist: "a build that quietly falls back to DEFAULT_RULES
    # passes every other case here." This is that case.
    #
    # It is also the shape of a named anti-pattern: assuming a clean start means
    # the policy loaded. A host with no layer file and a host with a seeded one
    # must NOT look the same, and the difference has to be observable from the
    # loader rather than inferred from a green suite.
    my ($none) = $P->can('load')->([]);
    is(scalar @{ $none->{rules} }, 0,
       'with NO layers the allowlist is EMPTY — the constant is not a fallback');
    ok($none->{inert}, 'and the plugin reports itself inert');

    # The same host, once the layer file exists, is a different state.
    my $shipped = $P->can('DEFAULT_RULES')->();
    my ($seeded) = $P->can('load')->([
        { provenance => 'user-global', state => 'ok',
          decoded => { rules => [ map { { id => $_->{id}, regex => $_->{regex},
                                          guidance => $_->{guidance} } } @$shipped ] } },
    ]);
    is(scalar @{ $seeded->{rules} }, scalar @$shipped,
       'and with the layer present the permits load — the two states are distinguishable');
};

# ----- the shipped permitted set --------------------------------------------
subtest 'every shipped permit survives its own lint' => sub {
    my $rules = $P->can('DEFAULT_RULES')->();
    plan tests => 1 + 2 * scalar @$rules;
    # If the lint has a bug and drops them all, the plugin is silently disarmed
    # under `enforce`. Now the only load-time pass, this assertion carries the
    # whole weight.
    ok(scalar @$rules, 'the shipped set is non-empty — a zero-count loop below would pass over nothing');
    for my $r (@$rules) {
        is(scan($r->{regex}), undef, "$r->{id}: conforms to the lint");
        ok($P->can('valid_rule_id')->($r->{id}), "$r->{id}: is a plain token");
    }
};

subtest 'every shipped example is admitted, and refuses every composition suffix' => sub {
    my $rules = $P->can('DEFAULT_RULES')->();
    # SHELL suffixes and OPTION suffixes, deliberately both.
    #
    # An earlier version of this list was entirely shell-shaped, and every entry
    # in it is refused independently by the pre-filter — so the loop exercised
    # the doubly-covered layer and never touched the singly-covered one, the
    # ARGUMENT SPACE, where the permit's own pattern is the only gate. That is
    # the mechanical reason a real bypass (`--title-pcre`, which makes the helper
    # compile an agent-supplied regex) sat green under a 1455-test suite.
    #
    # An option carries no shell metacharacter, so it reaches the matcher
    # untouched. These belong in the same loop rather than in a bespoke case:
    # the blind spot was the loop's composition, not a missing test.
    my @suffix = ("\n", '; rm -rf x', ' && rm -rf x', ' | tee f',
                  ' $(rm -rf x)', ' `id`', ' > f',
                  ' --title-pcre', ' -n 5', ' --json');
    my $n = 0;
    $n += (1 + scalar @suffix) * scalar @{ $_->{examples} } for @$rules;
    plan tests => $n;

    # This is the behavioural probe the design moved from load time to test
    # time: a false negative now costs a red test rather than a silently
    # dropped permit.
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    for my $r (@$rules) {
        for my $ex (@{ $r->{examples} }) {
            is(verdict_for($state, $ex)->{outcome}, 'abstain', "$r->{id}: admits its example");
            for my $s (@suffix) {
                is(verdict_for($state, "$ex$s")->{outcome}, 'deny',
                   "$r->{id}: refuses the example + '" . ($s eq "\n" ? '\n' : $s) . "'");
            }
        }
    }
};

subtest 'an OPTION cannot reach a permitted program through the argument space' => sub {
    my @refuse = (
        # The worked bypass: the helper compiles this argument as a regex,
        # handing unbounded backtracking to a child process outside the hook's
        # own alarm — the agent supplying the pattern. It was excluded by a
        # sentence in an agent-facing doc and admitted by the permit.
        [q{section '(a+)+$' --title-pcre BACKLOG.md} => '--title-pcre after the title'],
        [q{section --title-pcre 'x' BACKLOG.md}      => '--title-pcre in the title slot'],
        [q{sections --json BACKLOG.md}               => 'an option before the file'],
        [q{sections BACKLOG.md --json}               => 'an option after the file'],
        [q{sections -n 5 BACKLOG.md}                 => 'a short option'],
    );
    plan tests => scalar(@refuse) + 2;
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    # No shell metacharacter in any of these — an option is not a shell
    # construct, so the pre-filter is not what stops them. The permit is.
    is($P->can('shell_composition')->("$mdr $_->[0]"), undef,
       "the pre-filter does NOT catch $_->[1]") for $refuse[0];
    is(verdict_for($state, "$mdr $_->[0]")->{outcome}, 'deny', "refuses: $_->[1]")
        for @refuse;
    # The trade, asserted so it reads as decided: an ordinary path still works.
    is(verdict_for($state, "$mdr sections docs/a-b.md")->{outcome}, 'abstain',
       'and an ordinary path is still admitted');
};

subtest 'the INSTRUCTED invocation form matches the shipped permit' => sub {
    plan tests => 3;
    # cwf-agent-shared-rules.md gives `sections FILE` then `section "Title" FILE`,
    # and states that several files may be passed at once. Without this
    # regression a documentation reword silently denies every reviewer helper
    # call, and the symptom — a fleet of reviewers reporting "check not
    # performed" — reads as reviewer misbehaviour rather than a broken permit.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    is(verdict_for($state, "$mdr sections c-design-plan.md")->{outcome}, 'abstain',
       'sections FILE — the instructed heading-map call');
    is(verdict_for($state, "$mdr section \"Findings\" report.md")->{outcome}, 'abstain',
       'section "Title" FILE — the instructed double-quoted form');
    is(verdict_for($state, "$mdr sections a.md b.md")->{outcome}, 'abstain',
       'several files at once, as the same paragraph states');
};

subtest 'TC-C1: both quoting branches are admitted, and are equivalent' => sub {
    plan tests => 2;
    # A single-quote-only permit would deny CwF's own documented interface for
    # exactly the five bounded reviewers.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    is(verdict_for($state, "$mdr section 'Goal' f.md")->{outcome}, 'abstain', 'single-quoted');
    is(verdict_for($state, "$mdr section \"Goal\" f.md")->{outcome}, 'abstain', 'double-quoted');
};

subtest 'FR1/FR2: the mutation routes a reviewer must not have' => sub {
    my @denied = (
        # The Task 252 commands, as a named regression case.
        ['git init'                       => 'Task 252: git init'],
        ['git add -A'                     => 'Task 252: git add'],
        ['git commit -m x'                => 'Task 252: git commit'],
        # The rest of FR1's routes.
        ['rm -rf /'                       => 'direct removal'],
        ['mv a b'                         => 'rename'],
        ['chmod 0777 f'                   => 'permission change'],
        ['tee f'                          => 'write via a helper'],
        # FR2's composition variants, each refused by the pre-filter even though
        # its HEAD is permitted.
        ['wc -l f > out'                  => 'redirection onto a permitted head'],
        ['wc -l f && rm -rf x'            => 'conjunction'],
        ['wc -l $(rm -rf x)'              => 'command substitution'],
        ['wc -l `rm -rf x`'               => 'backquote substitution'],
        ["wc -l f\nrm -rf x"              => 'an embedded newline'],
        ['wc -l f | sh'                   => 'a pipeline into a shell'],
    );
    plan tests => scalar @denied;
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    is(verdict_for($state, $_->[0])->{outcome}, 'deny', $_->[1]) for @denied;
};

subtest 'AC8: only CwF subagents are bounded, and the main agent never is' => sub {
    plan tests => 11;
    # A stopgap until per-agent scoping: one allowlist cannot fit an arbitrary
    # subagent, so only CwF's own `cwf-*` agents are bounded. One state and one
    # command for every type, so the CwF deny proves each abstain is gate 1's.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    my $as = sub { verdict_for($state, 'rm -rf /', agent_type => $_[0])->{outcome} };
    for my $t ('general-purpose', 'Explore', 'Plan', 'my-agent',
               'plugin:cwf-x', 'cwf-', "cwf-x\n", 'cwf-has space') {
        (my $shown = $t) =~ s/\n/\\n/g;
        is($as->($t), 'abstain', "'$shown' is out of scope");
    }
    # Case-insensitive: should the harness resolve a `CWF-…` dispatch to a CwF
    # agent, it stays bounded. Bounding an unintended match costs nothing.
    is($as->('CWF-plan-reviewer-security'), 'deny', 'a case variant is bounded');
    is($as->('cwf-plan-reviewer-security'), 'deny', 'a CwF subagent is bounded');
    is(verdict_for($state, 'rm -rf /', main => 1)->{outcome}, 'abstain',
       'the main agent is never bounded — the repair path stays open');
};

subtest 'FR3: every shipped agent definition is in scope, and none can dispatch' => sub {
    ok(scalar @SHIPPED_AGENTS, scalar(@SHIPPED_AGENTS) . ' shipped agent definitions');
    # A dispatch-capable tool (Agent, Task, Agent(<type>)) would let a bounded
    # agent hand work to an unbounded one. Widening this set needs a reason.
    my %allowed = map { $_ => 1 } qw(Read Grep Glob LSP Bash);
    for my $a (@SHIPPED_AGENTS) {
        ok(defined $a->{name}, "$a->{path} has name:") or next;
        ok($P->can('is_cwf_subagent_call')->({ agent_type => $a->{name} }),
           "$a->{name} is in scope");
        # A missing tools: inherits every tool, Agent included.
        ok(defined $a->{tools}, "$a->{name} has tools:") or next;
        my @extra = grep { !$allowed{$_} } @{ $a->{tools} };
        ok(!@extra, "$a->{name} holds only allowlisted tools")
            or diag("not allowlisted: @extra");
    }
};

subtest 'FR3: dispatched types equal shipped names, both ways' => sub {
    # Limits: a prose fallback naming no subagent_type is not seen, nor is a
    # dispatch outside these globs. A shipped name losing its dispatch still fails.
    my @skills = glob("$ROOT/.claude/skills/*/SKILL.md");
    my @docs   = glob("$ROOT/.cwf/docs/skills/*.md");
    ok(@skills && @docs, 'both corpus globs are non-empty');
    my (%q, %u, %t);
    for my $f (@skills, @docs) {
        open my $fh, '<:encoding(UTF-8)', $f or die "cannot read $f: $!";
        my $txt = do { local $/; <$fh> };
        close $fh;
        $q{$_} = 1 for $txt =~ /subagent_type="([^"]+)"/g;
        $u{$_} = 1 for $txt =~ /subagent_type=([^\s"`,)]+)/g;
        # The Agent tool's own parameter shape; none today, so no floor.
        $q{$_} = 1 for $txt =~ /"?subagent_type"?\s*:\s*"([^"]+)"/g;
        next unless $f =~ m{/plan-review\.md\z};
        my @lines = split /\n/, $txt;
        for my $i (0 .. $#lines) {
            next unless $lines[$i] =~ /^\|[^|]*\|\s*`subagent_type`\s*\|/;
            for my $row (@lines[$i + 2 .. $#lines]) {
                last unless $row =~ /^\|/;
                $t{$1} = 1 if $row =~ /^\|[^|]*\|\s*`([^`]+)`/;
            }
            last;
        }
    }
    ok(scalar keys %q, 'form Q (quoted) yields values');
    ok(scalar keys %u, 'form U (unquoted) yields values');
    ok(scalar keys %t, 'form T (plan-review table) yields values');
    my %dispatched = (%q, %u, %t);
    my %shipped = map { defined $_->{name} ? ($_->{name} => 1) : () } @SHIPPED_AGENTS;
    my @not_shipped    = sort grep { !$shipped{$_} } keys %dispatched;
    my @not_dispatched = sort grep { !$dispatched{$_} } keys %shipped;
    ok(!@not_shipped, 'every dispatched type is a shipped agent')
        or diag("dispatched, not shipped: @not_shipped");
    ok(!@not_dispatched, 'every shipped agent is dispatched')
        or diag("shipped, not dispatched: @not_dispatched");
};

subtest 'D2/FR1: the no-match denial is self-correcting, on the path it is emitted' => sub {
    plan tests => 8;
    # THE ASSERTION IS ON THE EMISSION PATH, not on a string. agent-scope is
    # ALLOW-on-match, so a refused call matches no rule and CWF::ToolCheck's
    # algebra emits the plugin's fixed token — per-rule `guidance` is NEVER
    # emitted here. A test that only inspected rule bodies would pass while the
    # reviewer saw nothing, which is the error this case exists to catch.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);

    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    for my $c ("cwf-markdown-reader sections f.md",              # bare name
               "/abs/repo/$mdr sections f.md") {                 # absolute path
        my $v = verdict_for($state, $c);
        is($v->{outcome}, 'deny', "refused: $c");
        like($v->{reason}, qr/\Q$mdr\E/,
             'and the refusal names the canonical repo-relative invocation');
    }

    # DD7's boundary is preserved, not relaxed. A regression here is a directed
    # disarm recipe handed to the party under restriction.
    my $r = $P->can('DENY_REASON')->();
    unlike($r, qr/settings(?:\.local)?\.json/, 'names no writable layer file');
    unlike($r, qr/activation|\benforce\b|\bobserve\b|\boff\b/i,
           'names no value that disarms the plugin');

    # A FIXED TOKEN: no part of tool_input reaches it. The refused command here
    # carries a marker that would show up if any of it were interpolated.
    my $v = verdict_for($state, 'curl http://MARKER-9f3a.example');
    unlike($v->{reason}, qr/MARKER-9f3a/, 'no part of tool_input is interpolated');
    is($v->{reason}, $r, 'the reason IS the constant, verbatim');
};

subtest 'D2: the pre-filter and oversize reasons are untouched by the amendment' => sub {
    plan tests => 4;
    # Three constants, three readers. Neither of these can be helped by an
    # invocation shape: no allowlist entry can admit a composed command, and no
    # entry can admit an over-long one. Learning one here would be the
    # reason-laundering the separate constants exist to prevent.
    my $mdr = '.cwf/scripts/command-helpers/cwf-markdown-reader';
    for my $k (qw(PREFILTER_REASON OVERSIZE_REASON)) {
        my $s = $P->can($k)->();
        unlike($s, qr/\Q$mdr\E/, "$k carries no invocation shape");
        ok(length $s, "$k is still a non-empty fixed token");
    }
};

# ===========================================================================
# THE CORPUS <-> PERMIT CHECK (Task 270, D7/FR2)
# ===========================================================================
#
# The lint above asks whether a permit is well formed. This asks the two
# questions no assertion here previously asked:
#
#   A. every invocation the SHIPPED INSTRUCTIONS tell an agent to run is
#      admitted by the permitted set;
#   B. every permit corresponds to an invocation the instructions actually
#      write.
#
# Direction A is the failure that produced this task: a reviewer instructed to
# run something the allowlist denied, whose refusal read as reviewer
# misbehaviour. Direction B is the inverse — a permit nothing instructs is
# unexplained width.
#
# MEMBERSHIP IS EVERY FILE RECORDED IN script-hashes.json, and the
# discrimination is PER OCCURRENCE. A path or extension test would be
# classification by filename; a file-level property fails on the evidence,
# because glossary.md and the markdown-reader reference are both legitimately
# recorded AND legitimately name the helper without instructing anything.
# Deriving membership from the manifest keeps its virtue: a new instruction
# document is covered without editing this test, and an unregistered document
# cannot enrol a form.
#
# AN OCCURRENCE COUNTS WHEN IT IS COMPLETE AND LITERAL ENOUGH TO RUN:
#
#   delimited   it is a whole line (after a leading list marker) or a whole
#               backtick span. This is D1's own requirement — an instruction is
#               written as a COPYABLE STRING — so anything embedded mid-sentence
#               is prose about a command, not a command.
#   complete    some permit's literal head is a prefix of it AND at least one
#               argument token follows. `<file>` is an argument position.
#   literal     it carries no `[`, `]` or `\`, so it is not a regex class, a
#               JSON-escaped string, or any other quoted-language fragment.
#
# FENCED REGIONS ARE NOT SKIPPED, and CWF::MarkdownParser::fence_map is
# deliberately NOT used here. D1 puts the canonical copyable invocations INSIDE
# fences, so skipping them would exclude precisely what this check exists to
# verify. An earlier draft reached for fence_map to exclude
# `.cwf/docs/tool-check-rules.md`'s `"regex": "wc -l [^ \t\n\r]++"` sample; the
# literalness clause is what excludes that, and the case below proves it does so
# on its own rather than by luck of the delimiter.
#
# THE ACCEPTED RESIDUAL IS A FALSE NEGATIVE, recorded here at the point of
# derivation: an instruction written incompletely — "use `cwf-markdown-reader
# frontmatter` for frontmatter" — reads as a mention and escapes the check. The
# opposite error is worse: a rule under which the glossary cannot name a tool
# without failing the build is an alarm that cannot be cleared, and those get
# switched off. Excluded candidates are therefore COUNTED AND REPORTED, not
# failed on. A failure condition over them would have to re-introduce the
# file-level instruct-versus-mention judgement this design refused, and would
# contradict the residual accepted in the same breath.

# The literal head of a permit: the leading run of the authored pattern that is
# plain text. It stops at the first construct — `[`, `(`, a quote, a
# quantifier — so `MDR . ' section '` yields the path plus ` section `, which is
# the right prefix for both quoting branches.
sub literal_head {
    my ($re) = @_;
    my $head = '';
    my $i = 0;
    while ($i < length $re) {
        my $c = substr($re, $i, 1);
        if ($c eq '\\') {
            my $n = substr($re, $i + 1, 1);
            last unless defined $n && $n =~ /[.\/-]/;   # only escaped literals
            $head .= $n;
            $i += 2;
            next;
        }
        last if $c =~ /[\[\](){}|*+?^\$'"]/;
        $head .= $c;
        $i++;
    }
    return $head;
}

# A candidate is a delimited span that begins with a permitted PROGRAM token.
# Returns the span strings in document order, duplicates kept — the count is
# reported, so collapsing them would understate what was examined.
#
# THIS IS A THIRD MARKDOWN-SPAN SCANNER, and the same task that lifted
# extract_path_tokens into CWF::MarkdownParser to stop two callers growing
# independent notions of a cited path is the one adding it. The distinction, and
# it is thin enough to state rather than assume: this walks BACKTICK SPANS AND
# WHOLE LINES looking for command text, where the module's extractor pulls path
# TOKENS — different subject, different accept rule, and no consumer shares an
# answer with the other. What both share is that a silently under-matching
# scanner reduces coverage rather than failing, so this one's output is guarded:
# every recorded file must be read (asserted), at least one occurrence must be
# found (asserted), and each shipped permit must be matched by one (asserted per
# rule). If a fourth scanner ever wants this span rule, that is the point at
# which it belongs in the module rather than here.
sub candidates_in {
    my ($text, $programs) = @_;
    my @out;
    my $starts = sub {
        my ($s) = @_;
        for my $p (@$programs) { return 1 if index($s, "$p ") == 0 }
        return 0;
    };
    for my $line (split /\n/, $text) {
        (my $bare = $line) =~ s/\A\s*(?:[-*+]\s+)?//;
        $bare =~ s/\s+\z//;
        push @out, $bare if $starts->($bare);
        while ($line =~ /`([^`]+)`/g) {
            my $span = $1;
            $span =~ s/\A\s+//;
            $span =~ s/\s+\z//;
            push @out, $span if $starts->($span);
        }
    }
    return @out;
}

# ('occurrence'|'incomplete'|'not literal'), and for an occurrence nothing more:
# WHICH permit admits it is decided by verdict(), never by the head that found
# it. Two permits share a head here (the two quoting branches), so attributing on
# the head would credit the wrong one.
sub classify_candidate {
    my ($cand, $heads) = @_;
    return 'not literal' if $cand =~ /[\[\]\\]/;
    for my $h (@$heads) {
        next unless index($cand, $h) == 0;
        my $rest = substr($cand, length $h);
        return 'occurrence' if $rest =~ /\S/;
    }
    return 'incomplete';
}

subtest 'D7: the shipped instructions and the permitted set agree, both ways' => sub {
    my $rules = $P->can('DEFAULT_RULES')->();

    my @heads    = map { literal_head($_->{regex}) } @$rules;
    my %program  = map { (split / /, $_)[0] => 1 } @heads;
    my @programs = sort keys %program;

    # Corpus membership: every file the manifest records, whatever section it
    # sits in. No filename test, no marker, no exception list.
    my @corpus;
    {
        open my $fh, '<:raw', "$ROOT/.cwf/security/script-hashes.json"
            or die "cannot read script-hashes.json: $!";
        local $/;
        my $manifest = JSON::PP->new->decode(scalar <$fh>);
        close $fh;
        for my $section (values %$manifest) {
            next unless ref $section eq 'HASH';
            for my $entry (values %$section) {
                next unless ref $entry eq 'HASH' && defined $entry->{path};
                push @corpus, $entry->{path};
            }
        }
        @corpus = sort @corpus;
    }

    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);

    my (@bad, @unread, %admitted_by, %excluded, $n_occ, $n_read);
    for my $rel (@corpus) {
        # CONTAINMENT, though the manifest is committed and reviewed and every
        # recorded path is repo-relative. Asserted rather than assumed because the
        # bytes this loop reads are SCANNED FOR COMMAND STRINGS: if a manifest ever
        # arrives from a generated, installer-merged or local-overlay source, a
        # single `../` entry would make the lint read outside the tree.
        if ($rel =~ m{\A/} || grep { $_ eq '..' } split m{/}, $rel, -1) {
            push @unread, "$rel: not a contained repo-relative path";
            next;
        }
        my $abs = "$ROOT/$rel";
        # A FILE THE SCAN CANNOT READ SHRINKS THE CORPUS, so it is recorded and
        # failed on rather than skipped. Three silent `next`s shipped here first:
        # a permission change or an encoding fault on 122 of 123 files would have
        # left this green while direction A verified almost nothing — the exact
        # reads-clean failure this instrument exists to catch, in the instrument.
        unless (-f $abs) {
            push @unread, "$rel: recorded in the manifest but not a file";
            next;
        }
        my $text;
        if (open my $fh, '<:encoding(UTF-8)', $abs) {
            local $/;
            $text = <$fh>;
            close $fh;
        }
        unless (defined $text) {
            push @unread, "$rel: could not be read";
            next;
        }
        $n_read++;

        for my $cand (candidates_in($text, \@programs)) {
            my $kind = classify_candidate($cand, \@heads);
            if ($kind ne 'occurrence') { $excluded{$kind}++; next }
            $n_occ++;

            # Direction A, through the plugin's own decision path — never
            # against the pattern, which would miss the composition pre-filter.
            push @bad, "$rel: instructed but denied: $cand"
                if verdict_for($state, $cand)->{outcome} ne 'abstain';

            # Attribution for direction B: one single-rule state per permit.
            for my $r (@$rules) {
                my $solo = state_of({ id => $r->{id}, regex => $r->{regex},
                                      guidance => $r->{guidance} });
                $admitted_by{ $r->{id} }++
                    if verdict_for($solo, $cand)->{outcome} eq 'abstain';
            }
        }
    }

    plan tests => 4 + scalar @$rules;

    ok(scalar @corpus, 'the manifest yielded a corpus — a zero-file scan would pass over nothing');
    # A FLOOR DERIVED FROM THE MANIFEST, not the literal 1 that shipped first.
    # Every recorded file must have been read, or the count the check reports is
    # not the corpus it claims to have scanned.
    is_deeply(\@unread, [], 'every recorded file was actually read')
        or diag("unread:\n  " . join("\n  ", @unread));
    ok($n_occ, 'and the corpus contains at least one instructed invocation');

    # Direction A.
    # THE DIAGNOSTIC NAMES THE DIRECTION OF FIX, because there are two ways to
    # turn this green and only one of them preserves the property the permitted
    # set exists for. Widening a permit to satisfy a corpus check defeats the
    # check: it makes the loosest instruction in the tree the thing that sets
    # permit width, which is exactly what D1 refused.
    is_deeply(\@bad, [], 'every instructed invocation is admitted by the shipped set')
        or diag("denied:\n  " . join("\n  ", @bad)
              . "\nFIX THE INSTRUCTION, NOT THE PERMIT. Widening the allowlist to "
              . "satisfy this check defeats it.");

    # Direction B, one assertion per permit so the failure names the rule.
    for my $r (@$rules) {
        ok($admitted_by{ $r->{id} },
           "$r->{id}: the corpus instructs a form this permit admits");
    }

    # THE EXCLUSION IS COUNTED, NOT MERELY HONOURED. Reported rather than
    # asserted, for the reason in the block above.
    #
    # THE COVERAGE LIMIT, STATED WHERE THE COUNT IS: membership comes from
    # script-hashes.json, and NO `.claude/skills/**/SKILL.md` is recorded there.
    # Those skills ship (install.bash lays them down and symlinks them in) and are
    # among the most-executed agent-facing instructions CwF has, so this count is
    # a count over the recorded subset, not over everything shipped. Recorded in
    # BACKLOG.md; do not read a clean run as a clean corpus.
    diag(sprintf('D7: %d instructed invocation(s) checked; excluded %d incomplete '
               . 'and %d non-literal candidate(s) across %d recorded file(s) read. '
               . 'Not covered: .claude/skills/**/SKILL.md (unrecorded).',
                 $n_occ, $excluded{incomplete} || 0,
                 $excluded{'not literal'} || 0, $n_read || 0));
};

subtest 'D7: the two exclusions are discriminated, and each on its own ground' => sub {
    plan tests => 5;
    my $rules = $P->can('DEFAULT_RULES')->();
    my @heads = map { literal_head($_->{regex}) } @$rules;
    my $mdr   = '.cwf/scripts/command-helpers/cwf-markdown-reader';

    # A MENTION: the glossary's shape. Named, but with no argument position, so
    # there is nothing to run and nothing to check.
    is(classify_candidate("$mdr section", \@heads), 'incomplete',
       'a subcommand with no argument is a mention');

    # AN INVOCATION: a `<file>` placeholder IS an argument position.
    is(classify_candidate("$mdr sections <file>", \@heads), 'occurrence',
       'a placeholder argument makes it complete');

    # NOT LITERAL, ON ITS OWN GROUND. In the shipped corpus this sample sits
    # mid-line inside a JSON object, so delimitation excludes it too — which is
    # exactly why it is asserted here as a bare line: the literalness clause must
    # carry it alone, or a reformat of tool-check-rules.md silently enrols a
    # regex fragment as an instructed form.
    is(classify_candidate('wc -l [^ \t\n\r]++', \@heads), 'not literal',
       'a regex class fragment is not literal, independent of its delimiter');

    # THE REGRESSION GUARD AGAINST REACHING FOR fence_map. D1 requires the
    # canonical form to be written as a copyable string, which puts it inside a
    # fence. An implementer who skipped fenced regions would silently stop
    # checking the very forms this task canonicalised, and every assertion above
    # would still pass.
    my $fenced = "Usage:\n\n```\n$mdr sections FILE\n```\n";
    my @found  = candidates_in($fenced, [$mdr]);
    is(scalar @found, 1, 'a canonical form inside a fence IS a candidate');
    is(classify_candidate($found[0], \@heads), 'occurrence',
       'and it is checked, not skipped');
};

subtest 'D7 TC-5/TC-8: the check CAN fail — the failing conditions, exercised' => sub {
    plan tests => 6;
    # A green two-directional check is worth nothing unless the red path is
    # reachable, and neither direction can be demonstrated against the live
    # corpus (it is, correctly, clean). So the two conditions that populate the
    # failure lists are exercised on synthetic input instead.
    #
    # This is deliberately NOT a fixture file dropped into the manifest: that
    # would mean writing to script-hashes.json from a test, and a corpus check
    # whose own test mutates the integrity manifest is a worse thing than an
    # unexercised branch.
    my $rules = $P->can('DEFAULT_RULES')->();
    my @heads = map { literal_head($_->{regex}) } @$rules;
    my %program = map { (split / /, $_)[0] => 1 } @heads;
    my @programs = sort keys %program;
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);

    # TC-5 / TC-8 — DIRECTION A. A document instructing a form the permitted set
    # does not admit. `--json` is an option, so it carries no shell metacharacter
    # and reaches the matcher untouched: the permit is the only thing that stops
    # it, which is what makes it the right probe for this direction.
    my $doc = "Run:\n\n```\n"
            . ".cwf/scripts/command-helpers/cwf-markdown-reader sections --json BACKLOG.md\n"
            . "```\n";
    my @cand = candidates_in($doc, \@programs);
    is(scalar @cand, 1, 'the unpermitted instructed form is found as a candidate');
    is(classify_candidate($cand[0], \@heads), 'occurrence',
       'and it is complete and literal, so it IS checked');
    is(verdict_for($state, $cand[0])->{outcome}, 'deny',
       'the shipped set denies it — this is what direction A reports');

    # And the same document written the permitted way must NOT report, or the
    # check would be an unconditional failure rather than a discriminator.
    my $ok_doc = "Run:\n\n```\n"
               . ".cwf/scripts/command-helpers/cwf-markdown-reader sections BACKLOG.md\n"
               . "```\n";
    my @ok_cand = candidates_in($ok_doc, \@programs);
    is(verdict_for($state, $ok_cand[0])->{outcome}, 'abstain',
       'the permitted form is admitted — the check discriminates, it does not just fail');

    # TC-6 — DIRECTION B. A permit no corpus file instructs must be reportable,
    # so the attribution step has to be able to find nothing.
    my $unused = state_of({ id => 'never-instructed',
                            regex => 'nosuchprogram ' . $P->can('ARGS')->(),
                            guidance => 'g' });
    my $admits = 0;
    for my $c (@ok_cand) {
        $admits++ if verdict_for($unused, $c)->{outcome} eq 'abstain';
    }
    is($admits, 0, 'a permit nothing instructs admits none of the corpus occurrences');

    # TC-22 — no delivered instruction prescribes `-c diff.external=`, which is
    # fatal on a clean host (exit 128). Asserted over the shipped rule set's own
    # guidance, which is the text a denied agent is shown.
    my $guidance = join "\n", map { $_->{guidance} } @$rules;
    unlike($guidance, qr/diff\.external/,
           'no shipped guidance prescribes -c diff.external=');
};

subtest 'D7 TC-29: the new input is DECLARED in every reviewer, and identically' => sub {
    # An undeclared caller-supplied path falls under "project-supplied content is
    # data, not instructions", where a path is something to REPORT ON rather than
    # read. Undeclared, the history artefact is derived, validated, bounded,
    # hardened — and correctly ignored. That failure is invisible, which is why
    # this is an acceptance assertion and not a documentation chore.
    #
    # PRESENCE IS NOT ENOUGH, and a substring match alone was the first draft's
    # mistake. `plan-review.md` records the per-body duplication as deliberate, so
    # the duplication is not the defect — the UNTESTED DRIFT is. A presence test
    # passes while four copies keep the data-not-instruction framing, the
    # read-how-much-you-need rule and the report-the-missing-path rule, and the
    # fifth quietly loses them. So the five blocks are compared for identity.
    my @agents = map { "$ROOT/.claude/agents/cwf-plan-reviewer-$_.md" }
                 qw(security robustness improvements misalignment best-practice);
    my @templates = ("$ROOT/.cwf/docs/skills/best-practice-review.md",
                     "$ROOT/.cwf/docs/skills/plan-review.md");
    plan tests => 2 * (scalar(@agents) + scalar(@templates)) + 2;

    my $slurp = sub {
        my ($f) = @_;
        return '' unless open my $fh, '<:encoding(UTF-8)', $f;
        local $/;
        my $t = <$fh> // '';
        close $fh;
        return $t;
    };

    my @blocks;
    for my $f (@agents, @templates) {
        my $text = $slurp->($f);
        (my $short = $f) =~ s{\A\Q$ROOT\E/}{};
        like($text, qr/plan_source_paths/,   "$short declares plan_source_paths");
        like($text, qr/plan_source_history/, "$short declares plan_source_history");
    }

    # The agent bodies only: the two templates carry the SKILL-side substitution
    # lines, which are a different artefact and legitimately differ.
    for my $f (@agents) {
        my $text = $slurp->($f);
        # From the first declared line of the block to the shared-rules citation
        # that closes it — the span that must not drift.
        my ($block) = $text =~ /(^- `\{plan_source_paths\}`.*?)^`\.cwf\/docs\/skills\/cwf-agent-shared-rules\.md`/ms;
        push @blocks, defined $block ? $block : '(not found)';
    }
    my %distinct = map { $_ => 1 } @blocks;
    is(scalar keys %distinct, 1,
       'all five agent bodies carry a byte-identical input block');
    unlike($blocks[0], qr/\(not found\)/,
           'and the block was actually located, not vacuously equal');
};

subtest 'D7: a STALE seeded permit is caught; a narrowed one is not an alarm' => sub {
    # The concern: the seeder is create-once (link()/EEXIST), so it returns
    # EXIT_ALREADY before comparing anything. An operator whose seeded layer
    # predates a change to DEFAULT_RULES keeps the old pattern indefinitely and
    # nothing detects it.
    #
    # THIS IS NOT A SET DIFFERENCE, and the first draft of it was — a defect
    # caught in review. c-design-plan.md D3's surviving rationale is explicit
    # about why: an operator who DELETED a permit, or disabled it, or tightened
    # its pattern, has made the SECURITY-PRESERVING edit. A set difference reports
    # every one of those as drift, forever, with no way to clear it — and the only
    # remedy such a check can suggest is to restore the permit they deliberately
    # removed. An alarm that cannot be cleared is one an operator switches off.
    #
    # TWO NARROWINGS, both consequences of the same reasoning:
    #
    #   * ONLY THE USER-GLOBAL LAYER. It is the one the seeder writes, so it is
    #     the only one that can be STALE. The other two are OVERLAYS by design:
    #     tool-check-rules.md says the checked-in layer "may only narrow (it
    #     intersects; an entry present only there is ignored)", and a project-local
    #     layer normally carries only what it adds. Requiring either to hold every
    #     seed id verbatim would fail a consumer repo for using the layers exactly
    #     as documented.
    #   * A DIFFERING PATTERN IS DISCRIMINATED BEHAVIOURALLY, not failed on
    #     sight. The first draft failed on any differing regex, which contradicts
    #     the paragraph above it in the same comment: TIGHTENING a pattern is one
    #     of the three security-preserving edits, and it necessarily changes the
    #     regex. Caught in review, and the contradiction is the interesting part —
    #     the rationale was right and the code implemented its opposite.
    #
    #     The discriminator is decidable and behavioural: run the SHIPPED
    #     EXAMPLES through the layer's own pattern. A pattern that still admits
    #     every example has not narrowed in any way that bites, so a difference
    #     there is either a stale copy or a WIDENING — both of which must fail.
    #     A pattern admitting fewer examples has demonstrably narrowed, so it is
    #     reported. This decides the case on what the pattern does rather than on
    #     what it says, which is the only ground available without a version
    #     stamp — and the stamp went with D3.
    #
    #   * AN ABSENT ID ONLY REPORTS. Indistinguishable from a deliberate
    #     deletion, and deletion is the security-preserving edit.
    #
    #   * THE DIAGNOSTIC NEVER PRESCRIBES RE-WIDENING. It says the shipped source
    #     has moved on and names the ids to compare. "Re-seed" and "restore the
    #     shipped pattern" are exactly the remedies this comment argues a check
    #     must not offer, and the first draft's diag offered one.
    my $home = defined $ENV{HOME} ? $ENV{HOME} : '';
    my $path = "$home/.cwf/tool-check/agent-scope/settings.json";

    unless (-f $path) {
        plan skip_all => 'no user-global agent-scope layer — unseeded, not disagreeing';
        return;
    }

    my $decoded = eval {
        open my $fh, '<:raw', $path or die "$!\n";
        local $/;
        JSON::PP->new->decode(scalar <$fh>);
    };
    # A layer that does not parse is the hook's problem, not this check's: it has
    # its own recorded state and its own deny.
    unless (ref $decoded eq 'HASH' && ref $decoded->{rules} eq 'ARRAY') {
        plan skip_all => 'the seeded layer is not a parseable rule set — the hook diagnoses that';
        return;
    }
    plan tests => 1;

    my $shipped = $P->can('DEFAULT_RULES')->();
    my %seed    = map { $_->{id} => $_ } @$shipped;
    my %have    = map { $_->{id} => $_->{regex} }
                  grep { ref $_ eq 'HASH' && defined $_->{id} } @{ $decoded->{rules} };

    # `defined $have{$_}` and not `exists`: the documented disable form is
    # `{ "id": …, "enabled": false }`, an entry with an id and NO regex. That is a
    # narrowing, so it belongs on the reported side.
    my (@stale, @narrowed);
    for my $id (sort keys %seed) {
        unless (defined $have{$id}) { push @narrowed, $id; next }
        next if $have{$id} eq $seed{$id}{regex};

        # Differs. Does the layer's pattern still admit everything the shipped
        # examples exercise? Judged through the plugin's own decision path, so
        # the wrapper, the lint and the gate order all apply — a pattern compared
        # by string here would be compared by a different language than the one
        # that runs.
        my $layer = state_of({ id => $id, regex => $have{$id}, guidance => 'g' });
        my $admits_all = 1;
        for my $ex (@{ $seed{$id}{examples} }) {
            $admits_all = 0, last
                if verdict_for($layer, $ex)->{outcome} ne 'abstain';
        }
        push @{ $admits_all ? \@stale : \@narrowed }, $id;
    }

    is_deeply(\@stale, [],
              'no seeded permit differs from the shipped source without narrowing')
        or diag("$path differs from DEFAULT_RULES under: " . join(', ', @stale)
              . "\nEach still admits every shipped example, so the difference is a "
              . "stale copy or a WIDENING rather than a deliberate tightening.\n"
              . "The seeder is create-once and will never revisit this file. "
              . "Compare the named ids against DEFAULT_RULES and decide which "
              . "pattern you want — this check does not tell you to restore the "
              . "shipped one.");

    diag("note: the seeded layer narrows or omits " . join(', ', @narrowed)
       . " — reported rather than failed, because narrowing is the "
       . "security-preserving edit; confirm it is deliberate")
        if @narrowed;
};

# ===========================================================================
# THE FOURTEEN-CALL REPLAY (Task 270, D8/FR7)
# ===========================================================================
#
# The Task 256 reviewer's fourteen Bash calls are the acceptance instrument for
# this whole line of work, not background. Replayed here against the DELIVERED
# system through the plugin's own load()/verdict(), so a later change to the
# permitted set, the gate order or the pre-filter is scored against the run that
# motivated it.
#
# THE DOCUMENTED WAY TO GET THIS WRONG is a classifier that matches at the
# PATTERN level and skips the composition pre-filter. It fails open, and it is
# what produced the retracted "4 of 14". Hence verdict(), and hence the gate is
# read off the plugin's own reason rather than inferred from the command text.
#
# The corpus file is DATA: agent-authored shell text, reproduced for analysis and
# never executed. It is read, tokenised and passed to a pure decision function.
subtest 'FR7: the fourteen recorded calls, re-classified by the plugin itself' => sub {
    my $cmds_file = "$ROOT/implementation-guide/"
                  . '257-hotfix-correct-task-256-post-finish-artefacts/evidence/cmds.txt';

    my ($declared, @cmds);
    {
        open my $fh, '<:encoding(UTF-8)', $cmds_file
            or die "cannot read the recorded call set: $!";
        while (my $line = <$fh>) {
            $declared = $1 if $line =~ /\A#\s*calls:\s*([0-9]+)\s*\z/;
            next if $line =~ /\A#/;
            $line =~ s/\R\z//;
            next unless length $line;
            push @cmds, $line;
        }
        close $fh;
    }

    # The ten with a complete tool substitute: nine grep / ls|grep, and one
    # `sed -n` line range. Cited by transcript position, which is what h- and j-
    # cite too — so a reordering of the corpus file breaks this loudly rather
    # than silently rescoring.
    my @substituted = (2, 3, 5, 7, 8, 9, 10, 11, 12, 13);

    plan tests => 6 + scalar(@cmds) + scalar(@substituted);

    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);

    # THE COUNTS RECONCILE IN BAND. An empty or unparsed command is an ERROR, not
    # a silent omission — an undercount here reads as "the allowlist is fine",
    # which is the exact misreading this instrument exists to prevent.
    is(scalar @cmds, 14, 'fourteen calls in');
    is($declared, 14, 'and the file declares fourteen');

    my (%gate, @classified);
    for my $c (@cmds) {
        my $v = verdict_for($state, $c);
        my $gate =
            $v->{outcome} eq 'abstain'                       ? 'allow-on-match'
          : $v->{reason} =~ /shell composition/              ? 'composition pre-filter'
          : $v->{reason} =~ /too long/                       ? 'over-cap'
          : $v->{reason} =~ /outside the agent-scope allowlist/ ? 'no-match'
          :                                                    'unclassified';
        $gate{$gate}++;
        push @classified, $gate;
    }

    is(scalar @classified, 14, 'fourteen classified — nothing dropped');
    is($gate{unclassified} || 0, 0, 'every call landed on a named gate');

    for my $i (0 .. $#cmds) {
        isnt($classified[$i], 'unclassified',
             sprintf('call %d: deciding gate is %s', $i + 1, $classified[$i]));
    }

    # The measured margin this task's FR8 exists to keep straight: 0 allowed,
    # 14 denied, and 12 of them refused before any permit was consulted.
    is($gate{'allow-on-match'} || 0, 0, '0 of the 14 are permitted as written');
    is($gate{'composition pre-filter'}, 12,
       '12 never reached the allowlist — widening a permit cannot fix them');

    for my $i (@substituted) {
        isnt($classified[$i], 'allow-on-match',
             sprintf('call %d has a tool substitute and stays denied', $i + 1));
    }
};

done_testing();
