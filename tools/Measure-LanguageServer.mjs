// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import { spawn } from "node:child_process";
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [server, roms] = process.argv.slice(2);
if (!server || !roms) throw new Error("Usage: node tools/Measure-LanguageServer.mjs <server DLL> <SDK ROM directory>");

const start = performance.now();
const child = spawn("dotnet", [server, "--language-server", "--sdk-roms", roms], {
    env: { ...process.env, DOTNET_TC_CallCountingDelayMs: process.env.DOTNET_TC_CallCountingDelayMs ?? "0" },
    stdio: ["pipe", "pipe", "inherit"]
});
const timeout = setTimeout(() => child.kill(), 25000);
let buffer = Buffer.alloc(0);
const messages = [];
let notify;
let exited = false;
child.on("exit", () => { exited = true; notify?.(); });
child.on("error", error => { throw error; });
child.stdout.on("data", data => {
    buffer = Buffer.concat([buffer, data]);
    for (let next; (next = buffer.indexOf("\r\n\r\n")) !== -1;) {
        const length = Number(/Content-Length:\s*(\d+)/i.exec(buffer.subarray(0, next).toString())[1]);
        const body = next + 4;
        if (buffer.length < body + length) break;
        messages.push({ ...JSON.parse(buffer.subarray(body, body + length)), time: performance.now() });
        buffer = buffer.subarray(body + length);
        notify?.();
    }
});

function send(method, params, id) {
    const body = JSON.stringify({ jsonrpc: "2.0", method, params, id });
    child.stdin.write(`Content-Length: ${Buffer.byteLength(body)}\r\n\r\n${body}`);
}

async function receive(predicate) {
    for (;;) {
        const index = messages.findIndex(predicate);
        if (index >= 0) return messages.splice(index, 1)[0].time;
        if (exited) throw new Error("Language server exited before the expected reply.");
        await new Promise(resolve => { notify = resolve; });
    }
}

function open(uri, text) {
    send("textDocument/didOpen", { textDocument: { uri, text, version: 1, languageId: "retrocore-asm" } });
}

function diagnosed(uri, text) {
    return receive(message => message.method === "textDocument/publishDiagnostics"
        && message.params.uri === uri
        && message.params.diagnostics.some(diagnostic => diagnostic.message.includes(text)));
}

const editUri = pathToFileURL(resolve("artifacts", "MeasureEdit.retrocore.asm")).href;
const indexUri = pathToFileURL(resolve("artifacts", "MeasureIndex.retrocore.asm")).href;
async function edit(version, name) {
    const sent = performance.now();
    send("textDocument/didChange", {
        textDocument: { uri: editUri, version },
        contentChanges: [{ text: `.cpu Mos6502\n    jmp ${name}\n` }]
    });
    return await diagnosed(editUri, name) - sent;
}

try {
    send("initialize", { capabilities: {} }, 1);
    await receive(message => message.id === 1 && message.result?.capabilities);
    send("initialized", {});
    open(editUri, ".cpu Mos6502\n    jmp ProbeFirstMissing\n");
    const first = await diagnosed(editUri, "ProbeFirstMissing");
    // Broken SDK documentation links are only reported after the whole index has completed.
    open(indexUri, ".cpu Mos6502\n;; See <ProbeIndexMissing>.\nprobe:\n    rts\n");
    const during = await edit(2, "ProbeDuringMissing");
    const editedDuring = performance.now();
    const indexed = await diagnosed(indexUri, "ProbeIndexMissing");
    if (indexed < editedDuring) throw new Error("The edit did not complete during indexing.");
    const after = await edit(3, "ProbeAfterMissing");
    console.log(JSON.stringify({ first: first - start, during, indexDiagnostics: indexed - start, after }));
} finally {
    clearTimeout(timeout);
    child.stdin.end();
    child.kill();
}
