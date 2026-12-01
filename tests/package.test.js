// SPDX-License-Identifier: MIT
// Static consistency checks for the Plasma package. Run with: node tests/package.test.js
"use strict";
const fs = require("fs");
const path = require("path");
const assert = require("assert");

const root = path.join(__dirname, "..");
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");

let failures = 0;
function test(name, fn) {
    try { fn(); console.log("ok   " + name); }
    catch (e) { failures++; console.log("FAIL " + name + "\n     " + e.message.split("\n").join("\n     ")); }
}

const metadata = JSON.parse(read("package/metadata.json"));
const mainXml = read("package/contents/config/main.xml");
const configQml = read("package/contents/ui/config.qml");
const mainQml = read("package/contents/ui/main.qml");
const sceneQml = read("package/contents/ui/XmbScene.qml");

// <entry name="X" type="T"> from the KConfigXT schema.
const entries = [...mainXml.matchAll(/<entry\s+name="([^"]+)"\s+type="([^"]+)"/g)].map(m => ({ name: m[1], type: m[2] }));
const qmlType = { Int: "int", Double: "real", Bool: "bool", String: "string", Color: "color" };

test("metadata.json describes a Plasma 6 wallpaper", () => {
    assert.strictEqual(metadata.KPackageStructure, "Plasma/Wallpaper");
    assert.match(metadata.KPlugin.Id, /^[a-z0-9.]+$/);
    assert.match(metadata.KPlugin.Version, /^\d+\.\d+\.\d+$/, "Version must be MAJOR.MINOR.PATCH");
    assert.ok(metadata.KPlugin.Name && metadata.KPlugin.Description);
    assert.strictEqual(metadata["X-Plasma-API-Minimum-Version"], "6.0");
});

test("Justfile plugin id matches metadata.json", () => {
    const m = read("Justfile").match(/^plugin_id := "([^"]+)"/m);
    assert.ok(m, "plugin_id not found in Justfile");
    assert.strictEqual(m[1], metadata.KPlugin.Id);
});

test("translation domain matches the plugin id", () => {
    const expected = "plasma_wallpaper_" + metadata.KPlugin.Id;
    for (const f of fs.readdirSync(path.join(root, "package/contents/ui")).filter(f => f.endsWith(".qml"))) {
        for (const m of read("package/contents/ui/" + f).matchAll(/"(plasma_wallpaper_[^"]+)"/g))
            assert.strictEqual(m[1], expected, f);
    }
});

test("main.xml has entries with known types", () => {
    assert.ok(entries.length > 0);
    for (const e of entries)
        assert.ok(qmlType[e.type], `unsupported type ${e.type} for ${e.name}`);
});

test("every setting has a matching cfg_ property in config.qml", () => {
    const missing = entries.filter(e => !new RegExp(`property\\s+${qmlType[e.type]}\\s+cfg_${e.name}\\b`).test(configQml));
    assert.deepStrictEqual(missing.map(e => `${e.name} (${qmlType[e.type]})`), []);
});

test("config.qml has no cfg_ property without a setting", () => {
    const names = new Set(entries.map(e => e.name));
    const extra = [...configQml.matchAll(/property\s+\w+\s+cfg_(\w+)/g)].map(m => m[1]).filter(n => !names.has(n));
    assert.deepStrictEqual(extra, []);
});

test("main.qml only reads settings that exist, and reads every setting", () => {
    const names = new Set(entries.map(e => e.name));
    const used = new Set([...mainQml.matchAll(/\bcfg\.(\w+)/g)].map(m => m[1]));
    assert.deepStrictEqual([...used].filter(n => !names.has(n)), [], "unknown settings read");
    // Weather place name is display-only (config page).
    const unused = [...names].filter(n => !used.has(n) && n !== "WeatherPlace");
    assert.deepStrictEqual(unused, [], "settings never read by main.qml");
});

test("every shader source is used by the scene and vice versa", () => {
    const sources = fs.readdirSync(path.join(root, "shaders")).filter(f => /\.(vert|frag)$/.test(f)).sort();
    const referenced = [...sceneQml.matchAll(/shaders\/([\w.]+)\.qsb/g)].map(m => m[1]).sort();
    assert.deepStrictEqual([...new Set(referenced)], sources);
});

test("vertex and fragment stages share an identical uniform block", () => {
    const block = (f) => {
        const m = read("shaders/" + f).match(/uniform\s+buf\s*\{([^}]*)\}/);
        assert.ok(m, "no uniform block in " + f);
        return m[1].replace(/\/\/[^\n]*/g, "").replace(/\s+/g, " ").trim();
    };
    assert.strictEqual(block("wave.vert"), block("wave.frag"));
});

test("shader uniforms are exposed as ShaderEffect properties", () => {
    for (const f of fs.readdirSync(path.join(root, "shaders"))) {
        const m = read("shaders/" + f).match(/uniform\s+buf\s*\{([^}]*)\}/);
        const names = [...m[1].replace(/\/\/[^\n]*/g, "").matchAll(/\b\w+\s+(\w+)\s*;/g)].map(x => x[1]).filter(n => !n.startsWith("qt_"));
        for (const n of names)
            assert.match(sceneQml, new RegExp(`property\\s+\\w+\\s+${n}\\b`), `${f}: uniform ${n} has no property`);
    }
});

if (failures) { console.log(failures + " test(s) failed"); process.exit(1); }
console.log("all tests passed");
