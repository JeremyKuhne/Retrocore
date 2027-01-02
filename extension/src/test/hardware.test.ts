// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

import * as assert from "node:assert/strict";
import { test } from "node:test";
import { cardsFor, changesFrom, fingerprint, firstCards, fitting, group, printersByCard, restorable, type HardwareRow } from "../hardware";

const row = (id: string, devices: string[] = []): HardwareRow => ({ id, name: id, value: "", description: "", devices });

test("each device sits under the row that claims it, in the rows' order, empty slots included", () => {
    const devices = [{ id: "disk1" }, { id: "disk2" }, { id: "blockController" }];
    const grouped = group(
        [row("model"), row("slot5"), row("slot6", ["disk1", "disk2"]), row("slot7", ["blockController"])], devices);
    assert.deepEqual(grouped.rows.map(entry => [entry.row.id, entry.devices.map(device => device.id)]), [
        ["model", []], ["slot5", []], ["slot6", ["disk1", "disk2"]], ["slot7", ["blockController"]]
    ]);
    assert.deepEqual(grouped.loose, []);
});

test("devices no row claims, or a host without hardware rows, are listed on their own", () => {
    assert.deepEqual(group(undefined, [{ id: "cassette" }]), { rows: [], loose: [{ id: "cassette" }] });
    const grouped = group([row("disk", ["disk0", "missing"])], [{ id: "disk0" }, { id: "cassette" }]);
    assert.deepEqual(grouped.rows[0].devices, [{ id: "disk0" }], "an id with no device is skipped");
    assert.deepEqual(grouped.loose, [{ id: "cassette" }]);
});

const grapplers = ["Grappler+ and Epson MX-80", "Grappler+ and Epson FX-80", "Grappler+ and Epson JX-80",
    "Grappler+ and Epson FX-850", "Grappler+ and Star Gemini-10X", "Grappler+ and Okidata Microline 80",
    "Grappler+ and Okidata Microline 82A", "Grappler+ and Okidata Microline 83A", "Grappler+ and Centronics 779",
    "Grappler+ and Radio Shack DMP-100"];

test("the Mockingboard is offered only for slot 4, and Disk II, mouse, ProFile, SCSI, 3.5 controller, serial, printer and SoftCard cards for any free slot", () => {
    assert.deepEqual(cardsFor("slot4").map(card => card.label), [
        "Disk II controller", "Disk II controller, 13-sector", "Mockingboard", "Mouse card", "ProFile interface card",
        "Apple II SCSI Card", "3.5 disk controller", "3.5 disk controller, Apple's firmware", "Super Serial Card", "Super Serial Card and ImageWriter", "Super Serial Card and ImageWriter II",
        "Grappler+", ...grapplers, "Z80 SoftCard"
    ]);
    assert.deepEqual(cardsFor("slot5").map(card => card.label), [
        "Disk II controller", "Disk II controller, 13-sector", "Mouse card", "ProFile interface card", "Apple II SCSI Card", "3.5 disk controller",
        "3.5 disk controller, Apple's firmware", "Super Serial Card", "Super Serial Card and ImageWriter", "Super Serial Card and ImageWriter II", "Grappler+", ...grapplers, "Z80 SoftCard"
    ]);
    assert.deepEqual(cardsFor("slot5").find(card => card.label === "Z80 SoftCard")?.args, { action: "addSoftCard" });
    assert.deepEqual(cardsFor("slot3").filter(card => cardsFor("slot5").every(other => other.label !== card.label)).map(card => card.label),
        ["Videx Videoterm"], "only slot 3 takes the Videoterm");
    assert.deepEqual(cardsFor("slot0").map(card => card.label), ["Language card", "Firmware card"],
        "slot 0 takes the language and firmware cards");
});

test("the Apple IIgs's slots are offered Disk II, Mockingboard, ProFile, SCSI, 3.5 controller, serial and printer cards", () => {
    for (const slot of ["slot1", "slot4", "slot7"]) {
        assert.deepEqual(cardsFor(slot, "apple2gs").map(card => card.label), [
            "Disk II controller", "Disk II controller, 13-sector", "Mockingboard", "ProFile interface card",
            "Apple II SCSI Card", "3.5 disk controller, Apple's firmware", "Super Serial Card", "Super Serial Card and ImageWriter", "Super Serial Card and ImageWriter II", "Grappler+", ...grapplers
        ]);
    }
});

