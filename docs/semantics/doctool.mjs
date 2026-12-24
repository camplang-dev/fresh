// Run "node doctool.mjs check" or "node doctool.mjs update" from the semantics directory.
import { readFileSync, readdirSync, writeFileSync, renameSync, unlinkSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('.', import.meta.url));
const parts = [
    null,
    'Part I — Program structure and configuration',
    'Part II — Types, values and expressions',
    'Part III — Functions and type declarations',
    'Part IV — Generic and callable behavior',
    'Part V — Program boundaries and special facilities',
    'Part VI — Editorial policies',
];
const command = process.argv[2];
const anchors = new Map();
const errors = [];
const changes = [];
const startRefs = '<!-- references -->';
const endRefs = '<!-- /references -->';
const filename = /^([1-6])-(\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)\.md$/;
const anchor = /^<a id="([a-z0-9]+(?:-[a-z0-9]+)*)"><\/a>$/;

function error(doc, i, message) {
    errors.push(doc.name + ':' + (i + 1) + ': ' + message);
}

function read(name, exists = true) {
    const path = join(root, name);
    const raw = exists ? new TextDecoder('utf-8', {fatal: true, ignoreBOM: true})
        .decode(readFileSync(path)) : '';
    const bom = raw.startsWith('\uFEFF') ? '\uFEFF' : '';
    const eol = raw.includes('\r\n') ? '\r\n' : '\n';
    const lines = raw.slice(bom.length).split(/\r?\n/);
    return { name, path, raw, bom, eol, lines, exists };
}

