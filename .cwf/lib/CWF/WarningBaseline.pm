package CWF::WarningBaseline;
#
# CWF::WarningBaseline - reported warnings as records, and a baseline of them
# (Task 287). Generic: it knows no command, no store file and no kind. The
# caller declares its kinds as { <kind> => 'item' | 'none' } — whether a record
# of that kind carries an item — and every function takes that declaration.
#
# A record is { kind, task, item }: task a full task-path, item an optional
# scalar. Coverage is exact equality on key(), so a new item under a covered
# task is a new, uncovered record.
#
# THE CONTRACT A CALLER SIGNS: never declare an integrity, security or approvals
# kind baselinable. A baseline acknowledges a warning that is not a violation;
# it must never be a way to silence one. The declaration is the caller's, so
# this module cannot enforce that — it can only refuse any kind not declared.
#
# A record whose task is undef (a name withheld as unprintable) is never
# computed and never covered: there is nothing exact to key it on.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use JSON::PP ();
use CWF::IO qw(decode_text);

our @EXPORT_OK = qw(key parse compute apply diff);

sub key {
    my ($r) = @_;
    return join "\0", $r->{kind}, $r->{task}, $r->{item} // '';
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
        return (undef, 'unknown key') if grep { !/\A(?:kind|task|item)\z/ } keys %$e;
        my $rule = (defined $e->{kind} && !ref $e->{kind}) ? $kinds->{ $e->{kind} } : undef;
        return (undef, 'undeclared kind') unless defined $rule;
        return (undef, 'bad task') unless _plain($e->{task});
        if ($rule eq 'item') { return (undef, 'bad item') unless _plain($e->{item}) }
        else                 { return (undef, 'bad item') if exists $e->{item} }
        my $entry = { kind => $e->{kind}, task => $e->{task},
                      (exists $e->{item} ? (item => $e->{item}) : ()) };
        return (undef, 'duplicate entry') if $seen{ key($entry) }++;
        push @entries, $entry;
    }
    return (\@entries);
}

sub _plain { return defined $_[0] && !ref $_[0] && length $_[0] }

# compute(\@records, \%kinds) -> the entries a baseline of these records holds:
# declared kinds and a defined task only, sorted by (task, kind, item), no
# duplicates.
sub compute {
    my ($records, $kinds) = @_;
    my %seen;
    my @e = grep { !$seen{ key($_) }++ }
            map  { { kind => $_->{kind}, task => $_->{task},
                     ($kinds->{ $_->{kind} } eq 'item' ? (item => $_->{item}) : ()) } }
            grep { defined $_->{task} && $kinds->{ $_->{kind} // '' }
                   && ($kinds->{ $_->{kind} } ne 'item' || _plain($_->{item})) } @$records;
    return [ sort { $a->{task} cmp $b->{task} || $a->{kind} cmp $b->{kind}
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
    my @covered = grep { defined $_->{task} && $entry{ key($_) } } @$records;
    my %live = map { key($_) => 1 } grep { defined $_->{task} } @$records;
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
