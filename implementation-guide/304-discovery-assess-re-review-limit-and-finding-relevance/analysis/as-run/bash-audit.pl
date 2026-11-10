#!/usr/bin/env perl
# bash-audit.pl <collect-log>: list judge Bash commands that could write, and
# a count of command heads.
use strict;
use warnings;
use utf8;
open my $f, '<:encoding(UTF-8)', $ARGV[0] or die "open $ARGV[0]: $!";
my (%head, @risky);
my $WRITE = qr{(?:^|[;&|\s])(?:rm|mv|cp|tee|chmod|touch|mkdir|ln)\s|\b(?:sed|perl)\s+(?:-\S+\s+)*-i|>|\bgit\s+(?:commit|checkout|reset|add|stash|push|tag|rebase|merge|switch|restore|clean|worktree|branch\s+-[dDfmM]|update-ref|config)\b};
while (<$f>) {
    chomp;
    my (undef, $b, $cmd) = split /\t/, $_, 3;
    next unless defined $cmd && $_ =~ /\Abash\t/;
    # Quoted text is a pattern or a message, never a redirect target.
    my $stripped = $cmd =~ s/'[^']*'|"(?:[^"\\]|\\.)*"//gr;
    $stripped =~ s/\d?>\s*\/dev\/null|\d>&\d//g;
    push @risky, "$b\t$cmd" if $stripped =~ $WRITE;
    my ($h) = $cmd =~ /\A\s*(\S+(?:\s+[a-z-]+)?)/;
    $head{ $h // '?' }++;
}
print "RISKY\t$_\n" for @risky;
printf "%5d %s\n", $head{$_}, $_ for (sort { $head{$b} <=> $head{$a} } keys %head)[0 .. 14];
