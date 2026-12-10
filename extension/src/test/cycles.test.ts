// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { groupCycleLines, SessionCycles } from "../cycles";

test("cycle decorations group by file and displayed count", () => {
    const groups = groupCycleLines([
        { path: "C:\\Src\\A.asm", line: 1, cycles: 1000 },
        { path: "c:\\src\\a.asm", line: 2, cycles: 4000 },
        { path: "C:\\Src\\A.asm", line: 3, cycles: 999 },
        { path: "C:\\Src\\B.asm", line: 4, cycles: 1000 }
    ]);
    assert.deepEqual(groups.get("c:\\src\\a.asm")?.get(1000)?.map(line => line.line), [1, 2]);
    assert.deepEqual(groups.get("c:\\src\\a.asm")?.get(999)?.map(line => line.line), [3]);
    assert.deepEqual(groups.get("c:\\src\\b.asm")?.get(1000)?.map(line => line.line), [4]);
});

test("each session keeps its own counts, for the editors to show the one the screen shows", () => {
    const counts = new SessionCycles<string>();
    const a = { lines: [{ path: "a.s", line: 1, cycles: 2 }], calls: [] };
    const b = { lines: [{ path: "b.s", line: 3, cycles: 4 }], calls: [{ path: "b.s", line: 3, cycles: 9 }] };
    assert.deepEqual(counts.get("a"), { lines: [], calls: [] }, "a session that sent none has none");
    assert.deepEqual(counts.get(undefined), { lines: [], calls: [] }, "nor does no session");
    counts.set("a", a);
    counts.set("b", b);
    assert.deepEqual(counts.get("a"), a, "another session's counts do not replace a session's own");
    assert.deepEqual(counts.get("b"), b);
    counts.clear("b");
    assert.deepEqual(counts.get("b"), { lines: [], calls: [] }, "cleared or ended, a session has none");
    assert.deepEqual(counts.get("a"), a);
});
