.pragma library
// Small helpers shared by the widget and its settings pages.

// Quote a value for /bin/sh.
function q(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'";
}

// file:// URL (as given by Qt.resolvedUrl) -> local path.
function localPath(url) {
    return decodeURIComponent(String(url).replace(/^file:\/\//, ""));
}

function parseJson(s, fallback) {
    try {
        const v = JSON.parse(s);
        return v === null || v === undefined ? fallback : v;
    } catch (e) {
        return fallback;
    }
}

function parseList(s) {
    const a = parseJson(s || "[]", []);
    return Array.isArray(a) ? a : [];
}

function parseMap(s) {
    const o = parseJson(s || "{}", {});
    return o && typeof o === "object" && !Array.isArray(o) ? o : {};
}

// "key=value" lines -> object.
function parseKv(out) {
    const o = {};
    String(out || "").split("\n").forEach(l => {
        const i = l.indexOf("=");
        if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim();
    });
    return o;
}

function versionGreater(a, b) {
    const x = String(a).split(".").map(n => parseInt(n) || 0);
    const y = String(b).split(".").map(n => parseInt(n) || 0);
    for (let i = 0; i < Math.max(x.length, y.length); i++) {
        if ((x[i] || 0) !== (y[i] || 0))
            return (x[i] || 0) > (y[i] || 0);
    }
    return false;
}

// D-Bus values arrive as typed wrappers ({value: ...}) for strings and numbers.
// D-Bus replies hold Qt sequences: list-like, but Array.isArray() is false.
function isList(x) {
    return x !== null && typeof x === "object" && typeof x.length === "number" && x.value === undefined;
}

function unwrap(x) {
    if (x !== null && typeof x === "object" && x.value !== undefined && !Array.isArray(x))
        return x.value;
    return x;
}

function str(x) {
    const v = unwrap(x);
    return v === undefined || v === null ? "" : String(v);
}
