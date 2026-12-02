const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");

// util.js is a QML library, not a Node module: drop the pragma and evaluate it.
const src = fs.readFileSync(path.join(__dirname, "../package/contents/ui/lib/util.js"), "utf8")
    .replace(/^\.pragma library$/m, "");
const U = new Function(src + "\nreturn { q, parseNotes, parseKv, parseList, parseMap, versionGreater, findCode, mediaLink, pageImage };")();

test("q quotes for sh", () => {
    assert.strictEqual(U.q("a'b $x"), "'a'\\''b $x'");
});

test("parsers tolerate bad input", () => {
    assert.deepStrictEqual(U.parseKv("a=1\nnoise\nb=x=y\n"), { a: "1", b: "x=y" });
    assert.deepStrictEqual(U.parseList("{bad"), []);
    assert.deepStrictEqual(U.parseMap("[1]"), {});
});

test("versionGreater compares numerically", () => {
    assert.ok(U.versionGreater("2.10.0", "2.9.0"));
    assert.ok(!U.versionGreater("2.6", "2.6.0"));
});

test("findCode finds codes, not times", () => {
    assert.strictEqual(U.findCode("Your code is 123 456"), "123456");
    assert.strictEqual(U.findCode("Meeting at 12:30"), "");
});

test("media is only loaded from trusted hosts", () => {
    assert.strictEqual(U.mediaLink("https://evil.example/a.gif"), null);
    assert.strictEqual(U.mediaLink("see https://i.imgur.com/a.png.").src, "https://i.imgur.com/a.png");
    assert.strictEqual(U.pageImage('<meta property="og:image" content="https://evil.example/a.gif">'), "");
});

test("parseNotes groups bullets under headings", () => {
    assert.deepStrictEqual(U.parseNotes("## New\n- a\n- b\n\n## Fixed\n\n_by someone_\n"),
        [{ title: "New", items: ["a", "b"] }]);
});
