#!/usr/bin/env perl
# merge-labels.pl <labels.tsv> <classes.tsv>: the D8 label merge. Ordered
# rules, first match wins; an unmapped label is fatal (never defaulted).
use strict;
use warnings;
use utf8;
my ($in, $out) = @ARGV;
# Pass 2 labels, mapped by name into the Pass 1 classes (no new class).
my %PASS2 = (
    'security-input-handling'  => [qw(git-argument-injection shell-injection-unvalidated-input untrusted-text-in-output unvalidated-key-path-join agent-controlled-gate-input)],
    'security-permissions'     => [qw(writability-check-mode-bits writable-hook-path-gap unverified-directory-ownership unpinned-hook-environment debug-knob-committed-armed dropped-security-constraint)],
    'security-integrity'       => [qw(staged-record-escapes-check)],
    'fail-open-error-handling' => [qw(overbroad-exception-swallow silenced-stderr-diagnostics error-contract-departure)],
    'duplication-missed-reuse' => [qw(parallel-config-scheme parallel-duplicate-signal parallel-implementation reinvented-core-utility missed-mirror-registry inconsistent-help-mechanism)],
    'test-coverage-gap'        => [qw(missing-symlink-fixture missing-red-evidence)],
    'test-quality'             => [qw(test-depends-on-mutable-records test-helper-style test-misses-real-failure)],
    'requirement-quality'      => [qw(acceptance-check-misses-subtasks conflicting-requirements missing-acceptance-criteria unfalsifiable-acceptance-check ungrounded-requirement-clause weak-reuse-requirement unenforceable-route-check)],
    'over-engineering'         => [qw(mechanism-for-empty-set unnecessary-waiver-path unread-report-fields unrequired-scope-addition unused-parameter dead-code-construct derivable-stored-state over-wide-interface)],
    'underspecified-contract'  => [qw(caller-failure-policy-unstated security-bound-unstated ambiguous-return-shape unnamed-mapping-source unbound-record-field hidden-literal-dependency ambiguous-refusal-outcome)],
    'doc-drift-overclaim'      => [qw(convention-presented-as-control missing-upgrade-trigger-docs missing-convention-citation test-plan-count-mismatch)],
    'design-structure'         => [qw(contradictory-interface-contract interface-decision-contradiction convention-not-enforced considered-alternative-rejected missing-utility-script shared-code-behaviour-change)],
    'style-maintainability'    => [qw(inconsistent-return-shape misleading-name positional-args-over-three positional-boolean-argument unreadable-generated-code)],
    'state-logic-correctness'  => [qw(check-rejects-valid-output list-context-hash-hazard unrepairable-closure-refusal unscoped-refusal-blocks-halt)],
    'scope-completeness'       => [qw(missing-rename-audit)],
);
my @RULES = (
    (map { my $c = $_; [ $c => do { my $alt = join '|', map { quotemeta } @{ $PASS2{$c} }; qr/\A(?:$alt)\z/ } ] } sort keys %PASS2),
    [ 'not-a-finding'          => qr/\A(?:no-finding-summary|unknown|unavailable-finding|unrecoverable-finding)\z/ ],
    [ 'security-integrity'     => qr/\A(?:hash-.*|stale-hash-manifest|colocated-integrity-hashes|tracked-hook-code-execution|misnamed-tamper-signal|mask-hiding-channel|sha256-object-format-rejected|missing-pre-run-integrity-check|lost-security-hardening|unguarded-agent-store-write)\z/ ],
    [ 'security-permissions'   => qr/\A(?:overbroad-permission-grant|permission-.*|world-readable-file-mode|prefix-match-allowlist|unbounded-sensitive-route|convention-bypass-spawn|unsafe-manual-command)\z/ ],
    [ 'security-fs-race'       => qr/\A(?:toctou-check-then-open|symlink-.*|check-to-write-race|index-stat-cache-trust)\z/ ],
    [ 'security-input-handling'=> qr/\A(?:terminal-escape-injection|unescaped-.*|shell-string-interpolation|unsanitised-output-names|unvalidated-input|unconstrained-authored-line|path-encoding-gap|unbounded-(?:output-size|path-segment|file-hash|lifetime-spec))\z/ ],
    [ 'exit-status-contract'   => qr/\A(?:wrong-exit-status|misleading-exit-status|undocumented-exit-status|unstated-exit-status|incomplete-exit-status-.*|magic-exit-code|undecoded-wait-status|lost-exit-status-detail|errexit-swallows-exit-code|false-success-exit)\z/ ],
    [ 'fail-open-error-handling' => qr/\A(?:fail-.*|silent-.*|silently-dropped-records|swallowed-git-failure|unchecked-.*|unhandled-parse-failure|uncaught-unreadable-die|unguarded-croak-in-walk|unreadable-reads-as-absent|unsearchable-dir-misread|undetected-sweep-failure|unreported-failure-case|unsupported-file-type-failure|unsafe-default-.*|unproven-silent-check|misleading-return-in-eval|fragile-eval-idiom|ambiguous-failure-path)\z/ ],
    [ 'test-coverage-gap'      => qr/\A(?:missing-.*tests?|missing-test-.*|insufficient-test-coverage|untested-.*|unasserted-planned-cases|missing-fail-first-test|unlisted-breaking-tests)\z/ ],
    [ 'test-quality'           => qr/\A(?:weak-test-assertions|flaky-timing-test|timing-dependent-test|nondeterministic-signal-test|vacuous-.*|test-monkey-patching|test-git-env-isolation|contradictory-test-case|unbuildable-test-case|untestable-test-case|unreachable-state-test|redundant-test(?:-assertion)?|test-file-placement|misplaced-test-helpers|unnamed-test-file|unchecked-open-in-test)\z/ ],
    [ 'duplication-missed-reuse' => qr/\A(?:duplicat.*|duplicate-.*|reimplemented-existing-helper|reinvented-existing-mechanism|missed-existing-.*|missed-helper-reuse|hand-rolled-.*|bypassed-existing-.*|ignored-prior-art|redundant-parallel-mechanism|unsynced-second-source-of-truth|unreconciled-parallel-surface|divergent-security-check-copies|test-harness-duplication|unreused-existing-scaffolding|restated-rule|restated-convention-missing-step|wrong-reuse-pointer|unnamed-convention-helper)\z/ ],
    [ 'parsing-pattern-correctness' => qr/\A(?:regex-.*|lexer-misparse-masks-code|ambiguous-parse-boundary|loose-task-number-grammar|positional-capture-groups|split-rejoin-conversion-hazard|unquoted-regex-alternation|incomplete-detection-pattern|scanner-coverage-gap|incomplete-syntax-denylist|scope-pattern-gap|definedness-vs-truth-test|compound-unless-guard|closed-set-not-updated|fragile-task-membership-key)\z/ ],
    [ 'requirement-quality'    => qr/\A(?:requirement-.*|untestable-requirement|uncheckable-acceptance-criterion|inert-acceptance-criterion|narrow-acceptance-criterion|missing-acceptance-criterion|unenforceable-requirement|orphan-user-story|restated-requirement-drift|redundant-requirement|unneeded-requirement|missing-anti-rationalisation-requirement|missing-inconclusive-outcome)\z/ ],
    [ 'over-engineering'       => qr/\A(?:overbuilt-.*|redundant-.*|unneeded-.*|pass-through-wrapper|unreachable-defensive-check|unreachable-input-guard|unused-output-fields|per-item-process-spawn|bespoke-help-mechanism|over-shared-helper|scope-creep|awkward-api-workaround)\z/ ],
    [ 'scope-completeness'     => qr/\A(?:scope-.*|incomplete-.*|plan-omits-design-rows|plan-file-list-errors|missed-refactor-site|unlisted-git-invocation|rule-scope-incomplete|gate-scope-mismatch|understated-successor-scope|deleted-required-input|missing-entry-point|missing-step-ordering|missing-follow-up-step|missing-migration-rule|migration-boundary-unenforceable)\z/ ],
    [ 'underspecified-contract'=> qr/\A(?:unstated-.*|unspecified-.*|underspecified-.*|undefined-.*|undeclared-behaviour-delta|undocumented-token-asymmetry|missing-cli-argument-spec|unclear-decision-scope|vague-file-location|unscoped-claim|missing-invariant-comment|missing-threat-disposition)\z/ ],
    [ 'doc-drift-overclaim'    => qr/\A(?:stale-.*|doc-code-drift|doc-overclaims-cleanup|inconsistent-docs|inconsistent-manifest-count|overstated-.*|misleading-security-doc|false-.*-claim|wrong-count-in-header|citation-form-drift|dead-anchor-link|inaccurate-plan-note|convention-described-as-control|premature-pass-claim|gate-order-misstated|non-compiling-code-sample|misplaced-plan-sentence|missing-glossary-amendment|glossary-index-gap|missing-precedent-citation|wrong-stated-rationale|check-overclaims-coverage)\z/ ],
    [ 'diagnostics-usability'  => qr/\A(?:unhelpful-failure-message|unactionable-remedy-line|refusal-without-repair|unremediable-refusal-message|lost-refusal-reason|dropped-diagnostic-reason|misleading-repair-path|unnamed-diagnostic-detail|noisy-false-signal|false-positive-marker|misleading-status-annotation|conflated-status-wording|per-step-blocking-refusal|misfiled-failure-route|false-breakage-claim)\z/ ],
    [ 'style-maintainability'  => qr/\A(?:style-nit|line-length-style|line-wrap-width|dense-expression-readability|obsolete-perl-idiom|too-many-parameters|long-positional-parameter-lists|package-var-where-lexical|mutable-exported-globals|exported-mutable-constant|unnamed-magic-number|private-sub-cross-module-call|string-exception-not-typed|inconsistent-signature|inconsistent-config-key-names|inconsistent-path-format|caller-paired-version-args)\z/ ],
    [ 'design-structure'       => qr/\A(?:inverted-dependency-direction|wrong-loading-model|misplaced-helper-untestable|shipped-code-location|audience-boundary-violation|self-violating-rule|contradicts-gate-rule|self-contradictory-plan|unverified-design-premise|false-premise-closure-wedge|declined-design-alternative|unrecorded-design-alternative|ineffective-late-phase|missing-gate|missing-reviewer-guardrail|missing-runtime-guard|incomplete-signal-definition|config-reader-stricter-than-validate|inherited-unchecked-invariant|wrong-placement-anchor|missing-test-harness-pattern)\z/ ],
    [ 'state-logic-correctness'=> qr/\A(?:wrong-.*|output-contract-break|resume-.*|terminal-state-blocks-rehalt|refactor-reorders-gate|dangling-symref-ordering|worktree-resolution-mismatch|nested-repo-redirect|inconsistent-path-resolution|over-broad-delete-scope|empty-list-widens-delete|unrecoverable-partial-write|unrepairable-write-once-record|decline-overwritten-by-credit|unknown-status-raises-progress|writer-version-from-disk|hand-typed-machine-field|untracked-owner-action|unreviewed-owner-apply|unattributable-shared-log|dropped-unverified-record|untested-host-assumption)\z/ ],
);
open my $f, '<', $in or die "open $in: $!";
<$f>;
my (@rows, @unmapped);
while (<$f>) {
    chomp;
    my ($label) = split /\t/;
    my ($c) = map { $_->[0] } grep { $label =~ $_->[1] } @RULES;
    if (defined $c) { push @rows, "$label\t$c" } else { push @unmapped, $label }
}
die "unmapped: @unmapped\n" if @unmapped;
open my $o, '>', $out or die "open $out: $!";
print $o "label\tclass\n", map { "$_\n" } sort @rows;
close $o;
my %n; $n{ (split /\t/)[1] }++ for @rows;
printf "%-28s %d\n", $_, $n{$_} for sort keys %n;
