#!/usr/bin/env perl
#
# agent-scope-lint.t — the agent-scope pattern lint, the stored wrapper, the
# shell-composition pre-filter and the shipped permitted set (Task 253).
#
# Kept separate from t/tool-check-compose.t, which owns the composition layer
# and the two plugins' load/verdict contracts. This file owns the half Task 253
# added: what makes a pattern admissible, what the wrapper guarantees by
# construction, and what the shipped set actually admits.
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

binmode(Test::More->builder->$_, ':encoding(UTF-8)')
    for qw(output failure_output todo_output);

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
    $payload->{agent_type} = 'cwf-plan-reviewer-security' unless $opt{main};
    return $P->can('verdict')->($state, $payload, {});
}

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
       'is_subagent_call runs BEFORE the drop-to-empty deny');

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

subtest 'AC8: every subagent is bounded, and the main agent never is' => sub {
    plan tests => 4;
    # Owner-ruled for this release: per-agent scoping is deferred, so there is
    # no exemption path. `general-purpose`, `Explore` and `Plan` are bounded too,
    # and that is asserted rather than left to be discovered on upgrade.
    my $rules = $P->can('DEFAULT_RULES')->();
    my $state = state_of(map { { id => $_->{id}, regex => $_->{regex},
                                 guidance => $_->{guidance} } } @$rules);
    for my $t (qw(general-purpose Explore Plan)) {
        my $v = $P->can('verdict')->($state,
            { tool_name => 'Bash', agent_type => $t,
              tool_input => { command => 'rm -rf /' } }, {});
        is($v->{outcome}, 'deny', "$t is bounded — no exemption path exists");
    }
    is(verdict_for($state, 'rm -rf /', main => 1)->{outcome}, 'abstain',
       'the main agent is never bounded — the repair path stays open');
};

done_testing();
