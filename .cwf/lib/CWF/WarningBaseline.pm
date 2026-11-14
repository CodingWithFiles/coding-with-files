package CWF::WarningBaseline;
#
# CWF::WarningBaseline - reported warnings as records, and a baseline of them
# (Task 287). Generic: it knows no command, no store file and no kind. The
# caller declares its kinds as
#   { <kind> => { subject => 'task' | 'file', item => 'item' | 'none' } }
# — what a record of that kind is about, and whether it carries an item — and
# every function takes that declaration (Task 307).
#
# A record is { kind, task, item } or { kind, file, item }: exactly one subject
# key, the one its kind declares, holding a task-path or a repository path. The
# item is an optional scalar. Coverage is exact equality on key(), so a new item
# under a covered subject is a new, uncovered record.
#
# THE CONTRACT A CALLER SIGNS: never declare an integrity or security kind
# baselinable — a SECURITY line, either store's own integrity line (unreadable,
# uncommitted, stale), or a line saying a check did not run. A baseline
# acknowledges a warning that is not a violation; it must never be a way to
# silence one. An approvals-store line is integrity; an applied approval is
# not. The declaration is the caller's, so this module cannot enforce that — it
# can only refuse any kind not declared.
#
# A record whose subject is undef (a name withheld as unprintable) is never
# computed and never covered: there is nothing exact to key it on.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use JSON::PP ();
use CWF::IO qw(decode_text);

our @EXPORT_OK = qw(key subject parse compute apply diff);

# subject($record) -> its subject's value, the task-path or the file.
sub subject { return defined $_[0]{task} ? $_[0]{task} : $_[0]{file} }

# Both subject slots are in the key, so a task and a file of the same text
# never collide.
sub key {
    my ($r) = @_;
    return join "\0", $r->{kind}, $r->{task} // '', $r->{file} // '', $r->{item} // '';
}

# parse($octets, \%kinds) -> (\@entries) or (undef, $reason). Fails closed on
# anything off. The reason is a fixed phrase and never echoes the store's text.
# JSON::PP cannot see a duplicated object key, so that is not claimed.
sub parse {
    my ($octets, $kinds) = @_;
    my $data = eval { JSON::PP->new->decode(decode_text($octets, 'the warning baseline')) };
    return (undef, 'not JSON') unless defined $data;
    return (undef, 'unknown key')
        unless ref $data eq 'HASH' && ref $data->{baseline} eq 'ARRAY' && keys %$data == 1;
    my (%seen, @entries);
    for my $e (@{ $data->{baseline} }) {
        return (undef, 'unknown key') unless ref $e eq 'HASH';
        return (undef, 'unknown key') if grep { !/\A(?:kind|task|file|item)\z/ } keys %$e;
        my $rule = (defined $e->{kind} && !ref $e->{kind}) ? $kinds->{ $e->{kind} } : undef;
        return (undef, 'undeclared kind') unless defined $rule;
        my $s = $rule->{subject};
        # The other subject key is not this kind's: refused, never reinterpreted.
        return (undef, 'unknown key') if exists $e->{ $s eq 'task' ? 'file' : 'task' };
        return (undef, "bad $s") unless _plain($e->{$s});
        if ($rule->{item} eq 'item') { return (undef, 'bad item') unless _plain($e->{item}) }
        else                         { return (undef, 'bad item') if exists $e->{item} }
        my $entry = { kind => $e->{kind}, $s => $e->{$s},
                      (exists $e->{item} ? (item => $e->{item}) : ()) };
        return (undef, 'duplicate entry') if $seen{ key($entry) }++;
        push @entries, $entry;
    }
    return (\@entries);
}

sub _plain { return defined $_[0] && !ref $_[0] && length $_[0] }

# compute(\@records, \%kinds) -> the entries a baseline of these records holds:
# declared kinds and a defined subject of the declared key only, sorted by
# (subject, kind, item), no duplicates.
sub compute {
    my ($records, $kinds) = @_;
    my %seen;
    my @e = grep { !$seen{ key($_) }++ }
            map  { my $rule = $kinds->{ $_->{kind} };
                   { kind => $_->{kind}, $rule->{subject} => $_->{ $rule->{subject} },
                     ($rule->{item} eq 'item' ? (item => $_->{item}) : ()) } }
            grep { my $rule = $kinds->{ $_->{kind} // '' };
                   $rule && defined $_->{ $rule->{subject} }
                   && ($rule->{item} ne 'item' || _plain($_->{item})) } @$records;
    return [ sort { subject($a) cmp subject($b) || $a->{kind} cmp $b->{kind}
                    || ($a->{item} // '') cmp ($b->{item} // '') } @e ];
}

# apply(\@records, \@entries, $is_stale_candidate) ->
#   { covered => [ records ], stale_candidates => [ entries ] }
# A record is covered when an entry has its key. An entry matching no record is
# a stale candidate only when the caller's predicate says the record would have
# been seen had it existed — a partial source never makes an entry stale.
sub apply {
    my ($records, $entries, $is_stale_candidate) = @_;
    my %entry = map { key($_) => 1 } @$entries;
    my @live = grep { defined subject($_) } @$records;
    my @covered = grep { $entry{ key($_) } } @live;
    my %live = map { key($_) => 1 } @live;
    my @stale = grep { !$live{ key($_) } && $is_stale_candidate->($_) } @$entries;
    return { covered => \@covered, stale_candidates => \@stale };
}

# diff(\@old, \@new) -> { added => [ in new only ], dropped => [ in old only ] }
sub diff {
    my ($old, $new) = @_;
    my %o = map { key($_) => 1 } @$old;
    my %n = map { key($_) => 1 } @$new;
    return { added   => [ grep { !$o{ key($_) } } @$new ],
             dropped => [ grep { !$n{ key($_) } } @$old ] };
}

1;
