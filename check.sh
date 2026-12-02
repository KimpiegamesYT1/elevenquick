#!/bin/sh
# Static checks and tests, the same ones CI runs. Tools that aren't installed
# are skipped locally; in CI (CI=true) a missing tool is a failure.
cd "$(dirname "$0")" || exit 1
fail=0

have() {
    command -v "$1" >/dev/null 2>&1 && return 0
    echo "skip: $1 not installed"
    [ -z "$CI" ] || fail=1
    return 1
}
run() { echo "== $*"; "$@" || fail=1; }

have shellcheck && run shellcheck -S warning ./*.sh package/contents/code/*.sh

have python3 && run python3 -c '
import ast, glob, json, sys
for f in glob.glob("package/contents/code/*.py"):
    ast.parse(open(f, "rb").read(), f)
for f in ("package/metadata.json", "releases/latest.json"):
    json.load(open(f))
'

have xmllint && run xmllint --noout package/contents/config/main.xml docs/art/*.svg

# QML syntax only: the Plasma modules aren't available on the CI runner.
QMLFORMAT=$(command -v qmlformat || echo /usr/lib/qt6/bin/qmlformat)
if have "$QMLFORMAT"; then
    echo "== QML syntax"
    # shellcheck disable=SC2044  # no spaces in these file names
    for f in $(find package -name '*.qml'); do
        "$QMLFORMAT" "$f" >/dev/null 2>&1 || { echo "syntax error: $f"; "$QMLFORMAT" "$f" >/dev/null; fail=1; }
    done
fi

have node && run node --test tests/*.test.js

# Installed widgets reject an update whose checksum doesn't match latest.json.
echo "== release checksum"
echo "$(sed -n 's/.*"sha256": *"\([^"]*\)".*/\1/p' releases/latest.json)  releases/elevenquick.plasmoid" |
    sha256sum -c - || fail=1

[ $fail -eq 0 ] && echo "All checks passed." || echo "Checks FAILED."
exit $fail