test("Add Card lists the printers as one entry, which opens them by the card each comes on", () => {
    const first = firstCards(cardsFor("slot1"));
    assert.deepEqual(first.map(entry => entry.label), [
        "Printer", "Disk II controller", "Disk II controller, 13-sector", "Mouse card", "ProFile interface card", "Apple II SCSI Card",
        "3.5 disk controller", "3.5 disk controller, Apple's firmware", "Super Serial Card", "Grappler+", "Z80 SoftCard"
    ]);
    const printer = first[0];
    assert.ok("printers" in printer);
    assert.equal(printer.detail, "12 to choose from; its card comes with it");
    const groups = printersByCard(printer.printers);
    assert.deepEqual(groups.map(group => [group.on, group.cards.length]), [["Super Serial Card", 2], ["Grappler+", 10]]);
    for (const { on, cards } of groups) {
        for (const card of cards) assert.equal(card.label, `${on} and ${card.printer?.name}`);
    }
    assert.deepEqual(firstCards(cardsFor("slot0")), cardsFor("slot0"), "a slot that takes no printer has no such entry");
});

test("the Apple III's slots are offered the ProFile card and the SoftCard ///", () => {
    assert.deepEqual(cardsFor("slot4", "apple3").map(card => card.label), ["ProFile interface card", "SoftCard ///"]);
    assert.deepEqual(cardsFor("slot1", "apple3").find(card => card.label === "SoftCard ///")?.args, { action: "addSoftCard3" });
    assert.ok(!cardsFor("slot5").some(card => card.label === "SoftCard ///"), "the Apple II takes its own SoftCard");
    assert.deepEqual(cardsFor("serial8", "c64").map(card => card.args), [{ action: "add1541" }, { action: "add1581" }],
        "the 64 takes the 1541 and the 1581, not the 1540 timed for the VIC-20");
    assert.deepEqual(cardsFor("serial11", "vic20").map(card => card.args), [{ action: "add1541" }, { action: "add1540" }]);
    assert.deepEqual(cardsFor("serial9", "c128").map(card => card.args), [{ action: "add1571" }, { action: "add1541" }, { action: "add1581" }],
        "the 128 takes its own 1571 and the 64's drives");
});

test("the PET's Add Card offers D67 for the 4040 and 2040, but serial drives do not", () => {
    const pet = cardsFor("ieee8", "pet");
    assert.deepEqual(pet.map(card => card.args.action), ["add4040", "add2040"]);
    assert.equal(pet[0].detail, "Commodore's DOS 2.0 drive on the IEEE-488 bus; insert .d64, .d67 or .g64 disks");
    assert.match(pet[1].detail, /\.d67, \.d64 or \.g64/);
    const vic20 = cardsFor("serial8", "vic20");
    const c64 = cardsFor("serial8", "c64");
    assert.equal(vic20.length, 2);
    assert.equal(c64.length, 2);
    assert.ok(vic20.every(card => !card.detail.includes(".d67")));
    assert.ok(c64.every(card => !card.detail.includes(".d67")));
});

