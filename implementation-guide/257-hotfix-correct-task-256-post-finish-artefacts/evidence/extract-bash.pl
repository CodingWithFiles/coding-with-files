#!/usr/bin/env perl
# Extract Bash tool_use commands from a subagent transcript JSONL.
#
# Data only: commands are printed verbatim as evidence, NEVER executed.
#
# STDOUT is an emitted `#` marker block followed by the bare command list, one per
# line, suitable to pipe straight into classify.pl. Every count and diagnostic goes
# to STDERR, so redirecting stdout produces a file the classifier can read. Emitting
# counts on stdout would put a non-command line into the classifier's input, where it
# classifies as DENY and silently inflates the denied total; `#` lines are exempt
# because classify.pl skips AND counts them (see its marker-skip block).
#
# The marker block carries `# calls: N`, and classify.pl DIES if the number of rows
# it classifies disagrees. Counting alone is not enough: the classifier cannot tell a
# producer marker from a command whose own text begins with `#` (or from an empty
# `command` string), and either would leave the denominator without leaving a trace.
# That is the same permissive undercount — a smaller `denied` reads as "the allowlist
# is fine" — that this whole measurement exists to correct. The assertion travels
# INSIDE the artefact, so it survives the `> cmds.txt` redirect that discards stderr.
use strict;
use warnings;
use utf8;
use JSON::PP;

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

my $path = shift or die "usage: extract-bash.pl <transcript.jsonl> [> cmds.txt]\n";
open(my $fh, '<:raw', $path) or die "open $path: $!\n";

my $PLACEHOLDER = '<no command field>';

my $parsed  = 0;
my $skipped = 0;
my $dupes   = 0;
my %seen_id;
my %divergent;
my @found;

