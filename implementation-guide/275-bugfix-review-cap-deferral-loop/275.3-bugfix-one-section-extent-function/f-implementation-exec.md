# One section-extent function - Implementation Execution
**Task**: 275.3 (bugfix)

## Task Reference
- **Task ID**: internal-275.3
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.3-one-section-extent-function
- **Template Version**: 2.2
- **Review Anchor**: 01aa9e21133d8d391920f27db7f5ab0f3e220a13
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Step Results" for each step
- [x] Document any deviations from plan

## Implementation Steps (from d-implementation-plan.md)

S1–S8 and S7b, one commit each, in plan order. The regression-first baseline for
every step is the extracted `f0d513aa` tree in task scratch (`baseline/`); a case
that fails there and passes after is **R**, one that passes on both is **G**.

| Step | Commit | Suite |
|---|---|---|
| S1 fixtures | `95e72cc2` | red on `t/markdown-fences.t` (see S1) |
| S2 module | `816e0692` | PASS |
| S3 reader | `3c099129` | PASS |
| S4 structural map, Template Version | `56f67be6` | PASS |
| S5 Task Reference locator | `235dd21c` | PASS |
| S6 review-round readers | `0c31a714` | PASS |
| S7 disposition guards, roster | `9483e330` | PASS |
| S7b BACKLOG and CHANGELOG | `2670d9f7` | PASS |
| S8 sweep | `a2f14f13` | PASS |

Every commit after S1 ran `prove -r t/` (113 files at the end) and
`cwf-manage validate` clean, with hash refreshes and recorded modes in the same
commit. S7b also ran `backlog-manager validate --all` clean.

## Step Results

### S1: Oracle corpus, captured from the unmodified reader
- **Planned**: fixtures under `t/fixtures/markdown-headings/`, each with the
  unmodified reader's `sections --json` beside it; hand corrections listed.
- **Actual**: 17 fixtures captured. Zero hand corrections: no captured output
  contradicted b- FR1, including the unclosed-fence and U+00A0 cases.
- **Deviations**: the S1 commit alone is **red** on `t/markdown-fences.t`, which
  scans every tracked `.md` for an unclosed fence and so found the deliberately
  unclosed fixture. Fixed in S2 by excluding `t/fixtures/` from that scan (a
  fixture is data under test, not a document).

### S2: The module
- **Planned**: `heading_of`, `headings`, `heading_extent`; `section_bounds`
  re-expressed with the not-a-heading refusal; `fence_map` third value.
- **Actual**: as planned. `t/markdownparser.t` gains the fixture run (TC-1), the
  extent table (TC-4), the `heading_of` edges, the `headings` argument contract,
  the refusal (TC-5) and the `$open_idx` cases (TC-6).
- **Corpus (D9 scaffold)**: 2918 Markdown files at `f0d513aa`; field, has-section
  and extent probes identical between baseline and new lib; 0 lines matched by a
  live section pattern that are not headings (AC3).
- **Deviations**: TC-8's expected list length changed from 2 to 3 (the new
  `$open_idx`). The fixtures exclusion above.

### S3: Converge the reader
- **Actual**: `parse_headings` and `extract_section` deleted; the reader lists
  headings through a 7-line adapter over `headings` and ends sections with
  `heading_extent` (net −37 lines). Old vs new reader over the 2918 baseline
  files: `sections --json` and `section ""` byte-identical (5836 runs). TC-3's
  subprocess oracle deleted. New tests: a planted `CWF/MarkdownParser.pm` on
  `PERL5LIB` and as cwd is never loaded; the loaded module set is pinned through
  `t/lib/reader-inc-probe`.
- **Deviations**:
  1. **The fence map starts at the frontmatter boundary**, not line 0. A
     whole-file map lets a fence-like line inside frontmatter swallow the body;
     the existing TC-4 fixture reports `## Fenced Heading` instead of
     `## Live Heading` under the plan's form.
  2. **`__FILE__`, not `FindBin`** (owner confirmed). FindBin falls back to
     `Cwd::cwd()` when `getcwd()` fails, which runs `/bin/pwd`; the reader's
     recorded security property is that it executes no processes. The pin test
     names `FindBin.pm` as forbidden.
  3. `t/validate-section-refs.t` copies the reader into a temp repo; it now
     copies the module beside it (13 of 28 failed, fail-closed, until then).

### S4: Structural map and Template Version reads
- **Actual**: `Core.pm`'s pair are adapters over `headings`/`heading_extent`; the
  two context-inheritance scripts' verbatim copies deleted.
- **Structural map, old vs new Core** over 2114 baseline workflow files: one
  class only — 1159 `#` lines inside fences stop being headers, and 780 section
  ends move as a consequence. Pinned in `t/contextinheritance.t`.
