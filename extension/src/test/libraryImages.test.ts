// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { libraryPick, libraryPicks, openFilePick, type LibraryImage } from "../libraryImages";

const lode: LibraryImage = {
    library: "Software",
    path: "Games/Broderbund/lode.dsk",
    file: "C:\\Retrocore\\Software\\Games\\Broderbund\\lode.dsk",
    title: "Lode Runner",
    publisher: "Broderbund",
    year: 1983,
    tags: ["game", "puzzle"]
};

test("an image's pick has its title as the label, its folder in the description and its tags in the detail, and inserts its file", () => {
    assert.deepEqual(libraryPick(lode), {
        label: "Lode Runner",
        description: "Software · Games/Broderbund",
        detail: "Broderbund · 1983 · game · puzzle · Games/Broderbund/lode.dsk",
        file: lode.file
    });
});

test("a pick names its side and subtitle, marks an image in the cloud, and takes the developer for a publisher", () => {
    const side: LibraryImage = {
        library: "Masters", path: "ultima.woz", file: "/m/ultima.woz", title: "Ultima", subtitle: "Exodus",
        sideName: "Boot", developer: "Origin", inCloud: true
    };
    assert.deepEqual(libraryPick(side), {
        label: "$(cloud) Ultima: Exodus (Boot)", description: "Masters", detail: "Origin · ultima.woz", file: "/m/ultima.woz"
    });
    assert.equal(libraryPick({ ...side, sideName: undefined, side: "2", inCloud: false }).label, "Ultima: Exodus (Side 2)");
});

test("a library's own item can give any value, and a pick shows only the text it can", () => {
    const odd = { library: "Software", path: "odd.dsk", file: "/s/odd.dsk", title: 3, tags: "game", year: { at: 1983 } } as unknown as LibraryImage;
    assert.deepEqual(libraryPick(odd), { label: "3", description: "Software", detail: "odd.dsk", file: "/s/odd.dsk" });
    const untitled = { library: "Software", path: "Games/odd.dsk", file: "/s/odd.dsk", title: null } as unknown as LibraryImage;
    assert.equal(libraryPick(untitled).label, "odd.dsk");
});

test("the picks start with the open dialog's entry, and there are none without an image", () => {
    assert.deepEqual(libraryPicks([lode]).map(pick => pick.label), [openFilePick.label, "Lode Runner"]);
    assert.equal(libraryPicks([lode])[0].file, undefined);
    assert.deepEqual(libraryPicks([]), []);
    assert.deepEqual(libraryPicks([{ ...lode, file: "" }]), []);
});
