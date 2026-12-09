package CWF::Validate::Hooks;
#
# CWF::Validate::Hooks - Flag a CWF hook command that is not rooted at
# ${CLAUDE_PROJECT_DIR}.
#
# Claude Code runs a hook command with the cwd of the *invoking* process, not
# the project root. A registration like
#     "command": ".cwf/scripts/hooks/pretooluse-bash-tool-check"
# therefore resolves only when the agent happens to be sitting in the repo root.
# From any subdirectory the file is not found, the hook does not run, and
# Claude Code reports nothing: hooks fail OPEN. A guard that silently stops
# guarding is worse than no guard, so the rooted form is mandatory:
#     "command": "${CLAUDE_PROJECT_DIR}/.cwf/scripts/hooks/..."
#
# cwf-claude-settings-merge already emits the rooted form, but a hand-edited
# .claude/settings.json can reintroduce the bare-relative one with no signal.
# This validator is that signal.
#
# The invariant is "no bare `.cwf/` reference in a hook command", NOT "the
# command starts with the prefix" — the shipped rules-inject hook carries the
# prefix mid-string:
#     cat "${CLAUDE_PROJECT_DIR}/.cwf/rules-inject.txt" 2>/dev/null || true
#
# Scan target: the `hooks` tree of .claude/settings.json and (if present)
# .claude/settings.local.json. `permissions.allow` is deliberately NOT scanned:
# its entries such as Bash(.cwf/scripts/hooks/...) are match patterns, not exec
# paths, and both real settings files carry them.
#
# This validator surfaces; it never repairs. It is not wired into fix-security.
#
# A settings file that is present but unreadable, symlinked, non-regular, or
# undecodable yields ONE 'json-parse' violation and never dies — a die here
# would abort the sibling validators composed alongside it in cwf-manage.
#
# Returns a list of violation hashrefs, each with keys:
#   category, file, field, actual, expected, fix
#
# Usage:
#   use CWF::Validate::Hooks qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::IO qw(read_bytes read_json);

our @EXPORT_OK = qw(validate derive_plugin_matcher registered_matcher);

my @SETTINGS_FILES = ('.claude/settings.json', '.claude/settings.local.json');

# The tool-check hook and its plugin directory (Task 241). Compile-time literals:
# the derivation below must never be redirectable by file content.
my $TOOLCHECK_HOOK = '.cwf/scripts/hooks/pretooluse-bash-tool-check';
my $PLUGIN_DIR     = '.cwf/lib/CWF/ToolCheck/Plugin';

# registered_matcher($git_root) — the matcher the tool-check hook is registered
# under in .claude/settings.json: '' when registered with none (all tools), undef
# when it cannot be determined. Read-only and best-effort: an unreadable or
# unexpected settings file yields undef ("not found"), never a false divergence.
# Shared by the hook's --check and the owner-dialog control check (Task 319).
sub registered_matcher {
    my ($root) = @_;
    return undef unless defined $root && length $root;
    my $path = "$root/.claude/settings.json";
    return undef unless -f $path && !-l $path;
    my ($json) = read_json($path);
    return undef unless ref $json eq 'HASH' && ref $json->{hooks} eq 'HASH';
    my $pre = $json->{hooks}{PreToolUse};
    return undef unless ref $pre eq 'ARRAY';
    for my $entry (@$pre) {
        next unless ref $entry eq 'HASH' && ref $entry->{hooks} eq 'ARRAY';
        for my $h (@{ $entry->{hooks} }) {
            next unless ref $h eq 'HASH' && defined $h->{command} && !ref $h->{command};
            next unless index($h->{command}, $TOOLCHECK_HOOK) >= 0;
            return defined $entry->{matcher} ? $entry->{matcher} : '';
        }
    }
    return undef;
}