test("a saved machine comes back only while the launch's hardware options are the ones it was saved under", () => {
    const launch = { name: "IIe", machine: "apple2", diskImage: "a.dsk", stopOnEntry: true };
    const saved = { fingerprint: fingerprint(launch), configuration: { cards: { "4": "mockingboard" } } };
    assert.deepEqual(restorable(saved, { ...launch, stopOnEntry: false, program: "other.bin" }), saved.configuration,
        "options other than hardware do not matter");
    assert.equal(restorable(saved, { ...launch, diskImage: "b.dsk" }), undefined, "a new diskImage starts afresh");
    assert.equal(restorable(saved, { ...launch, mockingboard: true }), undefined, "so does a new hardware option");
    assert.equal(restorable(saved, { ...launch, softCard: 4 }), undefined, "and a SoftCard");
    const softCard = { ...launch, softCard: 4 };
    const withSoftCard = { fingerprint: fingerprint(softCard), configuration: { cards: { "4": "softCard", "6": "diskII16" } } };
    assert.deepEqual(restorable(withSoftCard, softCard), withSoftCard.configuration, "a machine with a SoftCard comes back as saved");
    assert.equal(restorable(undefined, launch), undefined);

    // An Altair's saved cassette belongs to the 88-ACR and the terminal board it was saved with.
    const altair = { machine: "altair" };
    const tape = { fingerprint: fingerprint(altair), configuration: { media: { cassette: { path: "a.tap", writeProtected: true } } } };
    assert.deepEqual(restorable(tape, altair), tape.configuration);
    assert.equal(restorable(tape, { ...altair, cassetteInterface: false }), undefined, "without the 88-ACR it starts afresh");
    assert.equal(restorable(tape, { ...altair, console: "sio" }), undefined, "so it does on the other terminal board");

    // Options added since saved machines began leave a launch without them with the fingerprint it always had: the
    // first 45 options, one by one.
    const original = [
        "machine", "model", "romDirectory", "rom", "revision", "ramKilobytes", "expansionInterface",
        "diskController", "lowercase", "characterGenerator", "doubler", "cassette", "disks", "diskImage", "dos",
        "dosYear", "diskSectors", "diskBootRom", "diskSequencerRom", "sequencerLayout", "mockingboard", "mouse",
        "proFiles", "disk35", "disk35Images", "sound", "slot0", "monitor", "boardRevision", "firmwareCardRoms",
        "programmersAid", "softCard", "softCard3", "cassetteInterface", "console", "basicRevision", "cassette1",
        "cassette2", "diskUnits", "diskModel", "driveRomDirectory", "proms", "project", "target", "retrocoreTarget"
    ];
    // Without retrocoreTarget, which stands in for a project launch's project and target.
    const every = Object.fromEntries(original.slice(0, -1).map(option => [option, option]));
    assert.equal(fingerprint(every), JSON.stringify([...original.slice(0, -1), null]), "each original option in its place");
    assert.equal(fingerprint({ machine: "pet" }), JSON.stringify(["pet", ...Array(44).fill(null)]));
    assert.notEqual(fingerprint({ machine: "pet", roms: "sdk" }), fingerprint({ machine: "pet" }));
    const lisa = { machine: "lisa", profileSize: "5MB", profile: "A.dc42", floppyDrive: "400K" };
    const savedLisa = { fingerprint: fingerprint(lisa), configuration: { media: { profile: { path: "A.dc42" } } } };
    assert.deepEqual(restorable(savedLisa, lisa), savedLisa.configuration);
    assert.equal(restorable(savedLisa, { ...lisa, profile: "B.dc42" }), undefined, "a different ProFile image starts afresh");
    assert.equal(restorable(savedLisa, { ...lisa, floppyDrive: "800K" }), undefined, "a different Lisa floppy starts afresh");

    // A Macintosh's saved machine belongs to the drives it was saved with.
    const mac = { machine: "mac128k", externalDrive: true };
    const savedMac = { fingerprint: fingerprint(mac), configuration: { media: { disk2: { path: "A.dc42" } } } };
    assert.deepEqual(restorable(savedMac, mac), savedMac.configuration);
    assert.equal(restorable(savedMac, { ...mac, externalDrive: false }), undefined, "without the external drive it starts afresh");
    const plus = { machine: "macplus", hardDisks: ["A.img"] };
    const savedPlus = { fingerprint: fingerprint(plus), configuration: { media: { scsi0: { path: "A.img" } } } };
    assert.deepEqual(restorable(savedPlus, plus), savedPlus.configuration);
    assert.equal(restorable(savedPlus, { ...plus, hardDisks: ["B.img"] }), undefined, "another hard disk starts afresh");

    // A 64's saved machine belongs to the cartridge it was saved with.
    const c64 = { machine: "c64", cartridge: "a.crt" };
    const saved64 = { fingerprint: fingerprint(c64), configuration: { cards: { "8": "1541" } } };
    assert.deepEqual(restorable(saved64, c64), saved64.configuration);
    assert.equal(restorable(saved64, { ...c64, cartridge: "b.crt" }), undefined, "another cartridge starts afresh");
    assert.equal(restorable(saved64, { ...c64, cartridgeUltimax: true }), undefined);

    // A Dragon's belongs to its disk controller's DOS, which fits the controller by itself.
    const dragon = { machine: "dragon", dragonDos: "dragondos" };
    const savedDragon = { fingerprint: fingerprint(dragon), configuration: { media: { disk0: { path: "a.vdk" } } } };
    assert.deepEqual(restorable(savedDragon, dragon), savedDragon.configuration);
    assert.equal(restorable(savedDragon, { machine: "dragon" }), undefined, "without its DOS it starts afresh");
    assert.equal(restorable(savedDragon, { ...dragon, dosRom: "ddos40.rom" }), undefined, "another DOS starts afresh");

    // A Color Computer's belongs to its serial ports: the cable, the rate and whether the RS-232 Pak is fitted.
    const coco = { machine: "coco" };
    const savedCoco = { fingerprint: fingerprint(coco), configuration: { media: {} } };
    assert.deepEqual(restorable(savedCoco, coco), savedCoco.configuration);
    assert.equal(restorable(savedCoco, { ...coco, rs232Pak: true }), undefined, "the pak starts afresh");
    assert.equal(restorable(savedCoco, { ...coco, serialCable: "line" }), undefined);
    assert.equal(restorable(savedCoco, { ...coco, serialBaud: 1200 }), undefined);
    assert.equal(restorable(savedCoco, { ...coco, multiPak: { slots: [null, null, null, "diskController"] } }), undefined,
        "a Multi-Pak starts afresh");

    // An Atari's belongs to its right cartridge and the BASIC in its left slot.
    const atari = { machine: "atari800", model: "atari800" };
    const atariFingerprint = JSON.stringify(["atari800", "atari800", ...Array(43).fill(null)]);
    assert.equal(fingerprint(atari), atariFingerprint, "a launch without them keeps its old fingerprint");
    assert.equal(fingerprint({ ...atari, basicCartridge: "c" }), atariFingerprint,
        "and so does one that gives BASIC C by name");
    const cartridge = { ...atari, cartridge: "star.rom" };
    assert.equal(fingerprint({ ...cartridge, basicCartridge: "none" }), fingerprint(cartridge),
        "Start Machine's cartridge launch, which takes BASIC out by name, keeps its old fingerprint too");
    const both = { ...atari, rightCartridge: "right.rom", basicCartridge: "b" };
    const savedAtari = { fingerprint: fingerprint(both), configuration: { media: {} } };
    assert.deepEqual(restorable(savedAtari, { ...both }), savedAtari.configuration, "the same cartridges restore it");
    assert.equal(restorable(savedAtari, { ...both, rightCartridge: "other.rom" }), undefined,
        "another right cartridge starts afresh");
    assert.equal(restorable(savedAtari, { ...both, basicCartridge: "a" }), undefined, "so does another BASIC");
    assert.equal(restorable(savedAtari, { ...both, basicCartridge: "none" }), undefined, "or none");
    assert.equal(restorable(savedAtari, { ...atari, basicCartridge: "b" }), undefined,
        "or taking the right cartridge out");
    const plain = { fingerprint: fingerprint(atari), configuration: { media: {} } };
    assert.equal(restorable(plain, { ...atari, rightCartridge: "right.rom" }), undefined,
        "a right cartridge starts it afresh");
    assert.equal(restorable(plain, { ...atari, basicCartridge: "none" }), undefined, "so does taking BASIC out");

    // An XL's and XE's default is the BASIC it was sold with, or none with an executable.
    const xl = { machine: "atari800", model: "atari800xl" };
    assert.equal(fingerprint({ ...xl, basicCartridge: "b" }), fingerprint(xl));
    assert.notEqual(fingerprint({ ...xl, basicCartridge: "c" }), fingerprint(xl));
    const xe = { machine: "atari800", model: "atari130xe" };
    assert.equal(fingerprint({ ...xe, basicCartridge: "c" }), fingerprint(xe));
    const xl1200 = { machine: "atari800", model: "atari1200xl", executable: "a.xex" };
    assert.equal(fingerprint({ ...xl1200, basicCartridge: "c" }), fingerprint(xl1200), "the 1200XL's BASIC is a cartridge");
    const program = { ...xe, executable: "a.xex" };
    assert.equal(fingerprint({ ...program, basicCartridge: "none" }), fingerprint(program));
    assert.notEqual(fingerprint({ ...program, basicCartridge: "c" }), fingerprint(program));
});

