#!/bin/sh
# Task 246 verdict census. Reads the bound scratch namespace; writes only to this
# task's directory and its own scratch leaf.
#
# INVARIANT: the triples in the call list below are literal committed data, derived
# in Step 1 from the committed f-/g- exec records of tasks 237-245. If this list is
# ever derived from a glob, `ls`, or report text, re-audit for word-splitting:
# every expansion here is quoted, but the safety of the roster argument rests on it
# being literal, not on the quoting.
#
# The classifier's stdout vocabulary is treated as a CLOSED set and anything
# outside it becomes a visible `unknown` row, never a verdict. `reduction:` was
# added to that vocabulary by Task 244 after the SKILLs documented two shapes, so
# the set demonstrably grows; a fail-open catch-all would silently inflate the
# denominator this task's conclusion rests on.
#
# Reproducible in any checkout of this repo while the scratch namespace survives.
# verdict-census.tsv is the durable artefact; this script is the method record.

set -eu

# Sanctioned agent-facing literal (`.cwf/docs/conventions/tmp-paths.md`): a writer
# appends `task-<num>` with no expansion, so no permission prompt. That rationale
# covers the scratch namespace only, which is why the repo root is derived below.
NS=/tmp/claude-1000/cwf-home-matt-repo-coding-with-files