# derive_plugin_matcher($git_root) -> ($matcher_or_undef, \@plugin_files)
#
# The `# cwf-hook-matcher:` directive in the tool-check hook and the SCOPE
# constant in each plugin are two statements of ONE fact, which is the thing this
# derivation exists to prevent. The matcher is the union of every SHIPPED
# plugin's SCOPE — shipped, not active, because activation resolves from
# untracked local layers, so an active-derived matcher would make a checked-in
# directive untrackable and fire differently on every machine.
#
# READ TEXTUALLY, NEVER LOADED. This runs inside `cwf-manage validate`, over
# whatever the tree happens to contain; `require`-ing a plugin would execute its
# body (and any BEGIN block in it) as a side effect of validating. A regex over
# the file is weaker than a parse, and deliberately so: the failure mode of a
# missed SCOPE is a reported disagreement, not an execution.
sub derive_plugin_matcher {
    my ($git_root) = @_;
    # opendir/readdir, NOT glob. File::Glob word-splits on whitespace, so a
    # checkout path containing a space yielded no files, hence an undef matcher,
    # hence `validate` skipping the DD13 agreement check entirely and reporting
    # green. A check that quietly stops existing for some users is worse than one
    # that was never written, because the green is read as evidence.
    opendir(my $dh, "$git_root/$PLUGIN_DIR") or return (undef, []);
    my %present = map { $_ => 1 } grep { /\.pm\z/ } readdir $dh;
    closedir $dh;

    # Restrict to the packages the hook actually LISTS, not every .pm sitting in
    # the directory. That directory arrives via `git clone`, and `cwf-manage
    # validate` is allowlist-based — it checks the files recorded in
    # script-hashes.json and never scans for unexpected ones — so a dropped-in
    # `Evil.pm` declaring `SCOPE => ['Read','Write']` used to widen the derived
    # matcher. It could not make the hook DECIDE anything (PLUGINS is a code
    # constant, so the package is never loaded), but the merge helper applies the
    # derived matcher unconditionally, so the hook would start firing on every
    # Read/Write — and `validate` would present it as "your directive is stale",
    # with a fix instructing the operator to accept the widening rather than to go
    # and look at the unexpected file.
    #
    # Reading PLUGINS also settles which of the two membership lists is
    # authoritative: the hook's constant is, and this derivation follows it.
    my @wanted = _listed_plugin_files($git_root, \%present);
    my @files  = sort @wanted;
    return (undef, []) unless @files;

    my %tools;
    for my $f (@files) {
        my ($blob) = read_bytes($f);
        next unless defined $blob;
        next unless $blob =~ /use\s+constant\s+SCOPE\s*=>\s*\[([^\]]*)\]/;
        my $list = $1;
        $tools{$1} = 1 while $list =~ /['"]([A-Za-z0-9_-]+)['"]/g;
    }
    return (undef, \@files) unless %tools;
    return (join('|', sort keys %tools), \@files);
}

