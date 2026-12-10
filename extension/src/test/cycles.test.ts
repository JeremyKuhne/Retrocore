// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { cycleCounts, groupCycleLines, SessionCycles } from "../cycles";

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

test("a clear's reply gives way to counts the session sent after the clear, which can come first", () => {
    const counts = new SessionCycles<string>();
    const before = { lines: [{ path: "a.s", line: 1, cycles: 2 }], calls: [], at: 100 };
    const reply = { lines: [], calls: [], at: 150 };
    const after = { lines: [{ path: "a.s", line: 1, cycles: 3 }], calls: [], at: 200 };
    counts.set("a", before);
    counts.clearAsked("a");
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), reply, "counts from before the clear give way to it");
    counts.clearAsked("a");
    counts.set("a", after);
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), after, "counts sent after the clear, coming first, are kept");
    counts.clearAsked("a");
    counts.set("a", { ...before, at: 150 });
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), reply, "counts from the clear's own cycle are the cleared ones");

    // A restored machine's cycle count can be past the reply's in counts from before the clear was asked.
    counts.set("a", { ...after, at: 900 });
    counts.clearAsked("a");
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), reply, "counts from before the clear was asked give way whatever their count");
    counts.clearAsked("b");
    counts.cleared("b", { lines: [], calls: [] });
    assert.deepEqual(counts.get("b"), { lines: [], calls: [] }, "a session with none takes the reply's");
});

test("a body's counts are its valid lines and calls, and the machine's cycle count", () => {
    assert.deepEqual(cycleCounts({ lines: [{ path: "a.s", line: 1, cycles: 2 }], calls: "no", cycles: 7 }),
        { lines: [{ path: "a.s", line: 1, cycles: 2 }], calls: [], at: 7 });
    assert.deepEqual(cycleCounts({ lines: [{ path: "a.s", line: 0, cycles: 2 }] }), { lines: [], calls: [] });
    assert.deepEqual(cycleCounts(undefined), { lines: [], calls: [] });
});

test("overlapping clears each give way only to counts sent since the reply before", () => {
    const counts = new SessionCycles<string>();
    const reply1 = { lines: [], calls: [], at: 150 };
    const reply2 = { lines: [], calls: [], at: 250 };
    const between = { lines: [{ path: "a.s", line: 1, cycles: 5 }], calls: [], at: 200 };
    const late = { lines: [{ path: "a.s", line: 1, cycles: 6 }], calls: [], at: 300 };
    counts.clearAsked("a");
    counts.set("a", between);
    counts.clearAsked("a");
    counts.cleared("a", reply1);
    assert.deepEqual(counts.get("a"), between, "counts past the first reply, sent while it was asked, stay");
    counts.set("a", late);
    counts.cleared("a", reply2);
    assert.deepEqual(counts.get("a"), late, "counts past the second reply, sent since the first, stay");

    counts.clearAsked("a");
    counts.clearAsked("a");
    counts.set("a", between);
    counts.cleared("a", reply1);
    counts.cleared("a", reply2);
    assert.deepEqual(counts.get("a"), reply2, "counts sent before the first reply give way to the second's, which comes after them");

    counts.clearAsked("a");
    counts.clearAsked("a");
    counts.cleared("a", reply1);
    counts.cleared("a", reply2);
    assert.deepEqual(counts.get("a"), reply2, "with nothing sent between, each reply takes over");
});

test("a failed clear and a session's end leave no clear in flight", () => {
    const counts = new SessionCycles<string>();
    const reply = { lines: [], calls: [], at: 150 };
    const old = { lines: [{ path: "a.s", line: 1, cycles: 5 }], calls: [], at: 900 };
    counts.clearAsked("a");
    counts.set("a", old);
    counts.clearFailed("a");
    counts.clearAsked("a");
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), reply, "counts sent while a failed clear was asked do not outlast the next");

    // The first of two clears failing, counts sent before it give way to the second's reply.
    counts.clearAsked("a");
    counts.clearAsked("a");
    counts.set("a", old);
    counts.clearFailed("a");
    counts.cleared("a", reply);
    assert.deepEqual(counts.get("a"), reply);

    counts.clearAsked("b");
    counts.clear("b");
    counts.cleared("b", reply);
    assert.deepEqual(counts.get("b"), { lines: [], calls: [] }, "a reply after the session ended adds nothing");
});
