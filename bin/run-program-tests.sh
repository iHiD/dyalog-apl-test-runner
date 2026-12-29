#!/usr/bin/env sh

# Synopsis:
# Test bin/run-program.sh by running the program in program-tests/maze with a
# stand-in for the caller on the other end of the two named pipes.

# Output:
# One line per test, and the differences for each test that fails.

# Example:
# ./bin/run-program-tests.sh

exit_code=0

# Runs the program, answers each call with the next argument (or "ok" once
# they run out), and compares the calls, the output and the exit code.
check() {
    name="$1"
    program_dir=$(realpath "program-tests/${PROGRAM:-maze}")
    expected_calls=$(printf '%b' "$2")
    expected_output="$3"
    expected_exit_code="$4"
    shift 4
    work_dir=$(mktemp -d)
    mkfifo "${work_dir}/calls" "${work_dir}/replies"

    INTEROP_CALLS="${work_dir}/calls" INTEROP_REPLIES="${work_dir}/replies" \
        bin/run-program.sh "${program_dir}" > "${work_dir}/output" 2>&1 &
    pid=$!

    exec 3< "${work_dir}/calls" 4> "${work_dir}/replies"
    while IFS= read -r line <&3; do
        echo "${line}" >> "${work_dir}/received"
        case "${line}" in @*) continue ;; esac
        printf '%b\n' "${1:-ok}" >&4
        [ $# -gt 0 ] && shift
    done
    exec 3<&- 4>&-

    wait "${pid}"
    actual_exit_code=$?
    calls=$(cat "${work_dir}/received")
    output=$(cat "${work_dir}/output")

    if [ "${calls}" = "${expected_calls}" ] && [ "${output}" = "${expected_output}" ] && [ "${actual_exit_code}" = "${expected_exit_code}" ]; then
        echo "${name}: passed"
    else
        echo "${name}: failed"
        echo "calls: expected '${expected_calls}', got '${calls}'"
        echo "output: expected '${expected_output}', got '${output}'"
        echo "exit code: expected ${expected_exit_code}, got ${actual_exit_code}"
        exit_code=1
    fi
}

check "calls carry their lines and replies reach the program" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t5\nmove\t5\n@line_started\t6\ncan_move\t6\n@line_started\t7\nturn_left\t7\n@line_started\t11\n@stdout_written\t11\tfinished\\n\n@line_started\t12' "finished" 3 \
    'ok' 'ok' 'ok\ttrue' 'ok'

check "a false reply takes the other branch" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t5\nmove\t5\n@line_started\t6\ncan_move\t6\n@line_started\t9\nturn_right\t9\n@line_started\t11\n@stdout_written\t11\tfinished\\n\n@line_started\t12' "finished" 3 \
    'ok' 'ok' 'ok\tfalse' 'ok'

check "an error reply stops the program with exit code 1" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t5\nmove\t5' "" 1 \
    'ok' 'error\tYou walked into a wall'

check "a done reply stops the program with exit code 0" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t5\nmove\t5' "" 0 \
    'ok' 'done'

# The lines program has a loop, a value set from a function's result and a dfn
PROGRAM=lines check "each line is sent before it runs, with the values it sets" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t19\n@line_started\t6\n@variable_changed\t6\tn\t2\n@variable_changed\t6\tr\t0\n@line_started\t7\n@variable_changed\t7\ti\t1\n@line_started\t8\nmove\t8\n@line_started\t9\n@variable_changed\t9\tr\t1\n@line_started\t7\n@variable_changed\t7\ti\t2\n@line_started\t8\nmove\t8\n@line_started\t9\n@variable_changed\t9\tr\t2\n@line_started\t7\n@variable_changed\t19\tsteps\t2\n@line_started\t20\n@variable_changed\t20\ttotal\t2\n@line_started\t21\n@variable_changed\t21\tname\t'"'"'it'"''"'s'"'"'\n@line_started\t22\ncan_move\t22\nmove\t22\nmove\t22\n@line_started\t23\n@line_started\t14\n@variable_changed\t14\t⍵\t2\n@variable_changed\t14\ta\t4\n@line_started\t15\n@variable_changed\t23\tsteps\t5\n@line_started\t24\n@stdout_written\t24\tdone 5\\n' "done 5" 0 \
    'ok' 'ok' 'ok' 'ok\ttrue' 'ok' 'ok'

# The output program prints from a function, around a world call and a matrix
PROGRAM=output check "each print is sent with the line that printed it" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t10\n@stdout_written\t10\tstart\\n\n@line_started\t11\n@line_started\t5\n@variable_changed\t5\tn\t'"'"'bob'"'"'\n@stdout_written\t5\thi bob\\n\n@line_started\t6\n@variable_changed\t6\tr\t'"'"'bob'"'"'\n@variable_changed\t11\tx\t'"'"'bob'"'"'\n@line_started\t12\n@stdout_written\t12\ta\\n\nmove\t12\n@stdout_written\t12\tb\\n\n@line_started\t13\n@stdout_written\t13\t1 2\\n3 4\\n\n@line_started\t14\n@stdout_written\t14\ttab\\tend\\n' \
    "$(printf 'start\nhi bob\na\nb\n1 2\n3 4\ntab\tend')" 0

# The errors program divides by zero in a function that Main calls
PROGRAM=errors check "an error is sent with its line, type, column and functions" \
    '@launched\ttests.results_per_test\tprograms.stdout\tprograms.executed_lines\tprograms.stdout_per_line\tprograms.structured_errors\nprogram_started\t0\n@line_started\t10\nmove\t10\n@line_started\t11\n@line_started\t5\n@variable_changed\t5\tx\t4\nmove\t5\n@line_started\t6\n@error_raised\truntime\t6\tDOMAIN ERROR\tDivide by zero\tfile\tMain.apln\tstart_column\t10\traw\tDOMAIN ERROR\\nHalf[2] r←x÷0\\n           ∧\n@error_frame_added\t6\tMain.apln\tHalf\n@error_frame_added\t11\tMain.apln\tMain' \
    "$(printf 'Main.apln:6: DOMAIN ERROR: Divide by zero\nHalf[2] r←x÷0\n           ∧')" 1

exit ${exit_code}
