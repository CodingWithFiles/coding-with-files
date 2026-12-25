#!/usr/bin/env bash
#
# CWF Bootstrap Install Script
# Installs Coding with Files (CWF) into the current git repository.
#
# Usage:
#   curl -fsSL <url> | bash                              # defaults (read-tree)
#   curl -fsSL <url> | CWF_METHOD=copy bash              # file-copy fallback
#   curl -fsSL <url> | CWF_REF=v2.0.0 bash              # specific version
#   curl -fsSL <url> | CWF_SOURCE=file:///path bash      # custom source
#
# Environment variables:
#   CWF_METHOD   read-tree (default, merge-free) or copy (fallback).
#                subtree is deprecated and refused — it forces merge commits.
#   CWF_REF      latest (default), tag, branch, or commit SHA
#   CWF_SOURCE   CWF repo URL (default: GitHub)
#   CWF_FORCE    set to 1 to overwrite existing install
#   CWF_UPDATE   internal: set by `cwf-manage update`, which prints its own
#                restart notice, to suppress this script's closing line
#
set -euo pipefail

# --- Configuration -----------------------------------------------------------

readonly CWF_METHOD="${CWF_METHOD:-read-tree}"
readonly CWF_REF="${CWF_REF:-latest}"
readonly CWF_SOURCE="${CWF_SOURCE:-https://github.com/CodingWithFiles/coding-with-files.git}"
readonly CWF_FORCE="${CWF_FORCE:-0}"

# Single source-of-truth list of (source-subpath:dest) laydown pairs. The
# symlink-escape guard, install_copy, and install_read_tree all iterate this
# SAME list, so a new source cannot be added without also being guarded. The
# source elements are BARE subpaths (no clone-dir prefix): copy and the guard
# prepend "$clone_dir/"; read-tree resolves them as "FETCH_HEAD:<src>".
readonly CWF_PAIRS=( ".cwf:.cwf" ".claude/skills:.cwf-skills" \
                     ".claude/rules:.cwf-rules" ".claude/agents:.cwf-agents" )

# --- Helpers ------------------------------------------------------------------

log() { echo "[CWF] $*" >&2; }
die() { echo "[CWF] ERROR: $*" >&2; exit 1; }

# Set by post_install when arming was refused or skipped, read by main's closing
# summary. Declared here rather than left to `${VAR:-0}` alone so `set -u` and a
# reader both see that it exists.
CWF_AGENT_SCOPE_UNARMED=0

TMPDIR_CWF=""
cleanup() {
    if [[ -n "$TMPDIR_CWF" && -d "$TMPDIR_CWF" ]]; then
        rm -rf "$TMPDIR_CWF"
    fi
}
trap cleanup EXIT

# --- Prerequisite checks ------------------------------------------------------

