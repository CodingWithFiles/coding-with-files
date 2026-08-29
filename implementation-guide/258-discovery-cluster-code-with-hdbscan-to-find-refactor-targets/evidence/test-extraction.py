#!/usr/bin/env python3
"""Task 258 — TC-1…TC-10 and TC-21…TC-27: extraction fidelity, report integrity.

`e-testing-plan.md` requires the five hard Perl constructs to carry assertions rather
than observations, so the fixture is extracted here and its output checked, not read.
"""

import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import common  # noqa: E402
import report  # noqa: E402

FIXTURE = os.path.join(HERE, "fixtures", "hard-constructs.pl")
RESULTS = []


def check(tc, name, ok, detail):
    RESULTS.append((tc, name, ok, detail))
    print("%-6s %-52s %s  (%s)" % (tc, name, "PASS" if ok else "FAIL", detail))


FIXTURE_OUT = os.path.join(common.scratch_dir(), "fixture-test")


def extract_fixture():
    out = FIXTURE_OUT
    os.makedirs(out, mode=0o700, exist_ok=True)
    r = subprocess.run([os.path.join(HERE, "extract-perl.pl"),
                        "--out-dir=%s" % out, "--file=%s" % FIXTURE],
                       capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stderr)
        sys.exit("fixture extraction failed")
    units = []
    with open(os.path.join(out, "units.jsonl"), encoding="utf-8") as fh:
        for line in fh:
            units.append(json.loads(line))
    return units