# Derived, not hardcoded - but the derivation is cwd-relative, so the script must
# be invoked with a cwd inside the checkout even though the executable copy lives
# in the scratch leaf. Guarded explicitly: a bare `git rev-parse` failure here
# reads as "not a git repository", which says nothing about what the caller did
# wrong. Pass CWF_ROOT to run from anywhere.
#
# CWF_ROOT IS TASK-LOCAL. It is claimed by this script only and appears nowhere
# else in the tree. If a general `CWF_ROOT` is ever defined with different
# semantics, this script would silently acquire it - rename here rather than
# assume the two agree. It feeds an executed path and two `rm -f` targets, so it
# is required to be absolute and to contain no `..` segment; the caller already
# has execution in this shell, so this bounds accident, not privilege.
ROOT=${CWF_ROOT:-$(git rev-parse --show-toplevel 2>/dev/null || true)}
case "$ROOT" in
/*) ;;
*)
	echo "verdict-census: cwd is not inside a CwF checkout and CWF_ROOT is unset" >&2
	echo "  or not absolute. Run from the repository, or:" >&2
	echo "  CWF_ROOT=/path/to/checkout $0" >&2
	exit 2
	;;
esac
case "$ROOT" in
*..*)
	echo "verdict-census: CWF_ROOT must not contain '..' - got $ROOT" >&2
	exit 2
	;;
esac
if [ ! -d "$ROOT/.cwf" ]; then
	echo "verdict-census: $ROOT is not a CwF checkout (no .cwf directory)." >&2
	exit 2
fi
TASKDIR="$ROOT/implementation-guide/246-discovery-why-changeset-verdicts-are-always-findings"
CLASSIFY="$ROOT/.cwf/scripts/command-helpers/security-review-classify"

OUT="$TASKDIR/verdict-census.tsv"
ERR="$TASKDIR/verdict-census.err"
TMP="$NS/task-246/.census-tmp"

# The classifier warns and exits 0 both on zero matches and on an unopenable
# directory. Without this channel the two are indistinguishable in the TSV.
# `rm -f` before each create: it removes a pre-planted symlink rather than
# following it, and unlike an `-L` test it is not check-then-use.
rm -f "$ERR"
exec 2>"$ERR"

# Truncate first: append-only would make the TSV a function of run history.
# `set -eu` aborts mid-loop on a classifier usage error, and the "stop, fix,
# re-run" recovery would then overlay a second run onto a partial first.
rm -f "$OUT"
printf 'kind\ttask\tphase\treviewer\ttoken\tsource\n' >"$OUT"

# Byte-for-byte the canonical roster at `.cwf/lib/CWF/Common.pm:302`
# (`changeset_reviewers()`). Held as a literal because this is a `sh` method
# record with no in-process access to the module; grep for that path before
# adding a sixth reviewer.
ALL5=best-practice,improvements,misalignment,robustness,security
TWO=best-practice,security

census() {
	task=$1
	phase=$2
	roster=$3
	dir="$NS/task-$task"

	# The classifier defends per-artefact with O_NOFOLLOW but opendir()s the
	# directory itself unchecked, so a symlinked task dir would be enumerated.
	# A non-existent directory is deliberately NOT guarded: the classifier
	# already reconciles that case into `missing:` lines, and suppressing them
	# would reinstate the silence `--expect` exists to remove.
	if [ -L "$dir" ]; then
		echo "skip: $dir is a symlink" >&2
		printf 'unknown\t%s\t%s\t\tsymlinked-directory\t%s\n' \
			"$task" "$phase" "$dir" >>"$OUT"
		printf 'frame\t%s\t%s\t\t0\t%s\n' "$task" "$phase" "$dir" >>"$OUT"
		return 0
	fi

	rm -f "$TMP"
	"$CLASSIFY" --dir "$dir" --phase "$phase" --expect "$roster" >"$TMP"

	# An `unknown` row is the one row kind whose fields are not closed-set - it
	# exists to carry data the vocabulary did not anticipate. That makes it the
	# one place a delimiter could be smuggled into a TSV: the classifier's
	# discovery regex captures the reviewer name with an unconstrained `(.+)`
	# over a filename, which admits a tab. A planted filename could otherwise
	# contribute a line rendering as a well-formed `verdict ... no findings`
	# row - fabricating the contrast class this census measured as absent.
	# Strip the delimiters; keep everything else visible.
	scrub() { printf '%s' "$1" | tr -d '\t\n'; }

	verdicts=0
	while IFS= read -r line; do
		[ -n "$line" ] || continue
		key=${line%%: *}
		value=${line#*: }
		# `$key` MUST stay inside the double quotes below. In a `case` pattern
		# the hazard is glob interpretation, not field splitting: quoted, a
		# `*` or `[` in a classifier-derived reviewer name matches literally;
		# unquoted, a name of `*` would match the roster and be written out as
		# a genuine verdict row.
		case ",$roster," in
		*",$key,"*)
			# A reviewer line. Its token must also be closed-set.
			case "$value" in
			'no findings' | findings | error)
				printf 'verdict\t%s\t%s\t%s\t%s\t%s\n' \
					"$task" "$phase" "$key" "$value" \
					"$dir/$key-review-output-$phase.out" >>"$OUT"
				verdicts=$((verdicts + 1))
				;;
			*)
				printf 'unknown\t%s\t%s\t%s\t%s\t%s\n' \
					"$task" "$phase" "$(scrub "$key")" \
					"$(scrub "$value")" "$dir" >>"$OUT"
				;;
			esac
			continue
			;;
		esac
		case "$key" in
		missing)
			printf 'missing\t%s\t%s\t%s\t\t%s\n' \
				"$task" "$phase" "$value" "$dir" >>"$OUT"
			;;
		reduction)
			printf 'reduction\t%s\t%s\t\t%s\t%s\n' \
				"$task" "$phase" "$value" "$dir" >>"$OUT"
			;;
		*)
			# Outside the closed vocabulary. Recorded as data, counted as
			# nothing - a new line shape must be visible, not absorbed.
			printf 'unknown\t%s\t%s\t%s\t%s\t%s\n' \
				"$task" "$phase" "$(scrub "$key")" \
				"$(scrub "$value")" "$dir" >>"$OUT"
			;;
		esac
	done <"$TMP"
	rm -f "$TMP"

	# Achieved count per (task, phase), in the TSV rather than a second file:
	# a separate summary can drift out of step with what it summarises.
	printf 'frame\t%s\t%s\t\t%s\t%s\n' "$task" "$phase" "$verdicts" "$dir" >>"$OUT"
}

# Literal triples: <task-number> <phase> <roster>.
# Only (task, phase) pairs holding at least one artefact are listed - enumerating
# a pair that never ran manufactures phantom `missing:` lines (Task 245 TC-10).
# (244, implementation-exec) is absent for that reason and is recorded as
# retention loss in f-implementation-exec.md, not as a census row.
census 237 implementation-exec "$ALL5"
census 237 testing-exec "$TWO"
census 239 implementation-exec "$ALL5"
census 239 testing-exec "$TWO"
census 240 implementation-exec "$ALL5"
census 240 testing-exec "$TWO"
census 241 implementation-exec "$ALL5"
census 241 testing-exec "$TWO"
census 242 implementation-exec "$ALL5"
census 242 testing-exec "$TWO"
census 243 implementation-exec "$ALL5"
census 243 testing-exec "$TWO"
census 244 testing-exec "$TWO"
census 245 implementation-exec "$ALL5"
census 245 testing-exec "$TWO"
