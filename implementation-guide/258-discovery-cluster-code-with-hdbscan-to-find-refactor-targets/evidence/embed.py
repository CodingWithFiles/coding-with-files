#!/usr/bin/env python3
"""Task 258 — embedding stage (d-implementation-plan Step 4).

THIS IS THE ONE UNSANDBOXED STAGE. The Bash tool's sandbox puts the process in a
network namespace with no route to host loopback, so a sandboxed run of this script
gets connection-refused on every endpoint (verified: curl exit 7 sandboxed, HTTP 200
unsandboxed). A sandboxed process cannot spawn an unsandboxed child, so this cannot be
folded into `run`; FR9's documented procedure is three invocations, with this one run
by hand in between. `run` never invokes it.

Because this is the only stage holding both filesystem and network reach, it accepts
NO path arguments and reads NOTHING from the environment. Input and output paths are
derived from the run directory it computes itself, and every endpoint is a literal
loopback IP constant. Taking an input path as an argument would turn the stage into a
general "read this file and POST it somewhere" gadget.
"""

import ipaddress
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

import numpy as np

from common import (assert_private_dir, atomic_write, die, scratch_dir, sha256_file)

DIM = 384

# Literal loopback IPs, never a hostname: a hostname is resolved through whatever the
# machine's resolver says, which is one more thing that has to be trusted for a
# localhost-only pipeline.
ENDPOINTS = tuple("http://127.0.0.1:%d" % p for p in range(8082, 8088))

# Window triple, stated explicitly because "overlap 48, window 246, stride 150" reads
# as a contradiction until you know the overlap is per SIDE:
#     246 = 48 (leading overlap) + 150 (new) + 48 (trailing overlap)
# so the stride is the derived quantity, 150. Adopted from sibling project E's Go chunking service.
WINDOW = 246
STRIDE = 150
OVERLAP_PER_SIDE = 48

TIMEOUT = 60
RETRIES = 3
BATCH = 8


class _NoRedirects(urllib.request.HTTPRedirectHandler):
    """Refuse every redirect.

    The loopback constant governs the first hop only. A compromised or mis-started
    listener on 8082-8087 could otherwise redirect the request off-host from the one
    process in this pipeline that has network reach. Nothing here has any reason to
    follow a 30x.
    """

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise RuntimeError("refusing a %s redirect to %s" % (code, newurl))


_OPENER = urllib.request.build_opener(_NoRedirects)


def assert_loopback(url):
    """AC12, as an enforced assertion rather than a property of the source text.

    ENDPOINTS is a literal tuple, so this cannot fail today — which is exactly the
    argument for having it: the test plan asserts the guard exists (TC-15), and without
    one, any later edit that makes endpoints configurable deletes the control silently
    and no test notices. This is the one stage documented as running unsandboxed with
    both network and filesystem reach; the Perl stages enforce their containment, and
    this one should enforce its own.
    """
    host = urllib.parse.urlparse(url).hostname
    try:
        addr = ipaddress.ip_address(host)
    except (ValueError, TypeError):
        die("endpoint %s is not a bare IP address — refusing to resolve a hostname" % url, 9)
    if not addr.is_loopback:
        die("endpoint %s is not a loopback address — refusing to send corpus text "
            "off-host" % url, 9)


def assert_inside(path, base):
    """AC12's other half: no output may resolve outside the run directory."""
    rp = os.path.realpath(path)
    rb = os.path.realpath(base)
    if rp != rb and not rp.startswith(rb + os.sep):
        die("refusing to write %s — outside the run directory %s" % (rp, rb), 9)
    return path


def post(endpoint, route, payload, retries=RETRIES):
    """POST JSON, retrying only on connection-class failures and timeouts.

    A malformed response is never retried: retrying a server that answered coherently
    with the wrong shape just multiplies the same wrong answer and hides it behind a
    delay. HTTPError is caught FIRST and re-raised, because it subclasses URLError — so
    the broad clause below would otherwise retry a 400 or a 500 three times, which is
    precisely what this docstring says must not happen.
    """
    body = json.dumps(payload).encode("utf-8")
    last = None
    for _attempt in range(retries):
        req = urllib.request.Request(
            endpoint + route, data=body,
            headers={"Content-Type": "application/json"},
        )
        try:
            with _OPENER.open(req, timeout=TIMEOUT) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            raise RuntimeError("%s%s answered HTTP %d" % (endpoint, route, exc.code))
        except (urllib.error.URLError, TimeoutError, ConnectionError) as exc:
            last = exc
            continue
    raise RuntimeError("%s%s failed after %d attempts: %s"
                       % (endpoint, route, retries, last))


