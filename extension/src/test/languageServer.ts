// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import * as fs from "node:fs";
import * as path from "node:path";
import * as vscode from "vscode";
import { basicLanguages, documentSelector, languageServerEnvironment } from "../languageClient";

async function until<T>(what: string, probe: () => Promise<T | undefined> | T | undefined, timeout = 30000): Promise<T> {
    const end = Date.now() + timeout;
    for (;;) {
        const value = await probe();
        if (value !== undefined) return value;
        if (Date.now() > end) throw new Error(`Timed out waiting for ${what}.`);
        await new Promise(resolve => setTimeout(resolve, 250));
    }
}

const text = (hover: vscode.Hover): string =>
    hover.contents.map(part => typeof part === "string" ? part : "value" in part ? part.value : "").join("\n");

/** Drives the retrocore language server through VS Code's own provider commands. */
export async function testLanguageServer(root: string): Promise<void> {
    const env = { DOTNET_TC_CallCountingDelayMs: "100", DOTNET_TieredPGO: "0" };
    assert.deepEqual(languageServerEnvironment(env), env, "The server keeps explicit runtime settings.");
    assert.equal(languageServerEnvironment({}).DOTNET_TC_CallCountingDelayMs, "0");

    for (const languageId of ["retrocore-asm", "retrocore-macro10", "retrocore-pascal", ...basicLanguages]) {
        for (const scheme of ["file", "chat-editing-text-model", "chat-editing-snapshot-text-model", "retrocore-basic", "retrocore-basic-file", "untitled"]) {
            const document = { uri: vscode.Uri.from({ scheme, path: "/main.asm" }), languageId } as vscode.TextDocument;
            assert.equal(vscode.languages.match(documentSelector, document) > 0,
                scheme === "file" || basicLanguages.includes(languageId), `${languageId} in ${scheme}`);
        }
    }

    const folder = path.join(root, "artifacts", "vscode-m1-tests", "language-server");
    fs.mkdirSync(folder, { recursive: true });
    await testBibliographyPreview(folder);
    await testInstructionModes(folder);
    fs.writeFileSync(path.join(folder, "equates.retrocore.asm"),
        "; Keyboard data, bit 7 set when a key is waiting.\nKBD = $C000\n\n.macro show value\n    lda #value\n.endmacro\n");
    const mainPath = path.join(folder, "main.retrocore.asm");
    fs.writeFileSync(mainPath, ".include \"equates.retrocore.asm\"\n.org $6000\n;; Waits for a key; see <KBD>, <keyboard at main:KBD>; KBD stays plain.\n;; Out:   A = the key, negative = a key is waiting\n;; Keeps: X, Y\nstart:\n    lda KBD\n    bpl start\n    show 1\n    jmp missing\n;; Documents nothing.\n\n");
    const document = await vscode.workspace.openTextDocument(vscode.Uri.file(mainPath));
    await vscode.window.showTextDocument(document);

    const diagnostics = await until("diagnostics", () => {
        const found = vscode.languages.getDiagnostics(document.uri);
        return found.length > 0 ? found : undefined;
    });
    assert.equal(diagnostics[0].range.start.line, 9, "The unresolved name is reported on its line.");
    assert.match(diagnostics[0].message, /missing/);
    const misplaced = await until("documentation diagnostics", () =>
        vscode.languages.getDiagnostics(document.uri).find(diagnostic => diagnostic.range.start.line === 10));
    assert.match(misplaced.message, /directly above the definition/);

    const kbd = new vscode.Position(6, document.lineAt(6).text.indexOf("KBD") + 1);
    const hovers = await until("hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", document.uri, kbd);
        return found.length > 0 ? found : undefined;
    });
    assert.match(text(hovers[0]), /Keyboard data/, "Hover shows the comment above the definition.");

    // A ;; comment renders its sections and links.
    const startHover = await vscode.commands.executeCommand<vscode.Hover[]>(
        "vscode.executeHoverProvider", document.uri, new vscode.Position(7, 9));
    assert.match(text(startHover[0]), /Waits for a key; see \[`KBD`\]\(file:/);
    assert.match(text(startHover[0]), /\*\*Keeps\*\*: `X`, `Y`/);

    // Bare names and flags in comments do not produce hovers.
    const flag = await vscode.commands.executeCommand<vscode.Hover[]>(
        "vscode.executeHoverProvider", document.uri, new vscode.Position(3, document.lineAt(3).text.indexOf("negative") + 2));
    assert.equal(flag.length, 0);
    for (const link of ["<KBD>", "<keyboard at main:KBD>"]) {
        const linkStart = document.lineAt(2).text.indexOf(link);
        for (let column = linkStart; column < linkStart + link.length; column++) {
            const linked = await vscode.commands.executeCommand<vscode.Hover[]>(
                "vscode.executeHoverProvider", document.uri, new vscode.Position(2, column));
            assert.match(text(linked[0]), /Keyboard data/);
            assert.equal(linked[0].range?.start.character, linkStart);
            assert.equal(linked[0].range?.end.character, linkStart + link.length);
        }
    }
    const bare = await vscode.commands.executeCommand<vscode.Hover[]>(
        "vscode.executeHoverProvider", document.uri, new vscode.Position(2, document.lineAt(2).text.lastIndexOf("KBD") + 1));
    assert.equal(bare.length, 0);

    const equates = await vscode.workspace.openTextDocument(vscode.Uri.file(
        path.join(root, "src", "Retrocore.Machines.Apple2", "Roms", "System", "IIeEquates.asm")));
    await vscode.window.showTextDocument(equates);
    const monitorLine = equates.getText().split(/\r?\n/).findIndex(line => line.includes("<Monitor:LOC1>"));
    assert.ok(monitorLine >= 0);
    const monitorStart = equates.lineAt(monitorLine).text.indexOf("<Monitor:LOC1>");
    await until("qualified Monitor link hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>(
            "vscode.executeHoverProvider", equates.uri, new vscode.Position(monitorLine, monitorStart + 1));
        return found.length > 0 ? true : undefined;
    });
    for (let column = monitorStart; column < monitorStart + "<Monitor:LOC1>".length; column++) {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>(
            "vscode.executeHoverProvider", equates.uri, new vscode.Position(monitorLine, column));
        assert.match(text(found[0]), /\(constant\) LOC1 = /);
        assert.equal(found[0].range?.start.character, monitorStart);
        assert.equal(found[0].range?.end.character, monitorStart + "<Monitor:LOC1>".length);
    }
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
    await vscode.window.showTextDocument(document);

    // A lint diagnostic carries its rule as its code; the quick fix writes the exclusion, which turns it off; and
    // the rule IDs complete after ignore= and describe themselves on hover.
    const lintPath = path.join(folder, "lint.retrocore.asm");
    const wide = "    .byte " + Array(26).fill("$C1").join(", ");
    fs.writeFileSync(lintPath, `; retrocore: style=strict\n.org $6000\n;; A table.\nTable:\n${wide}\n`);
    const lint = await vscode.workspace.openTextDocument(vscode.Uri.file(lintPath));
    await vscode.window.showTextDocument(lint);
    const long = await until("line-length diagnostic", () =>
        vscode.languages.getDiagnostics(lint.uri).find(diagnostic => diagnostic.range.start.line === 4));
    assert.equal(typeof long.code === "object" ? long.code.value : long.code, "line-length");
    const actions = await vscode.commands.executeCommand<vscode.CodeAction[]>(
        "vscode.executeCodeActionProvider", lint.uri, long.range, vscode.CodeActionKind.QuickFix.value);
    const fix = actions.find(action => action.title === "Ignore line-length on this line");
    assert.ok(fix?.edit, `Expected the line's quick fix, got ${actions.map(action => action.title).join(", ")}`);
    assert.ok(actions.some(action => action.title === "Ignore line-length in this file"));
    assert.ok(await vscode.workspace.applyEdit(fix.edit));
    assert.equal(lint.lineAt(4).text, `${wide} ; retrocore: ignore=line-length`);
    await until("the exclusion to turn the diagnostic off", () =>
        vscode.languages.getDiagnostics(lint.uri).some(diagnostic => diagnostic.range.start.line === 4) ? undefined : true);

    const typed = lint.lineAt(4).text.indexOf("ignore=") + "ignore=line-l".length;
    const completions = await vscode.commands.executeCommand<vscode.CompletionList>(
        "vscode.executeCompletionItemProvider", lint.uri, new vscode.Position(4, typed));
    const rule = completions.items.find(item => item.label === "line-length");
    assert.ok(rule, "Rule IDs complete after ignore=.");
    const replaced = rule.range instanceof vscode.Range ? rule.range : rule.range?.replacing;
    assert.equal(replaced?.start.character, lint.lineAt(4).text.indexOf("line-length"), "A completion replaces the whole rule typed.");
    assert.ok(!completions.items.some(item => item.label === "lda"), "Only rules complete in an exclusion.");
    const ruleHover = await vscode.commands.executeCommand<vscode.Hover[]>(
        "vscode.executeHoverProvider", lint.uri, new vscode.Position(4, typed));
    assert.match(text(ruleHover[0]), /^\*\*line-length\*\* \(lint rule\): A line is at most 120 columns/);
    assert.ok(await lint.save());
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
    await vscode.window.showTextDocument(document);

    // User words add to the repository's workspace words and changes refresh existing diagnostics.
    const wordPath = path.join(folder, "lint-words.retrocore.asm");
    fs.writeFileSync(wordPath, "; retrocore: style=strict\n.org $6000\n"
        + ";; A flag.\nROM = 1\n;; Another flag.\nPersonalTerm = 2\n;; A third flag.\nOtherTerm = 3\n"
        + ";; Reads ROM and PersonalTerm and OtherTerm.\nStart:\n    rts\n");
    const wordSettings = vscode.workspace.getConfiguration("retrocore.lint");
    const originalUserWords = wordSettings.inspect<string[]>("unlinkedNameWords")?.globalValue;
    const originalRules = wordSettings.inspect<string[]>("enabledRules")?.globalValue;
    try {
        await wordSettings.update("unlinkedNameWords", ["PersonalTerm"], vscode.ConfigurationTarget.Global);
        const words = await vscode.workspace.openTextDocument(vscode.Uri.file(wordPath));
        await vscode.window.showTextDocument(words);
        // The rule is off by default.
        await wordSettings.update("enabledRules", ["unlinked-name"], vscode.ConfigurationTarget.Global);
        const unlinked = (): string[] => vscode.languages.getDiagnostics(words.uri)
            .filter(diagnostic => diagnostic.code === "unlinked-name").map(diagnostic => diagnostic.message);
        await until("combined word settings", () => {
            const found = unlinked();
            return found.some(message => message.includes("OtherTerm"))
                && !found.some(message => message.includes("ROM") || message.includes("PersonalTerm")) ? true : undefined;
        });
        await wordSettings.update("unlinkedNameWords", [], vscode.ConfigurationTarget.Global);
        await until("updated user words", () => {
            const found = unlinked();
            return found.some(message => message.includes("PersonalTerm"))
                && !found.some(message => message.includes("ROM")) ? true : undefined;
        });

        // The quick fix adds the word to the user's dictionary, which turns the warning off.
        const personal = vscode.languages.getDiagnostics(words.uri)
            .find(diagnostic => diagnostic.code === "unlinked-name" && diagnostic.message.includes("PersonalTerm"));
        assert.ok(personal);
        const wordActions = await vscode.commands.executeCommand<vscode.CodeAction[]>(
            "vscode.executeCodeActionProvider", words.uri, personal.range, vscode.CodeActionKind.QuickFix.value);
        const addWord = wordActions.find(action => action.title === "Add PersonalTerm to the user dictionary");
        assert.ok(addWord?.command, `Expected the dictionary quick fix, got ${wordActions.map(action => action.title).join(", ")}`);
        await vscode.commands.executeCommand(addWord.command.command, ...(addWord.command.arguments ?? []));
        assert.deepEqual(wordSettings.inspect<string[]>("unlinkedNameWords")?.globalValue, ["PersonalTerm"]);
        await until("the dictionary word to turn the warning off", () =>
            unlinked().some(message => message.includes("PersonalTerm")) ? undefined : true);

        // With the rule off again, the other name's warning goes too.
        assert.ok(unlinked().some(message => message.includes("OtherTerm")));
        await wordSettings.update("enabledRules", [], vscode.ConfigurationTarget.Global);
        await until("the rule to turn off", () => unlinked().length === 0 ? true : undefined);
        await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
    } finally {
        await wordSettings.update("enabledRules", originalRules, vscode.ConfigurationTarget.Global);
        await wordSettings.update("unlinkedNameWords", originalUserWords, vscode.ConfigurationTarget.Global);
        fs.rmSync(wordPath, { force: true });
    }
    await vscode.window.showTextDocument(document);

    const lda = await vscode.commands.executeCommand<vscode.Hover[]>(
        "vscode.executeHoverProvider", document.uri, new vscode.Position(6, 5));
    assert.match(text(lda[0]), /Loads A from memory/);

    const definitions = await vscode.commands.executeCommand<vscode.Location[]>("vscode.executeDefinitionProvider", document.uri, kbd);
    assert.equal(path.basename(definitions[0].uri.fsPath), "equates.retrocore.asm");
    assert.equal(definitions[0].range.start.line, 1);

    // Find All References: the definition in the include, the code that uses it and the documentation link.
    const references = await vscode.commands.executeCommand<vscode.Location[]>("vscode.executeReferenceProvider", document.uri, kbd);
    assert.deepEqual(references.map(location => `${path.basename(location.uri.fsPath)}:${location.range.start.line}`).sort(),
        ["equates.retrocore.asm:1", "main.retrocore.asm:2", "main.retrocore.asm:6"]);
    const startReferences = await vscode.commands.executeCommand<vscode.Location[]>(
        "vscode.executeReferenceProvider", document.uri, new vscode.Position(7, 9));
    assert.deepEqual(startReferences.map(location => location.range.start.line).sort(), [5, 7], "start: its label and the branch to it.");

    const operand = await vscode.commands.executeCommand<vscode.CompletionList>(
        "vscode.executeCompletionItemProvider", document.uri, new vscode.Position(7, 8));
    assert.ok(operand.items.some(item => item.label === "KBD"), "Operands complete the assembly's names.");
    const documented = operand.items.find(item => item.label === "start");
    assert.match(typeof documented?.documentation === "string" ? documented.documentation : documented?.documentation?.value ?? "",
        /Waits for a key/, "Completion carries the summary.");
    const operation = await vscode.commands.executeCommand<vscode.CompletionList>(
        "vscode.executeCompletionItemProvider", document.uri, new vscode.Position(8, 4));
    assert.ok(operation.items.some(item => item.label === "lda"), "Operations complete mnemonics.");
    assert.ok(operation.items.some(item => item.label === "show"), "Operations complete macros.");

    // The server may still be indexing the SDK, so wait for the outline as for the other results.
    const symbols = await until("document symbols", async () => {
        const found = await vscode.commands.executeCommand<vscode.DocumentSymbol[] | undefined>(
            "vscode.executeDocumentSymbolProvider", document.uri);
        return found?.some(symbol => symbol.name === "start") ? found : undefined;
    });
    assert.ok(symbols.length > 0);

    // A file's outline is right the first time it is asked for: VS Code keeps the symbols it gets as a file opens
    // until the file changes, so the server waits for the file's first assembly rather than answering empty.
    const outlinePath = path.join(folder, `outline-${Date.now()}.retrocore.asm`);
    fs.writeFileSync(outlinePath, ".org $6000\nfirst:\n    rts\nsecond:\n    rts\n");
    const outline = await vscode.workspace.openTextDocument(vscode.Uri.file(outlinePath));
    await vscode.window.showTextDocument(outline);
    const firstSymbols = await vscode.commands.executeCommand<vscode.DocumentSymbol[] | undefined>(
        "vscode.executeDocumentSymbolProvider", outline.uri);
    assert.deepEqual(firstSymbols?.map(symbol => symbol.name), ["first", "second"], "The first outline has the file's labels.");
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
    fs.rmSync(outlinePath, { force: true });

    // The SDK's ROM sources beside the host are indexed for workspace search.
    const cout = await until("workspace symbols", async () => {
        const found = await vscode.commands.executeCommand<vscode.SymbolInformation[]>("vscode.executeWorkspaceSymbolProvider", "COUT");
        return found.some(symbol => symbol.name === "CharacterOut (COUT)") ? found : undefined;
    });
    // The Monitor's CharacterOut is found by its old name, COUT; the Apple III's boot ROM has a COUT too.
    const homes = cout.filter(symbol => symbol.name === "CharacterOut (COUT)").map(symbol => path.basename(symbol.location.uri.fsPath));
    assert.ok(homes.includes("Examine.asm"), homes.join(", "));

    await until("AppleSoft symbols", async () => {
        const found = await vscode.commands.executeCommand<vscode.SymbolInformation[]>("vscode.executeWorkspaceSymbolProvider", "INVERS");
        return found.some(symbol => symbol.name === "INVERS" && path.basename(symbol.location.uri.fsPath) === "applesoft.mac")
            ? found : undefined;
    });

    const configured = path.join(folder, "configured");
    const broken = path.join(folder, "broken");
    const diskFolder = fs.mkdtempSync(path.join(root, "retrocore-config-test-"));
    try {
        await testProcedureFixtures(configured, broken, diskFolder);
    } finally {
        fs.rmSync(configured, { recursive: true, force: true });
        fs.rmSync(broken, { recursive: true, force: true });
        fs.rmSync(diskFolder, { recursive: true, force: true });
    }

    // The card ROMs' declared origins put their entries at the same addresses as the generated firmware.
    for (const [file, routine, address] of [
        ["Mouse.rom.asm", "BasicInput", "$C405"],
        ["Disk35.rom.asm", "Disk35Driver", "$C51C"]
    ] as const) {
        const romPath = path.join(root, "src", "Retrocore.Machines.Apple2", "Roms", file);
        const rom = await vscode.workspace.openTextDocument(vscode.Uri.file(romPath));
        await vscode.window.showTextDocument(rom);
        const line = rom.getText().split(/\r?\n/).findIndex(text => text.trim() === `.proc ${routine}`);
        assert.ok(line >= 0, `${routine} is in ${file}`);
        const position = new vscode.Position(line, rom.lineAt(line).text.indexOf(routine) + 1);
        await until(`${routine} ROM address`, async () => {
            const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", rom.uri, position);
            return found.find(item => text(item).includes(`${routine} = ${address}`));
        });
        const errors = vscode.languages.getDiagnostics(rom.uri).filter(diagnostic => diagnostic.severity === vscode.DiagnosticSeverity.Error);
        assert.deepEqual(errors.map(diagnostic => diagnostic.message), [], `${file} has no assembly errors`);
        await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
    }

    // MACRO-10 sources are a language of their own, for their own icon, and the server serves them as assembly.
    const overlayPath = path.join(root, "src", "Retrocore.Machines.Apple2", "Roms", "AppleSoft", "applesoft.mac");
    const overlay = await vscode.workspace.openTextDocument(vscode.Uri.file(overlayPath));
    assert.equal(overlay.languageId, "retrocore-macro10");
    await vscode.window.showTextDocument(overlay);
    const overlaySymbols = await until("MACRO-10 symbols", async () => {
        const found = await vscode.commands.executeCommand<vscode.DocumentSymbol[] | undefined>(
            "vscode.executeDocumentSymbolProvider", overlay.uri);
        return found !== undefined && found.length > 0 ? found : undefined;
    });
    assert.ok(overlaySymbols.length > 0, "The server outlines a MACRO-10 source.");
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");

    // Last, once the SDK is indexed, as indexing analyzes every root again, which would find the change without the
    // watcher.
    await testWatchedInclude(root);
}

