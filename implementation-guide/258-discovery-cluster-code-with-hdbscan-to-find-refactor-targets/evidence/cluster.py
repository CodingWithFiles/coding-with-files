#!/usr/bin/env python3
"""Task 258 — HDBSCAN, hand-rolled in numpy (d-implementation-plan Step 5).

Neither `hdbscan` nor `sklearn` nor `scipy` is installed on this machine and none will
be, so the algorithm is implemented directly: cosine distance on L2-normalised vectors
-> core distance -> mutual reachability -> Prim MST (dense) -> single-linkage hierarchy
-> condensed tree at min_cluster_size -> excess-of-mass selection. Unselected points are
labelled -1.

A hand-rolled clusterer that is subtly wrong produces plausible clusters and no error,
so `--self-test` carries three oracles and `run --cluster-and-report` executes it before
every run rather than leaving it as an optional check.
"""

import argparse
import json
import os
import sys

import numpy as np

from common import (assert_private_dir, atomic_write, die, scratch_dir, sha256_file)

DEFAULT_MIN_CLUSTER_SIZE = 3
DEFAULT_MIN_SAMPLES = 2

# Degeneracy thresholds, fixed in advance so the sweep is not a search for a result
# that looks good after seeing the data.
NOISE_FRACTION_LIMIT = 0.90
LARGEST_CLUSTER_LIMIT = 0.50
SWEEP_MIN_CLUSTER_SIZE = (2, 3, 5, 8)
SWEEP_MIN_SAMPLES = (1, 2, 4)

# The finite stand-in for 1/0 in the condensed tree — see condense() for why an actual
# infinity is not survivable. 1e12 is far above any lambda a real cosine distance
# produces (the smallest non-zero float32 distance here is ~1e-7, giving ~1e7), so it
# preserves the ordering it stands in for.
LAMBDA_MAX = 1e12


# ---------------------------------------------------------------------------
# The algorithm
# ---------------------------------------------------------------------------

def cosine_distance(vectors):
    """1 - cosine similarity. Vectors arrive L2-normalised, so this is 1 - V V^T.

    Clipped into [0, 2] because floating-point error puts a self-similarity fractionally
    above 1, and a negative distance breaks the MST's ordering invariant.
    """
    sim = vectors @ vectors.T
    dist = 1.0 - sim
    np.fill_diagonal(dist, 0.0)
    return np.clip(dist, 0.0, 2.0)


def core_distances(dist, min_samples):
    """Distance to the min_samples-th nearest neighbour, EXCLUDING the point itself.

    Row 0 of a sorted row is always the self-distance, so index min_samples is the
    min_samples-th other point. With fewer points than min_samples the farthest
    available neighbour is used rather than raising: a corpus that small is a test
    fixture, not a run.
    """
    n = dist.shape[0]
    k = min(min_samples, n - 1)
    part = np.partition(dist, k, axis=1)
    return part[:, k]


def mutual_reachability(dist, core):
    """max(core_i, core_j, d_ij) — the distance that makes sparse regions expensive."""
    return np.maximum(np.maximum(core[:, None], core[None, :]), dist)


def prim_mst(mr):
    """Prim's algorithm on the dense mutual-reachability matrix.

    Dense is the right choice here and not laziness: the corpora are ~2100 and ~3500
    units, so the matrix is 3500^2 float64 ~= 98 MB. That is comfortably in memory on a
    desktop, and a sparse neighbour graph would need a correctness argument about
    whether the omitted edges could have belonged to the MST. (The design recorded this
    as "~8 MB", computed for a 1000-unit corpus before the markdown side was measured;
    the figure is corrected here and in report.md.)
    """
    n = mr.shape[0]
    in_tree = np.zeros(n, dtype=bool)
    best = np.full(n, np.inf)
    best_from = np.full(n, -1, dtype=np.int64)
    edges = []

    current = 0
    in_tree[0] = True
    for _ in range(n - 1):
        row = mr[current]
        better = (~in_tree) & (row < best)
        best[better] = row[better]
        best_from[better] = current
        best[in_tree] = np.inf
        nxt = int(np.argmin(best))
        edges.append((int(best_from[nxt]), nxt, float(best[nxt])))
        in_tree[nxt] = True
        best[nxt] = np.inf
        current = nxt
    return edges


