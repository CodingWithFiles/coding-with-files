package CWF::ContextInheritance::Core;

=head1 NAME

CWF::ContextInheritance::Core - Version-agnostic context inheritance logic

=head1 SYNOPSIS

    use CWF::ContextInheritance::Core;

    my @parent_data = CWF::ContextInheritance::Core::generate_context(\@parent_tasks, $workflow_mappings);

=head1 DESCRIPTION

Core context inheritance logic shared across v2.0 and v2.1 workflow versions.
Generates structural maps of parent task content with headers and line ranges.

=cut

use strict;
use warnings;
use utf8;
use File::Basename;
use CWF::IO qw(read_bytes read_text);
use CWF::TaskState qw(status_get);
use CWF::MarkdownParser qw(fence_map headings heading_extent);

=head1 FUNCTIONS

=head2 extract_headers($file_path)

Extract markdown headers with line numbers from a file. The heading grammar and
the fence rule are C<CWF::MarkdownParser>'s, so a C<#> comment inside a fenced
block is not a header.

Parameters:
  $file_path - Path to markdown file

Returns:
  Array of hashes with level, title, line (1-based) keys; empty if the file
  cannot be opened

=cut

sub extract_headers {
    my ($file_path) = @_;
    my ($text) = read_text($file_path);
    return () unless defined $text;
    my @lines = split /^/, $text;
    return map { { level => $_->{level}, title => $_->{title}, line => $_->{idx} + 1 } }
           @{ headings(\@lines, scalar fence_map(\@lines)) };
}

=head2 calculate_boundaries(\@headers, $total_lines)

Calculate section boundaries from headers: each section ends before the next
header of the same or higher level (C<CWF::MarkdownParser::heading_extent>), or
at the last line.

Parameters:
  \@headers     - Array of header hashes from extract_headers()
  $total_lines  - Total number of lines in file

Returns:
  Array of section hashes with title, level, start, end keys (1-based)

=cut

sub calculate_boundaries {
    my ($headers_ref, $total_lines) = @_;
    my @list = map { { idx => $_->{line} - 1, level => $_->{level} } } @$headers_ref;
    return map {
        my $h = $headers_ref->[$_];
        { title => $h->{title}, level => $h->{level}, start => $h->{line},
          end   => heading_extent(\@list, $_, $total_lines - 1) + 1 };
    } 0 .. $#list;
}

=head2 count_lines($file_path)

Count total lines in a file.

Parameters:
  $file_path - Path to file

Returns:
  Number of lines in file

=cut

sub count_lines {
    my ($file_path) = @_;
    my ($bytes) = read_bytes($file_path);
    return 0 unless defined $bytes && length $bytes;
    # As many lines as `<$fh>` would read: one per newline, plus an unterminated last.
    return ($bytes =~ tr/\n//) + ($bytes =~ /\n\z/ ? 0 : 1);
}

=head2 generate_context(\@parent_tasks, $workflow_mappings)

Generate context data for parent tasks.

Parameters:
  \@parent_tasks      - Array of hashes with num, dir keys
  $workflow_mappings  - Array of workflow file mappings from CWF::WorkflowFiles

Returns:
  Array of parent data hashes with name, num, files keys

=cut

sub generate_context {
    my ($parent_tasks, $workflow_mappings) = @_;

    my @parent_data;

    foreach my $parent (@$parent_tasks) {
        my $parent_dir = $parent->{dir};
        my $parent_name = basename($parent_dir);

        my @files_data;

        # Check each workflow file using provided mappings
        foreach my $wf (@$workflow_mappings) {
            my $file_path;
            my $file_name;

            # Check new format first, then old format
            if ($wf->{new} && -f "$parent_dir/$wf->{new}") {
                $file_path = "$parent_dir/$wf->{new}";
                $file_name = $wf->{new};
            } elsif ($wf->{old} && -f "$parent_dir/$wf->{old}") {
                $file_path = "$parent_dir/$wf->{old}";
                $file_name = $wf->{old};
            } else {
                next;  # File doesn't exist, skip
            }

            # Extract status using shared library
            my $status = status_get($file_path);

            # Extract headers
            my @headers = extract_headers($file_path);

            # Calculate boundaries
            my $total_lines = count_lines($file_path);
            my @sections = calculate_boundaries(\@headers, $total_lines);

            push @files_data, {
                name => $file_name,
                path => $file_path,
                status => $status,
                sections => \@sections
            };
        }

        push @parent_data, {
            name => $parent_name,
            num => $parent->{num},
            files => \@files_data
        };
    }

    return @parent_data;
}

1;

__END__

=head1 AUTHOR

CIG System

=head1 LICENSE

This is free software; you can redistribute it and/or modify it under
the same terms as Perl itself.

=cut