// Preserve character offsets while hiding code spans from the link scanner.
function maskCode(line) {
    return line.replace(/(?<!`)(`+)(?!`).*?(?<!`)\1(?!`)/g, span => ' '.repeat(span.length));
}

function scan(doc) {
    const { lines } = doc;
    const headings = [];
    const ignored = new Set();
    const definitions = new Map();
    let fence, refs, contents, pending = [];
    let sub = 0, child = 0;
    for (const [i, line] of lines.entries()) {
        if (fence) {
            ignored.add(i);
            if (fence.end.test(line)) fence = null;
            continue;
        }
        const open = /^ {0,3}(`{3,}|~{3,})/.exec(line);
        if (open && !refs) {
            ignored.add(i);
            fence = { i, end: new RegExp('^ {0,3}' + open[1][0] + '{' + open[1].length + ',}\\s*$') };
            continue;
        }
        if (line === startRefs) {
            if (refs) error(doc, i, 'Repeated reference block');
            refs = { start: i };
            ignored.add(i);
            continue;
        }
        if (line === endRefs) {
            if (!refs || refs.end != null) error(doc, i, 'Unexpected reference block end');
            else refs.end = i;
            ignored.add(i);
            continue;
        }
        const def = /^\s{0,3}\[([^\]]+)\]:\s*(.*)$/.exec(line);
        if (def) {
            const key = def[1].toLowerCase();
            if (definitions.has(key)) error(doc, i, 'Duplicate definition [' + key + '] first seen on line ' + (definitions.get(key) + 1));
            definitions.set(key, i);
            if (!refs || refs.end != null) error(doc, i, 'Move reference definitions into the final reference block');
        }
        if (refs) {
            ignored.add(i);
            if (line.trim() && (!def || refs.end != null)) error(doc, i, 'Unexpected text in or after reference block');
            continue;
        }
        if (!line.trim()) continue;
        if (line === '## Contents') {
            if (contents) error(doc, i, 'Duplicate Contents heading');
            let end = i + 1;
            while (end < lines.length && (!lines[end].trim() || /^\s*[-*+] \[.+\]\(#[^)]+\)\s*$/.test(lines[end]))) {
                ignored.add(end++);
            }
            if (/^\s*[-*+] /.test(lines[end] ?? ''))
                error(doc, end, 'Expected a fragment link in the Contents list');
            contents = { start: i, end };
            continue;
        }
        const tag = anchor.exec(line);
        if (tag) {
            pending.push({ id: tag[1], i });
            ignored.add(i);
            continue;
        }
        if (/^\s*<a\b/i.test(line)) error(doc, i, 'Malformed anchor, expected <a id="topic-name"></a>');
        const h = /^(#{1,6})\s+(.+)$/.exec(line);
        if (!h) {
            if (pending.length) error(doc, pending[0].i, 'Expected a heading after the anchor');
            pending = [];
            continue;
        }
        const depth = h[1].length;
        const title = h[2].replace(/^\d+(?:\.\d+)*\.?\s+/, '').trim();
        if (depth <= 3 && !pending.length) error(doc, i, 'Missing anchor for ' + title);
        if (depth === 1 && headings.length) error(doc, i, 'Only one section title is allowed');
        if (depth === 2) { sub++; child = 0; }
        if (depth === 3 && !sub) error(doc, i, 'Missing parent subsection');
        if (depth === 3) child++;
        const number = [null, doc.section + '.', doc.section + '.' + sub, doc.section + '.' + sub + '.' + child][depth];
        const label = depth <= 3 ? number + ' ' + title : h[2];
        const heading = { i, depth, label, tags: pending, id: pending[0]?.id };
        headings.push(heading);
        for (const { id, i: at } of pending) {
            const first = anchors.get(id);
            if (first) error(doc, at, 'Duplicate anchor ' + id + ', first at ' + first.doc.name + ':' + (first.i + 1));
            else anchors.set(id, {doc, i: at, depth});
        }
        pending = [];
        ignored.add(i);
    }
    if (pending.length) error(doc, pending[0].i, 'Anchor without a heading');
    if (fence) error(doc, fence.i, 'Unclosed code fence');
    if (refs && refs.end == null) error(doc, refs.start, 'Unclosed reference block');
    if (headings[0]?.depth !== 1) return error(doc, 0, 'Expected a section title');
    const title = headings[0];
    const firstBody = headings[1]?.tags[0]?.i ?? headings[1]?.i ?? refs?.start ?? lines.length;
    if (contents && (contents.start <= title.i || contents.start >= firstBody))
        error(doc, contents.start, 'Contents must follow the overview and precede the first subsection');
    const limit = contents?.start ?? firstBody;
    let start = title.i + 1;
    while (start < limit && !lines[start].trim()) start++;
    let end = start;
    while (end < limit && lines[end].trim()) end++;
    if (start === end) error(doc, title.i, 'Missing overview paragraph');
    Object.assign(doc, { headings, ignored, refs, contents, firstBody, start, end });
}

// Match the collection's explicit reference links and direct Markdown links.
// Code inside a link label stays verbatim when the link changes form.
function links(doc, i, forIndex = false) {
    const line = doc.lines[i];
    const visible = maskCode(line);
    const pattern = /(?<![!\\])\[([^\[\]]+)\](?:\[([^\]]*)\]|\(([^)]*)\))?/g;
    let result = '', pos = 0;
    for (const match of visible.matchAll(pattern)) {
        const [, text, label, path] = match;
        const left = match.index, right = left + match[0].length;
        const caption = line.slice(left, left + text.length + 2);
        let id;
        if (path !== undefined) {
            if (/^(?:[a-z]+:|\/)/i.test(path)) continue;
            const [file, fragment] = path.split('#');
            if (file && file !== 'index.md' && !/^\d.*\.md$/i.test(file)) {
                if (file.endsWith('.md') && !files.includes(file)) error(doc, i, 'Unknown file ' + file);
                continue;
            }
            if (file && !fragment) {
                if (file !== 'index.md' && !files.includes(file)) error(doc, i, 'Unknown file ' + file);
                continue;
            }
            id = fragment;
        } else {
            if (label === undefined && !/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(text)) continue;
            id = label || text;
        }
        const target = anchors.get(id);
        if (!target) {
            error(doc, i, 'Unknown link target ' + (id || match[0]));
            continue;
        }
        // A copied overview must not publish links to deeper headings.
        if (forIndex && target.depth > 2) {
            result += line.slice(pos, left) + caption.slice(1, -1);
            pos = right;
            continue;
        }
        result += line.slice(pos, left) + caption;
        if (forIndex) result += '(' + target.doc.name + '#' + id + ')';
        else if (target.doc === doc) result += '(#' + id + ')';
        else {
            doc.used.add(id);
            if (label !== undefined || path !== undefined) result += '[' + id + ']';
        }
        pos = right;
    }
    return result + line.slice(pos);
}