async function testBibliographyPreview(folder: string): Promise<void> {
    const fixture = path.join(folder, "citations (preview)");
    fs.mkdirSync(fixture, { recursive: true });
    const bibliography = path.join(fixture, "Bibliography.md");
    fs.writeFileSync(bibliography,
        "# Bibliography\n\n| Key | Title | Year | Publisher | Link |\n| --- | --- | --- | --- | --- |\n"
        + "| FIRSTBOOK | First book | 1976 | Example | |\n"
        + "| TESTBOOK | Test book | 1978 | Example | <https://example.com/book> |\n");
    const source = path.join(fixture, "citations.retrocore.asm");
    fs.writeFileSync(source, ";; Prints a byte.\n;; Also: PRINTBYTE (TESTBOOK)\nPrintByte:\n    rts\n");
    const document = await vscode.workspace.openTextDocument(source);
    await vscode.window.showTextDocument(document);

    const key = document.lineAt(1).text.indexOf("TESTBOOK");
    const citation = await until("citation hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>(
            "vscode.executeHoverProvider", document.uri, new vscode.Position(1, key));
        return found[0];
    });
    assert.deepEqual(citation.range, new vscode.Range(1, key, 1, key + "TESTBOOK".length));
    const content = citation.contents[0];
    assert.ok(content instanceof vscode.MarkdownString);
    const link = /^\[Open bibliography\]\(command:(retrocore\.openBibliography)\?([^)]+)\)$/.exec(content.value);
    assert.ok(link, content.value);
    assert.deepEqual(content.isTrusted, { enabledCommands: [link[1]] });
    const args: unknown[] = JSON.parse(decodeURIComponent(link[2]));
    assert.equal(args.length, 1);
    assert.ok(typeof args[0] === "string");
    const destination = vscode.Uri.parse(args[0]);
    assert.equal(destination.fsPath, vscode.Uri.file(bibliography).fsPath);
    assert.equal(destination.fragment, "L6");

    const markdown = await vscode.workspace.openTextDocument(bibliography);
    const rendered = await vscode.commands.executeCommand<string>("markdown.api.render", markdown);
    assert.match(rendered, /<tr\b[^>]*\bid="L6"[^>]*>\s*<td>TESTBOOK<\/td>/);

    await vscode.commands.executeCommand(link[1], ...args);
    const preview = await until("Bibliography.md Markdown Preview tab", () => vscode.window.tabGroups.activeTabGroup.tabs
        .find(tab => tab.input instanceof vscode.TabInputWebview && tab.label.includes("Bibliography.md")));
    assert.ok(preview.isActive);
    await vscode.window.tabGroups.close(preview);

    const config = vscode.workspace.getConfiguration("markdown.preview", markdown);
    const setting = "scrollPreviewWithEditor";
    const previous = config.inspect<boolean>(setting)?.globalValue;
    try {
        await config.update(setting, false, vscode.ConfigurationTarget.Global);
        await vscode.commands.executeCommand(link[1], ...args);
        const editor = vscode.window.activeTextEditor;
        assert.equal(editor?.document.uri.fsPath, markdown.uri.fsPath);
        assert.equal(editor?.selection.active.line, 5);
    } finally {
        await config.update(setting, previous, vscode.ConfigurationTarget.Global);
    }
}