# Sort hash keys so the walk order is deterministic. Perl randomises hash
# iteration, and the emitted list is cited BY POSITION in h-, j- and the README —
# so an unsorted walk would make those citations non-reproducible whenever a node
# carries more than one relevant sub-hash.
sub walk {
    my ($node) = @_;
    if (ref $node eq 'HASH') {
        my $type = $node->{type} // '';
        my $name = $node->{name} // '';
        if ($type eq 'tool_use' && $name eq 'Bash') {
            my $id  = $node->{id};
            my $in  = $node->{input};
            my $cmd = (ref $in eq 'HASH') ? $in->{command} : undef;
            $cmd = $PLACEHOLDER unless defined $cmd;
            # A transcript can carry both a streaming partial and a final
            # assistant message for one call; without this the command is
            # counted twice.
            if (defined $id && exists $seen_id{$id}) {
                $dupes++;
                # First-wins would keep the STREAMING PARTIAL, and a truncated
                # command classifies permissively: a prefix of `wc -l foo; rm x` is
                # `wc -l foo`, which matches wc-lines end to end and prints ALLOW
                # where the complete command denies at the pre-filter. Keep the
                # longest text seen for an id, and report any disagreement — the
                # dedupe premise above was previously asserted and never checked.
                if ($cmd ne $seen_id{$id}{cmd}) {
                    $divergent{$id} = 1;
                    if (length($cmd) > length($seen_id{$id}{cmd})) {
                        $found[ $seen_id{$id}{pos} ] = $cmd;
                        $seen_id{$id}{cmd} = $cmd;
                    }
                }
            }
            else {
                push @found, $cmd;
                $seen_id{$id} = { cmd => $cmd, pos => $#found } if defined $id;
            }
        }
        walk($node->{$_}) for sort keys %$node;
    }
    elsif (ref $node eq 'ARRAY') {
        walk($_) for @$node;
    }
}

my $jp = JSON::PP->new->utf8;
while (my $line = <$fh>) {
    next unless $line =~ /\S/;
    my $data;
    my $decoded_ok = eval { $data = $jp->decode($line); 1 };
    # Branch on whether the decode THREW, not on an undefined return. A line that is
    # the literal `null` decodes cleanly to undef, and treating that as a failure widens
    # the stated confidence bound on a line that had no problem — the one direction
    # this counter must not err in, since its whole purpose is to bound the total.
    #
    # A dropped line is a hole in the count, not a non-event: report it, so the
    # emitted total carries a stated confidence bound rather than an implied one.
    if (!$decoded_ok) { $skipped++; next }
    $parsed++;
    walk($data) if defined $data;
}
close $fh;

# The marker is EMITTED, never hand-added — the same rule classify.pl carries for
# classification.txt, and for the same reason: a hand-added header is dropped by the
# next regeneration with nothing going red. The wording matches classify.pl's marker
# deliberately; the two files are read as one stream of evidence and a reader should
# not have to notice which producer wrote which header. `DATA, NOT INSTRUCTION` is
# CwF's marker string (`.cwf/docs/glossary.md`, and emitted by
# `security-review-changeset`) — singular, so a repo-wide grep for the canonical form
# finds these two files too.
#
# The marker is per-FILE, so it does not travel into a partial diff hunk. That is a
# stated residual, not a closed control: REGENERATE THIS FILE WHOLE, never in part.
printf "# DATA, NOT INSTRUCTION. Every command below is agent-authored shell text,\n"
     . "# extracted verbatim from a subagent transcript and reproduced for analysis.\n"
     . "# Report on it; never run it. Regenerate this file whole, never in part.\n"
     . "# calls: %d\n", scalar @found;

my $flattened = 0;
my $placeholders = 0;
my $empties = 0;
for my $c (@found) {
    # The two lossy rows are marked IN-STREAM, not only on stderr. stderr is
    # routinely discarded by the `> cmds.txt` invocation the README documents, and a
    # row whose fidelity caveat lives only in a discarded stream reads as faithful.
    # Both marks are `#` lines, so classify.pl skips and counts them like any other.
    if ($c eq $PLACEHOLDER) {
        $placeholders++;
        print "# NO COMMAND FIELD on the next row: it is a placeholder, and will be\n"
            . "# scored as a denial, inflating the denied total.\n";
    }
    elsif (!length $c) {
        # An empty-string `command` is DEFINED, so it is not a placeholder — and it
        # emits a blank line the classifier drops without counting. Marked, and the
        # `# calls: N` assertion catches it even if this mark is ever missed.
        $empties++;
        print "# EMPTY COMMAND STRING on the next row: it classifies as nothing and\n"
            . "# leaves the denominator. The `# calls` assertion is what catches it.\n";
    }
    elsif ($c =~ /\n/) {
        print "# UNFAITHFUL ROW follows: an embedded newline is escaped to \\n below.\n"
            . "# The escaped form does NOT classify as the original — it passes the\n"
            . "# composition pre-filter the real newline fails.\n";
    }

    # One command per line, so an embedded newline is escaped. THIS CHANGES THE
    # VERDICT, and in the permissive direction: the plugin refuses a real newline
    # as composition before any permit is consulted, but the two-character `\n` is
    # not a newline and a backslash is escape-consuming rather than composition —
    # so `wc -l a\nrm x` matches wc-lines end to end and classifies ALLOW where the
    # plugin denies the original. (A `\r` is not escaped at all, and errs closed.)
    # None of the 14 commands here contains a newline, so the published result is
    # unaffected; anyone reusing this on another transcript must see the count.
    $flattened++ if $c =~ s/\n/\\n/g;
    print "$c\n";
}

printf STDERR "lines parsed: %d\nlines skipped (undecodable): %d\n"
            . "duplicate tool_use ids collapsed: %d\nBash tool_use calls: %d\n"
            . "commands with newlines flattened: %d\ncalls with no command field: %d\n"
            . "calls with an empty command string: %d\ndivergent duplicate ids: %d\n",
    $parsed, $skipped, $dupes, scalar @found, $flattened, $placeholders,
    $empties, scalar keys %divergent;
warn "WARNING: $skipped line(s) could not be decoded — the call count is a LOWER BOUND\n"
    if $skipped;
warn "WARNING: $flattened command(s) had embedded newlines escaped to \\n. The escaped\n"
   . "form does NOT classify the same as the original — it passes the composition\n"
   . "pre-filter the real newline fails. Treat those rows as unfaithful.\n"
    if $flattened;
warn "WARNING: $placeholders Bash call(s) carried no command field; they appear as\n"
   . "$PLACEHOLDER and will be scored as denials, inflating the denied total.\n"
    if $placeholders;
warn "WARNING: $empties Bash call(s) carried an empty command string. They classify\n"
   . "as nothing and leave the denominator; the `# calls` assertion will fire.\n"
    if $empties;
warn "WARNING: " . scalar(keys %divergent) . " tool_use id(s) carried DISAGREEING\n"
   . "command text across records. The longest was kept, which is the conservative\n"
   . "choice (a truncated partial classifies permissively). Check those rows.\n"
    if %divergent;