test("the Model 100 and Tandy 102 restore saved media only for the same TPDD selection", () => {
    for (const model of ["100", "102"]) {
        const bare = { machine: "trs80-model100", model };
        const launch = { ...bare, tpdd: "work.pdd1" };
        const saved = { fingerprint: fingerprint(launch), configuration: { media: { tpdd: { path: "work.pdd1" } } } };
        assert.deepEqual(restorable(saved, { ...launch, stopOnEntry: true }), saved.configuration);
        assert.equal(restorable(saved, { ...launch, tpdd: "other.pdd2" }), undefined, "a different image starts afresh");
        assert.equal(restorable(saved, bare), undefined, "removing the image starts afresh");
        const empty = { fingerprint: fingerprint(bare), configuration: { media: {} } };
        assert.equal(restorable(empty, launch), undefined, "a new image does not restore old saved media");
        assert.equal(fingerprint(bare), JSON.stringify(["trs80-model100", model, ...Array(43).fill(null)]),
            "a launch without TPDD keeps the fingerprint it had before TPDD was listed");
    }
});

test("the TI-99/4A restores a saved machine only with the same expansion box cards and speech", () => {
    const bare = { machine: "ti99-4a" };
    const expanded = { ...bare, memoryExpansion: true };
    const saved = { fingerprint: fingerprint(expanded), configuration: { media: {} } };
    assert.deepEqual(restorable(saved, expanded), saved.configuration);
    assert.equal(restorable(saved, bare), undefined, "taking the expansion away starts afresh");
    const plain = { fingerprint: fingerprint(bare), configuration: { media: {} } };
    assert.equal(restorable(plain, expanded), undefined, "adding the expansion starts afresh");
    const serial = { ...bare, rs232Card: true };
    assert.equal(restorable(plain, serial), undefined, "adding the RS232 card starts afresh");
    assert.equal(restorable(plain, { ...bare, pcodeCard: true }), undefined, "adding the P-Code card starts afresh");
    assert.equal(restorable(plain, { ...bare, speech: true }), undefined, "adding the Speech Synthesizer starts afresh");
});

