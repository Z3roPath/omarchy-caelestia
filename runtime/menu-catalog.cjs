#!/usr/bin/node
"use strict";

const { readFileSync } = require("node:fs");
const { execFileSync, spawnSync } = require("node:child_process");
const { join } = require("node:path");

const stockPath = "/usr/share/omarchy";
const { parseMenuJsonc, guardScript } = require(join(stockPath, "shell/plugins/menu/MenuModel.js"));
const manifest = parseMenuJsonc(readFileSync(join(stockPath, "default/omarchy/omarchy-menu.jsonc"), "utf8"));
const byId = new Map(manifest.map(entry => [entry.id, entry]));

function guards(entries) {
    const script = guardScript(Object.fromEntries(entries.map(entry => [entry.id, entry])));
    const output = script ? execFileSync("/bin/bash", ["-c", script], {
        encoding: "utf8",
        timeout: 5000
    }) : "";
    return new Set(output.split("\n").filter(line => line.endsWith(":1")).map(line => line.slice(0, -2)));
}

function list(route) {
    if (route !== "root" && !byId.has(route))
        throw new Error("Omarchy menu page is unavailable");

    const children = manifest.filter(entry => entry.parent === route);
    const allowed = guards(children);
    const rows = children.filter(entry => !entry.when || allowed.has(entry.id + ":w")).map(entry => {
        const submenu = entry.kind === "link" ? entry.target :
            entry.kind === "menu" && manifest.some(child => child.parent === entry.id) ? entry.id : "";
        return {
            id: entry.id,
            label: entry.label,
            description: entry.description,
            submenu,
            installed: entry.id.startsWith("install.") && allowed.has(entry.id + ":d"),
            checked: allowed.has(entry.id + ":c"),
            direct: entry.id.startsWith("install.") && entry.kind === "action"
        };
    });

    const breadcrumbs = [];
    for (let entry = byId.get(route); entry; entry = byId.get(entry.parent))
        breadcrumbs.unshift(entry.label);
    console.log(JSON.stringify({ title: breadcrumbs.join(" › ") || "Omarchy menu", rows }));
}

async function openNative(route) {
    if (route !== "root" && !byId.has(route))
        throw new Error("Omarchy menu page is unavailable");

    const ready = () => spawnSync("omarchy-shell", ["shell", "desktopReady"], {
        encoding: "utf8",
        timeout: 1200
    }).stdout?.trim() === "true";

    if (!ready()) {
        execFileSync(join(__dirname, "shell-toggle"), ["toggle"], { stdio: "inherit", timeout: 15000 });
        for (let attempt = 0; attempt < 30; attempt++) {
            if (ready())
                break;
            await new Promise(resolve => setTimeout(resolve, 250));
        }
    }
    if (!ready())
        throw new Error("Omarchy did not become ready");
    execFileSync("omarchy-menu", ["summon", route], { timeout: 4000, stdio: "inherit" });
}

async function main(mode, id) {
    if (mode === "list") {
        list(id);
        return;
    }
    if (mode === "native") {
        await openNative(id);
        return;
    }
    const entry = byId.get(id);
    if (mode !== "select" || !entry)
        throw new Error("Unknown Omarchy menu action");

    const state = guards([entry]);
    if ((entry.when && !state.has(id + ":w")) || state.has(id + ":d"))
        return;

    if (id.startsWith("install.") && entry.kind === "action") {
        // Execute only the trusted, packaged Omarchy installer for this ID.
        execFileSync("/bin/bash", ["-lc", entry.action], { stdio: "inherit" });
    } else {
        await openNative(entry.kind === "menu" ? entry.id : entry.parent);
    }
}

main(...process.argv.slice(2)).catch(error => {
    console.error(error.message);
    process.exitCode = 1;
});