def single_linkage(edges, n):
    """MST edges -> a scipy-shaped linkage matrix: rows of (left, right, dist, size).

    Nodes 0..n-1 are the leaves; row i creates node n+i. Union-find with a
    current-cluster map, which is the standard reduction from an MST to a
    single-linkage dendrogram.
    """
    order = sorted(edges, key=lambda e: e[2])
    parent = list(range(n))
    size = [1] * n
    node_of = list(range(n))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    out = np.zeros((n - 1, 4))
    for i, (a, b, d) in enumerate(order):
        ra, rb = find(a), find(b)
        na, nb = node_of[ra], node_of[rb]
        out[i] = (na, nb, d, size[ra] + size[rb])
        parent[ra] = rb
        size[rb] = size[ra] + size[rb]
        node_of[rb] = n + i
    return out


def _bfs(hierarchy, root, n):
    """Every node in the subtree rooted at `root`, including internal nodes."""
    out = []
    stack = [root]
    while stack:
        node = stack.pop()
        out.append(node)
        if node >= n:
            left, right = hierarchy[node - n][0], hierarchy[node - n][1]
            stack.append(int(left))
            stack.append(int(right))
    return out


def condense(hierarchy, n, min_cluster_size):
    """Condensed tree: rows of (parent, child, lambda, child_size).

    A split where both sides are large enough creates two new clusters. A split where
    one side is too small is not a split at all — the small side's points "fall out" of
    the surviving cluster at that lambda, which is what makes the stability measure
    below mean anything.
    """
    root = 2 * n - 2
    relabel = {root: n}
    next_label = n + 1
    ignore = set()
    result = []

    for node in _bfs(hierarchy, root, n):
        if node in ignore or node < n:
            continue
        left, right, dist, _ = hierarchy[node - n]
        left, right = int(left), int(right)
        # A zero merge distance is reachable, and an infinite lambda poisons everything
        # downstream: stability becomes (inf - inf) * size = nan, every comparison in
        # select_clusters is False against nan so selection silently takes the
        # else-branch, json.dump writes a bare NaN literal, and report.py's score sorts
        # arbitrarily. Nothing anywhere asserted finiteness.
        #
        # Zero is reachable because cosine_distance computes 1.0 - sim on float32
        # vectors: two distinct units whose dot product rounds to exactly 1.0 give a
        # distance of exactly 0. The exact-duplicate collapse does not cover this — it
        # keys on unit text, so it catches byte-identical text, not distinct text with
        # identical vectors, which is precisely the case that produces the zero.
        #
        # LAMBDA_MAX substitutes a large finite value, so such a pair is still the
        # tightest possible merge without making the arithmetic undefined.
        lam = LAMBDA_MAX if dist <= 0 else min(1.0 / dist, LAMBDA_MAX)
        lcount = int(hierarchy[left - n][3]) if left >= n else 1
        rcount = int(hierarchy[right - n][3]) if right >= n else 1

        if lcount >= min_cluster_size and rcount >= min_cluster_size:
            relabel[left] = next_label
            next_label += 1
            result.append((relabel[node], relabel[left], lam, lcount))
            relabel[right] = next_label
            next_label += 1
            result.append((relabel[node], relabel[right], lam, rcount))
        elif lcount < min_cluster_size and rcount < min_cluster_size:
            for side in (left, right):
                for sub in _bfs(hierarchy, side, n):
                    if sub < n:
                        result.append((relabel[node], sub, lam, 1))
                    ignore.add(sub)
        else:
            big, small = (left, right) if lcount >= rcount else (right, left)
            relabel[big] = relabel[node]
            for sub in _bfs(hierarchy, small, n):
                if sub < n:
                    result.append((relabel[node], sub, lam, 1))
                ignore.add(sub)

    return np.array(result, dtype=[("parent", np.int64), ("child", np.int64),
                                   ("lambda_val", np.float64),
                                   ("child_size", np.int64)])


def stabilities(tree):
    """Excess of mass: for each cluster, sum of (lambda_fallout - lambda_birth)."""
    # A cluster is born at the lambda of the row in which it appears as a child.
    births = {}
    for row in tree:
        births[int(row["child"])] = float(row["lambda_val"])
    root = int(tree["parent"].min())
    births[root] = 0.0

    stab = {}
    for row in tree:
        parent = int(row["parent"])
        birth = births.get(parent, 0.0)
        stab[parent] = stab.get(parent, 0.0) + \
            (float(row["lambda_val"]) - birth) * int(row["child_size"])
    return stab


