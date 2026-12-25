package CWF::ToolCheck::Layer;
#
# CWF::ToolCheck::Layer — the one reader of a tool-check layer file, for the hook
# and for tool-check-seed, so that the two cannot disagree on which file counts
# (Task 342). CWF::ToolCheck holds the policy and does no I/O.
#
# POSIX-only project; core Perl modules only.
#
use strict;
use warnings;
use utf8;
use Carp ();
use Exporter 'import';
use CWF::IO qw(is_content_fault read_json);

our @EXPORT_OK = qw(LAYER_MAX read_layer);

# The largest layer that is read. JSON::PP reads about 1 MB a second, before any
# rule is judged and outside the time limit that a rule gets, and a repository can
# ship a layer of any size.
use constant LAYER_MAX => 65_536;

# read_layer($path, $provenance) -> ($contents, $state)
#
# $contents is the decoded JSON object, and is there only when $state is `ok`:
#   ok           sound
#   absent       no such file
#   exposed      another account owns it or can write to it (trusted layers only)
#   oversize     over LAYER_MAX
#   unparseable  it was read, and is not a JSON object
#   unreadable   anything else, a symlink and a folder included
#
# The checked-in layer is not judged on exposure: a clone may be shared with a
# group, and nothing in that layer is trusted whoever wrote it.
sub read_layer {
    my ($path, $provenance) = @_;
    Carp::croak('read_layer: list context required') unless wantarray;
    my ($json, $why) = read_json($path, max            => LAYER_MAX,
                                        refuse_exposed => $provenance ne 'checked-in');
    return ($json, 'ok') if ref $json eq 'HASH';
    return (undef, 'unparseable') if defined $json || is_content_fault($why);
    return (undef, $why =~ /\A(?:absent|exposed|oversize)\z/ ? $why : 'unreadable');
}

1;