- **Template Version**: old vs new over 3245 baseline file and directory reads,
  identical. `t/task-reference-template-version.t`: the fenced-field-inside and
  `# x`-ends-the-section cases are **R** for all three readers; the rest **G**.
- **Deviations**: one shared helper, `CWF::WorkflowFiles::template_version`,
  instead of three inline `extract_field`/`find_field_line` calls. The audit
  note that the reader no longer runs outside a CwF checkout (c- `:272`, missed
  in S3) folded in here by owner decision.

### S5: Task Reference locator
- **Actual**: `_task_reference_locate` replaces the two scans, with
  `<cut-short Task Reference>` for cases 1, 2 and the masked 2'. Writers refuse
  before any write; the two line readers return the class; `anchor_get` returns
  `($sha, $why)` and croaks in scalar context. Callers: checkpoint-commit warns
  and returns at both reads; the disposition recorder refuses under EX_IO (the
  record stands); `security-review-changeset` exits 1.
- **Regression-first**: every cut-short reader and writer case **R**, except
  the masked case's byte-identical writer assertions (**G**: the old writer
  croaked with no section). The dangling-fence-elsewhere subtest **G**.
- **Live check**: 0 of 2854 workflow files read as cut-short.
- **Deviations**: none beyond d-'s recorded warn-and-return at checkpoint-commit.

### S6: Review-round readers
- **Actual**: any heading ends a lens; `orphan-state` and `level1-in-block` make
  the round undecidable before the roster and launch tests;
  `plan_review_states_get` returns `{}`; `read_verdicts`' terminator widened.
- **Regression-first** (`t/review-round-headings.t`): `# x` and `##### x` above a
  State **R**; the orphan State **R** (baseline dropped it and closed over a
  configured `findings`); `####` / empty-title marker **R** on closure (baseline
  read partial and closed); the level-1-in-block cases **R**; the disposition
  and clean-round guards **G**. `read_verdicts` `#####` and bare-marker case **R**.
- **Live corpus** (2122 phase files, baseline vs new verdicts): three differences,
  all partial → undecidable — `207 f-`, `243 f-`, `265 f-`. Each records a later
  pass's States under `###` headings that the old reader dropped. All three
  tasks are closed; the gate only runs on a status change.
- **Deviations**: orphan tracking starts only after a real lens has been
  entered. Without it ~70 historical exec files that keep `### <Lens> Review`
  under `## Changeset Review` read undecidable instead of as no record.

### S7: Disposition guards and records
- **Actual**: three FR4 cases in `t/task-state.t`. On the baseline the `# x`
  case is **R** (the old `^## `-only extent kept the block in the section, and a
  resealed waiver verified); the unclosed opener and second `##` are **G**.
  Roster rows updated (TaskState scoping converged, the Template Version reads,
  the structural map, `read_verdicts`, the named states replacing absence).
- **Census re-run** (regex literals scanning for heading-shaped lines under
  `.cwf/lib`, `.cwf/scripts`, `.claude/hooks`; 42 hits): Backlog entry grammar
  (S15, converged in S7b); converged section patterns passed to
  `section_bounds`/`find_field_line`; the lens start patterns (S12/S13, by
  design); shebang, hook-marker and `# changeset-context` lines (not Markdown);
  shell one-off scripts. One new site: `context-manager.d/version:76-78`, a
  presence lint that runs only after `get_template_version` found the field
  inside the section — given a roster row, no code change.
- **Deviations**: the Backlog roster row moved to S7b, when it converged.

### S7b: BACKLOG and CHANGELOG on the one rule
- **Actual**: D12 parser, D13 string task numbers and `canonical_task_num`, D15
  `#####` embedding, `write_tree` refusal and round-trip check,
  `parse_tree_string`, `assert_structure` on every writer (before and on the
  would-be result). `body_before_meta` and its check deleted.
- **Regression-first**: in `t/backlog-structure.t` every case **R** except the
  GLOBAL-002 raw-line case (**G**: a trailing control character was already
  inside the old capture). In `t/backlog-manager.t` all four writers' stray
  refusals, retire's CHANGELOG refusal, the `add` body refusal, D15 and D13
  **R**; the no-entry subtask bootstrap leaving CHANGELOG unchanged **G** (the
  old integer guard also refused, for a different reason).
