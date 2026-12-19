// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { PictureCache } from "../pictures";

const frame = (pixels?: string): Record<string, unknown> => ({
    machine: "apple2", running: true, video: { width: 560, height: 192, pixelFormat: "rgba", ...(pixels === undefined ? {} : { pixels }) }
});

test("a new panel gets the last picture when its first frame has none; an open one does not", () => {
    const cache = new PictureCache();
    const first = frame("AAAA");
    assert.equal(cache.frame(first, false), first, "a frame with pixels passes as it is");
    const still = frame();
    assert.equal(cache.frame(still, false), still, "an open panel already has the picture");
    assert.deepEqual(cache.frame(still, true), frame("AAAA"));
    assert.deepEqual(still, frame(), "the frame itself is not changed");
});

test("a new picture replaces the kept one, and a cache with none adds none", () => {
    const cache = new PictureCache();
    cache.frame(frame("AAAA"), false);
    cache.frame(frame("BBBB"), false);
    assert.deepEqual(cache.frame(frame(), true), frame("BBBB"));
    assert.deepEqual(new PictureCache().frame(frame(), true), frame(), "a session's own cache starts empty");
    assert.equal(cache.frame(undefined, true), undefined, "a body that is not a frame passes as it is");
});

test("a new panel gets each other display's last picture too, as the 128's 80-column screen", () => {
    const cache = new PictureCache();
    const withDisplays = (main?: string, vdc?: string): Record<string, unknown> => ({
        ...frame(main),
        displays: [
            { id: "main", name: "40 columns", kind: "raster" },
            { id: "vdc", name: "80 columns", kind: "raster", video: { width: 640, height: 200, pixelFormat: "rgba", ...(vdc === undefined ? {} : { pixels: vdc }) } }
        ]
    });
    cache.frame(withDisplays("AAAA", "VVVV"), false);
    const still = withDisplays();
    assert.equal(cache.frame(still, false), still, "an open panel keeps its own pictures");
    assert.deepEqual(cache.frame(still, true), withDisplays("AAAA", "VVVV"));
    assert.deepEqual(cache.frame(withDisplays("BBBB"), true), withDisplays("BBBB", "VVVV"), "a frame with the main picture still gets the other");
    const whole = withDisplays("CCCC", "WWWW");
    assert.equal(cache.frame(whole, true), whole, "a whole frame passes as it is");
});