function sectionText(doc) {
    const body = doc.lines.slice(0, doc.refs?.start ?? doc.lines.length);
    doc.used = new Set();
    for (let i = 0; i < body.length; i++) {
        if (!doc.ignored.has(i)) body[i] = links(doc, i);
    }
    const toc = ['## Contents', ''];
    for (const h of doc.headings) {
        if (h.depth > 3) continue;
        body[h.i] = '#'.repeat(h.depth) + ' ' + h.label;
        if (h.depth > 1) toc.push((h.depth === 3 ? '  ' : '') + '- [' + h.label + '](#' + h.id + ')');
    }
    const before = doc.contents?.start ?? doc.firstBody;
    const after = doc.contents?.end ?? doc.firstBody;
    // Only replace the list below Contents. Keep the overview and body intact.
    if (body[before - 1]?.trim()) toc.unshift('');
    body.splice(before, after - before, ...toc, '');
    while (body.at(-1) === '') body.pop();
    if (doc.used.size) {
        body.push('', startRefs, '');
        for (const id of [...doc.used].sort()) {
            body.push('[' + id + ']: ' + anchors.get(id).doc.name + '#' + id);
        }
        body.push('', endRefs);
    }
    return body.join('\n') + '\n';
}

function indexText(docs, index) {
    const output = [];
    let part;
    for (const doc of docs) {
        if (part !== doc.part) {
            part = doc.part;
            output.push('## ' + parts[part], '');
        }
        for (const h of doc.headings) {
            if (h.depth > 2) continue;
            const tags = h.tags.map(t => doc.lines[t.i]);
            if (h.depth === 1) {
                output.push(...tags, '', '### [' + h.label + '](' + doc.name + ')', '');
                for (let i = doc.start; i < doc.end; i++) output.push(links(doc, i, true));
                output.push('');
            } else {
                output.push('- ' + tags.join('') + '[' + h.label + '](' + doc.name + '#' + h.id + ')');
            }
        }
        output.push('');
    }
    for (const [i, line] of index.lines.entries()) {
        for (const tag of maskCode(line).matchAll(/<a id="([^"]+)"><\/a>/g)) {
            const target = anchors.get(tag[1]);
            if (!target || target.depth > 2)
                error(index, i, 'Retain published anchor ' + tag[1] + ' on a section or first-level subsection');
        }
    }
    return output.join('\n').trimEnd() + '\n';
}

function plan(doc, text) {
    const next = doc.bom + text.replaceAll('\n', doc.eol);
    if (next === doc.raw) return;
    changes.push({doc, next});
    if (command === 'check') {
        const expected = text.split('\n');
        let i = 0;
        while (i < expected.length && expected[i] === doc.lines[i]) i++;
        const reason = !doc.exists ? 'Missing index' : 'Stale Markdown, expected ' + JSON.stringify(expected[i] ?? 'end of file');
        error(doc, i, reason + ' (run node doctool.mjs update)');
    }
}

function save({doc, next}) {
    const temp = doc.path + '.' + process.pid + '.tmp';
    writeFileSync(temp, next, {flag: 'wx'});
    try {
        renameSync(temp, doc.path);
    } catch (err) {
        unlinkSync(temp);
        throw err;
    }
    console.log('Updated ' + doc.name);
}

const files = readdirSync(root).sort();
function main() {
    if (Number(process.versions.node.split('.')[0]) < 24)
        throw new Error('Node.js 24 or later required, found ' + process.version);
    if (!['check', 'update'].includes(command) || process.argv.length !== 3)
        throw new Error('Usage: node doctool.mjs check|update');
    const docs = [];
    const last = new Map();
    for (const name of files) {
        if (!/^\d+[-_].*\.md$/i.test(name)) continue;
        const match = filename.exec(name);
        if (!match) {
            error({name}, 0, 'Expected P-SS-topic.md with a lowercase topic and part 1 through 6');
            continue;
        }
        const part = Number(match[1]), section = Number(match[2]);
        const expected = (last.get(part)?.section ?? 0) + 1;
        if (section !== expected) {
            const previous = last.get(part);
            error({name}, 0, previous?.section === section
                ? 'Duplicate section number also used by ' + previous.name + ':1'
                : 'Expected section ' + expected + ' in part ' + part);
        }
        const doc = { ...read(name), part, section };
        last.set(part, doc);
        docs.push(doc);
        scan(doc);
    }
    if (!docs.length) errors.push('No numbered section files found');
    if (files.some(name => name.toLowerCase() === 'index.md' && name !== 'index.md'))
        errors.push('Use the exact filename index.md');
    if (errors.length === 0) {
        const index = read('index.md', files.includes('index.md'));
        for (const doc of docs) plan(doc, sectionText(doc));
        plan(index, indexText(docs, index));
    }
    if (errors.length) {
        for (const message of new Set(errors)) console.error(message);
        process.exitCode = 1;
        return;
    }
    for (const change of changes) save(change);
    console.log(docs.length + ' sections, ' + anchors.size + ' anchors, ' + changes.length + ' files changed.');
}

try {
    main();
} catch (err) {
    console.error(err.message);
    process.exitCode = 1;
}