def probe():
    """Reachability first, before any retry budget is spent.

    The six llama.cpp instances not running is this machine's ordinary state, so
    "unavailable" is a distinct verdict from "failed" — FR7 asks for the former to be
    reported as evidence, not raised as an error.
    """
    live = []
    for ep in ENDPOINTS:
        assert_loopback(ep)
        try:
            with _OPENER.open(ep + "/health", timeout=5) as resp:
                if resp.status == 200:
                    live.append(ep)
        # Narrow, not bare `Exception`: a programming error inside the probe must not
        # report as "unavailable". The unavailable verdict is a claim the report makes
        # about the machine, so it has to mean what it says.
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError):
            continue
    return live


def agreement(live):
    """Embed one fixed string on every live endpoint and require they agree.

    Six separate server processes are six chances for a different model file, a
    different pooling mode, or a stale binary. Without this check a divergent instance
    would silently contribute vectors from a different space, and the clustering would
    read that as structure.
    """
    probe_text = "the quick brown fox jumps over the lazy dog"
    vecs = {}
    for ep in live:
        data = post(ep, "/v1/embeddings", {"input": [probe_text]})
        v = np.asarray(data["data"][0]["embedding"], dtype=np.float64)
        # Shape, finiteness and norm are checked HERE, before the division.
        #
        # Without them a zero or non-finite embedding produces nan through the
        # normalisation, nan through the dot product, and `nan < 0.999` is False — so
        # the gate whose entire purpose is to refuse to mix vector spaces would PASS,
        # record `agreement_worst: NaN`, and let the run proceed. embed_batch twenty
        # lines below validates exactly these properties; the gate that runs first and
        # authorises everything after it had neither check.
        if v.shape != (DIM,):
            die("endpoint %s returned %s dims on the agreement probe, expected %d"
                % (ep, v.shape, DIM), 8)
        if not np.all(np.isfinite(v)):
            die("endpoint %s returned a non-finite agreement probe vector" % ep, 8)
        norm = np.linalg.norm(v)
        if not np.isfinite(norm) or norm == 0:
            die("endpoint %s returned a zero-norm agreement probe vector" % ep, 8)
        vecs[ep] = v / norm
    ref = vecs[live[0]]
    sims = {ep: float(np.dot(ref, v)) for ep, v in vecs.items()}
    worst = min(sims.values())
    if not np.isfinite(worst):
        die("the endpoint agreement comparison is not finite", 8)
    return sims, worst


def tokenize(ep, text):
    return post(ep, "/tokenize", {"content": text})["tokens"]


def detokenize(ep, tokens):
    return post(ep, "/detokenize", {"tokens": tokens})["content"]


