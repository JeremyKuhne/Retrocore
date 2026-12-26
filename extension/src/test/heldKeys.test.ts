// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { HeldMatrixKeys, heldKeyRequest, routeMatrixKey } from "../heldKeys";

test("a key let go goes only to the session it was held down on", () => {
    const held = new HeldMatrixKeys<string>();
    held.press("model2", "A");
    held.press("model2", "REPEAT");
    assert.equal(held.release("model2", "A"), true);
    assert.equal(held.release("model2", "A"), false, "it is up already");
    assert.equal(held.release("c64", "REPEAT"), false, "another session has no Model II key down");
    assert.equal(held.release("model2", "REPEAT"), true);
});

test("moving the screen to another session lets go of the keys held on the one it leaves", () => {
    const held = new HeldMatrixKeys<string>();
    assert.equal(held.show("model2"), undefined, "no keys down");
    held.press("model2", "A");
    assert.equal(held.show("model2"), undefined, "the same session keeps its keys");
    assert.equal(held.show("c64"), "model2", "the keys left down are let go there");
    assert.equal(held.release("c64", "A"), false, "and A's own release sends nothing");
    assert.equal(held.release("model2", "A"), false);
    assert.equal(held.show("model2"), undefined, "nothing is down any more");

    // A second Model II session gets the keys pressed after the move; the first gets a releaseAll for B.
    held.press("model2", "B");
    assert.equal(held.show("other model2"), "model2");
    held.press("other model2", "C");
    assert.equal(held.release("other model2", "B"), false, "B went up on the first");
    assert.equal(held.release("other model2", "C"), true);

    // A session with every key let go has nothing to let go when the screen moves, nor when it closes.
    held.press("model2", "D");
    assert.equal(held.release("model2", "D"), true);
    assert.equal(held.show("c64"), undefined);
    held.press("c64 model2", "F");
    assert.equal(held.show(undefined), "c64 model2", "closing the screen lets go of F");
});

test("a session that ends takes its keys with it", () => {
    const held = new HeldMatrixKeys<string>();
    held.press("model2", "A");
    held.ended("c64");
    assert.equal(held.release("model2", "A"), true, "another session's end changes nothing");
    held.press("model2", "A");
    held.ended("model2");
    assert.equal(held.show("c64"), undefined, "nothing is left to let go");
    assert.equal(held.release("model2", "A"), false);
});

test("only a session showing a machine whose keys are held gets the screen's keys, and a release only the session holding the key", () => {
    const held = new HeldMatrixKeys<string>();
    const down = { key: "A", pressed: true };
    const up = { key: "A", pressed: false };
    assert.equal(routeMatrixKey(held, undefined, "trs80-model2", down), undefined, "no session, as while off");
    assert.equal(routeMatrixKey(held, "c64", "c64", down), undefined, "another machine gets no Model II key");
    assert.equal(routeMatrixKey(held, "c64", "c64", up), undefined);
    assert.equal(routeMatrixKey(held, "model2", "trs80-model2", down), "model2");
    assert.equal(routeMatrixKey(held, "model2", "trs80-model2", up), "model2");
    assert.equal(routeMatrixKey(held, "model2", "trs80-model2", up), undefined, "it is up already");
    assert.equal(routeMatrixKey(held, "iigs", "apple2gs", { key: "55", pressed: true }), "iigs");
    assert.equal(routeMatrixKey(held, "iigs", "apple2gs", { key: "55", pressed: false }), "iigs");

    // A key held as the screen moves goes up on the session it went down on, by releaseAll, and not on the new one.
    routeMatrixKey(held, "model2", "trs80-model2", down);
    assert.equal(held.show("other model2"), "model2");
    assert.equal(routeMatrixKey(held, "other model2", "trs80-model2", up), undefined);
});

test("each machine whose keys are held has its own request", () => {
    assert.deepEqual(heldKeyRequest("trs80-model2", { key: "A", pressed: true }), { command: "trs80m2/key", args: { key: "A", pressed: true } });
    assert.deepEqual(heldKeyRequest("trs80-model2"), { command: "trs80m2/key", args: { releaseAll: true } });
    assert.deepEqual(heldKeyRequest("apple2gs", { key: "55", pressed: true }), { command: "apple2gs/key", args: { code: 55, pressed: true } });
    assert.deepEqual(heldKeyRequest("apple2gs"), { command: "apple2gs/key", args: { releaseAll: true } });
    assert.equal(heldKeyRequest("apple2gs", { key: "REPEAT", pressed: true }), undefined, "a Model II key, as the screen moved");
    assert.deepEqual(heldKeyRequest("mac512k", { key: "55", pressed: true }), { command: "mac/key", args: { code: 55, pressed: true } });
    assert.deepEqual(heldKeyRequest("ibmpc", { key: "59", pressed: true }), { command: "ibmpc/key", args: { code: 59, pressed: true } });
    assert.deepEqual(heldKeyRequest("pcjr", { key: "84", pressed: true }), { command: "ibmpc/key", args: { code: 84, pressed: true } });
    assert.deepEqual(heldKeyRequest("tandy1000", { key: "59", pressed: true }), { command: "tandy1000/key", args: { code: 59, pressed: true } });
    assert.deepEqual(heldKeyRequest("atarist", { key: "98", pressed: true }), { command: "atarist/key", args: { code: 98, pressed: true } });
    assert.deepEqual(heldKeyRequest("alto", { key: "2", pressed: true }), { command: "alto/keyset", args: { code: 2, pressed: true } });
    assert.deepEqual(heldKeyRequest("msx", { key: "24", pressed: true }), { command: "msx/music", args: { code: 24, pressed: true } });
    assert.deepEqual(heldKeyRequest("alto"), { command: "alto/keyset", args: { releaseAll: true } });
    assert.deepEqual(heldKeyRequest("macse"), { command: "mac/key", args: { releaseAll: true } });
    assert.equal(heldKeyRequest("c64"), undefined);
});