- **D14 data correction** (`correct-entry-files.pl`, below; all invariants held):
  - strays: BACKLOG 60, CHANGELOG 41, parser and independent census agree;
  - region headings: BACKLOG 2 `###` + 4 `####`, CHANGELOG 27 `###` + 5 `####`
    (29 / 9);
  - subsections: BACKLOG 76 → 134, CHANGELOG 700 → 714 (+101 / −29 overall);
  - entries: BACKLOG 316, unchanged; CHANGELOG +2, `275.2` and `275.1` out of
    the intro;
  - invariant 5 blank-line differences, each beside a rewritten heading:
    BACKLOG 60 (`-5345 -6364 -6371 -6383 -6411 -6421 -6451 -6469 -6560 -6569
    -6593 -6606 -6624 -6636 -6663 -6676 -6689 -6697 -7361 -7398 -7411 -7445
    -7455 -7460 -7684 -7704 -7723 -7758 -7777 -7812 -7825 -7839 -7845 -7928
    -7952 -7989 -8000 -8089 -8122 -8139 -8154 -8166 -8182 -8222 -8233 -8285
    -8292 -8323 -8336 -8472 -8539 -8549 -8566 -8586 -8595 -8611 -8624 -9704
    -9717 -9725`), CHANGELOG 46 (`-440 -495 -565 -639 -653 -747 -760 -784 -808
    -826 -835 -849 -1102 -1126 -1141 -1180 -1252 -1297 -1310 -1903 -1942 -1961
    -1970 -2143 -2175 -2596 -2602 -2609 -2613 -2970 -2999 -3027 -3054 -3064
    -3070 -3082 -3096 -9411 -9413 -9431 -9433 -9476 -9478 -9672 -9674 -9675`).
    Every one is the blank line between a demoted heading and its body, which the
    canonical form does not carry.
- **Owner decision — Task 138 repair**: CHANGELOG-003, no longer stopping at an
  unknown name, surfaced a lost `## Task 138:` heading. Its metadata had been
  absorbed into Task 139, its Changes, Notable and New Backlog Items sat after
  139's Retired Backlog Items, and a retired item's four `###` headings had split
  that block (the D15 defect in the wild). Stopped, surfaced, and repaired in
  this commit by `repair-task-138.pl` (below): entries 239 → 240; 139 keeps its
  three metadata fields and four subsections, with the four sections embedded as
  `#####`; 138 restored (title from commit `46305683`); every other entry
  byte-identical; the content multiset equal apart from the heading and the four
  demotions.
- **Deviations**:
  1. **BACKLOG-007/CHANGELOG-004 key on the file's metadata keys** (plus the
     required ones), not on the bare `Word: text` shape. After D11 the bare shape
     fired on 10 prose headings (`### The proposal: …`); the design had measured
     0 because its census checked only headings inside stray regions.
  2. The Task 138 repair above.
  3. The writer-refusal CLI cases sit in `t/backlog-manager.t`; the library cases
     in `t/backlog-structure.t`.
- **The BACKLOG entry** "the CHANGELOG parser does not recognise subtask
  entries" is **not** retired here, as planned: `retire --task 275.3` needs this
  task's own CHANGELOG entry, which the retrospective writes.

### S8: Sweep and gates
- **D9 with the final code** over the 2918 baseline files: no field, has-section
  or extent difference; 0 non-heading matches.
- **NFR1** (median of five, the two largest tracked Markdown files): reader
  `sections BACKLOG.md` 0.042s → 0.053s (1.26×); structural map over BACKLOG.md
  and CHANGELOG.md 0.047s → 0.057s (1.22×). Both within 2×.
- **Deleted names**: one live reference, the audit doc's divergence list naming
  `parse_headings`, reworded. The roster's "was `_task_reference_key_scan` +
  `_task_reference_insert_point`" is history.
- **R6 window**: after S4 721 production lines; after S7b 1928 of the 2000 cap,
  no breach.

### Scratch scripts that changed data

`correct-entry-files.pl` (D14):

~~~~perl
#!/usr/bin/env perl
# Task 275.3, c- D14: demote the stray level-2 headings in BACKLOG.md and
# CHANGELOG.md (D11), check the five invariants, and write both files or
# neither. Run once from the repository root; not committed.
#
# Usage: correct-entry-files.pl [--dry-run]
use strict;
use warnings;
use utf8;
use JSON::PP ();
use Encode qw(decode encode);

my $DRY  = grep { $_ eq '--dry-run' } @ARGV;
my $ROOT = '/home/matt/repo/coding-with-files';
my $T    = '/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275.3';
my $OLD_LIB = "$T/baseline/.cwf/lib";
my $NEW_LIB = "$ROOT/.cwf/lib";

unshift @INC, $NEW_LIB;
require CWF::Backlog;
require CWF::MarkdownParser;

sub run_capture {
    my (@cmd) = @_;
    open my $ph, '-|', @cmd or die "exec $cmd[0]: $!\n";
    local $/;
    my $out = <$ph> // '';
    close $ph or die "@cmd failed: $?\n";
    return $out;
}

# --- Refuse unless both files are clean in git ------------------------------
{
    my $st = run_capture('git', '-C', $ROOT, 'status', '--porcelain', '--', 'BACKLOG.md', 'CHANGELOG.md');
    die "refusing: BACKLOG.md or CHANGELOG.md has uncommitted changes\n" if length $st;
}

