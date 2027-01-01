#!/bin/bash
# Copyright (C) 2026 Eugenio BAYE
#
# A program with std and threads sometimes stops with a segmentation fault on the board.
# This script runs it many times, counts the failures, and shows where the first one is.
# Usage: threads.sh directory_of_rva23-rust-bootstrap output_directory

set -eu
root=$(realpath "$1")
mkdir -p "$2"
cd "$2"
RUNS=100
GDB_SECONDS=300
source_name=rust-src-1.100.0
source_sum=107afa7819b500c573b21a160b08f1a20bc2dfd99550717e1ffbbdb09da7ec6e

echo "== Build rust2"
"$root/rust0" "$root/rust1.rs" rust1.txt
"$root/asm" rust1 "$root/riscv.txt" "$root/elf.txt" rust1.txt
./rust1 "$root/join.rs" join
# The list of the files is in the documentation
IFS=, read -ra files < <(grep -oE '\{memory,[^}]*\}' "$root/docs/rust2.md" | tr -d '{}')
files=("${files[@]/#/$root/rust2/}")
./join rust2.rs "${files[@]/%/.rs}"
./rust1 rust2.rs rust2

echo "== Build the program"
curl -sSfO "https://static.rust-lang.org/dist/$source_name.tar.xz"
echo "$source_sum  $source_name.tar.xz" | sha256sum -c
tar xf "$source_name.tar.xz"
library=$PWD/$source_name/rust-src/lib/rustlib/src/rust/library
cat > threads.rs << 'END'
use std::sync::{Mutex, atomic::{AtomicU64, Ordering::Relaxed}};

// threads COUNT ADDITIONS: each thread adds the numbers below ADDITIONS
fn main() {
    let arguments: Vec<u64> = std::env::args().skip(1).map(|text| text.parse().unwrap()).collect();
    let (threads, additions) = (arguments[0], arguments[1]);
    let (count, sum) = (AtomicU64::new(0), Mutex::new(0u64));
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| {
                for number in 0..additions {
                    count.fetch_add(1, Relaxed);
                    *sum.lock().unwrap() += number;
                }
            });
        }
    });
    println!("{} {}", count.into_inner(), sum.into_inner().unwrap());
}
END
{
    grep '^option ' "$root/docs/rust2.md"
    sed "s#LIBRARY#$library#; s#REPOSITORY#$root#; s#PROGRAM#threads.rs#" "$root/runtime/std.txt"
} > threads.txt
./rust2 build threads.txt threads

ulimit -c 0
run_many() { # run_many threads additions
    local threads=$1 additions=$2 crashes=0 wrong=0 result code
    local expected="$((threads * additions)) $((threads * (additions * (additions - 1) / 2)))"
    for ((i = 0; i < RUNS; i++)); do
        code=0
        result=$(timeout 20 ./threads "$threads" "$additions" 2>> errors.txt) || code=$?
        if [ $code != 0 ]; then
            crashes=$((crashes + 1))
            echo "$threads $additions: exit code $code" >> errors.txt
        elif [ "$result" != "$expected" ]; then
            wrong=$((wrong + 1))
            echo "$threads $additions: $result" >> errors.txt
        fi
    done
    echo "$threads threads, $additions additions: $crashes failures and $wrong wrong results in $RUNS runs"
}

echo "== Run it many times"
run_many 1 100000
run_many 2 100000
run_many 8 100000
# Almost only the start and the end of the threads
run_many 8 1
run_many 64 1
touch errors.txt
sort errors.txt | uniq -c | sort -rn | head -20

echo "== The first crash in gdb"
runs=0
end=$((SECONDS + GDB_SECONDS))
while [ $SECONDS -lt $end ]; do
    runs=$((runs + 1))
    timeout 60 gdb -q -batch -ex 'set disable-randomization off' -ex run \
        -ex 'info threads' -ex 'info registers' -ex 'p $_siginfo._sifields._sigfault' \
        -ex 'x/24i $pc-48' -ex 'x/32gx $sp' -ex 'info proc mappings' \
        --args ./threads 8 100000 > gdb.txt 2>&1 < /dev/null || true
    if grep -q 'received signal' gdb.txt; then
        cat gdb.txt
        echo "crash after $runs runs in gdb"
        exit 0
    fi
done
tail -5 gdb.txt
echo "no crash in $runs runs in gdb"
