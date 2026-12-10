// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { HeldMatrixKeys } from "../heldKeys";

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

    // A second Model II gets the keys pressed after the move, and the first its release of those before it.
    held.press("model2", "B");
    assert.equal(held.show("other model2"), "model2");
    held.press("other model2", "C");
    assert.equal(held.release("other model2", "C"), true);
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
