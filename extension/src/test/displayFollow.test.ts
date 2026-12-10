// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { showsFrame } from "../displayFollow";

test("with two machines running, the screen stays on one until VS Code makes the other active or it ends", () => {
    assert.equal(showsFrame(undefined, "a", undefined), true, "a screen showing nothing takes the first frame");
    assert.equal(showsFrame("a", "a", "b"), true, "the session shown goes on showing");
    assert.equal(showsFrame("a", "b", "a"), false, "another session's frames do not move it");
    assert.equal(showsFrame("a", "b", undefined), false, "nor while no session is active");
    assert.equal(showsFrame("a", "b", "b"), true, "the session VS Code makes active does");
    assert.equal(showsFrame(undefined, "b", "a"), true, "once the session shown ends, the other's frames show");
});