/**
 * An include no editor has open, changed on disk: the watcher reports it and the root is analyzed again, so the hover
 * gives the include's new value, which only a new analysis has. Its files are in the extension's gitignored output,
 * as the repository's settings keep VS Code from watching artifacts.
 */
async function testWatchedInclude(root: string): Promise<void> {
    const folder = path.join(root, "extension", "out", "test-watched-include");
    fs.rmSync(folder, { recursive: true, force: true });
    fs.mkdirSync(folder, { recursive: true });
    try {
        const include = path.join(folder, "shared.inc");
        fs.writeFileSync(include, "Watched = $1234\n");
        const bibliography = path.join(folder, "Bibliography.md");
        fs.writeFileSync(bibliography,
            "| Key | Title | Year | Publisher | Link |\n| --- | --- | --- | --- | --- |\n"
            + "| OLDBOOK | Old book | 1978 | Example | |\n");
        const main = path.join(folder, "main.retrocore.asm");
        fs.writeFileSync(main,
            ".include \"shared.inc\"\n.org $6000\n;; Reads the watched value.\n;; Also: WATCHED_ENTRY (NEWBOOK)\nEntry:\n    lda Watched\n    rts\n");
        const document = await vscode.workspace.openTextDocument(vscode.Uri.file(main));
        await vscode.window.showTextDocument(document);
        const watched = new vscode.Position(5, document.lineAt(5).text.indexOf("Watched") + 1);
        const hoverWith = (value: RegExp) => until(`hover with ${value.source}`, async () => {
            const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", document.uri, watched);
            return found.length > 0 && value.test(text(found[0])) ? found : undefined;
        });

        await hoverWith(/\$1234/);
        await until("initial unknown bibliography diagnostic", () =>
            vscode.languages.getDiagnostics(document.uri).find(diagnostic => diagnostic.message.includes("NEWBOOK")));

        fs.writeFileSync(include, "Watched = $5678\n");
        await hoverWith(/\$5678/);

        fs.writeFileSync(bibliography,
            "| Key | Title | Year | Publisher | Link |\n| --- | --- | --- | --- | --- |\n"
            + "| OLDBOOK | Old book | 1978 | Example | |\n"
            + "| NEWBOOK | New book | 1980 | Example | |\n");
        await until("cleared bibliography diagnostic after watched Bibliography.md update", () =>
            vscode.languages.getDiagnostics(document.uri).every(diagnostic => !diagnostic.message.includes("NEWBOOK"))
                ? true
                : undefined);
    } finally {
        await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
        fs.rmSync(folder, { recursive: true, force: true });
    }
}

