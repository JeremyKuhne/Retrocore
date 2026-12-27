// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { cheatSheetPage, describeLibrary, explainLibrary, fileName, findTitles, type Library, type ListedTitle } from "../libraryTitles";

const title = (name: string, words: string, libraryName = "Games"): ListedTitle =>
    ({ library: `/libraries/${libraryName}`, libraryName, id: name, name, by: "", platforms: [], releases: 1, words });

test("titles are found by every word typed, wherever the library says it", () => {
    const titles = [title("Maze", "Example Software\nCommodore 64\npuzzle"), title("Cave", "Example Software\nVIC-20"), title("DOS 3.3", "Apple II", "Systems")];
    assert.deepEqual(findTitles(titles, "").map(each => each.name), ["Maze", "Cave", "DOS 3.3"]);
    assert.deepEqual(findTitles(titles, " example  64").map(each => each.name), ["Maze"]);
    assert.deepEqual(findTitles(titles, "systems apple").map(each => each.name), ["DOS 3.3"]);
    assert.deepEqual(findTitles(titles, "example apple"), []);
});

test("a library says what machines do with its images", () => {
    const library: Library = { name: "Games", root: "/games", readOnly: false, archive: true };
    assert.equal(describeLibrary(library), "archive");
    assert.equal(describeLibrary({ ...library, archive: false, readOnly: true }), "shared, read-only");
    assert.equal(describeLibrary({ ...library, zip: "/games.zip", readOnly: true }), "pack");
    assert.equal(explainLibrary({ ...library, archive: false }), "Machines save to its images.");
    assert.equal(explainLibrary({ ...library, archive: false, readOnly: true }), "Machines can't save to its images.");
    assert.equal(fileName("Maze/Disk 1/maze.d64"), "maze.d64");
});

test("a cheat sheet's page has no links or forms, and may run and fetch nothing", () => {
    const page = cheatSheetPage('<p>See <a href="https://example.com/">the map</a></p><FORM action="x"><meta http-equiv="refresh"><script>1</script>');
    assert.match(page, /<p>See the map<\/p>1/);
    assert.match(page, /default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'/);
    assert.doesNotMatch(page, /<a |<form|refresh/i);
    // One with no end is text, taking one out makes no other, and many take no long time.
    assert.match(cheatSheetPage('<div>\n<a href="https://example.com/"\n'), /<div>\n&lt;a href/);
    assert.match(cheatSheetPage("<td>1 < 2</td><br/><IMG alt='x'>"), /<td>1 &lt; 2<\/td><br\/><IMG alt='x'>/);
    assert.match(cheatSheetPage("<b\u00a0x>"), /&lt;b/);
    const from = performance.now();
    cheatSheetPage("<div " + "<a ".repeat(300_000) + "<".repeat(300_000) + "a>".repeat(300_000));
    assert.ok(performance.now() - from < 5000);
    assert.doesNotMatch(cheatSheetPage('<div><<a>a href="https://example.com/">the map<<a>/a></div>'), /<a /i);
});
