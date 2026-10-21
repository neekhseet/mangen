set -u

if [ $# -ne 1 ]; then
    echo "usage: $0 PATH_TO_BINARY" >&2
    exit 2
fi

case "$1" in
/*) BIN=$1 ;;
*) BIN=$(pwd)/$1 ;;
esac

if [ ! -x "$BIN" ]; then
    echo "binary not found: $BIN" >&2
    exit 2
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT INT TERM

PASSED=0
FAILED=0

TREE=$WORK/tree
mkdir -p "$TREE/build" "$TREE/sub/deep" "$TREE/sub/build"
printf '123456789' >"$TREE/check.txt"
: >"$TREE/empty"
printf 'abc' >"$TREE/abc"
printf 'a' >"$TREE/a.c"
printf 'o' >"$TREE/build/out.o"
printf 'hi\n' >"$TREE/sub/hi.txt"
printf 'log' >"$TREE/sub/debug.log"
printf 'x' >"$TREE/sub/deep/x.log"
printf 'inner' >"$TREE/sub/build/inner.txt"
ln -s .. "$TREE/sub/loop"

L_CHECK='check.txt : CBF43926'
L_EMPTY='empty : 00000000'
L_ABC='abc : 352441C2'
L_AC='a.c : E8B7BE43'
L_OUT='build/out.o : 0F0F9344'
L_HI='sub/hi.txt : ED6F7A7A'
L_DEBUG='sub/debug.log : 8F3F68C5'
L_X='sub/deep/x.log : 8CDC1683'
L_INNER='sub/build/inner.txt : 6D310BC9'


pass() {
    PASSED=$((PASSED + 1))
    echo "ok   - $1"
}

fail() {
    FAILED=$((FAILED + 1))
    echo "FAIL - $1"
}

run() {
    dir=$1
    shift
    (cd "$dir" && "$BIN" "$@") >"$WORK/out.raw" 2>"$WORK/err"
    CODE=$?
    sort "$WORK/out.raw" >"$WORK/out"
}

expect() {
    name=$1
    want_code=$2
    want_out=$3
    shift 3

    run "$TREE" "$@"
    if [ -n "$want_out" ]; then
        printf '%s\n' "$want_out" | sort >"$WORK/want"
    else
        : >"$WORK/want"
    fi

    if [ "$CODE" -ne "$want_code" ]; then
        fail "$name (exit code $CODE, want $want_code)"
        sed 's/^/       stderr: /' "$WORK/err"
    elif ! diff -u "$WORK/want" "$WORK/out" >"$WORK/diff"; then
        fail "$name (stdout differs)"
        sed 's/^/       /' "$WORK/diff"
    else
        pass "$name"
    fi
}

lines() {
    printf '%s\n' "$@" | sed '/^$/d'
}

ALL=$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" \
    "$L_HI" "$L_DEBUG" "$L_X" "$L_INNER")

expect "walks the whole tree recursively, skips symlinks" 0 "$ALL"

run "$WORK" tree/sub
printf '%s\n' 'tree/sub/hi.txt : ED6F7A7A' 'tree/sub/debug.log : 8F3F68C5' \
    'tree/sub/deep/x.log : 8CDC1683' 'tree/sub/build/inner.txt : 6D310BC9' | sort >"$WORK/want"
if [ "$CODE" -eq 0 ] && diff -u "$WORK/want" "$WORK/out" >/dev/null; then
    pass "directory argument: paths are relative to it"
else
    fail "directory argument: paths are relative to it"
fi

run "$WORK" tree/sub/
if grep -q '^tree/sub/hi.txt : ' "$WORK/out" && ! grep -q '//' "$WORK/out"; then
    pass "trailing slash in directory argument gives no double slash"
else
    fail "trailing slash in directory argument gives no double slash"
fi

expect "-e NAME excludes a file at any depth" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" "$L_DEBUG" "$L_X" "$L_INNER")" \
    -e hi.txt

expect "-e NAME excludes directories at any depth with their contents" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_HI" "$L_DEBUG" "$L_X")" \
    -e build

expect "-e NAME excludes a top-level directory" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT")" \
    -e sub

expect "-e can be given several times" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_HI")" \
    -e build -e debug.log -e deep

expect "-e matches the whole name, not a substring" 0 "$ALL" -e b

expect "-e with a name that does not exist changes nothing" 0 "$ALL" -e nope

# ---------- -e: шаблоны ----------

expect "'*' matches any sequence: -e '*.log'" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" "$L_HI" "$L_INNER")" \
    -e '*.log'

expect "'*' matches an empty sequence: -e 'empt*y'" 0 \
    "$(lines "$L_CHECK" "$L_ABC" "$L_AC" "$L_OUT" "$L_HI" "$L_DEBUG" "$L_X" "$L_INNER")" \
    -e 'empt*y'

expect "'.' matches any single character: -e 'a.c' hits both abc and a.c" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_OUT" "$L_HI" "$L_DEBUG" "$L_X" "$L_INNER")" \
    -e 'a.c'

expect "'.' matches exactly one character, not zero: -e 'ab.c'" 0 "$ALL" -e 'ab.c'

expect "'*' alone excludes everything" 0 "" -e '*'

expect "'*' in the middle with backtracking: -e '*e*.txt'" 0 \
    "$(lines "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" "$L_HI" "$L_DEBUG" "$L_X")" \
    -e '*e*.txt'

expect "pattern combines '.' and '*': -e '.*.l.g'" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" "$L_HI" "$L_INNER")" \
    -e '.*.l.g'

# ---------- порядок аргументов: ./mangen [DIR_PATH] [OPTIONS] ----------

expect "options after directory argument" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_OUT" "$L_DEBUG" "$L_X" "$L_INNER")" \
    . -e hi.txt

expect "options both before and after directory argument" 0 \
    "$(lines "$L_CHECK" "$L_EMPTY" "$L_ABC" "$L_AC" "$L_HI")" \
    -e build . -e debug.log -e deep

run "$TREE" . -v
if [ "$CODE" -eq 0 ] && [ "$(wc -l <"$WORK/out")" -eq 1 ]; then
    pass "-v after directory argument"
else
    fail "-v after directory argument"
fi

run "$TREE" . -e
if [ "$CODE" -eq 2 ]; then
    pass "-e without argument after directory: exit 2"
else
    fail "-e without argument after directory: exit 2"
fi

run "$TREE" sub -e x build
if [ "$CODE" -eq 2 ]; then
    pass "two directories separated by an option: exit 2"
else
    fail "two directories separated by an option: exit 2"
fi

mkdir "$WORK/-e"
printf 'z' >"$WORK/-e/z"
run "$WORK" -- -e
if [ "$CODE" -eq 0 ] && grep -q '^-e/z : ' "$WORK/out"; then
    pass "'--' ends options: directory named -e"
else
    fail "'--' ends options: directory named -e"
fi

run "$TREE" -v
if [ "$CODE" -eq 0 ] && [ "$(wc -l <"$WORK/out")" -eq 1 ] &&
    grep -q '[^[:space:]]' "$WORK/out" && [ ! -s "$WORK/err" ]; then
    pass "-v prints a single non-empty version line"
else
    fail "-v prints a single non-empty version line"
fi

run "$TREE" -h
if [ "$CODE" -eq 0 ] && grep -q 'usage:' "$WORK/out" && grep -q -- '-e' "$WORK/out"; then
    pass "-h prints usage with -e"
else
    fail "-h prints usage with -e"
fi

run "$TREE" -x
if [ "$CODE" -eq 2 ] && [ ! -s "$WORK/out" ] && grep -q 'usage:' "$WORK/err"; then
    pass "unknown option: exit 2, usage on stderr"
else
    fail "unknown option: exit 2, usage on stderr"
fi

run "$TREE" -e
if [ "$CODE" -eq 2 ]; then
    pass "-e without argument: exit 2"
else
    fail "-e without argument: exit 2"
fi

run "$TREE" sub build
if [ "$CODE" -eq 2 ]; then
    pass "two directories: exit 2"
else
    fail "two directories: exit 2"
fi

run "$TREE" does-not-exist
if [ "$CODE" -eq 1 ] && [ -s "$WORK/err" ] && [ ! -s "$WORK/out" ]; then
    pass "missing directory: exit 1, error on stderr"
else
    fail "missing directory: exit 1, error on stderr"
fi

if [ "$(id -u)" -ne 0 ]; then
    chmod 000 "$TREE/sub/hi.txt"
    run "$TREE"
    chmod 644 "$TREE/sub/hi.txt"
    if [ "$CODE" -eq 1 ] && grep -q 'sub/hi.txt' "$WORK/err" && grep -q "$L_CHECK" "$WORK/out"; then
        pass "unreadable file: reported, others still processed, exit 1"
    else
        fail "unreadable file: reported, others still processed, exit 1"
    fi
else
    echo "skip - unreadable file (running as root)"
fi

echo
echo "passed: $PASSED, failed: $FAILED"
[ "$FAILED" -eq 0 ]