async function testInstructionModes(folder: string): Promise<void> {
    const fixture = path.join(folder, "instruction modes");
    fs.mkdirSync(fixture, { recursive: true });
    const source = path.join(fixture, "modes.retrocore.asm");
    fs.writeFileSync(source, ".cpu Mos6502\n.org $0300\nStart:\n    cmp #$41\n    rts\n");
    const document = await vscode.workspace.openTextDocument(source);
    await vscode.window.showTextDocument(document);

    // The instance hover comes once the file is assembled; before that, the mnemonic's table.
    const content = await until("instance hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>(
            "vscode.executeHoverProvider", document.uri, new vscode.Position(3, 5));
        const markdown = found[0]?.contents[0];
        return markdown instanceof vscode.MarkdownString && markdown.value.includes("All CMP modes") ? markdown : undefined;
    });
    assert.match(content.value, /^\*\*CMP\*\* `#\$41` · immediate/);
    const link = /\[All CMP modes\]\(command:(retrocore\.instructionModes)\?([^)]+)\)/.exec(content.value);
    assert.ok(link, content.value);
    assert.deepEqual(content.isTrusted, { enabledCommands: [link[1]] });
    const args: unknown[] = JSON.parse(decodeURIComponent(link[2]));
    assert.deepEqual(args, ["CMP", "Mos6502"]);

    await vscode.commands.executeCommand(link[1], ...args);
    const page = await vscode.workspace.openTextDocument(vscode.Uri.from({ scheme: "retrocore-modes", path: "/CMP (Mos6502).md" }));
    assert.match(page.getText(), /\| immediate `#value` \| \$C9 \| 2 \| N Z C \|/);
    const preview = await until("CMP modes Markdown Preview tab", () => vscode.window.tabGroups.all.flatMap(group => group.tabs)
        .find(tab => tab.input instanceof vscode.TabInputWebview && tab.label.includes("CMP (Mos6502)")));
    await vscode.window.tabGroups.close(preview);
    await assert.rejects(Promise.resolve(vscode.commands.executeCommand(link[1], "LDA)", "Mos6502")), /expected a mnemonic/);

    // The selected CPU determines the instruction's hover and the operation completions.
    const m6800 = path.join(fixture, "m6800.retrocore.asm");
    fs.writeFileSync(m6800, ".cpu M6800\n.org $0300\n    ldaa 1,x\n    rts\n    \n");
    const motorola = await vscode.workspace.openTextDocument(m6800);
    await vscode.window.showTextDocument(motorola);
    const motorolaHover = await until("MC6800 instruction hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>(
            "vscode.executeHoverProvider", motorola.uri, new vscode.Position(2, 5));
        return found.find(hover => text(hover).includes("Loads A from memory or an immediate value"));
    });
    assert.match(text(motorolaHover), /\*\*LDAA\*\*: Loads A from memory or an immediate value/);
    assert.match(text(motorolaHover), /indexed `offset,X`/);
    const motorolaCompletions = await vscode.commands.executeCommand<vscode.CompletionList>(
        "vscode.executeCompletionItemProvider", motorola.uri, new vscode.Position(4, 4));
    assert.ok(motorolaCompletions.items.some(item => item.label === "ldaa"));
    assert.ok(!motorolaCompletions.items.some(item => item.label === "lda"));
    assert.ok(!vscode.languages.getDiagnostics(motorola.uri)
        .some(diagnostic => diagnostic.severity === vscode.DiagnosticSeverity.Error));
}

