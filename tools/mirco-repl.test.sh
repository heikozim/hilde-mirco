#!/bin/sh
# The checks of tools/mirco-repl from the outside, a session in a new
# directory of mktemp: the command lines it refuses, a binding kept and
# shown, a change of a kept variable, an input the compiler refuses (exit 1,
# its message, not kept), a failing run (exit 1, not kept), an import kept,
# state saved by Mirco.Cell in one input and loaded in the next, reset, and
# the loop of the terminal with a line joined at its backslash, and batch.  HILDE and
# HILDE_COMPILER as for the tool.  POSIX sh; exit 0 when every check holds.
#
#     HILDE=/path/to/hilde sh tools/mirco-repl.test.sh
set -u
root=$(cd "$(dirname "$0")/.." && pwd) || exit 9
tool="$root/tools/mirco-repl"
d=$(mktemp -d) || exit 9
trap 'rm -rf "$d"' EXIT
s="$d/session"
checks=0
failed=0
check() {
	checks=$((checks + 1))
	if [ "$1" = 0 ]; then
		echo "ok   $2"
	else
		echo "FAIL $2"
		failed=$((failed + 1))
	fi
}
# One input to the session; its answer in $d/out, its exit in $rc.
ask() {
	printf '%s\n' "$1" | sh "$tool" eval "$s" > "$d/out" 2> "$d/err"
	rc=$?
}

sh "$tool" > /dev/null 2>&1
check "$([ $? = 9 ] && echo 0 || echo 1)" "no arguments: exit 9"
sh "$tool" eval > /dev/null 2>&1
check "$([ $? = 9 ] && echo 0 || echo 1)" "eval without a session: exit 9"

ask 'let x: Float64 := 2.5;'
check "$([ "$rc" = 0 ] && [ ! -s "$d/out" ] && echo 0 || echo 1)" "a binding: exit 0, nothing printed"
ask '= x * 4.0'
check "$([ "$rc" = 0 ] && [ "$(cat "$d/out")" = "10.000000" ] && echo 0 || echo 1)" "the binding kept: x * 4.0 is 10"
ask 'var n: Int64 := 6;'
ask 'n := n * 7;'
ask '= n'
check "$([ "$rc" = 0 ] && [ "$(cat "$d/out")" = "42" ] && echo 0 || echo 1)" "a change of a kept variable kept: 42"

ask 'let y: Float64 := missing;'
check "$([ "$rc" = 1 ] && grep -q 'H6039' "$d/out" && echo 0 || echo 1)" "a name the compiler does not know: exit 1 and its message"
check "$(grep -q 'missing' "$s/lines.txt" && echo 1 || echo 0)" "the refused input is not kept"
ask '= n + 1'
check "$([ "$rc" = 0 ] && [ "$(cat "$d/out")" = "43" ] && echo 0 || echo 1)" "the session goes on after a refusal: 43"

ask 'abort("stop");'
check "$([ "$rc" = 1 ] && grep -q '^exit ' "$d/out" && echo 0 || echo 1)" "a run that stops: exit 1 and its status"
check "$(grep -q 'abort' "$s/lines.txt" && echo 1 || echo 0)" "the failing input is not kept"

ask 'printLn("hallo");'
ask '= 1'
check "$([ "$rc" = 0 ] && [ "$(cat "$d/out")" = "1" ] && echo 0 || echo 1)" "a kept print runs again but is not shown"

ask 'import Mirco.Cell (saveText, readState);'
check "$([ "$rc" = 0 ] && grep -q 'Mirco.Cell' "$s/imports.txt" && echo 0 || echo 1)" "an import is kept"
ask 'let saved: Bool := saveText("note", "aus der Sitzung");'
check "$([ "$rc" = 0 ] && [ -f "$s/state/note.txt" ] && echo 0 || echo 1)" "Mirco.Cell saves into state/ of the session"

sh "$tool" reset "$s" > /dev/null 2>&1
ask '= x'
check "$([ "$rc" = 1 ] && [ ! -e "$s/state/note.txt" ] && echo 0 || echo 1)" "reset forgets the bindings and the state"

printf 'let a: Int64 := \\\n20 + 1;\n= a * 2\n' | sh "$tool" "$s" > "$d/loop" 2>&1
check "$(grep -q '42' "$d/loop" && echo 0 || echo 1)" "the loop joins a line at its backslash and answers"

# batch: three inputs in one programme, the answer of each after the line
# of its number, the inputs kept for eval; a batch with a refused input
# exits 1 and keeps nothing.
sh "$tool" reset "$s" > /dev/null 2>&1
printf 'let b: Float64 := 1.5;\n--- mirco-repl next ---\n= b * 2.0\n--- mirco-repl next ---\n= b + 1.0\n' | sh "$tool" batch "$s" > "$d/batch" 2>&1
brc=$?
check "$([ "$brc" = 0 ] && [ "$(tr '\n' '|' < "$d/batch")" = "--- mirco-repl answer 1 ---|--- mirco-repl answer 2 ---|3.000000|--- mirco-repl answer 3 ---|2.500000|" ] && echo 0 || echo 1)" "batch: the answer of each input after the line of its number"
ask '= b * 4.0'
check "$([ "$rc" = 0 ] && [ "$(cat "$d/out")" = "6.000000" ] && echo 0 || echo 1)" "batch keeps its inputs for eval"
printf 'let c: Float64 := 2.0;\n--- mirco-repl next ---\n= c * missing\n' | sh "$tool" batch "$s" > "$d/batch" 2>&1
brc=$?
check "$([ "$brc" = 1 ] && ! grep -q 'let c' "$s/lines.txt" && echo 0 || echo 1)" "a batch with a refused input: exit 1, nothing kept"

echo "checks: $((checks - failed)) of $checks"
[ "$failed" = 0 ]
