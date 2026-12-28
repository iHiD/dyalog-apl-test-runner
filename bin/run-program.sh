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
    printf '@launched\ttests.results_per_test\tprograms.stdout\tprograms.structured_errors\n' >&9
fi

cd "$1" || exit 1

# The world's Interop.Run fixes this file's namespace and calls its Fixed and Failed.
# Errors.apln sends each error with its line, its type and the functions it happened in.
export INTEROP_SCRIPTS="/opt/test-runner/program/Errors.apln"

# ⎕FIX writes the functions it can't fix to stderr, and Errors.apln reads them back from this file.
DYALOG_STDERR=$(mktemp)
export DYALOG_STDERR

# Dyalog ends each line it writes to a redirected stdout with a carriage return
set -o pipefail
dyalog -script main.apls 2> "${DYALOG_STDERR}" | tr '\r' '\n'
status=$?
tr '\r' '\n' < "${DYALOG_STDERR}" >&2
rm "${DYALOG_STDERR}"
exit ${status}
