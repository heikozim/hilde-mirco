#!/bin/sh
#
# Part of Hilde, under the Apache License v2.0 with LLVM Exceptions.
# See LICENSE file for details.
#
# SPDX-FileCopyrightText: 2026 Heiko Zimmermann
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
#
# A programme of the default backend of Mirco.SchluckiStore is pure C: it
# links neither libduckdb nor a C++ library.  examples/scripts/StoreDefault.hiq
# is built and run, and the libraries its binary needs are read; with
# --duckdb the control examples/scripts/StoreDuckDb.hiq, which imports the
# opt-in module, must need libduckdb, so the check can fail.
#
#     HILDE=/path/to/hilde sh scripts/check-pure-c.sh [--duckdb]
#
# Exit 0 held, 1 not held, 9 not run.
set -u
H=${HILDE:-}
[ -n "$H" ] && [ -x "$H/hilde" ] || { echo "ABORT: HILDE does not name a built Hilde -- nothing ran"; exit 9; }
command -v objdump > /dev/null 2>&1 || { echo "ABORT: objdump not on PATH -- nothing ran"; exit 9; }
control=0
[ "${1:-}" = --duckdb ] && control=1
out=.hilde-cache/run
pat='libduckdb|libstdc\+\+|libc\+\+'

# The libraries a binary needs, one a line.
needed() {
	objdump -p "$1" 2> /dev/null | sed -n 's/^ *NEEDED *//p'
}

run=$(HILDE=$H sh tools/mirco-run examples/scripts/StoreDefault.hiq 2>&1)
rc=$?
echo "default: exit=$rc said: $run"
[ "$rc" = 0 ] && [ "$run" = "store sqlite" ] || { echo "FAIL: the default store did not run as SQLite"; exit 1; }
libs=$(needed "$out/Example-StoreDefault")
[ -n "$libs" ] || { echo "FAIL: objdump names no library of $out/Example-StoreDefault"; exit 1; }
n=$(echo "$libs" | wc -l | tr -d ' ')
bad=$(echo "$libs" | grep -E -c "$pat")
echo "default: needs $n libraries: $(echo "$libs" | tr '\n' ' ')"
[ "$bad" = 0 ] || { echo "FAIL: the default build needs $bad of libduckdb or a C++ library"; exit 1; }
if [ "$control" = 1 ]; then
	run=$(HILDE=$H sh tools/mirco-run examples/scripts/StoreDuckDb.hiq 2>&1)
	echo "control: exit=$? said: $run"
	hit=$(needed "$out/Example-StoreDuckDb" | grep -c libduckdb)
	[ "$hit" -ge 1 ] || { echo "FAIL: the control with DuckDB needs no libduckdb, so the check sees nothing"; exit 1; }
	echo "control: needs libduckdb"
fi
echo "pure-c held: the default build needs $n libraries, none of them libduckdb or C++; control=$control"