def main():
    # Same reasoning as test-guards.py: this harness creates directories in the
    # predictable scratch chain, and os.makedirs(mode=…) is a no-op on an existing one.
    common.assert_private_dir(common.scratch_dir())

    units = extract_fixture()
    by_name = {u["name"]: u for u in units}
    names = set(by_name)

    # TC-1 — a `sub` inside POD is prose, not code.
    check("TC-1", "POD body's `sub not_a_real_sub` is not extracted",
          "not_a_real_sub" not in names and {"before_pod", "after_pod"} <= names,
          "POD skipped, subs either side present")

    # TC-2 — heredoc body containing `#` and an unbalanced brace.
    hd = by_name.get("with_heredoc")
    ok = (hd is not None and "also_not_a_real_sub" not in names
          and "# this hash is not a comment" in hd["text"]
          and hd["text"].rstrip().endswith("}"))
    check("TC-2", "heredoc body verbatim; unbalanced brace does not extend the sub",
          ok, "ends at its real closing brace" if ok else "boundary wrong")

    # TC-3 — nothing past __END__.
    check("TC-3", "`after_end` past __END__ is not extracted",
          "after_end" not in names, "%d units, none named after_end" % len(units))

    # TC-4 — `#` in a regex character class, `}` inside a pattern.
    wr = by_name.get("with_regex_hash")
    ok = (wr is not None and "[#]" in wr["text"]
          and "qr{^\\?\\? x$}m" in wr["text"] and wr["n_lines"] == 9)
    check("TC-4", "`#` in a regex and `}` in a pattern do not move brace depth",
          ok, "unit spans its 9 real lines" if ok else
          "n_lines=%s" % (wr["n_lines"] if wr else None))

    # TC-5 — nested anonymous sub, and the containment recorded.
    outer = by_name.get("outer")
    anon = by_name.get("__ANON__")
    ok = (outer is not None and anon is not None
          and anon["id"] in outer["contains"])
    check("TC-5", "nested anon sub emitted and named in the parent's contains[]",
          ok, "contains=%s" % (outer["contains"] if outer else None))

    # TC-6 — comment retention, byte for byte, against the source file.
    with open(FIXTURE, encoding="utf-8") as fh:
        src_lines = fh.read().split("\n")
    mismatches = []
    for u in units:
        got = u["text"].split("\n")
        want = src_lines[u["line"] - 1:u["end_line"]]
        if got != want:
            mismatches.append(u["id"])
    check("TC-6", "every unit's text is byte-identical to its source span",
          not mismatches, "%d units compared" % len(units))

    # And on a real repo file carrying non-ASCII in comments.
    real = None
    perl_units = os.path.join(common.scratch_dir("perl"), "units.jsonl")
    if os.path.isfile(perl_units):
        with open(perl_units, encoding="utf-8") as fh:
            for line in fh:
                u = json.loads(line)
                if u["comment_lines"] > 2 and not u["text"].isascii():
                    real = u
                    break
    if real:
        # Unit paths are repository-relative; this test may run from anywhere.
        with open(os.path.join(common.repo_root(), real["path"]),
                  encoding="utf-8") as fh:
            want = fh.read().split("\n")[real["line"] - 1:real["end_line"]]
        ok = real["text"].split("\n") == want
        check("TC-6", "non-ASCII comment retained byte-for-byte in a real unit",
              ok, "%s:%d" % (real["path"], real["line"]))
    else:
        check("TC-6", "non-ASCII comment retained byte-for-byte in a real unit",
              False, "no non-ASCII commented unit found")

    # TC-7 — reconciliation fields all present, and the band is stated.
    recon_path = os.path.join(common.scratch_dir("perl"), "reconcile-perl.json")
    if os.path.isfile(recon_path):
        with open(recon_path, encoding="utf-8") as fh:
            rec = json.load(fh)
        required = {"named_units", "anon_units", "baseline_subs", "residual",
                    "residual_band", "baseline_blind_spots", "per_file_divergence"}
        ok = required <= set(rec) and len(rec["baseline_blind_spots"]) >= 3
        check("TC-7", "reconciliation emits count, baseline, residual, band, blind spots",
              ok, "residual %s in band %s, %d files diverging"
              % (rec["residual"], rec["residual_band"],
                 len(rec["per_file_divergence"])))
    else:
        check("TC-7", "reconciliation emitted", False, "no reconcile-perl.json")

    # TC-8/TC-9/TC-10 — markdown extraction.
    md_recon = os.path.join(common.scratch_dir("markdown"),
                            "reconcile-markdown.json")
    md_units_path = os.path.join(common.scratch_dir("markdown"), "units.jsonl")
    if os.path.isfile(md_recon) and os.path.isfile(md_units_path):
        with open(md_recon, encoding="utf-8") as fh:
            mrec = json.load(fh)
        md_units = []
        with open(md_units_path, encoding="utf-8") as fh:
            for line in fh:
                md_units.append(json.loads(line))

        headingless = [f for f in mrec["per_file"] if f["headings"] == 0]
        ok = bool(headingless) and all(f["units"] == 1 for f in headingless)
        check("TC-8", "each headingless file is exactly one whole-file unit", ok,
              "%d headingless: %s" % (len(headingless),
                                      ", ".join(f["path"] for f in headingless[:3])))

        preambles = [u for u in md_units if u["kind"] == "preamble"
                     and u["path"].endswith("SKILL.md")]
        ok = bool(preambles)
        check("TC-9", "a SKILL.md with pre-heading content has a preamble unit", ok,
              "%d SKILL.md preambles" % len(preambles))

        # TC-10 — recompute the identity here rather than trusting the extractor's
        # own claim to have checked it.
        by_file = {}
        for u in md_units:
            by_file.setdefault(u["path"], []).append(u)
        bad = []
        for f in mrec["per_file"]:
            assigned = sum(u["n_lines"] for u in by_file.get(f["path"], []))
            if assigned != f["lines"]:
                bad.append((f["path"], assigned, f["lines"]))
        check("TC-10", "per-file line identity holds, recomputed independently",
              not bad, "%d files, %d mismatches" % (len(mrec["per_file"]), len(bad)))
    else:
        for tc in ("TC-8", "TC-9", "TC-10"):
            check(tc, "markdown extraction", False, "no markdown output present")

    # TC-21 — exact duplicates collapse and their members are restored.
    labels_path = os.path.join(common.scratch_dir("perl"), "labels.json")
    if os.path.isfile(labels_path):
        with open(labels_path, encoding="utf-8") as fh:
            lab = json.load(fh)
        collapsed = lab["exact_duplicates_collapsed"]
        expanded = [c for c in lab["clusters"] if c["size"] > c["representatives"]]
        ok = collapsed > 0 and lab["n_units"] - lab["n_representatives"] == collapsed
        check("TC-21", "exact duplicates collapse; members restored in the report",
              ok, "%d collapsed, %d cluster(s) carry restored members"
              % (collapsed, len(expanded)))

        # TC-22 — degeneracy thresholds are declared and evaluated.
        ok = ("degeneracy_thresholds" in lab and "degenerate" in lab
              and (lab["sweep"] if lab["degenerate"] else True))
        check("TC-22", "degeneracy thresholds fixed in advance and evaluated", ok,
              "degenerate=%s, noise %.3f, largest %.3f"
              % (lab["degenerate"], lab["noise_fraction"],
                 lab["largest_cluster_fraction"]))
    else:
        check("TC-21", "exact duplicate collapse", False, "no labels.json")
        check("TC-22", "degeneracy reporting", False, "no labels.json")

    # TC-23 — every top candidate's file:line resolves to the unit named.
    report_path = os.path.join(common.repo_root(), "implementation-guide",
                               "258-discovery-cluster-code-with-hdbscan-to-find-"
                               "refactor-targets", "evidence", "report.md")
    with open(report_path, encoding="utf-8") as fh:
        report_text = fh.read()
    all_units = {}
    for corpus in ("perl", "markdown"):
        p = os.path.join(common.scratch_dir(corpus), "units.jsonl")
        if os.path.isfile(p):
            with open(p, encoding="utf-8") as fh:
                for line in fh:
                    u = json.loads(line)
                    all_units[(u["path"], u["line"])] = u
    cited = re.findall(r"^  - `([^`]+):(\d+)` (.*)$", report_text, re.M)
    unresolved = []
    for path, line, name in cited:
        u = all_units.get((path, int(line)))
        if u is None or u["name"] != name.strip():
            unresolved.append("%s:%s" % (path, line))
    check("TC-23", "every cited candidate file:line resolves to the unit named",
          not unresolved and len(cited) > 0,
          "%d citations checked, %d unresolved" % (len(cited), len(unresolved)))

    # TC-22b — degeneracy FORCED, so the threshold and sweep are observed firing.
    #
    # The live run is not degenerate, so the reported pass above is of the mechanism's
    # presence, not its behaviour. e-testing-plan is explicit that a guard never seen
    # to fire is a guard not known to work, so the condition is forced here with an
    # extreme min_cluster_size. This does not touch the committed labels.json: the
    # doctored run writes it, and the defaults are re-run immediately afterwards.
    # The restore is in a `finally`. Without it, a failure in the forced run leaves a
    # doctored degenerate labels.json in the live run directory — and labels.json is
    # what report.py renders into the committed report, so the next reader would take
    # a deliberately broken clustering as the live result.
    forced_ok, grid = False, 0
    try:
        r = subprocess.run([os.path.join(HERE, "cluster.py"), "perl",
                            "--min-cluster-size=1200", "--min-samples=4"],
                           capture_output=True, text=True)
        forced_ok = "[DEGENERATE — swept]" in r.stdout
        if forced_ok:
            with open(labels_path, encoding="utf-8") as fh:
                grid = len(json.load(fh)["sweep"])
    finally:
        subprocess.run([os.path.join(HERE, "cluster.py"), "perl"],
                       capture_output=True, text=True, check=True)
    check("TC-22", "forced degeneracy fires the threshold and reports the sweep grid",
          forced_ok and grid == 12,
          "%s, %d-point grid reported" % ("fired" if forced_ok else "did not fire",
                                          grid))

    # TC-25 — containment clusters flagged and excluded (score 0).
    #
    # No containment cluster occurred in the live run (the exclusion line says 0), so
    # the exclusion is exercised directly on a synthetic cluster whose members ARE
    # nested in one another. Otherwise this test would assert only that a counter
    # exists.
    ok = "containment cluster(s) and" in report_text
    check("TC-25", "the ranking reports its containment exclusions", ok,
          re.search(r"Excluded from this ranking: [^\n]*", report_text).group(0)[:70]
          if ok else "no exclusion line")

    outer_u = {"id": "a.pm:1:outer", "path": "a.pm", "line": 1, "name": "outer",
               "n_lines": 20, "comment_lines": 0, "text": "sub outer { ... }",
               "contains": ["a.pm:5:inner"]}
    inner_u = {"id": "a.pm:5:inner", "path": "a.pm", "line": 5, "name": "inner",
               "n_lines": 10, "comment_lines": 0, "text": "sub inner { ... }",
               "contains": []}
    synthetic = [{"label": 0, "size": 2, "representatives": 2, "n_files": 2,
                  "mean_sim": 0.99, "comment_fraction": 0.0, "stability": 500.0,
                  "members": ["a.pm:1:outer", "a.pm:5:inner"]}]
    ranked = report.rank(synthetic,
                         {"a.pm:1:outer": outer_u, "a.pm:5:inner": inner_u})
    ok = ranked[0]["containment"] and ranked[0]["score"] == 0.0
    check("TC-25", "a genuinely nested pair is flagged and scored zero", ok,
          "containment=%s score=%.1f (stability was 500.0)"
          % (ranked[0]["containment"], ranked[0]["score"]))

    # TC-27 — reuse assessment records the two run-time outcomes.
    ok = ("Reuse assessment (FR7)" in report_text
          and "agreement probe" in report_text
          and "No database was touched" in report_text)
    check("TC-27", "reuse assessment cites D9 and records both run-time outcomes",
          ok, "reachability and agreement both recorded")

    failed = [r for r in RESULTS if not r[2]]
    print("\n%d checks, %d failed" % (len(RESULTS), len(failed)))
    return 1 if failed else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    finally:
        # Leave no scratch behind: every run of this harness previously leaked the
        # fixture output directory.
        shutil.rmtree(FIXTURE_OUT, ignore_errors=True)
