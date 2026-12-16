// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { isAdapterClosedError } from "../adapterError";

test("the error VS Code raises when the host's output closes is recognized", () => {
    assert.equal(isAdapterClosedError(new Error("read error")), true);
});

test("other errors are not recognized", () => {
    assert.equal(isAdapterClosedError(new Error("write EPIPE")), false);
    assert.equal(isAdapterClosedError(new Error("read error: ECONNRESET")), false);
    assert.equal(isAdapterClosedError("read error"), false);
    assert.equal(isAdapterClosedError(undefined), false);
});