def embed_batch(ep, texts):
    data = post(ep, "/v1/embeddings", {"input": texts})
    rows = sorted(data["data"], key=lambda d: d["index"])
    if len(rows) != len(texts):
        raise RuntimeError("endpoint returned %d embeddings for %d inputs"
                           % (len(rows), len(texts)))
    out = []
    for row in rows:
        v = np.asarray(row["embedding"], dtype=np.float32)
        # Never substitute a zero vector for a bad response: a zero vector is
        # equidistant from everything and would land in the middle of every cluster.
        if v.shape != (DIM,):
            raise RuntimeError("expected %d dims, got %s" % (DIM, v.shape))
        if not np.all(np.isfinite(v)):
            raise RuntimeError("non-finite value in embedding")
        out.append(v)
    return out


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("perl", "markdown"):
        die("usage: embed.py <perl|markdown>   (no path arguments, by design)", 2)
    corpus = sys.argv[1]

    run_dir = scratch_dir(corpus)
    units_path = os.path.join(run_dir, "units.jsonl")
    if not os.path.isdir(run_dir):
        die("run directory %s does not exist — run `run --extract` first" % run_dir)
    assert_private_dir(run_dir)
    if not os.path.isfile(units_path):
        die("%s not found — run `run --extract` first" % units_path)

    units = []
    with open(units_path, encoding="utf-8") as fh:
        for line in fh:
            units.append(json.loads(line))
    if not units:
        die("empty corpus")

    live = probe()
    endpoints_record = {
        "corpus": corpus,
        "configured": list(ENDPOINTS),
        "live": live,
        "window": WINDOW,
        "stride": STRIDE,
        "overlap_per_side": OVERLAP_PER_SIDE,
    }
    if not live:
        endpoints_record["verdict"] = "unavailable"
        endpoints_record["evidence"] = (
            "no endpoint answered GET /health on 127.0.0.1:8082-8087; the llama.cpp "
            "instances not running is the machine's ordinary state, so this is an "
            "unavailability verdict, not a failure"
        )
        atomic_write(assert_inside(os.path.join(run_dir, "endpoints.json"), run_dir),
                     json.dumps(endpoints_record, ensure_ascii=False, indent=2))
        die("no embedding endpoint is reachable — recorded the unavailable verdict "
            "in %s/endpoints.json" % run_dir, 7)

    sims, worst = agreement(live)
    endpoints_record["agreement_cosine"] = sims
    endpoints_record["agreement_worst"] = worst
    if worst < 0.999:
        endpoints_record["verdict"] = "divergent"
        atomic_write(assert_inside(os.path.join(run_dir, "endpoints.json"), run_dir),
                     json.dumps(endpoints_record, ensure_ascii=False, indent=2))
        die("endpoints disagree on a fixed probe string (worst cosine %.6f) — "
            "refusing to mix vector spaces" % worst, 8)
    endpoints_record["verdict"] = "available"

    # --- tokenize -----------------------------------------------------------
    def tok_one(i):
        return i, tokenize(live[i % len(live)], units[i]["text"])

    token_lists = [None] * len(units)
    with ThreadPoolExecutor(max_workers=len(live)) as pool:
        for i, toks in pool.map(tok_one, range(len(units))):
            token_lists[i] = toks

    # --- window -------------------------------------------------------------
    # Each window's text comes back through /detokenize so the model sees exactly the
    # tokens the window names. Under-length units are embedded as their original text,
    # which avoids a detokenise round trip for the large majority.
    jobs = []          # (unit_index, text, weight)
    over_length = 0
    for i, toks in enumerate(token_lists):
        if len(toks) <= WINDOW:
            jobs.append((i, units[i]["text"], max(len(toks), 1)))
            continue
        over_length += 1
        start = 0
        while start < len(toks):
            piece = toks[start:start + WINDOW]
            if not piece:
                break
            text = detokenize(live[i % len(live)], piece)
            jobs.append((i, text, len(piece)))
            if start + WINDOW >= len(toks):
                break
            start += STRIDE

    # --- embed --------------------------------------------------------------
    batches = [jobs[k:k + BATCH] for k in range(0, len(jobs), BATCH)]

    def run_batch(args):
        idx, batch = args
        ep = live[idx % len(live)]
        return idx, embed_batch(ep, [t for (_, t, _) in batch])

    results = [None] * len(batches)
    with ThreadPoolExecutor(max_workers=len(live)) as pool:
        for idx, vecs in pool.map(run_batch, enumerate(batches)):
            results[idx] = vecs

    # --- aggregate ----------------------------------------------------------
    acc = np.zeros((len(units), DIM), dtype=np.float64)
    wsum = np.zeros(len(units), dtype=np.float64)
    pos = 0
    for bi, batch in enumerate(batches):
        for (unit_i, _text, weight), vec in zip(batch, results[bi]):
            acc[unit_i] += vec.astype(np.float64) * weight
            wsum[unit_i] += weight
        pos += len(batch)

    if not np.all(wsum > 0):
        die("some unit received no vector")
    vectors = acc / wsum[:, None]
    norms = np.linalg.norm(vectors, axis=1)
    if not np.all(norms > 0):
        die("a unit's aggregated vector has zero norm")
    vectors = (vectors / norms[:, None]).astype(np.float32)

    vec_path = assert_inside(os.path.join(run_dir, "vectors.npy"), run_dir)
    atomic_write(vec_path, lambda fh: np.save(fh, vectors, allow_pickle=False),
                 binary=True)

    tok_path = assert_inside(os.path.join(run_dir, "tokens.jsonl"), run_dir)
    atomic_write(tok_path, "".join(
        json.dumps({"id": units[i]["id"], "tokens": len(toks)},
                   ensure_ascii=False) + "\n"
        for i, toks in enumerate(token_lists)))

    # ids.json is where the stamp chain crosses the language boundary: .npy has
    # nowhere to carry one, so the row-order id list, the input stamp of the
    # units.jsonl actually consumed, and this stage's own stamp all live here.
    ids_path = assert_inside(os.path.join(run_dir, "ids.json"), run_dir)
    ids_record = {
        "corpus": corpus,
        "ids": [u["id"] for u in units],
        "input_stamp": sha256_file(units_path),
        "vectors_stamp": sha256_file(vec_path),
        "n_units": len(units),
        "n_windows": len(jobs),
        "over_length_units": over_length,
        "window": WINDOW,
        "stride": STRIDE,
        "overlap_per_side": OVERLAP_PER_SIDE,
        "endpoints": endpoints_record,
    }
    atomic_write(ids_path, json.dumps(ids_record, ensure_ascii=False, indent=2))
    atomic_write(assert_inside(os.path.join(run_dir, "endpoints.json"), run_dir),
                 json.dumps(endpoints_record, ensure_ascii=False, indent=2))

    print("embed: %s — %d units, %d windows (%d over-length), %d live endpoints, "
          "worst pairwise agreement %.8f"
          % (corpus, len(units), len(jobs), over_length, len(live), worst))


if __name__ == "__main__":
    main()
