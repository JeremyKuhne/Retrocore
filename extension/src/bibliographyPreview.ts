// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as path from "node:path";
import type { Uri } from "vscode";

type RowToken = { map: [number, number] | null; attrSet(name: string, value: string): void };
type TableRowRenderer = (
    tokens: readonly RowToken[],
    index: number,
    options: unknown,
    env: { currentDocument?: Uri },
    renderer: { renderToken(tokens: readonly RowToken[], index: number, options: unknown): string }
) => string;

/** Adds line anchors to bibliography table rows, which Markdown Preview doesn't give them by default. */
export function extendMarkdownIt<T extends { renderer: { rules: { tr_open?: TableRowRenderer } } }>(markdown: T): T {
    const renderRow = markdown.renderer.rules.tr_open;
    markdown.renderer.rules.tr_open = (tokens, index, options, env, renderer) => {
        const row = tokens[index];
        const document = env.currentDocument;
        if (row.map !== null && document?.scheme === "file" && path.basename(document.fsPath) === "Bibliography.md") {
            row.attrSet("id", `L${row.map[0] + 1}`);
        }
        return renderRow === undefined
            ? renderer.renderToken(tokens, index, options)
            : renderRow(tokens, index, options, env, renderer);
    };
    return markdown;
}
