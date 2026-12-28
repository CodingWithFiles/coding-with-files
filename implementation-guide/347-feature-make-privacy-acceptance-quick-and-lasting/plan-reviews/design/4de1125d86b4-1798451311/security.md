<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: design   Task: 347
     Window start: 4de1125d86b4736ad538a8534c76d841bcbc3c3c   Run key: 4de1125d86b4-1798451311
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — important; an entry whose only evidence is the note says in the list that the scanner did not check its id and rule, most prominently for always fine; a place the scanner can read supplies the rule instead; D3 states the case. Corner case: refusing always fine there would remove it, but narrows what the owner asked for (Correct)

I read both plans whole and checked them against `cwf-privgrep`, `cwf-privacy-accept`, `cwf-privacy-check`, `CWF::Privacy`, `CWF::IO::write_bytes` and `read_free_text_file`. All checks were by reading; nothing was run.

**Checked and sound**
- **Waiver scope.** `:message:<hash>` still goes through the scanner's `accepted()`, so a `clear` finding (a private term, or the user's own location) stays unacceptable. The staged entry still needs the owner's ledger, because `acceptance_vouch` matches on id and scope. File names beginning with `:message` get no `once`, so the new scope cannot be produced for a file.
- **The hash.** It is keyed, so a committed entry does not let an outsider guess a scrubbed message. Dropping comment lines cannot hide a different finding, because the entry is tied to one id. The residue is the same id in a message that differs only in `#` lines, which is negligible.
  - For d-: give the message hash its own prefix under the shared key, so its input can never equal a finding id's (`rule\0text`). It is safe today because a git message holds no NUL.
  - If git changes the message in a way the rule does not mirror, the finding is raised again. That is the safe direction.
- **The note as a file.** It holds no message text. Written with `write_bytes` (temporary file and rename), a symlink planted at its path is replaced and not followed. d- should name that writer, and a failed note write must still refuse the commit.
- **The answers file.** It is read once, through the owned-scratch reader. Places are compared with names git gives and are never opened as given.
- **The ledger and the scanner.** Refusing an untrusted ledger before the confirmation tightens today's behaviour. Removing the scanner's `baseline` writer also removes a write made before confirmation.

## Findings

1. **An always-fine entry can rest only on the note, which a session can write**

   Where: D3 (trade-offs), "What refuses an answers file", "The list", and the first Constraint.

   D3 accepts that a session could forge the note, and argues the risk is bounded. That argument holds for `once`, where a forged note buys one message. It does not address `always`. A line `<id> always message <hash> <reason>` is checked against the note alone, yet it records `**`: every file and every message, lasting. So the widest scope can rest on the weakest evidence.

   A session that writes both the answers file and the note chooses the id and the rule name the owner reads. It could, for example, label a private-term-in-token id as a harmless rule. The scanner's `clear` check does not catch that, because in-token matches are `ambiguous`. The owner's confirmation then vouches for the entry in the ledger, and the commit check passes it everywhere.

   Requirements FR2 says the rule comes from the scanner's own findings. The b- known limit admits the exception for an uncommitted message, but does not say that it reaches always-fine entries. In c-, "The list" omits the "as noted by the commit check" wording that D3 relies on, and the Constraint treats "the scanner or its note" as equal sources.

   The old form checked nothing either, but its owner typed the wide scope and `--all-paths` themselves. Here an agent writes the choice and the owner types only a count.

   What to do:
   - In "The list", require every entry whose only evidence is the note to say that the scanner did not check its id and rule. Make this most prominent on an always-fine entry.
   - State the `always` case in D3's trade-off.
   - If an always-fine answer also names a place the scanner can read, take the rule from there and not from the note.
   - A stronger option is to refuse `always` when the note is the only evidence. That narrows a choice the owner asked for (FR3), so put it to the owner and do not adopt it silently.
   - A keyed signature on the note would not help, since the session's own scanner runs can read the key.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: accepting a finding everywhere can rest only on a note a session can write, so the owner may confirm a repository-wide entry whose id and rule the scanner never checked; the list must say so
```