def select_clusters(tree, stab):
    """Bottom-up excess-of-mass selection.

    A cluster is selected when its own stability beats the total of its selected
    descendants; otherwise the descendants win and it is not selected. This is what
    lets HDBSCAN pick different densities in different parts of the space.
    """
    clusters = sorted(stab.keys(), reverse=True)
    cluster_set = set(clusters)
    children_of = {c: [] for c in clusters}
    for row in tree:
        child = int(row["child"])
        if child in cluster_set:
            children_of[int(row["parent"])].append(child)

    # The ROOT is excluded from selection, not merely discarded afterwards. The root
    # cluster is the whole dataset, so its excess of mass beats almost any partition of
    # itself; leaving it in the loop lets it win, deselect every child, and then be
    # dropped at the end — yielding zero clusters and 100% noise. That is what this
    # implementation did on the Perl corpus at every parameter pair but one, which is
    # the shape of a bug rather than a property of the data.
    root = min(clusters)
    node_list = [c for c in clusters if c != root]

    selected = set(node_list)
    adjusted = dict(stab)
    for c in node_list:                     # descending label == deepest first
        kids = children_of.get(c, [])
        subtotal = sum(adjusted[k] for k in kids)
        if kids and subtotal > adjusted[c]:
            adjusted[c] = subtotal
            selected.discard(c)
        else:
            for k in kids:
                for d in _descendants(children_of, k):
                    selected.discard(d)
                selected.discard(k)

    return selected


def _descendants(children_of, node):
    out = []
    stack = list(children_of.get(node, []))
    while stack:
        cur = stack.pop()
        out.append(cur)
        stack.extend(children_of.get(cur, []))
    return out


def labels_from(tree, selected, n):
    """-1 for every point not inside a selected cluster."""
    parent_of = {}
    for row in tree:
        parent_of[int(row["child"])] = int(row["parent"])

    label_of_cluster = {c: i for i, c in enumerate(sorted(selected))}
    labels = np.full(n, -1, dtype=np.int64)
    for row in tree:
        child = int(row["child"])
        if child >= n or row["child_size"] != 1:
            continue
        cur = int(row["parent"])
        while cur is not None:
            if cur in label_of_cluster:
                labels[child] = label_of_cluster[cur]
                break
            cur = parent_of.get(cur)
    return labels


def hdbscan(vectors, min_cluster_size=DEFAULT_MIN_CLUSTER_SIZE,
            min_samples=DEFAULT_MIN_SAMPLES):
    n = vectors.shape[0]
    if n < 2:
        return np.full(n, -1, dtype=np.int64), {}
    dist = cosine_distance(vectors)
    core = core_distances(dist, min_samples)
    mr = mutual_reachability(dist, core)
    edges = prim_mst(mr)
    hierarchy = single_linkage(edges, n)
    tree = condense(hierarchy, n, min_cluster_size)
    if tree.size == 0:
        return np.full(n, -1, dtype=np.int64), {}
    stab = stabilities(tree)
    # Assert what the LAMBDA_MAX substitution is there to guarantee. A hand-rolled
    # clusterer's errors are silent and plausible, so the invariant is checked rather
    # than reasoned about.
    bad = [c for c, s in stab.items() if not np.isfinite(s)]
    if bad:
        die("non-finite stability for cluster(s) %s — the condensed tree produced an "
            "undefined lambda" % bad[:5], 6)
    selected = select_clusters(tree, stab)
    labels = labels_from(tree, selected, n)
    per_cluster = {label_i: float(stab[c])
                   for label_i, c in enumerate(sorted(selected))}
    return labels, per_cluster


# ---------------------------------------------------------------------------
# Oracles
# ---------------------------------------------------------------------------

def _brute_single_linkage(dist):
    """O(n^3) single linkage, written the naive way on purpose.

    Its only job is to disagree with the MST implementation if that one is wrong, so it
    shares no code with it.
    """
    n = dist.shape[0]
    groups = [[i] for i in range(n)]
    merges = []
    while len(groups) > 1:
        best = None
        for a in range(len(groups)):
            for b in range(a + 1, len(groups)):
                d = min(dist[i][j] for i in groups[a] for j in groups[b])
                if best is None or d < best[0]:
                    best = (d, a, b)
        d, a, b = best
        merges.append(round(d, 9))
        groups[a] = groups[a] + groups[b]
        del groups[b]
    return sorted(merges)