sub slurp { open my $fh, '<:raw', $_[0] or die "$_[0]: $!"; local $/; scalar <$fh> }
sub spew  { open my $fh, '>:raw', $_[0] or die "$_[0]: $!"; print $fh $_[1]; close $fh or die "$_[0]: $!" }
sub dump_tree {
    my ($lib, $file, $kind) = @_;
    return JSON::PP->new->decode(run_capture("$T/dump-tree.pl", $lib, $file, $kind));
}

my @CANON_SUB = @CWF::Backlog::CANONICAL_SUBSECTIONS;
my $META_RE   = qr/\A$CWF::Backlog::METADATA_KEY_RE:/;

my %result;
for my $job ([ 'BACKLOG.md', 'backlog', 0 ], [ 'CHANGELOG.md', 'changelog', 2 ]) {
    my ($name, $kind, $entry_delta) = @$job;
    my $path  = "$ROOT/$name";
    my $bytes = slurp($path);
    # LEAVE_SRC: without it decode() empties $bytes in place.
    my @lines = split /^/, decode('UTF-8', $bytes, Encode::FB_CROAK | Encode::LEAVE_SRC);
    my @rep   = ("== $name ==");

    # --- Strays, from the converged parser --------------------------------
    my (undef, $errs) = CWF::Backlog::parse_tree_string($bytes, $kind, $path);
    my $stray_rule = $kind eq 'backlog' ? 'BACKLOG-008' : 'CHANGELOG-006';
    my @other = grep { $_->{rule} ne $stray_rule } @$errs;
    die "$name: parse errors other than $stray_rule: "
      . join(', ', map { "$_->{rule}\@$_->{line}" } @other) . "\n" if @other;
    my @strays = map { $_->{line} - 1 } @$errs;

    # --- Independent census scan: must agree ------------------------------
    my $fence = scalar CWF::MarkdownParser::fence_map(\@lines);
    my $entry = $kind eq 'backlog' ? qr/\A## (?:Task|Bug):/ : qr/\A## Task [0-9]+(?:\.[0-9]+)*:/;
    my ($seen_entry, @census) = (0);
    for my $i (0 .. $#lines) {
        next if $fence->[$i];
        next unless $lines[$i] =~ /\A#{1,2} \S/;
        if ($lines[$i] =~ $entry) { $seen_entry = 1; next }
        push @census, $i if $seen_entry;
    }
    die "$name: census (@{[scalar @census]}) and parser (@{[scalar @strays]}) disagree\n"
        unless "@census" eq "@strays";
    push @rep, sprintf('strays: %d (parser and census agree)', scalar @strays);

    # --- Regions and the D11 rewrite --------------------------------------
    my $h = CWF::MarkdownParser::headings(\@lines, $fence);
    my %is_stray = map { $_ => 1 } @strays;
    my (%rewrite, %region_level);
    for my $s (@strays) {
        $rewrite{$s} = 1;
        for my $x (grep { $_->{idx} > $s } @$h) {
            last if $is_stray{ $x->{idx} };
            last if $x->{level} == 2 && $lines[ $x->{idx} ] =~ $entry;
            die "$name: a level-$x->{level} heading at line " . ($x->{idx} + 1)
              . " inside a stray region\n" if $x->{level} <= 2 || $x->{level} >= 6;
            if ($x->{level} == 3) {
                (my $text = $lines[ $x->{idx} ]) =~ s/\A[ ]{0,3}#+[ \t]+//;
                $text =~ s/[ \t]*\n?\z//;
                die "$name: line " . ($x->{idx} + 1) . " is a canonical subsection in a stray region\n"
                    if $kind eq 'changelog' && grep { $_ eq $text } @CANON_SUB;
                die "$name: line " . ($x->{idx} + 1) . " is metadata-shaped in a stray region\n"
                    if $text =~ $META_RE;
            }
            $region_level{ $x->{level} }++;
            $rewrite{ $x->{idx} } = 1;
        }
    }
    push @rep, 'region headings: ' . join(', ', map { "level $_: $region_level{$_}" } sort keys %region_level);

    my @new = @lines;
    for my $i (sort { $a <=> $b } keys %rewrite) {
        $new[$i] =~ s/\A([ ]{0,3})(#)/$1#$2/ or die "$name: line " . ($i + 1) . " is not a heading\n";
    }
    my $rewritten = join '', @new;
    my @rewritten_nums = map { $_ + 1 } sort { $a <=> $b } keys %rewrite;

    # --- Canonicalise once -------------------------------------------------
    my ($tree, $e2) = CWF::Backlog::parse_tree_string(encode('UTF-8', $rewritten), $kind, $path);
    die "$name: the rewritten file does not parse cleanly: "
      . join(', ', map { "$_->{rule}\@$_->{line}" } @$e2) . "\n" if @$e2;
    my $canon = CWF::Backlog::serialize_tree($tree);

    # --- Invariant 4: idempotent under the converged parser ---------------
    my ($t4, $e4) = CWF::Backlog::parse_tree_string(encode('UTF-8', $canon), $kind, $path);
    die "$name: invariant 4 failed\n" if @$e4 || CWF::Backlog::serialize_tree($t4) ne $canon;
    push @rep, 'invariant 4 (idempotent): ok';

    # --- Invariant 5: blank-line differences sit next to a rewritten line --
    my @r = split /^/, $rewritten;
    my @c = split /^/, $canon;
    my ($i, $j, @blank_diffs) = (0, 0);
    my %rw = map { $_ => 1 } keys %rewrite;
    my $near = sub {
        my ($k) = @_;
        my ($p, $n) = ($k - 1, $k);
        $p-- while $p >= 0 && $r[$p] !~ /\S/;
        $n++ while $n <= $#r && $r[$n] !~ /\S/;
        return ($p >= 0 && $rw{$p}) || ($n <= $#r && $rw{$n});
    };
    while ($i < @r || $j < @c) {
        if ($i < @r && $j < @c && $r[$i] eq $c[$j]) { $i++; $j++; next }
        if ($i < @r && $r[$i] !~ /\S/) {
            die "$name: invariant 5: a removed blank at line " . ($i + 1) . " is not next to a rewritten heading\n"
                unless $near->($i);
            push @blank_diffs, '-' . ($i + 1); $i++; next;
        }
        if ($j < @c && $c[$j] !~ /\S/) {
            die "$name: invariant 5: an added blank before line " . ($i + 1) . " is not next to a rewritten heading\n"
                unless $near->($i);
            push @blank_diffs, '+' . ($i + 1); $j++; next;
        }
        die "$name: invariant 5: a non-blank difference at rewritten line " . ($i + 1) . "\n";
    }
    push @rep, sprintf('invariant 5 (blank lines): ok, %d differences: %s',
                       scalar @blank_diffs, join(' ', @blank_diffs) || 'none');

    # --- Invariants 1-3: old parser on old bytes, converged on new ---------
    my $tmp = "$T/corrected-$name";
    spew($tmp, encode('UTF-8', $canon));
    my $old = dump_tree($OLD_LIB, $path, $kind);
    my $nu  = dump_tree($NEW_LIB, $tmp, $kind);
    die "$name: the new dump has errors: @{ $nu->{errors} }\n" if @{ $nu->{errors} };

    my @moved = splice @{ $nu->{entries} }, 0, $entry_delta;
    my @old_titles = map { $_->{title} } @{ $old->{entries} };
    my @new_titles = map { $_->{title} } @{ $nu->{entries} };
    die "$name: invariant 2: entries differ beyond the named delta\n"
        unless "@old_titles" eq "@new_titles" && @old_titles == @new_titles;
    die "$name: invariant 2: the moved entries are not the dotted subtasks\n"
        if grep { ($_->{task_num} // '') !~ /\A275\.[12]\z/ } @moved;
    push @rep, sprintf('invariant 2 (entries): ok, %d entries, +%d moved out of the intro (%s)',
                       scalar @new_titles, scalar @moved, join(', ', map { $_->{task_num} } @moved));

    my $old_rewritten_texts = [ map { s/\n\z//r } @lines[ map { $_ - 1 } @rewritten_nums ] ];
    my $compare = sub {
        my ($what, $a, $b) = @_;
        my @queue = @$old_rewritten_texts;
        my ($x, $y) = (0, 0);
        while ($x < @$a || $y < @$b) {
            die "$name: invariant 1: $what is shorter on one side\n" if $x >= @$a || $y >= @$b;
            if ($a->[$x] ne $b->[$y]) {
                my ($lead) = $a->[$x] =~ /\A([ ]{0,3})/;
                my $demoted = $a->[$x] =~ s/\A([ ]{0,3})#/$1##/r;
                my ($pos) = grep { $queue[$_] eq $a->[$x] } 0 .. $#queue;
                die "$name: invariant 1: $what differs at '" . substr($a->[$x], 0, 40) . "'\n"
                    unless $demoted eq $b->[$y] && defined $pos;
                splice @queue, $pos, 1;
            }
            $x++; $y++;
        }
    };
    my @new_intro = (@{ $nu->{intro} }, map { @{ $_->{flat} } } @moved);
    $compare->('the intro', $old->{intro}, \@new_intro);
    my ($old_subs, $new_subs) = (0, 0);
    for my $k (0 .. $#{ $old->{entries} }) {
        my ($o, $n) = ($old->{entries}[$k], $nu->{entries}[$k]);
        $compare->("entry '$o->{title}'", $o->{flat}, $n->{flat});
        die "$name: invariant 3: metadata differs for '$o->{title}'\n"
            unless "@{ $o->{meta} }" eq "@{ $n->{meta} }";
        $old_subs += $o->{subs};
        $new_subs += $n->{subs};
    }
    push @rep, 'invariant 1 (flattened content): ok';
    push @rep, 'invariant 3 (metadata): ok';
    push @rep, sprintf('subsections: %d -> %d (%+d = +%d strays, -%d level-3 region headings)',
                       $old_subs, $new_subs, $new_subs - $old_subs,
                       scalar @strays, $region_level{3} // 0);
    push @rep, 'rewritten lines: ' . join(' ', @rewritten_nums);

    $result{$name} = { canon => $canon, report => \@rep, tmp => $tmp };
}

print join("\n", @{ $result{$_}{report} }), "\n\n" for sort keys %result;
if ($DRY) { print "dry run: nothing written\n"; exit 0 }
# Stage beside the target (rename cannot cross filesystems), with its mode, then
# rename both. A crash between the renames: `git restore BACKLOG.md CHANGELOG.md`.
for my $name (sort keys %result) {
    my $stage = "$ROOT/.$name.task-275.3";
    spew($stage, encode('UTF-8', $result{$name}{canon}));
    chmod((stat "$ROOT/$name")[2] & 07777, $stage) or die "chmod $stage: $!\n";
    $result{$name}{stage} = $stage;
}
for my $name (sort keys %result) {
    rename $result{$name}{stage}, "$ROOT/$name" or die "rename $name: $!\n";
    print "wrote $name\n";
}
~~~~

`dump-tree.pl` (its helper, run once per library):

~~~~perl
#!/usr/bin/env perl
# D14 helper: parse one entry file with a chosen CWF lib and print, as JSON, what
# the invariants compare. Usage: dump-tree.pl <lib> <file> <backlog|changelog>
use strict;
use warnings;
use utf8;
use JSON::PP ();

my ($lib, $file, $kind) = @ARGV;
die "usage\n" unless defined $kind;
unshift @INC, $lib;
require CWF::Backlog;

my ($tree, $errs) = $kind eq 'backlog'
    ? CWF::Backlog::parse_backlog_tree($file)
    : CWF::Backlog::parse_changelog_tree($file);

my $nonblank = sub { [ grep { /\S/ } map { s/\n\z//r } @_ ] };
my @entries = map {
    my $e = $_;
    {
        title    => $e->{title},
        task_num => $e->{task_num},
        meta     => [ sort map { "$_->{key}=$_->{value}" } @{$e->{metadata}} ],
        subs     => scalar @{$e->{subsections}},
        flat     => $nonblank->(split /^/, CWF::Backlog::_serialize_entry($e)),
    }
} @{$tree->{entries}};

print JSON::PP->new->canonical->encode({
    errors  => [ map { "$_->{rule}\@$_->{line}" } @$errs ],
    intro   => $nonblank->(@{$tree->{intro}}),
    entries => \@entries,
});
~~~~

`repair-task-138.pl` (owner decision):

~~~~perl
#!/usr/bin/env perl
# Task 275.3, owner decision after the D14 correction: repair the CHANGELOG
# entry where Task 138's heading was lost. Run once, after
# correct-entry-files.pl, from the repository root; not committed.
#
# Before (one entry, `## Task 139: …`):
#   metadata  Status, Duration, Impact (139), Status, Duration, Impact (138)
#   subs      Changes, Notable, New Backlog Items, Retired Backlog Items,
#             <4 sections of the retired item, split out by the D15 defect>,
#             Changes, Notable, New Backlog Items (138)
# After:
#   `## Task 139: …` with its own three metadata fields and its first four
#   subsections, the retired item's four sections embedded back into Retired
#   Backlog Items as `#####` (the D15 form); then `## Task 138: …` with the other
#   three metadata fields and the last three subsections.
#
# Usage: repair-task-138.pl [--dry-run]
use strict;
use warnings;
use utf8;
use Encode qw(encode);

my $DRY  = grep { $_ eq '--dry-run' } @ARGV;
my $ROOT = '/home/matt/repo/coding-with-files';
my $PATH = "$ROOT/CHANGELOG.md";
my $TITLE_138 = 'Remove cd-to-git-root cargo cult from cwf-backlog-manager SKILL.md';
unshift @INC, "$ROOT/.cwf/lib";
require CWF::Backlog;

sub slurp { open my $fh, '<:raw', $_[0] or die "$_[0]: $!"; local $/; scalar <$fh> }
sub flat  { my ($t) = @_; [ grep { /\S/ } split /\n/, CWF::Backlog::serialize_tree($t) ] }

my $bytes = slurp($PATH);
my ($tree, $errs) = CWF::Backlog::parse_tree_string($bytes, 'changelog', $PATH);
die "refusing: CHANGELOG.md does not parse cleanly\n" if @$errs;
my $before_flat = flat($tree);
my $before_n    = @{ $tree->{entries} };
my @before_other = map { CWF::Backlog::_serialize_entry($_) }
                   grep { $_->{task_num} ne '139' } @{ $tree->{entries} };

my ($e139, $i139) = CWF::Backlog::find_changelog_entry_by_task_num($tree, '139');
die "refusing: no Task 139 entry\n" unless $e139;
die "refusing: a Task 138 entry already exists\n"
    if CWF::Backlog::find_changelog_entry_by_task_num($tree, '138');

# --- The exact shape, or nothing ---------------------------------------------
my @keys = map { $_->{key} } @{ $e139->{metadata} };
die "refusing: Task 139 metadata is not the expected doubled triple (@keys)\n"
    unless "@keys" eq 'Status Duration Impact Status Duration Impact';
my @meta138 = @{ $e139->{metadata} }[3 .. 5];
die "refusing: the second Impact is not Task 138's\n"
    unless $meta138[2]{value} =~ /cwf-backlog-manager\/SKILL\.md/ && $meta138[2]{value} =~ /git rev-parse --show-toplevel/;

my @names = map { $_->{name} } @{ $e139->{subsections} };
my @want = ('Changes', 'Notable', 'New Backlog Items', 'Retired Backlog Items',
            '1. Perl invocation shape', '2. Convention docs structure and CLAUDE.md anchoring',
            'Why "Very High"', 'Suggested task split',
            'Changes', 'Notable', 'New Backlog Items');
die "refusing: Task 139 subsections are not the expected eleven:\n  @names\n"
    unless join("\0", @names) eq join("\0", @want);

# --- Repair --------------------------------------------------------------------
my @subs     = @{ $e139->{subsections} };
my $retired  = $subs[3];
my @embedded = @subs[4 .. 7];
my @subs138  = @subs[8 .. 10];

for my $s (@embedded) {
    push @{ $retired->{body_raw} }, "\n", "##### $s->{name}\n", @{ $s->{body_raw} };
}
$e139->{subsections} = [ @subs[0 .. 3] ];
$e139->{metadata}    = [ @{ $e139->{metadata} }[0 .. 2] ];

my $e138 = {
    type => 'Task', task_num => '138', title => $TITLE_138, header_lineno => undef,
    metadata => \@meta138, subsections => \@subs138, body_raw => [],
};
splice @{ $tree->{entries} }, $i139 + 1, 0, $e138;

# --- Invariants --------------------------------------------------------------
my $out = CWF::Backlog::serialize_tree($tree);
my ($again, $e2) = CWF::Backlog::parse_tree_string(encode('UTF-8', $out), 'changelog', $PATH);
die "invariant: the repaired file does not parse cleanly\n" if @$e2;
die "invariant: not idempotent\n" unless CWF::Backlog::serialize_tree($again) eq $out;
die "invariant: entry count is not +1\n" unless @{ $again->{entries} } == $before_n + 1;
my $v = CWF::Backlog::validate_changelog_tree($again, $PATH);
my @verr = grep { ($_->{severity} // 'error') eq 'error' } @$v;
die "invariant: validate still reports: " . join(', ', map { "$_->{rule}\@$_->{line}" } @verr) . "\n"
    if @verr;

# Content: the same non-blank lines as a multiset, except the one added heading
# and the four headings demoted from `###` to `#####`.
my (%a, %b);
$a{$_}++ for @$before_flat;
$b{$_}++ for @{ flat($again) };
$b{"## Task 138: $TITLE_138"}--;
# One occurrence each: the same heading text can appear in another entry.
for my $s (@embedded) {
    $b{"##### $s->{name}"}--;
    $b{"### $s->{name}"}++;
}
delete $b{$_} for grep { !$b{$_} } keys %b;
my @diff = grep { ($a{$_} // 0) != ($b{$_} // 0) } (keys %a, keys %b);
die "invariant: content differs beyond the repair:\n  " . join("\n  ", @diff[0 .. ($#diff < 4 ? $#diff : 4)]) . "\n"
    if @diff;

# Every other entry is untouched, in order.
my @after_other = map { CWF::Backlog::_serialize_entry($_) }
                  grep { $_->{task_num} !~ /\A13[89]\z/ } @{ $again->{entries} };
die "invariant: an entry other than 138/139 changed\n"
    unless join("\0", @after_other) eq join("\0", @before_other);

print "entries: $before_n -> ", scalar @{ $again->{entries} }, "\n";
print "Task 139: metadata 6 -> 3, subsections 11 -> 4 (4 sections embedded as #####)\n";
print "Task 138: restored with 3 metadata fields and 3 subsections\n";
print "validate: no errors; content multiset equal apart from the repair\n";
if ($DRY) { print "dry run: nothing written\n"; exit 0 }

my $stage = "$ROOT/.CHANGELOG.md.task-275.3";
open my $fh, '>:raw', $stage or die "$stage: $!";
print $fh encode('UTF-8', $out);
close $fh or die "$stage: $!";
chmod((stat $PATH)[2] & 07777, $stage) or die "chmod: $!";
rename $stage, $PATH or die "rename: $!";
print "wrote CHANGELOG.md\n";
~~~~

## Blockers Encountered

- S7b stopped once, as the design requires, when CHANGELOG-003 surfaced the lost
  Task 138 heading. Resolved by owner decision (repair in S7b).
- Review round 1 (reports `changeset-reviews/implementation-exec/01aa9e21133d-1789639962/`):
  findings in all five lenses. The owner selected security 1 and 2, and
  improvements/misalignment 3, 4, 5, 6, 7 and 10; acted on in `daa533f0`. The rest
  were accepted as recorded. Round 2 below reviews the changeset with those fixes.
- Review round 2 (reports linked below): findings in all five lenses. The owner
  chose to fix the misattributed undecidable refusal (new class
  `undecidable-heading`) and to make `$TASK_REFERENCE_RE` `/aai`, both in
  `8ca68b61`. Two became BACKLOG entries in the same commit: the CHANGELOG intro
  accepting a malformed entry heading, and BACKLOG-000 plus the `# Changelog`
  count bypassing the shared heading rule. The rest were accepted as recorded:
  the reader falling back to PERL5LIB, `plan_review_states_get` `{}`, the wider
  GLOBAL-002 scope, and the minor items. No third round: it would breach the cap
  and the fixes are covered by regression tests (both red on the old code).
- Pass 3: see `## Pass 3 Results`.

## Pass 3 Results

A manual review of `8ca68b61` (five reviewers, plain `git show`, reports not
captured) found the `undecidable-heading` message wrong for `level1-in-block`,
a redundant `closure_refusal` call, and constant/POD formatting. The owner chose
to fix all three; done in `a13ef27b` with the `TaskState.pm` sha256 refreshed.
The new level1-in-block assertions pass on the old code too (its message already
echoed the detail), so they add coverage, not a red/green proof of the wording.
Suite 113 files / 2236 PASS; `cwf-manage validate` OK.

The skill's changeset helper anchored at `01aa9e21` (the anchor never moves
within a phase) and breached the cap: 2080 production lines > 2000. The halt was
recorded. By owner decision the five reviewers were then run manually over
`7316e27f..a13ef27b` (107 lines): security, best-practice, improvements,
robustness and misalignment all no findings. Robustness noted, optionally, that
the plan-shape check at `t/review-round-headings.t:138` could assert the class.
The owner waived the halted window on that basis (record below). The review
sections above stay as round 2 recorded them.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/changeset-reviews/implementation-exec/01aa9e21133d-1789648752/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/changeset-reviews/implementation-exec/01aa9e21133d-1789648752/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/changeset-reviews/implementation-exec/01aa9e21133d-1789648752/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/changeset-reviews/implementation-exec/01aa9e21133d-1789648752/robustness.md`

In both rounds the first capture held the reviewer's acknowledgement (`error`);
the reviewer was resumed and re-sent the report, which classified `findings`.

### Misalignment Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.3-bugfix-one-section-extent-function/changeset-reviews/implementation-exec/01aa9e21133d-1789648752/misalignment.md`

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable) — the
      deviations are recorded per step above
- [x] No planned work deferred without user approval — the BACKLOG retire moves
      to the retrospective as d- planned
- [x] If work deferred: Follow-up task created and linked — none needed

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented S1–S8 and S7b in nine commits. Deviations and measurements are
recorded per step above.

## Lessons Learned
The review anchor does not move within a phase, so re-entering `f` after its own
checkpoint measured 107 lines of fixes as the phase's whole 2080-line window and
breached the cap. The breach was mechanical, not a judgement that the fixes were
unreviewable — and it is the reason this phase carries the task's only waiver. Filed.

The manual review route the owner then chose produces real verdicts and no captured
evidence: the hook never fires, so the waiver's basis lives in the session transcript
rather than on disk. Also filed.

## Review: Owner Choice (Waived)

**State**: waived

Pass 3 fixes (7316e27f..a13ef27b) reviewed manually by all five reviewers: no findings. The rest of the window was reviewed in rounds 1 and 2.

```text
window 01aa9e21133d8d391920f27db7f5ab0f3e220a13 phase f production 2080 cap 2000 files 118
digest 29014150f9f4
```