# The plugin files the hook's PLUGINS constant names, intersected with what is
# actually on disk. Read textually, like everything else here — this runs inside
# `validate`, so loading the hook to ask it would execute it.
#
# A named package with no file on disk is simply absent from the result: it
# contributes no SCOPE, which is the conservative direction (a narrower matcher,
# never a wider one).
sub _listed_plugin_files {
    my ($git_root, $present) = @_;
    my $hook = "$git_root/$TOOLCHECK_HOOK";
    my ($blob) = read_bytes($hook);
    return () unless defined $blob;
    return () unless $blob =~ /use\s+constant\s+PLUGINS\s*=>\s*\[(.*?)\]\s*;/s;
    my $list = $1;

    my @files;
    while ($list =~ /['"]CWF::ToolCheck::Plugin::([A-Za-z0-9_]+)['"]/g) {
        my $file = "$1.pm";
        push @files, "$git_root/$PLUGIN_DIR/$file" if $present->{$file};
    }
    return @files;
}

# The matcher the tool-check hook DECLARES, or undef if it declares none.
sub _declared_matcher {
    my ($git_root) = @_;
    my $path = "$git_root/$TOOLCHECK_HOOK";
    my ($blob) = read_bytes($path);
    return undef unless defined $blob;
    my $n = 0;
    for my $line (split /^/, $blob) {
        $n++;
        last if $n > 1 && $line !~ /^\s*#/ && $line !~ /^\s*$/;
        return $1 if $line =~ /^#\s*cwf-hook-matcher:\s*(\S+)/;
    }
    return undef;
}

sub _scope_violation {
    my ($declared, $derived) = @_;
    return { category => 'HOOKS', file => $TOOLCHECK_HOOK,
             field => 'cwf-hook-matcher',
             actual => (defined $declared ? $declared : '(no matcher directive)'),
             expected => "$derived (the union of every shipped plugin's SCOPE)",
             fix => 'Update the `# cwf-hook-matcher:` directive to match, then '
                  . 're-run .cwf/scripts/command-helpers/cwf-claude-settings-merge. '
                  . 'Scope is declared once, in the plugin SCOPE constant.' };
}

my $ROOTED_PREFIX = '${CLAUDE_PROJECT_DIR}/';

# A .cwf/ path handed to the harness must be rooted at the project dir.
# Fixed-width lookbehind: '${CLAUDE_PROJECT_DIR}/' is 22 chars.
#
# Accepted imprecision (each pinned by a test in t/validate-hooks.t): an
# absolute path and the unbraced $CLAUDE_PROJECT_DIR/ form are both reported
# unrooted (neither survives a clone); a `.cwf` reference without a trailing
# slash is not matched.
sub command_is_rooted {
    my ($command) = @_;
    return 1 unless defined $command && !ref $command;
    return $command !~ m{(?<!\$\{CLAUDE_PROJECT_DIR\}/)\.cwf/};
}

# Read + decode one settings file. Called ONLY for a path that already exists,
# so $ok == 0 unambiguously means "present but unusable". Mirrors read_layer_file
# in pretooluse-bash-tool-check: degrade a bad file to nothing, never die.
sub _read_settings {
    my ($abs) = @_;
    my ($decoded) = read_json($abs);
    return (undef, 0) unless ref $decoded eq 'HASH';
    return ($decoded, 1);
}

sub validate {
    my ($git_root) = @_;
    my @violations;

    for my $rel (@SETTINGS_FILES) {
        my $abs = "$git_root/$rel";
        next unless -e $abs;   # absence gate: settings.local.json is optional

        my ($settings, $ok) = _read_settings($abs);
        if (!$ok) {
            push @violations, _parse_violation($rel);
            next;
        }
        push @violations, _scan_hooks($settings->{hooks}, $rel);
    }

    # DD13: the declared matcher must agree with the derived one. Wrapped so a
    # failure yields ONE violation rather than dying — this module is composed
    # alongside sibling validators, and a die here would abort all of them.
    my ($derived) = eval { derive_plugin_matcher($git_root) };
    if (defined $derived) {
        my $declared = eval { _declared_matcher($git_root) };
        push @violations, _scope_violation($declared, $derived)
            unless defined $declared && $declared eq $derived;
    }
    return @violations;
}

# Walk hooks -> event -> group -> hooks[] -> command, type-checking every level
# before descent. A malformed tree is skipped, never fatal.
sub _scan_hooks {
    my ($hooks, $rel) = @_;
    my @violations;
    return @violations unless ref $hooks eq 'HASH';

    for my $event (sort keys %$hooks) {
        my $groups = $hooks->{$event};
        next unless ref $groups eq 'ARRAY';

        for my $group (@$groups) {
            next unless ref $group eq 'HASH';
            my $entries = $group->{hooks};
            next unless ref $entries eq 'ARRAY';

            for my $entry (@$entries) {
                next unless ref $entry eq 'HASH';
                my $command = $entry->{command};
                next if command_is_rooted($command);
                push @violations, _command_violation($rel, $command);
            }
        }
    }
    return @violations;
}

sub _command_violation {
    my ($rel, $command) = @_;
    return { category => 'HOOKS', file => $rel,
             field => 'hook-command', actual => $command,
             expected => "a command whose .cwf/ paths are prefixed with $ROOTED_PREFIX",
             fix => 'Re-run .cwf/scripts/command-helpers/cwf-claude-settings-merge '
                  . 'to regenerate the hook registrations.' };
}

sub _parse_violation {
    my ($rel) = @_;
    return { category => 'HOOKS', file => $rel,
             field => 'json-parse', actual => 'unreadable or malformed JSON',
             expected => 'a readable, regular file containing a JSON object',
             fix => "Repair $rel (it must be a regular file, not a symlink, "
                  . 'containing a valid JSON object).' };
}

1;
