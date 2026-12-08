package CWFTest::IOExempt;
#
# CWFTest::IOExempt - the raw I/O calls in t/ that stay, each for a reason
# CWF::IO cannot serve. Same shape as %CWF::Validate::PerlConventions::IO_BYTES_EXEMPT,
# which t/test-suite-io.t merges this table into; every key is under t/.
#

use strict;
use warnings;
use utf8;

our %EXEMPT = (
    't/artefacthelpers.t' => [
        # Tests CWF::IO::write_json's output against a ->utf8 reader: the byte
        # decoder is the subject.
        { sub => '', call => qr/\Autf8->decode\(\$raw\)->\{k\}, "caf\\x\{e9\} \\x\{2014\}", 'round-trips through ->utf8'\z/ },
    ],
    't/security-review-classify.t' => [
        # Task 318 FR10: the subject is a stdout that cannot be written, so the
        # child's STDOUT is /dev/full and its STDERR a file; run_cmd captures both.
        { sub => '', call => qr/\Aopen STDOUT, '>', '\/dev\/full'\z/ },
        { sub => '', call => qr/\Aopen STDERR, '>', "\$leaf\/err\.txt"\z/ },    ],
    't/closure-gate.t' => [
        # LC-40: the stub probe's stderr reaches the gate's caller; the parent's
        # own STDERR is redirected to a log, then restored, as t/common.t does.
        { sub => '', call => qr/\Aopen my \$olderr, '>&', \\\*STDERR\z/ },
        { sub => '', call => qr/\Aopen STDERR, '>', \$log\z/ },
        { sub => '', call => qr/\Aopen STDERR, '>&', \$olderr\z/ },
    ],
    't/common.t' => [
        # capture_git's stdin disposition: the parent's own STDIN must be a feed
        # the child could eat, then restored.
        { sub => '', call => qr/\Aopen my \$oldin, '<&', \\\*STDIN\z/ },
        { sub => '', call => qr/\Aopen STDIN, '<', \$feed\z/ },
        { sub => '', call => qr/\Aopen STDIN, '<&', \$oldin\z/ },
        # capture_git's default stderr inheritance: the parent's own STDERR is
        # redirected to a log the inherited child writes to, then restored.
        { sub => '', call => qr/\Aopen my \$olderr, '>&', \\\*STDERR\z/ },
        { sub => '', call => qr/\Aopen STDERR, '>', \$log\z/ },
        { sub => '', call => qr/\Aopen STDERR, '>&', \$olderr\z/ },
    ],
    't/cwf-manage-update.t' => [
        # The lock itself is the subject: O_NOFOLLOW contention and symlink
        # refusal on the update lock, as cwf-manage opens it.
        { sub => '', count => 2,
          call => qr/\Asysopen\(my \$fh[12], \$lockpath, O_RDWR \| O_CREAT \| O_NOFOLLOW, 0600\)\z/ },
        { sub => '',
          call => qr/\Asysopen\(my \$fh, "\$tmp\/\.cwf\/\.update\.lock", O_RDWR \| O_CREAT \| O_NOFOLLOW, 0600\)\z/ },
    ],
    't/cwf-markdown-reader.t' => [
        # TC-30a: the child runs with STDOUT closed, which no run_cmd option
        # gives; its stderr is silenced on the way.
        { sub => '', call => qr/\Aopen STDERR, '>', File::Spec->devnull\z/ },
    ],
    't/io.t' => [
        # The subject is CWF::IO itself: read_bytes following a symlink.
        { sub => '', call => qr/\Aread_bytes\("\$tmp\/link", follow => 1\)\z/ },
        # _read_line driven by an in-memory handle, and the no-terminal case
        # reported from a setsid child (a new session has no /dev/tty).
        { sub => '', call => qr/\Aopen\(my \$fh, '<', \\"yes\\r\\nno\\n\\xff\\n"\)\z/ },
        { sub => '', call => qr/\Apipe\(my \$r, my \$w\)\z/ },
    ],
    't/lib/CWFTest/Fixtures.pm' => [
        # held_by_child: the forked holder's "held" handshake is a pipe between
        # processes, not file I/O, which CWF::IO does not provide.
        { sub => 'held_by_child', call => qr/\Apipe\(my \$r, my \$w\)\z/ },
        { sub => 'held_by_child', call => qr/\Abinmode \$_, ':raw'\z/ },
        { sub => 'held_by_child', call => qr/\Asyswrite \$w, '1'\z/ },
        { sub => 'held_by_child', call => qr/\Asysread \$r, my \$signal, 1\z/ },
        # Test::Builder's own handles, duplicated from STDOUT and STDERR when it
        # loads: init_script's layers never reach them.
        { sub => 'tap_utf8', call => qr/\Abinmode \$_, ':encoding\(UTF-8\)'\z/ },
        # A test reads through a fixture's symlink, as it always has.
        { sub => 'read_file', call => qr/\ACWF::IO::read_text\(\$path, follow => 1\)\z/ },
        # The sink runner. CWF::IO's spawn helpers capture stdout only, read
        # whole, and scrub the environment; a test needs both streams, each to
        # its own sink, and its armed variables passed through (BACKLOG "Move
        # the sink-based command runner into CWF::IO ...").
        # stdin goes through a file, so the parent never writes and reads at once.
        { sub => '_spawn', call => qr/\Atempfile\(DIR => \$RUN_TMPDIR, UNLINK => 1\)\z/ },
        { sub => '_spawn', call => qr/\Abinmode \$ifh, ':raw'\z/ },
        { sub => '_spawn', call => qr/\Apipe\(my \$or, my \$ow\)\z/ },
        { sub => '_spawn', call => qr/\Apipe\(\$er, \$ew\)\z/ },
        { sub => '_spawn', call => qr/\Aopen STDIN, '<', \(defined \$in \? \$in : '\/dev\/null'\)\z/ },
        { sub => '_spawn', call => qr/\Aopen STDOUT, '>&', \$ow\z/ },
        { sub => '_spawn', call => qr/\Aopen STDERR, '>&', \(\$ew \/\/ \$ow\)\z/ },
        { sub => '_spawn', call => qr/\Asysread \$fh, my \$buf, 65536\z/ },
        # A chunk can end inside a character: FB_QUIET decodes what is whole and
        # leaves the tail. CWF::IO has no chunked decoder yet (same BACKLOG item).
        { sub => 'text_sink',
          call => qr/\AEncode::decode\('UTF-8', \$pending, Encode::FB_QUIET\(\)\)\z/ },
        { sub => 'text_sink', call => qr/\AEncode::FB_QUIET\(\)\z/ },
    ],
    't/migrate-v21-to-v22.t' => [
        # The answer is typed only once the prompt is up, after a change made
        # during the wait; run_cmd writes all of stdin before the child starts.
        { sub => '', call => qr/\AIPC::Open3 \(\)\z/ },
        { sub => 'run_write_at_tty',
          call => qr/\Aopen3\(my \$to, my \$from, undef,\s+'script', '-c', '"\$CWF_T_SCRIPT" --base-dir="\$CWF_T_BASE" --write > "\$CWF_T_OUT"', '-qe', '\/dev\/null'\)\z/ },
        { sub => 'run_write_at_tty', call => qr/\Asysread\(\$from, \$out, 4096, length \$out\)\z/ },
    ],
    't/phase-baseline.t' => [
        # PhaseBaseline::update prints its report to a handle it is given; an
        # in-memory handle captures it, and no file is involved.
        { sub => 'upd', call => qr/\Aopen my \$fh, '>', \\\$buf\z/ },
    ],
    't/report-preserve.t' => [
        # In-process capture of the module's own STDOUT into a scalar, to prove
        # it prints nothing; there is no child to run_cmd.
        { sub => '', call => qr/\Aopen STDOUT, '>', \\\$out\z/ },
    ],
    't/security-review-changeset.t' => [
        # The signal case kills the helper before reaping it, mid-run; run_cmd
        # reaps its child before returning, so the fork stays.
        { sub => '', call => qr/\Aopen\(STDOUT, '>', '\/dev\/null'\)\z/ },
        { sub => '', call => qr/\Aopen\(STDERR, '>', '\/dev\/null'\)\z/ },
    ],
    't/status-set-one-read.t' => [
        # The read-counting overrides of open and sysopen: they forward their
        # caller's open to the real one, so they open nothing of their own.
        { sub => '', call => qr/\Aopen\(\$h \/\/ \$_\[0\], '<', \@rest\)\z/ },
        { sub => '', call => qr/\Aopen\(\$h \/\/ \$_\[0\], '>', \@rest\)\z/ },
        { sub => '', call => qr/\Aopen\(\$h \/\/ \$_\[0\], '-\|'\)\z/ },
        { sub => '', call => qr/\Aopen\(\$h \/\/ \$_\[0\], '>&', \$1\)\z/ },
        { sub => '', call => qr/\Asysopen\(\$_\[0\], \$_\[1\], \$_\[2\], \$_\[3\]\)\z/ },
        { sub => '', call => qr/\Asysopen\(\$_\[0\], \$_\[1\], \$_\[2\]\)\z/ },
        # The probe: a plain three-argument open the override must see, proving
        # it intercepts at all.
        { sub => '', call => qr/\Aopen my \$fh, '<', \$probe\z/ },
    ],
    't/task-state.t' => [
        # The subject is the internal representation: the digest and the mask
        # must not depend on whether a string carries the UTF-8 flag.
        { sub => '', call => qr/\Autf8::upgrade\(\$flagged\)\z/ },
        { sub => '', call => qr/\Autf8::upgrade\(\$chars\)\z/ },
        { sub => '', call => qr/\Autf8::downgrade\(\$octets\)\z/ },
    ],
    't/v22-rounds.t' => [
        # The mask must see U+0085 and U+0009 as UTF-8 characters, not reach the
        # decode: the upgrade is the subject.
        { sub => '', call => qr/\Autf8::upgrade\(\$body\)\z/ },
        # The lax 'utf8' encoder on purpose: the strict one writes a noncharacter
        # as U+FFFD, and the test needs its octets.
        { sub => 'report_of', call => qr/\AEncode::encode\('utf8',"# Report\\n.*"summary: \$summary\\n```\\n"\)\z/s },
    ],
);

1;
