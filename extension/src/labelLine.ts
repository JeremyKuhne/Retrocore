// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

/**
 * Finds the line of a label's first instruction: the label's own line if code follows it, else the next code line. The
 * label may be indented, as one inside a routine is.
 */
export function labelLine(text: string, label: string): number | undefined {
    const lines = text.split(/\r?\n/);
    const name = label.toUpperCase();
    const index = lines.findIndex(line => {
        const match = /^\s*([A-Za-z_.@][\w.@$%]*):/.exec(line);
        return match !== null && match[1].toUpperCase() === name;
    });
    if (index < 0) return undefined;
    for (let line = index; line < lines.length; line++) {
        const code = (line === index ? lines[line].slice(lines[line].indexOf(":") + 1) : lines[line]).split(";")[0].trim();
        if (code.length === 0 || /^[A-Za-z_.@][\w.@$%]*:$/.test(code)) continue;
        return line;
    }
    return undefined;
}