test("a saved machine's changes are what differs from the launch's own machine", () => {
    const base = { cards: { "0": "languageCard", "4": "empty", "6": "diskII16" }, media: { disk1: null, disk2: null } };
    const saved = {
        cards: { "0": "languageCard", "4": "mockingboard", "6": "diskII16" },
        media: { disk1: { path: "games.dsk", writeProtected: true }, disk2: null }
    };
    assert.deepEqual(changesFrom(saved, base), {
        cards: { "4": "mockingboard" },
        media: { disk1: { path: "games.dsk", writeProtected: true } }
    }, "slot 0 and the empty drive are the launch's own, so a setting can change them");
    assert.deepEqual(changesFrom({ media: { cassette: null } }, { media: {} }), { media: { cassette: null } }, "a drive the base lacks is kept");
    assert.deepEqual(changesFrom(undefined, base), {}, "nothing saved, nothing changed");
});

test("saved media for drives a machine lacks, as Level I lacks disks, is left out of its changes", () => {
    const changes = { cards: {}, media: { cassette: { path: "a.cas" }, drive0: { path: "ldos.dsk" } } };
    assert.deepEqual(fitting(changes, { media: { cassette: null } }), { cards: {}, media: { cassette: { path: "a.cas" } } });
    assert.deepEqual(fitting(changes, { media: { cassette: null, drive0: null } }), changes, "a machine with the drive keeps it");
    assert.deepEqual(fitting(changes, undefined), changes, "a machine not described leaves them as they are");
});

test("a changed display adapter or drives of an IBM PC start its saved machine afresh", () => {
    const pc = { machine: "ibmpc" };
    for (const change of [{ displayAdapter: "ega" }, { cgaVersion: "new" }, { serialPort: "mouse" }, { soundCard: "adlib" }, { midiCard: "mpu401" }, { midiOut: "auto" }, { egaKilobytes: 64 }, { vgaMonitor: "monochrome" }, { model: "5170" }, { model: "clone286" }, { bios: "ibm" }, { biosYear: 1986 }, { biosImage: "bios.bin" }, { processorMegahertz: 8 }, { extendedKilobytes: 512 }, { floppyDrives: "360" }]) {
        assert.notEqual(fingerprint({ ...pc, ...change }), fingerprint(pc), JSON.stringify(change));
    }
});