async function testProcedureFixtures(configured: string, broken: string, diskFolder: string): Promise<void> {
    // A companion linker configuration supplies the included procedure's address and documentation.
    fs.mkdirSync(configured, { recursive: true });
    const configuredRoot = path.join(configured, "system.asm");
    const configuredBios = path.join(configured, "Bios.asm");
    fs.writeFileSync(configuredRoot, ".section HIGH\n.include \"Bios.asm\"\n    jsr InverseCapitalsOn\n    jsr Outer::Inner\n");
    fs.writeFileSync(path.join(configured, "system.cfg"),
        "MEMORY { HIGH: start = $FE00, size = $0200, file = %O; }\nSEGMENTS { HIGH: load = HIGH, type = ro; }\n");
    fs.writeFileSync(configuredBios,
        ";; Shows capitals inverse. See <InverseCapitalsNext>.\n.proc InverseCapitalsOn\n    rts\n.endproc\nInverseCapitalsNext:\n    rts\n.scope Outer\n.proc Inner\n    rts\n.endproc\n.endscope\n");
    const bios = await vscode.workspace.openTextDocument(vscode.Uri.file(configuredBios));
    await vscode.window.showTextDocument(bios);
    const procedure = new vscode.Position(1, bios.lineAt(1).text.indexOf("InverseCapitalsOn") + 1);
    const procedureHover = await until("configured procedure hover", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", bios.uri, procedure);
        return found.find(item => text(item).includes("(label) InverseCapitalsOn = $FE00"));
    });
    assert.match(text(procedureHover), /Shows capitals inverse/);
    assert.match(text(procedureHover), /\[`InverseCapitalsNext`\]\(file:[^)]*Bios\.asm#L5\)/);
    const procedureDefinitions = await vscode.commands.executeCommand<vscode.Location[]>("vscode.executeDefinitionProvider", bios.uri, procedure);
    assert.equal(procedureDefinitions[0].uri.fsPath, configuredBios);
    assert.equal(procedureDefinitions[0].range.start.line, 1);
    assert.equal(procedureDefinitions[0].range.start.character, 6);
    assert.equal(procedureDefinitions[0].range.end.character, 6 + "InverseCapitalsOn".length);
    const configuredDocument = await vscode.workspace.openTextDocument(vscode.Uri.file(configuredRoot));
    const scopedDefinitions = await vscode.commands.executeCommand<vscode.Location[]>(
        "vscode.executeDefinitionProvider", configuredDocument.uri, new vscode.Position(3, 10));
    assert.equal(scopedDefinitions[0].uri.fsPath, configuredBios);
    assert.equal(scopedDefinitions[0].range.start.line, 7);
    assert.equal(scopedDefinitions[0].range.start.character, 6);
    assert.equal(scopedDefinitions[0].range.end.character, 11);

    // Unsaved configuration edits change diagnostics and addresses without touching the assembly.
    const config = await vscode.workspace.openTextDocument(vscode.Uri.file(path.join(configured, "system.cfg")));
    await vscode.window.showTextDocument(config);
    const replaceConfig = async (value: string): Promise<void> => {
        const edit = new vscode.WorkspaceEdit();
        edit.replace(config.uri, new vscode.Range(config.positionAt(0), config.positionAt(config.getText().length)), value);
        assert.ok(await vscode.workspace.applyEdit(edit));
    };
    await replaceConfig("MEMORY {");
    await until("invalid configuration diagnostic", () =>
        vscode.languages.getDiagnostics(vscode.Uri.file(configuredRoot)).find(item => item.severity === vscode.DiagnosticSeverity.Error));
    await replaceConfig("MEMORY { HIGH: start = $FE20, size = $01E0, file = %O; }\nSEGMENTS { HIGH: load = HIGH, type = ro; }\n");
    await until("updated configuration address", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", bios.uri, procedure);
        return found.find(item => text(item).includes("InverseCapitalsOn = $FE20"));
    });
    assert.ok(await config.save());
    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");

    // A change on disk is picked up even when the configuration was never opened.
    const diskRoot = path.join(diskFolder, "disk.asm");
    const diskConfig = path.join(diskFolder, "disk.cfg");
    const diskBios = path.join(diskFolder, "diskBios.asm");
    const diskConfiguration = (address: string): string =>
        `MEMORY { HIGH: start = $${address}, size = $0080, file = %O; }\nSEGMENTS { HIGH: load = HIGH, type = ro; }\n`;
    fs.writeFileSync(diskRoot, ".section HIGH\n.include \"diskBios.asm\"\n");
    fs.writeFileSync(diskConfig, diskConfiguration("FE60"));
    fs.writeFileSync(diskBios, ".proc DiskEntry\n    rts\n.endproc\n");
    const diskDocument = await vscode.workspace.openTextDocument(vscode.Uri.file(diskBios));
    await vscode.window.showTextDocument(diskDocument);
    const diskPosition = new vscode.Position(0, 7);
    await until("initial disk configuration address", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", diskDocument.uri, diskPosition);
        return found.find(item => text(item).includes("DiskEntry = $FE60"));
    });
    fs.writeFileSync(diskConfig, diskConfiguration("FE80"));
    await until("disk configuration address", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", diskDocument.uri, diskPosition);
        return found.find(item => text(item).includes("DiskEntry = $FE80"));
    });

    // An assembly with errors still finds its procedure; an unrelated native name cannot resolve to INVERS.
    fs.mkdirSync(broken, { recursive: true });
    const brokenRoot = path.join(broken, "system.asm");
    const brokenBios = path.join(broken, "Bios.asm");
    fs.writeFileSync(brokenRoot, ".org $6000\n.include \"Bios.asm\"\n    jsr InverseCapitalsMissing\n    jsr Outer::Inner\n");
    fs.writeFileSync(brokenBios,
        ";; Shows capitals inverse.\n.proc InverseCapitalsOn\n    rts\n.endproc\n.scope Outer\n.proc Inner\n    rts\n.endproc\n.endscope\n");
    const brokenDocument = await vscode.workspace.openTextDocument(vscode.Uri.file(brokenRoot));
    await vscode.window.showTextDocument(brokenDocument);
    await until("broken assembly diagnostics", () => {
        const found = vscode.languages.getDiagnostics(brokenDocument.uri);
        return found.some(diagnostic => diagnostic.message.includes("InverseCapitalsMissing")) ? found : undefined;
    });
    const missing = new vscode.Position(2, brokenDocument.lineAt(2).text.indexOf("InverseCapitalsMissing") + 1);
    const missingDefinitions = await vscode.commands.executeCommand<vscode.Location[]>("vscode.executeDefinitionProvider", brokenDocument.uri, missing);
    assert.deepEqual(missingDefinitions, [], "A native name must not resolve to the SDK's six-character INVERS.");

    const brokenBiosDocument = await vscode.workspace.openTextDocument(vscode.Uri.file(brokenBios));
    await vscode.window.showTextDocument(brokenBiosDocument);
    const brokenProcedure = new vscode.Position(1, brokenBiosDocument.lineAt(1).text.indexOf("InverseCapitalsOn") + 1);
    const brokenHover = await until("procedure hover after an error", async () => {
        const found = await vscode.commands.executeCommand<vscode.Hover[]>("vscode.executeHoverProvider", brokenBiosDocument.uri, brokenProcedure);
        return found.find(item => text(item).includes("(label) InverseCapitalsOn"));
    });
    assert.match(text(brokenHover), /Shows capitals inverse/);
    const brokenDefinitions = await vscode.commands.executeCommand<vscode.Location[]>(
        "vscode.executeDefinitionProvider", brokenBiosDocument.uri, brokenProcedure);
    assert.equal(brokenDefinitions[0].uri.fsPath, brokenBios);
    assert.equal(brokenDefinitions[0].range.start.character, 6);
    const brokenScopedDefinitions = await vscode.commands.executeCommand<vscode.Location[]>(
        "vscode.executeDefinitionProvider", brokenDocument.uri, new vscode.Position(3, 10));
    assert.equal(brokenScopedDefinitions[0].uri.fsPath, brokenBios);
    assert.equal(brokenScopedDefinitions[0].range.start.line, 5);
    assert.equal(brokenScopedDefinitions[0].range.start.character, 6);
    assert.equal(brokenScopedDefinitions[0].range.end.character, 11);

    await vscode.commands.executeCommand("workbench.action.closeActiveEditor");
}
