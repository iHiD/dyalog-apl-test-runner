#!/usr/bin/env sh

# Synopsis:
# Run a student's program once.
# The caller sets INTEROP_CALLS and INTEROP_REPLIES to the paths of two named
# pipes, and the program's library uses them.

# Arguments:
# $1: path to the directory that holds main.apls

# Output:
# The program's own output, error output and exit code.

# Example:
# ./bin/run-program.sh path/to/program/directory/

if [ -z "$1" ]; then
    >&2 echo "usage: ./bin/run-program.sh path/to/program/directory/"
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    printf '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\n' >&9
fi

cd "$1" || exit 1

# The world's Interop.Run fixes this file's namespace and calls its Started before Main.Main.
# Lines.apln sends each line of Main.apln as it runs, with the values it sets.
# Stdout.apln sends what the program prints, with the line that printed it.
# Errors.apln sends each error with its line, its type and the functions it happened in.
export INTEROP_SCRIPTS="/opt/test-runner/program/Lines.apln /opt/test-runner/program/Stdout.apln /opt/test-runner/program/Errors.apln"

# Stdout.apln reads what the program prints back from this file.
DYALOG_STDOUT=$(mktemp)
export DYALOG_STDOUT

# ⎕FIX writes the functions it can't fix to stderr, and Errors.apln reads them back from this file.
DYALOG_STDERR=$(mktemp)
export DYALOG_STDERR

# A dfn that Lines.apln stops at waits in the session for its next line of input.
# After main.apls, the session reads this line again and again: it resumes the
# stopped function, or ends the session once nothing is waiting.
resume="→⎕LC⊣⍎(1+0=≢⎕LC)⊃'0' '⎕OFF'"

# Dyalog ends each line it writes to a redirected stdout with a carriage return
{ cat main.apls; yes "${resume}" || true; } | dyalog -script /dev/stdin > "${DYALOG_STDOUT}" 2> "${DYALOG_STDERR}"
status=$?
tr '\r' '\n' < "${DYALOG_STDOUT}"
tr '\r' '\n' < "${DYALOG_STDERR}" >&2
rm "${DYALOG_STDOUT}" "${DYALOG_STDERR}"
exit ${status}