check_prerequisites() {
    # Must have git
    command -v git >/dev/null 2>&1 || die "git is not installed"

    # Must have bash 4+
    if (( BASH_VERSINFO[0] < 4 )); then
        die "Bash 4+ required (found ${BASH_VERSION})"
    fi

    # Must be inside a git repo
    if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        echo "[CWF] ERROR: Not inside a git repository" >&2
        exit 2
    fi

    # Must be at git root
    local git_root
    git_root="$(git rev-parse --show-toplevel)"
    if [[ "$PWD" != "$git_root" ]]; then
        die "Must run from git root ($git_root), not $PWD"
    fi

    # Check for existing install
    if [[ -d ".cwf" && "$CWF_FORCE" != "1" ]]; then
        echo "[CWF] ERROR: CWF is already installed (.cwf/ exists). Set CWF_FORCE=1 to overwrite." >&2
        exit 3
    fi

    # Refuse before anything changes when a .claude/ target is read-only to this
    # process (Claude Code's Bash-tool sandbox bind-mounts settings.json,
    # skills/ and agents/ read-only), so re-running outside the sandbox starts
    # from an untouched tree. Twin of CWF::ArtefactHelpers::claude_targets_unwritable
    # and claude_targets_message: rules, order and text must stay identical
    # (t/install-bash-read-tree.t checks).
    local t a
    local -a bad=()
    for t in .claude .claude/settings.json .claude/skills .claude/rules .claude/agents; do
        if [[ -L "$t" ]]; then
            bad+=("'$t' (is a symlink)")
        elif [[ -e "$t" ]]; then
            if [[ "$t" == */settings.json ]]; then
                [[ -f "$t" ]] || { bad+=("'$t' (is not a regular file)"); continue; }
            else
                [[ -d "$t" ]] || { bad+=("'$t' (is not a directory)"); continue; }
            fi
            [[ -w "$t" ]] || bad+=("'$t' (not writable)")
        else
            a="$(dirname -- "$t")"
            while [[ ! -e "$a" && "$a" != "." ]]; do a="$(dirname -- "$a")"; done
            [[ -d "$a" && -w "$a" ]] || bad+=("'$t' (cannot be created)")
        fi
    done
    if (( ${#bad[@]} )); then
        local all="${bad[*]}"
        {
            echo "[CWF] ERROR: cannot write under .claude/:"
            printf '  %s\n' "${bad[@]}"
            [[ "$all" == *"(is a symlink)"* ]] \
                && echo "A symlink: replace it with the real file or directory; CwF does not write through links."
            [[ "$all" == *"(is not a "* ]] \
                && echo "Wrong kind: move it aside (settings.json must be a file; skills, rules and agents directories)."
            [[ "$all" == *"(not writable)"* || "$all" == *"(cannot be created)"* ]] \
                && echo "Read-only: if Claude Code's Bash-tool sandbox protects it, re-run this same command from your own terminal, outside Claude Code; otherwise make it writable and re-run."
            echo "Nothing was changed."
        } >&2
        exit 1
    fi

    # Validate method. subtree is deprecated and refused: it forces a merge
    # commit into the consumer's history. read-tree (default) is merge-free;
    # copy is the fallback for environments where read-tree cannot run.
    if [[ "$CWF_METHOD" == "subtree" ]]; then
        die "CWF_METHOD=subtree is deprecated: it forces merge commits into your history. Use 'read-tree' (default) or 'copy' if read-tree cannot run."
    elif [[ "$CWF_METHOD" != "read-tree" && "$CWF_METHOD" != "copy" ]]; then
        die "Invalid CWF_METHOD: $CWF_METHOD (must be 'read-tree' or 'copy')"
    fi
}

# --- Ref resolution -----------------------------------------------------------

resolve_ref() {
    local clone_dir="$1"
    local ref="$2"

    if [[ "$ref" == "latest" && "$CWF_SOURCE" == file://* ]]; then
        log "file:// source detected — defaulting CWF_REF to HEAD"
        echo "HEAD"
        return
    fi

    if [[ "$ref" == "latest" ]]; then
        local latest
        latest="$(git -C "$clone_dir" tag -l 'v*' --sort=-version:refname | head -1)"
        if [[ -z "$latest" ]]; then
            die "No version tags found in source repo. Use CWF_REF=main (or a branch name) instead."
        fi
        log "Resolved 'latest' to $latest"
        echo "$latest"
        return
    fi

    # Validate the ref exists (check local, then origin remote)
    if git -C "$clone_dir" rev-parse --verify "$ref" >/dev/null 2>&1; then
        echo "$ref"
        return
    fi

    if git -C "$clone_dir" rev-parse --verify "origin/$ref" >/dev/null 2>&1; then
        echo "origin/$ref"
        return
    fi

    die "Invalid ref: $ref — not found in source repo"
}

# --- Symlink creation ---------------------------------------------------------

create_cwf_symlinks() {
    local source_dir="$1"   # e.g. .cwf-skills or .cwf-rules
    local target_dir="$2"   # e.g. .claude/skills or .claude/rules
    local glob="$3"         # e.g. "cwf-*" or "cwf-*.md"
    local test_flag="$4"    # e.g. "-d" or "-f"
    local label="$5"        # e.g. "skill" or "rule"

    mkdir -p "$target_dir"

    # Remove stale CWF symlinks (handles renames across versions)
    for link in "$target_dir"/$glob; do
        [[ -L "$link" ]] && rm "$link"
    done

    # Create relative symlinks
    local count=0
    for item in "$source_dir"/$glob; do
        if test "$test_flag" "$item"; then
            local name target
            name="$(basename "$item")"
            target="$target_dir/$name"
            # Conflict-check (ported from cwf-manage create_agent_symlinks): a
            # regular file at the cwf-* path blocks the install rather than
            # being silently overwritten. cwf-* is CWF's namespace.
            if [[ -e "$target" && ! -L "$target" ]]; then
                die "Regular file $target blocks CWF $label install; remove it or rename your custom $label"
            fi
            ln -s "../../$source_dir/$name" "$target"
            count=$((count + 1))
        fi
    done

    log "Created $count $label symlinks in $target_dir/"
}

# --- Install methods ----------------------------------------------------------

# Run the release's cwf-laydown-prepare: refuse a release that carries a kept
# path (exit 5, nothing changed), clear the four directories except the owner's
# kept files, and create the release's directories at 0700, so the files written
# next under umask 0277 still land in directories the owner can write.
laydown_prepare() {
    local clone_dir="$1"; shift
    local helper="$clone_dir/.cwf/scripts/command-helpers/cwf-laydown-prepare"
    [[ -x "$helper" ]] || die "laydown helper missing from source tree ($helper); cannot safely install"
    local rc=0
    "$helper" --source="$clone_dir" "$@" "${CWF_PAIRS[@]}" || rc=$?
    if [[ "$rc" == "5" ]]; then
        echo "[CWF] ERROR: this release carries a file at a path CwF keeps in your tree (named above). Nothing in your tree was changed. Do not re-run against this release; check the source ($CWF_SOURCE)." >&2
        exit 5
    fi
    [[ "$rc" == "0" ]] || die "laydown preparation failed (exit $rc)"
}

install_read_tree() {
    local clone_dir="$1"
    local ref="$2"

    log "Installing via read-tree method..."

    # Checkout the resolved ref in the clone so the scanned filesystem and the
    # subsequently-fetched tree are the same object.
    git -C "$clone_dir" checkout --quiet "$ref"

    # Build the present source roots from the shared pair list (same filter as
    # install_copy: a source dir absent from this release is simply skipped).
    local p src dest tree
    local -a roots=()
    for p in "${CWF_PAIRS[@]}"; do
        src="$clone_dir/${p%%:*}"
        [[ -d "$src" ]] && roots+=("$src")
    done

    # Refuse out-of-tree symlinks in the source BEFORE any change to the
    # consumer tree (fail-closed; same guard install_copy runs before cp -r).
    local guard="$clone_dir/.cwf/scripts/command-helpers/cwf-check-tree-symlinks"
    [[ -x "$guard" ]] || die "symlink-escape guard missing from source tree ($guard); cannot safely install"
    "$guard" "${roots[@]}" || die "refusing to install: source tree contains an out-of-tree symlink"

    # Bring source objects into the consumer object store. The clone is local
    # (no network), so this is a cheap object copy. Fetch the clone's HEAD
    # (just checked out to $ref above): HEAD is always advertised, so this
    # works whether $ref arrived as a tag, branch, or raw SHA — a raw SHA not
    # at a ref tip is not fetchable by name on the local transport.
    git fetch --no-tags "$clone_dir" HEAD >/dev/null || die "git fetch from clone failed"

    # Clear the worktree (keeping the owner's kept files) and make the release's
    # directories; the helper lists the kept files present.
    local kept_list="$TMPDIR_CWF/kept-list" kept_index="$TMPDIR_CWF/kept-index" k
    local -a kept=()
    laydown_prepare "$clone_dir" --list-kept="$kept_list"
    while IFS= read -r -d '' k; do kept+=("$k"); done < "$kept_list"

    # Save the tracked kept files' index entries, from HEAD when there is one: a
    # resumed run's index may already have lost them. Literal pathspecs, because
    # a name read from disk may hold glob characters.
    if (( ${#kept[@]} )); then
        if git rev-parse --verify --quiet HEAD >/dev/null; then
            git --literal-pathspecs ls-tree -r -z HEAD -- "${kept[@]}" > "$kept_index" \
                || die "cannot save the index entries of kept files"
        else
            git --literal-pathspecs ls-files -s -z -- "${kept[@]}" > "$kept_index" \
                || die "cannot save the index entries of kept files"
        fi
    fi

    # Clear all four dest prefixes from the index: read-tree --prefix refuses to
    # overlay an existing prefix. --ignore-unmatch makes it a no-op on a fresh repo.
    for p in "${CWF_PAIRS[@]}"; do
        dest="${p##*:}"
        git rm -r --cached --quiet --ignore-unmatch -- "$dest" >/dev/null \
            || die "failed to clear prefix $dest before laydown"
    done

    # Read each mapped source subtree into the index at its dest prefix. Use the
    # FETCHED object (FETCH_HEAD), never a re-resolved moving tip.
    for p in "${CWF_PAIRS[@]}"; do
        src="${p%%:*}"
        dest="${p##*:}"
        [[ -d "$clone_dir/$src" ]] || continue
        tree="$(git rev-parse "FETCH_HEAD:$src")" || die "no source subtree $src"
        git read-tree --prefix="$dest/" "$tree" || die "read-tree failed for $dest"
    done

    # Materialise ONLY the four laid-down prefixes into the worktree, NUL-safe
    # (no shell word-split/glob). NOT `-a`: the fresh-install path has no
    # clean-tree precondition, so `-a` could overwrite unrelated dirty files.
    # Owner-only files; the umask stays inside the subshell.
    ( umask 0277
      git ls-files -z -- .cwf .cwf-skills .cwf-rules .cwf-agents \
          | git checkout-index -f -z --stdin ) || die "checkout-index materialise failed"

    # Put the tracked kept files back in the index; their worktree files were never touched.
    if [[ -s "$kept_index" ]]; then
        git update-index -z --index-info < "$kept_index" \
            || die "cannot restore the index entries of kept files"
    fi

    log "Laid down .cwf/, .cwf-skills/, .cwf-rules/, .cwf-agents/ (staged, not committed)"
}

install_copy() {
    local clone_dir="$1"
    local ref="$2"

    log "Installing via copy method..."

    # Checkout the resolved ref
    git -C "$clone_dir" checkout --quiet "$ref"

    # Iterate the file-level CWF_PAIRS single source of truth (shared with the
    # symlink-escape guard and install_read_tree) so a new source cannot be
    # added without also being guarded.
    local p src
    local roots=()
    for p in "${CWF_PAIRS[@]}"; do
        src="$clone_dir/${p%%:*}"
        [[ -d "$src" ]] && roots+=("$src")
    done

    # Refuse out-of-tree symlinks in the source BEFORE any destructive removal
    # or copy (fail-closed; a post-copy check is too late — cp -r copies an
    # escaping symlink verbatim). The guard runs from the target-version clone.
    local guard="$clone_dir/.cwf/scripts/command-helpers/cwf-check-tree-symlinks"
    [[ -x "$guard" ]] || die "symlink-escape guard missing from source tree ($guard); cannot safely copy"
    "$guard" "${roots[@]}" || die "refusing to install: source tree contains an out-of-tree symlink"

    # Keep the release commit in this repository, as read-tree does, so an
    # upgrade task's review can match the laid-down files against it. Soft: copy
    # needs no object, and without it those files are simply reviewed in full.
    git fetch --no-tags "$clone_dir" HEAD >/dev/null 2>&1 \
        || log "NOTE: could not keep the release commit; an upgrade review will review CwF's files in full"

    # Clear the four directories (keeping the owner's kept files) and make the
    # release's directories at 0700.
    laydown_prepare "$clone_dir"

    # Copy each present source into its dest, owner-only; cp keeps the source's
    # exec bits under the umask, and post_install's fix-security clamps the rest.
    for p in "${CWF_PAIRS[@]}"; do
        src="$clone_dir/${p%%:*}"
        if [[ -d "$src" ]]; then
            ( umask 0277; cp -R "$src/." "${p##*:}/" ) || die "copy failed for ${p##*:}"
            log "Copied ${p##*:}/"
        fi
    done
}

# --- Post-install setup -------------------------------------------------------

# keep_release <sha> - keep the release just laid down, and the one it replaced,
# reachable under two fixed refs, so gc cannot prune the commits an upgrade
# task's review matches the laydown against (Task 309). Fixed names outside
# refs/cwf/checkpoints/, so no per-task sweep removes them. A keepalive: every
# failure logs and the install goes on, and no hook runs.
keep_release() {
    local sha="$1" prev
    local -a git_nh=(git -c core.hooksPath=/dev/null)
    if [[ ! $sha =~ ^[0-9a-f]{40}$ ]] || [[ "$(git cat-file -t "$sha" 2>/dev/null)" != commit ]]; then
        log "NOTE: release commit not in this repository; an upgrade review will review CwF's files in full"
        return 0
    fi
    if prev="$(git rev-parse -q --verify 'refs/cwf/install/release^{commit}' 2>/dev/null)" \
            && [[ $prev != "$sha" ]]; then
        "${git_nh[@]}" update-ref refs/cwf/install/previous "$prev" \
            || log "NOTE: could not keep the previous release under refs/cwf/install/previous"
    fi
    "${git_nh[@]}" update-ref refs/cwf/install/release "$sha" \
        || log "NOTE: could not keep the release under refs/cwf/install/release"
    return 0
}

post_install() {
    local ref="$1"
    local resolved_sha="$2"

    # Create skill, rule, and agent symlinks
    create_cwf_symlinks .cwf-skills .claude/skills "cwf-*"    -d skill
    create_cwf_symlinks .cwf-rules  .claude/rules  "cwf-*.md" -f rule
    create_cwf_symlinks .cwf-agents .claude/agents "cwf-*.md" -f agent

    # Clamp every recorded file to its recorded ceiling, so a fresh install
    # validates clean under any umask. It also checks each file against the
    # manifest, which records the links above, so it runs here: before any hook,
    # setting or agent-scope is registered, and on failure the links go too.
    local fs_rc=0
    .cwf/scripts/cwf-manage fix-security || fs_rc=$?
    if (( fs_rc != 0 )); then
        local link
        for link in .claude/skills/cwf-* .claude/rules/cwf-*.md .claude/agents/cwf-*.md; do
            if [[ -L "$link" ]]; then rm -- "$link"; fi
        done
        if (( fs_rc != 3 )); then
            die "cwf-manage fix-security failed (exit $fs_rc) without finding a changed file: see above. This run registered no skills, settings or agent-scope. Fix the cause and re-run"
        fi
        echo "[CWF] ERROR: cwf-manage fix-security failed: the laid-down tree fails its own manifest (.cwf/security/script-hashes.json; unfixable files listed above). This run registered no skills, settings or agent-scope, but the tree stays on disk, and any hooks an earlier install registered in .claude/settings.json run scripts from it: do not start Claude Code in this repo until it is reinstalled (CWF_FORCE=1) from a source you have checked ($CWF_SOURCE at $ref)" >&2
        exit 4   # cwf-manage update reads 4 as "the release fails its own manifest"
    fi

    # Merge .claude/settings.json (Bash allowlist + hooks).
    # install.bash is otherwise laydown-only; this mirrors cwf-manage's
    # run_settings_merge so a raw `CWF_FORCE=1 bash install.bash` migration —
    # which has no /cwf-init or `cwf-manage update` completion caller — still
    # lands these entries. The `-x` guard tolerates installs predating the
    # helper; a non-zero exit aborts before the version write below (never
    # record a version the install did not fully reach). The helper is
    # idempotent, so a later /cwf-init re-run is a harmless no-op.
    local merge_helper=".cwf/scripts/command-helpers/cwf-claude-settings-merge"
    if [[ -x "$merge_helper" ]]; then
        "$merge_helper" || die "cwf-claude-settings-merge failed; .claude/settings.json may be partially updated"
    fi

    # Arm the agent-scope permitted set (Task 256). This is the single choke
    # point: `cwf-manage update` delegates laydown here rather than laying files
    # down itself, so one call covers both the fresh install and the upgrade.
    #
    # `set -euo pipefail` is on (:19), so the status must be captured in a form
    # errexit does not swallow. A bare call followed by `local rc=$?` is an
    # UNTESTED command: any non-zero status kills the script before rc is read,
    # and 3 -- "already armed", the ordinary status on every re-install and every
    # upgrade after the first -- would abort the install. On the upgrade path
    # that aborts at cwf-manage:549, before run_apply_artefacts,
    # run_settings_merge and apply_exact_perms_or_die: a tree laid down with the
    # permission clamp never run.
    #
    # 4 is loud but not fatal: the condition is in $HOME and the rest of the
    # install has no stake in it. The warning is loud because the cost of
    # continuing is a host left as it was: with no allowlist, or with one that cannot
    # be used and so refuses every bounded call.
    local seed_helper=".cwf/scripts/command-helpers/tool-check-seed"
    if [[ -x "$seed_helper" ]]; then
        local rc=0
        "$seed_helper" seed-agent-scope || rc=$?
        case "$rc" in
            0|3) ;;                        # armed, or already armed -- proceed
            4)   log "WARNING: could not arm agent-scope on this host; run '.cwf/scripts/hooks/pretooluse-bash-tool-check --check' to see the state"
                 CWF_AGENT_SCOPE_UNARMED=1 ;;
            *)   die "tool-check-seed seed-agent-scope failed (exit $rc)" ;;
        esac
    else
        # Say so. The merge-helper guard above is silent on a skip and that is
        # fine for it, but this block's entire point is that the developer is
        # told what changed — a silent skip is the one outcome that defeats it.
        log "NOTE: tool-check-seed not present; agent-scope was not armed"
        CWF_AGENT_SCOPE_UNARMED=1
    fi

    # The source as recorded: the home written as ~ (Task 321), so the committed
    # record names no home path. An older cwf-manage lacks source-record.
    local recorded="$CWF_SOURCE" out="" rc=0
    out=$(.cwf/scripts/cwf-manage source-record "$CWF_SOURCE") || rc=$?
    if [[ "$rc" == 0 && -n "$out" && "$out" != *$'\n'* ]]; then
        recorded="$out"
    else
        log "NOTE: cwf_source is recorded as given (cwf-manage source-record exited $rc; an \"Unknown command\" error above means this release predates it)"
    fi

    # Write version file
    cat > .cwf/version <<VEOF
cwf_version=$ref
cwf_method=$CWF_METHOD
cwf_ref=$ref
cwf_sha=$resolved_sha
cwf_installed=$(date -u +%Y-%m-%dT%H:%M:%SZ)
cwf_source=$recorded
VEOF
    log "Post-install: wrote .cwf/version"

    keep_release "$resolved_sha"

    # The remove-then-add laydown left .cwf/version staged-deleted; stage the new
    # one. -f: a consumer may have it in .gitignore.
    if [[ "$CWF_METHOD" == "read-tree" ]]; then
        git add -f -- .cwf/version || die "failed to stage .cwf/version"
    fi
}

# --- Main ---------------------------------------------------------------------

main() {
    log "CWF Bootstrap Installer"
    log "Method: $CWF_METHOD | Ref: $CWF_REF | Source: $CWF_SOURCE"

    check_prerequisites

    # A home form has no home to expand here (the shell expands only a bare
    # leading ~), and a dash-led source would reach git as an option.
    case "$CWF_SOURCE" in
        '~'|'~/'*|'file://~'|'file://~/'*)
            die "The CwF source cannot be used here: it names the home directory as ~. Set CWF_SOURCE to the source's absolute path or URL." ;;
        -*)
            die "The CwF source cannot be used here: it starts with \"-\". Set CWF_SOURCE to the source's absolute path or URL." ;;
        *$'\n'*)
            die "The CwF source cannot be used here: it holds a newline. Set CWF_SOURCE to the source's absolute path or URL." ;;
    esac

    # Clone source to temp dir
    TMPDIR_CWF="$(mktemp -d)"
    log "Cloning CWF source..."
    git clone --quiet -- "$CWF_SOURCE" "$TMPDIR_CWF/cwf-source"

    # Resolve ref
    local resolved_ref
    resolved_ref="$(resolve_ref "$TMPDIR_CWF/cwf-source" "$CWF_REF")"

    # Get the SHA for the version file
    local resolved_sha
    resolved_sha="$(git -C "$TMPDIR_CWF/cwf-source" rev-parse "${resolved_ref}^{commit}")"

    # Install
    case "$CWF_METHOD" in
        read-tree) install_read_tree "$TMPDIR_CWF/cwf-source" "$resolved_ref" ;;
        copy)      install_copy "$TMPDIR_CWF/cwf-source" "$resolved_ref" ;;
    esac

    # Post-install
    post_install "$resolved_ref" "$resolved_sha"

    log ""
    log "CWF $resolved_ref installed successfully (method: $CWF_METHOD)"
    # The closing summary must match the state of the host. A mid-stream WARNING
    # scrolls away; this is the last line the operator reads, and an unqualified
    # "installed successfully" on a host where agent-scope was not set up is
    # the wrong thing for it to say. One variable (SUDO_USER) is enough to reach
    # this branch, so the trace must not be a single buried log line.
    if [[ "${CWF_AGENT_SCOPE_UNARMED:-0}" == "1" ]]; then
        log "  agent-scope: NOT set up on this host."
        log "  Run '.cwf/scripts/hooks/pretooluse-bash-tool-check --check' to see what is in force."
    fi
    # Skills, agents, hooks and rules load at session start, so without a restart the
    # new install is invisible. `cwf-manage update` sets CWF_UPDATE and prints its
    # own notice once the whole update has succeeded; /cwf-init is wrong there.
    if [[ -z "${CWF_UPDATE:-}" ]]; then
        log "Next: restart Claude Code (or start a new session) so it loads CWF's skills, agents, hooks and rules, then run /cwf-init"
    fi
}

main "$@"
