#!/usr/bin/env python3
"""Task 258 — the single Python-side derivation of paths, hashes and safe writes.

Python cannot `use` `CWF::Common`, so exactly one Python copy of the scratch-path
formula is unavoidable. Three copies plus a fourth in `run` was not: they had already
drifted (only one of them checked for "not a git repository"), and all four resolved
the wrong root — see `repo_root` below. `run` now asks this module for the path rather
than deriving its own, so there is one formula on the Python/shell side and one in
`CWF::Common`, held in step by the `path_contained` assertion in both extractors.
"""

import hashlib
import os
import subprocess
import sys
import tempfile

TASK_NUM = "258"


def die(msg, code=1):
    sys.stderr.write("%s: %s\n" % (os.path.basename(sys.argv[0]), msg))
    sys.exit(code)


def repo_root():
    """The MAIN worktree root, mirroring `CWF::Common::find_git_root`.

    `--show-toplevel` returns the *linked worktree* root, which is the wrong answer
    here: `.cwf/docs/conventions/tmp-paths.md` requires the scratch namespace to be
    stable whether the pipeline runs from the main tree or a worktree, and the Perl
    extractors get that right via `find_git_root`. Four Python and shell copies used
    `--show-toplevel`, so running from a linked worktree put the Perl side and every
    other stage in different directories. It failed closed on the extractors'
    containment assertion rather than corrupting anything, but only by luck of ordering.
    """
    common = subprocess.run(
        ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
        capture_output=True, text=True).stdout.strip().rstrip("/")
    if common.endswith("/.git"):
        root = common[: -len("/.git")]
        if root:
            return root
    root = subprocess.run(["git", "rev-parse", "--show-toplevel"],
                          capture_output=True, text=True).stdout.strip()
    if not root:
        die("not inside a git repository")
    return root


def scratch_dir(corpus=None):
    """/tmp/claude-<euid>/cwf<dashed-main-root>/task-258[/<corpus>].

    $TMPDIR is deliberately not consulted, exactly as the Perl side does not consult
    it, so both languages land on one directory regardless of sandbox mode.
    """
    dashed = repo_root().replace("/", "-")
    path = os.path.join("/tmp/claude-%d" % os.geteuid(), "cwf" + dashed,
                        "task-" + TASK_NUM)
    return os.path.join(path, corpus) if corpus else path


def assert_private_dir(path):
    """The scratch leaf must exist, be a real directory, be ours, and be ours alone.

    `mkdir -p` succeeds silently on a directory it did not create, and
    `CWF::Common::scratch_dir` only mkdirs `unless -d`, so a pre-created
    /tmp/claude-<euid>/cwf<dashed-root>/task-258 — a fully predictable path under a
    world-writable /tmp — would otherwise be accepted by every stage with no check.
    What is at stake is not only confidentiality: `units.jsonl` and `labels.json` are
    what `report.py` renders into the committed artefact, so a planted scratch file is
    a route for chosen text into a document later agents read.
    """
    if os.path.islink(path) or not os.path.isdir(path):
        die("%s is not a directory (or is a symlink)" % path)
    st = os.lstat(path)
    if st.st_uid != os.geteuid():
        die("%s is not owned by this user" % path)
    if st.st_mode & 0o077:
        die("%s is group- or world-accessible (mode %o)" % (path, st.st_mode & 0o777))


def sha256_file(path):
    """The one stage-stamp definition, matching `Corpus::stage_stamp` byte for byte."""
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def atomic_write(path, blob, binary=False):
    """Same-directory temp + fsync + rename, with every failure point checked.

    The Perl side hardened `write_jsonl_atomic` against exactly one hazard: a `print`
    succeeds into the buffer, the flush fails at `close`, and an unconditional rename
    then publishes a *truncated but current* file that no stage stamp can detect,
    because a stamp records the input's identity and not the output's completeness.
    Every Python write was a plain `open(..., "w")` — including `report.md`, the one
    artefact that leaves the scratch directory. Same discipline, both languages.
    """
    directory = os.path.dirname(os.path.abspath(path))
    mode = "wb" if binary else "w"
    kwargs = {} if binary else {"encoding": "utf-8", "newline": "\n"}
    fd, tmp = tempfile.mkstemp(prefix=".cwf258-", dir=directory)
    try:
        with os.fdopen(fd, mode, **kwargs) as fh:
            if callable(blob):
                blob(fh)
            else:
                fh.write(blob)
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if __name__ == "__main__":
    # `run` calls this so the shell has no copy of the formula of its own.
    if len(sys.argv) == 2 and sys.argv[1] == "--scratch-dir":
        print(scratch_dir())
    else:
        die("usage: common.py --scratch-dir", 2)