def self_test():
    """Three oracles. Any failure aborts the pipeline rather than warning."""
    rng = np.random.default_rng(20250829)
    results = []

    # Oracle 1 — planted blobs must be recovered.
    centres = rng.normal(size=(4, 32))
    centres /= np.linalg.norm(centres, axis=1)[:, None]
    pts, truth = [], []
    for c in range(4):
        block = centres[c] + rng.normal(scale=0.02, size=(25, 32))
        pts.append(block)
        truth.extend([c] * 25)
    v = np.vstack(pts)
    v /= np.linalg.norm(v, axis=1)[:, None]
    labels, _ = hdbscan(v.astype(np.float32), min_cluster_size=5, min_samples=3)
    found = len(set(labels[labels >= 0]))
    # Purity: every planted blob must land in exactly one found cluster.
    pure = all(len(set(labels[np.array(truth) == c])) == 1 for c in range(4))
    ok1 = found == 4 and pure and (labels >= 0).all()
    results.append(("planted-blobs", ok1,
                    "found %d clusters (expected 4), pure=%s, noise=%d"
                    % (found, pure, int((labels < 0).sum()))))

    # Oracle 2 — pure uniform noise must return all -1. A clusterer that always finds
    # something is the failure mode this catches, and it is the likeliest one.
    v2 = rng.normal(size=(120, 32))
    v2 /= np.linalg.norm(v2, axis=1)[:, None]
    labels2, _ = hdbscan(v2.astype(np.float32), min_cluster_size=5, min_samples=3)
    ok2 = bool((labels2 == -1).all())
    results.append(("uniform-noise-is-all-noise", ok2,
                    "%d of %d points clustered" % (int((labels2 >= 0).sum()),
                                                   len(labels2))))

    # Oracle 3 — the MST-derived merge heights must equal a brute-force single linkage
    # edge for edge, at a size where the O(n^3) version is affordable.
    v3 = rng.normal(size=(30, 8))
    v3 /= np.linalg.norm(v3, axis=1)[:, None]
    d3 = cosine_distance(v3.astype(np.float32))
    mine = sorted(round(e[2], 9) for e in prim_mst(d3))
    theirs = _brute_single_linkage(d3)
    ok3 = np.allclose(mine, theirs, atol=1e-7)
    results.append(("mst-matches-brute-force-single-linkage", ok3,
                    "%d edges compared" % len(mine)))

    for name, ok, detail in results:
        print("self-test %-38s %s  (%s)" % (name, "PASS" if ok else "FAIL", detail))
    return all(ok for _, ok, _ in results)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("corpus", nargs="?", choices=("perl", "markdown"))
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--min-cluster-size", type=int, default=DEFAULT_MIN_CLUSTER_SIZE)
    ap.add_argument("--min-samples", type=int, default=DEFAULT_MIN_SAMPLES)
    args = ap.parse_args()

    if args.self_test:
        sys.exit(0 if self_test() else 1)
    if not args.corpus:
        die("a corpus is required unless --self-test is given", 2)

    run_dir = scratch_dir(args.corpus)
    if os.path.isdir(run_dir):
        assert_private_dir(run_dir)
    units_path = os.path.join(run_dir, "units.jsonl")
    ids_path = os.path.join(run_dir, "ids.json")
    vec_path = os.path.join(run_dir, "vectors.npy")
    for path in (units_path, ids_path, vec_path):
        if not os.path.isfile(path):
            die("%s not found — the embed stage has not run for this corpus" % path)

    with open(ids_path, encoding="utf-8") as fh:
        ids_record = json.load(fh)

    # THE STAMP CHAIN IS VERIFIED BEFORE ANYTHING IS PARSED.
    #
    # Both stamps are checked here, over raw bytes, before units.jsonl is read as JSON
    # and before vectors.npy is loaded. Order matters and the first version had it
    # wrong: the stamp check sat after the parse, so a units.jsonl with a stray blank
    # line appended died in json.loads with a traceback and exit 1 — the generic
    # "something went wrong" — instead of the specific, actionable STALE diagnostic and
    # exit 5. TC-13 caught it. An identity check that only runs on files intact enough
    # to parse is not an identity check.
    actual = sha256_file(units_path)
    if actual != ids_record["input_stamp"]:
        die("STALE VECTORS: ids.json was built from units.jsonl %s but the file on "
            "disk is %s. Re-run embed for this corpus."
            % (ids_record["input_stamp"][:12], actual[:12]), 5)

    vec_actual = sha256_file(vec_path)
    if vec_actual != ids_record.get("vectors_stamp"):
        die("STALE VECTORS: ids.json records vectors.npy %s but the file on disk is "
            "%s. Re-run embed for this corpus."
            % (str(ids_record.get("vectors_stamp"))[:12], vec_actual[:12]), 5)

    units = []
    with open(units_path, encoding="utf-8") as fh:
        for lineno, line in enumerate(fh, 1):
            if not line.strip():
                continue
            try:
                units.append(json.loads(line))
            except json.JSONDecodeError as exc:
                die("units.jsonl line %d is not valid JSON (%s) — the file matched its "
                    "stamp, so it was written this way" % (lineno, exc), 5)

    # Set equality, not row order and not length: a length check passes for two
    # corpora that share a size, and row order is exactly what a re-extraction changes.
    if set(ids_record["ids"]) != set(u["id"] for u in units):
        die("id set mismatch between ids.json and units.jsonl", 5)

    vectors = np.load(vec_path, allow_pickle=False)
    if vectors.shape[0] != len(ids_record["ids"]):
        die("vectors.npy has %d rows, ids.json names %d"
            % (vectors.shape[0], len(ids_record["ids"])), 5)

    by_id = {u["id"]: u for u in units}
    ordered = [by_id[i] for i in ids_record["ids"]]

    # Exact duplicates collapse to one representative. Two byte-identical units are one
    # point in the space; leaving both in inflates every cluster containing them and
    # makes a copy-paste pair look like a dense region.
    first_of = {}
    rep_index, members = [], []
    for i, unit in enumerate(ordered):
        key = unit["text"]
        if key in first_of:
            members[first_of[key]].append(unit["id"])
        else:
            first_of[key] = len(rep_index)
            rep_index.append(i)
            members.append([unit["id"]])
    reps = vectors[rep_index]
    n_dupes = len(ordered) - len(rep_index)

    labels, stab = hdbscan(reps, args.min_cluster_size, args.min_samples)

    n = len(labels)
    noise_fraction = float((labels < 0).sum()) / n if n else 1.0
    sizes = {}
    for lab in labels:
        if lab >= 0:
            sizes[int(lab)] = sizes.get(int(lab), 0) + 1
    non_noise = sum(sizes.values())
    largest = max(sizes.values()) / non_noise if non_noise else 0.0
    degenerate = noise_fraction > NOISE_FRACTION_LIMIT or largest > LARGEST_CLUSTER_LIMIT

    sweep = []
    if degenerate:
        for mcs in SWEEP_MIN_CLUSTER_SIZE:
            for ms in SWEEP_MIN_SAMPLES:
                lab, _ = hdbscan(reps, mcs, ms)
                s = {}
                for x in lab:
                    if x >= 0:
                        s[int(x)] = s.get(int(x), 0) + 1
                nn = sum(s.values())
                sweep.append({
                    "min_cluster_size": mcs, "min_samples": ms,
                    "clusters": len(s),
                    "noise_fraction": float((lab < 0).sum()) / len(lab),
                    "largest_fraction": (max(s.values()) / nn) if nn else 0.0,
                })

    clusters = []
    for lab in sorted(sizes):
        idxs = [i for i, x in enumerate(labels) if x == lab]
        member_ids = [mid for i in idxs for mid in members[i]]
        member_units = [by_id[m] for m in member_ids]
        sub = reps[idxs]
        sims = sub @ sub.T
        iu = np.triu_indices(len(idxs), k=1)
        mean_sim = float(sims[iu].mean()) if len(idxs) > 1 else 1.0
        total_lines = sum(u["n_lines"] for u in member_units) or 1
        clusters.append({
            "label": int(lab),
            "size": len(member_ids),
            "representatives": len(idxs),
            "n_files": len(set(u["path"] for u in member_units)),
            "mean_sim": mean_sim,
            "comment_fraction": sum(u["comment_lines"] for u in member_units)
                                / total_lines,
            "stability": stab.get(int(lab), 0.0),
            "members": member_ids,
        })

    out = {
        "corpus": args.corpus,
        "n_units": len(ordered),
        "n_representatives": len(rep_index),
        "exact_duplicates_collapsed": n_dupes,
        "min_cluster_size": args.min_cluster_size,
        "min_samples": args.min_samples,
        "noise_fraction": noise_fraction,
        "largest_cluster_fraction": largest,
        "degenerate": bool(degenerate),
        "degeneracy_thresholds": {
            "noise_fraction_above": NOISE_FRACTION_LIMIT,
            "largest_cluster_above": LARGEST_CLUSTER_LIMIT,
        },
        "sweep": sweep,
        "input_stamp": actual,
        "clusters": clusters,
    }
    # allow_nan=False: a bare NaN literal is invalid JSON that Python happily writes
    # and happily reads back, so it would cross into report.py undetected.
    atomic_write(os.path.join(run_dir, "labels.json"),
                 json.dumps(out, ensure_ascii=False, indent=2, allow_nan=False))

    print("cluster: %s — %d units (%d representatives, %d exact duplicates "
          "collapsed), %d clusters, noise %.1f%%%s"
          % (args.corpus, len(ordered), len(rep_index), n_dupes, len(clusters),
             100 * noise_fraction, " [DEGENERATE — swept]" if degenerate else ""))


if __name__ == "__main__":
    main()
