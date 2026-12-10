// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { movesToActive, showsFrame } from "../displayFollow";

test("with two machines running, the screen stays on one until VS Code makes the other active or it ends", () => {
    assert.equal(showsFrame(undefined, "a", undefined), true, "a screen showing nothing takes the first frame");
    assert.equal(showsFrame("a", "a", "b"), true, "the session shown goes on showing");
    assert.equal(showsFrame("a", "b", "a"), false, "another session's frames do not move it");
    assert.equal(showsFrame("a", "b", undefined), false, "nor while no session is active");
    assert.equal(showsFrame("a", "b", "b"), true, "the session VS Code makes active does");
    assert.equal(showsFrame(undefined, "b", "a"), true, "once the session shown ends, the other's frames show");
});

test("a session ending keeps the screen until it ends, so Machine off shows", () => {
    assert.equal(showsFrame("a", "b", "b", true), false, "the active session's frames wait while the one shown ends");
    assert.equal(showsFrame("a", "a", "b", true), true, "the ending session's own frames still show");
    assert.equal(movesToActive("a", "b", false), true, "VS Code making another active moves the screen");
    assert.equal(movesToActive("a", "b", true), false, "not while the one shown is ending");
    assert.equal(movesToActive(undefined, "b", false), false, "nor while it shows Machine off");
    assert.equal(movesToActive("a", "a", false), false);
    assert.equal(movesToActive("a", undefined, false), false);
});
