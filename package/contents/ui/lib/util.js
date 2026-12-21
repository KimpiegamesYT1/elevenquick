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

// Hosts a notification may load pictures from without a click. Anyone who can
// message you could otherwise make the widget contact a server of their choice.
const MEDIA_HOSTS = /^(cdn\.discordapp\.com|media\.discordapp\.net|images-ext-\d+\.discordapp\.net|media\d*\.tenor\.com|c\.tenor\.com|media\d*\.giphy\.com|i\.giphy\.com|static\.klipy\.com|i\.imgur\.com)$/;

function urlHost(url) {
    const m = /^https:\/\/([^\/?#:@]+)(?=[\/?#]|$)/i.exec(url);
    return m ? m[1].toLowerCase() : "";
}

// First previewable picture link in a notification body, or null.
// {link: as written, src: picture address, page: true when src still has to be
// looked up on the page, animated}
function mediaLink(body) {
    const text = String(body || "").replace(/<a\s[^>]*href="([^"]*)"[^>]*>.*?<\/a>/gi, " $1 ")
                                   .replace(/<[^>]*>/g, " ").replace(/&amp;/g, "&");
    const links = text.match(/https:\/\/[^\s<>"']+/gi) || [];
    for (let i = 0; i < links.length; i++) {
        const link = links[i].replace(/[.,;:!?)\]|]+$/, "");
        const host = urlHost(link);
        const path = link.slice(8 + host.length).split(/[?#]/)[0];
        let src = "", page = false, m;
        if (MEDIA_HOSTS.test(host) && /\.(gif|gifv|png|jpe?g|webp)$/i.test(path))
            src = link.replace(/\.gifv(?=$|\?)/i, ".gif");
        else if (/^(www\.)?giphy\.com$/.test(host) && (m = /^\/gifs\/(?:[^\/]*-)?([A-Za-z0-9]+)\/?$/.exec(path)))
            src = "https://i.giphy.com/" + m[1] + ".gif";
        else if (/^(www\.)?tenor\.com$/.test(host) && /^\/([a-z-]+\/)?view\/|\.gif$/i.test(path)) {
            src = link;
            page = true;
        }
        if (src)
            return { link: link, src: src, page: page,
                     animated: page || /\.(gif|webp)($|[?#])/i.test(src) };
    }
    return null;
}

// The picture a GIF page announces for link previews ("" if none we trust).
function pageImage(html) {
    const tag = /<meta[^>]+property="og:image"[^>]*>/i.exec(String(html || ""));
    const m = tag && /content="([^"]+)"/i.exec(tag[0]);
    const url = m ? m[1].replace(/&amp;/g, "&") : "";
    return MEDIA_HOSTS.test(urlHost(url)) ? url : "";
}

// The one-time code (login, verification, PIN) in a notification, without
// spaces or dashes, or "". It takes a keyword (Dutch or English) plus 4-8
// digits that aren't a time, date or amount; with several, the nearest wins.
function findCode(text) {
    const s = String(text || "").replace(/<[^>]*>/g, " ").replace(/&nbsp;/g, " ")
                                .replace(/https?:\/\/\S+/gi, " ").replace(/\d+([.,:\/]\d+)+/g, " ")
                                // Other kinds of "code": postcode, discount code, ...
                                .replace(/\b(post(al)?|zip|uni|bar|kortings?|actie|promo|discount|coupon)[- ]?codes?\b/gi, " ");
    const words = /code|verifi|verify|one[- ]?time|eenmalig|authenti|\botp\b|\bpin\b|\b[2m]fa\b/gi;
    const keys = [];
    let m;
    while ((m = words.exec(s)))
        keys.push([m.index, words.lastIndex]);
    const digits = /\b(\d{3}[ -]\d{3}|\d{4,8})\b/g;
    let best = "", bestDist = Infinity;
    while (keys.length && (m = digits.exec(s))) {
        // "your code is 123456" is the usual order: before the word counts less.
        keys.forEach(k => {
            const d = m.index >= k[1] ? m.index - k[1] : (k[0] - digits.lastIndex) * 2 + 1;
            // Further away, 2026 is a year rather than a code.
            if (/^(19|20)\d\d$/.test(m[1]) && !(m.index >= k[1] && d <= 5))
                return;
            if (d < bestDist) {
                bestDist = d;
                best = m[1].replace(/[ -]/, "");
            }
        });
    }
    return best;
}

// Release notes ("## New" headings with "- " bullets) -> [{title, items}].
function parseNotes(md) {
    const out = [];
    String(md || "").split("\n").forEach(line => {
        let m;
        if ((m = /^##\s+(.+?)\s*$/.exec(line)))
            out.push({ title: m[1], items: [] });
        else if (out.length && (m = /^[-*]\s+(.+?)\s*$/.exec(line)))
            out[out.length - 1].items.push(m[1]);
    });
    return out.filter(s => s.items.length > 0);
}
