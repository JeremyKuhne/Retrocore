// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.S100;
using Retrocore.Machines.Sol;
using Retrocore.Media.NorthStar;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests for fitting the North Star MDS-A single-density floppy controller on the Sol-20: launch validation, MDC-A4
///  boot PROM loading (combined dump, split 4-bit halves, and SDK fallback), symbol mapping, media speed policy, media
///  lifecycle (atomic save, outside-edit conflict, failed insert preservation, write-protect, capture/restore), and
///  booting real Sol CP/M 2.2, Sol games, and North Star DOS/BASIC disks via <c>EXEC E900</c>.
/// </summary>
[TestClass]
public sealed class SolNorthStarTests
{
    private const string MediaVariable = "RETROCORE_SOL_MEDIA";
    private const string CpmDiskRelativePath = "north-star-sol/CPM22b14-48K-SDC-SOL.NSI";
    private const string DoubleDensityCpmRelativePath = "north-star-sol/CPM-223DQ-48K-SSDD.NSI";
    private const string GamesDiskRelativePath = "north-star-sol/SOLGAMES1-SDC.NSI";
    private const string NsDosArchiveRelativePath = "north-star-sol/nsdos-originals.zip";
    private const string NsDosEntryName = "NS DOS BASIC ser 5378.DSK";

    // MIT-licensed 31-byte North Star DOS Sol console personalization stub from docs/Sol.md ($2900-$291E, sector 13).
    private static readonly byte[] s_solConsoleStub =
    [
        // COUT ($2900, 7 bytes): call SOLOS CharacterOut ($C019), return output char in A, preserve B..L.
        0xC5,             // PUSH B
        0xCD, 0x19, 0xC0, // CALL $C019
        0xC1,             // POP  B
        0x78,             // MOV  A,B
        0xC9,             // RET

        // CIN ($2907, 9 bytes): poll SOLOS CharacterIn ($C01F) until key ready, return 7-bit ASCII.
        0xCD, 0x1F, 0xC0, // CALL $C01F
        0xCA, 0x07, 0x29, // JZ   $2907
        0xE6, 0x7F,       // ANI  $7F
        0xC9,             // RET

        // TINIT ($2910, 1 byte): no-op under SOLOS.
        0xC9,             // RET

        // CONTC ($2911, 14 bytes): non-blocking ^C check -> Z=1 iff ^C, else Z=0.
        0xCD, 0x1F, 0xC0, // CALL $C01F
        0xCA, 0x1C, 0x29, // JZ   $291C (NO_CONTC)
        0xE6, 0x7F,       // ANI  $7F
        0xFE, 0x03,       // CPI  $03
        0xC9,             // RET
        0xF6, 0x01,       // NO_CONTC: ORI $01
        0xC9              // RET
    ];

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-sol-ns-").FullName;

    /// <summary>
    ///  Removes temporary files created by the test.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Sol-20 fits the North Star MDS-A controller via <c>diskController</c> or <c>disks</c>, keeps reset PC at
    ///  <c>$0000</c> with <c>PHANTOM</c> armed, exposes card regions and drives, and rejects invalid combinations.
    /// </summary>
    [TestMethod]
    public void LaunchFitsControllerAndRejectsInvalidCombinations()
    {
        string romDir = WriteSolosFolder();
        string diskPath = WriteBlankDisk("work.nsi");

        using SolDebugTarget byOption = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar"
        });

        byOption.ProgramCounter.Should().Be(0x0000u);
        byOption.Machine.Bus.IsPhantomActive.Should().BeTrue();
        byOption.SdkCardProm.Should().BeTrue("no North Star PROM dump was placed in romDirectory");
        byOption.Machine.Cards.Should().ContainSingle().Which.Should().BeOfType<NorthStarController>();
        byOption.InstalledDevices.OfType<IDiskDrive>().Select(drive => drive.Id)
            .Should().Equal("northStar1", "northStar2", "northStar3");

        string[] regionNames = [.. byOption.Regions.Select(region => region.Name)];
        regionNames.Should().Contain("North Star empty PROM")
            .And.Contain("North Star PROM")
            .And.Contain("North Star I/O");

        DebugRegion.At(byOption.Regions, 0xE800).Should().NotBeNull();
        DebugRegion.At(byOption.Regions, 0xE900).Should().NotBeNull();
        DebugRegion.At(byOption.Regions, 0xEA00).Should().NotBeNull();
        DebugRegion.At(byOption.Regions, 0xEBFF).Should().NotBeNull();
        HardwareRow diskRow = byOption.Hardware().Single(row => row.Id == "disk");
        diskRow.Value.Should().Be("North Star MDS-A at $E800");
        diskRow.Devices.Should().Equal("northStar1", "northStar2", "northStar3");

        using SolDebugTarget byDisk = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(null, diskPath)
        });

        byDisk.Machine.Cards.Should().ContainSingle().Which.Should().BeOfType<NorthStarController>();
        byDisk.InstalledDevices.Single(device => device.Id == "northStar2").Media.Should().NotBeNull();
        byDisk.InstalledDevices.Single(device => device.Id == "northStar1").Media.Should().BeNull();

        using SolDebugTarget byBool = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = true
        });

        byBool.Machine.Cards.Should().ContainSingle();

        using SolDebugTarget disabled = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "none"
        });

        disabled.Machine.Cards.Should().BeEmpty();
        disabled.Hardware().Single(row => row.Id == "disk").Value.Should().Be("none");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10",
            ["diskController"] = "northStar"
        }).Should().Contain("Sol-10");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10",
            ["disks"] = new JsonArray(diskPath)
        }).Should().Contain("Sol-10");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = false,
            ["disks"] = new JsonArray(diskPath)
        }).Should().Contain("diskController");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "none",
            ["disks"] = new JsonArray(diskPath)
        }).Should().Contain("diskController");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "tarbell"
        }).Should().Contain("northStar, northStarDoubleDensity, helios or none");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar",
            ["disks"] = new JsonArray(diskPath, null, null, null)
        }).Should().Contain("3 drives");
    }

    /// <summary>
    ///  The MDC-A4 boot PROM loads identically from <c>mds-a-boot.bin</c>, split 4-bit inverted halves
    ///  <c>mdc-a4/LE8-20-3.BIN</c> + <c>RE8-20-3.BIN</c>, and the SDK fallback source.
    /// </summary>
    [TestMethod]
    public void BootPromLoadsFromCombinedDumpSplitHalvesAndSdkFallback()
    {
        byte[] expected = AltairSdkModules.AssembleNorthStar().Sections[0].Bytes.ToArray();

        string combinedDir = WriteSolosFolder("combined-roms");
        File.WriteAllBytes(Path.Join(combinedDir, SolDebugTarget.NorthStarDump), expected);
        using (SolDebugTarget fromCombined = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = combinedDir,
            ["diskController"] = "northStar"
        }))
        {
            fromCombined.SdkCardProm.Should().BeFalse();
            ReadProm(fromCombined).Should().Equal(expected);
        }

        string splitDir = WriteSolosFolder("split-roms");
        string mdcDir = Directory.CreateDirectory(Path.Join(splitDir, "mdc-a4")).FullName;
        byte[] high = new byte[NorthStarController.PromSize];
        byte[] low = new byte[NorthStarController.PromSize];
        for (int index = 0; index < NorthStarController.PromSize; index++)
        {
            // Store inverted addresses so the loader recovers expected[index] = (high << 4) | low.
            high[255 - index] = (byte)(expected[index] >> 4);
            low[255 - index] = (byte)(expected[index] & 0x0F);
        }

        File.WriteAllBytes(Path.Join(mdcDir, "le8-20-3.bin"), high);
        File.WriteAllBytes(Path.Join(mdcDir, "re8-20-3.bin"), low);
        using (SolDebugTarget fromSplit = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = splitDir,
            ["diskController"] = "northStar"
        }))
        {
            fromSplit.SdkCardProm.Should().BeFalse();
            ReadProm(fromSplit).Should().Equal(expected);
        }

        string fallbackDir = WriteSolosFolder("fallback-roms");
        using (SolDebugTarget fromSdk = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = fallbackDir,
            ["diskController"] = "northStar"
        }))
        {
            fromSdk.SdkCardProm.Should().BeTrue();
            ReadProm(fromSdk).Should().Equal(expected);
        }

        Action dumpsOnlyMissing = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = fallbackDir,
            ["roms"] = "dumps",
            ["diskController"] = "northStar"
        });

        dumpsOnlyMissing.Should().Throw<MissingRomsException>().WithMessage("*mds-a-boot.bin*");

        // Named romDirectory rejects partial split halves and wrong-sized combined dumps.
        string partialDir = WriteSolosFolder("partial-roms");
        string partialMdc = Directory.CreateDirectory(Path.Join(partialDir, "mdc-a4")).FullName;
        File.WriteAllBytes(Path.Join(partialMdc, "LE8-20-3.BIN"), high);
        Action partialNamed = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = partialDir,
            ["diskController"] = "northStar"
        });

        partialNamed.Should().Throw<ArgumentException>().WithMessage("*RE8-20-3.BIN*");

        // Unnamed user folders with a partial dump are passed over cleanly in favor of the next folder.
        string fallbackValidDir = WriteSolosFolder("fallback-valid-roms");
        byte[] customProm = (byte[])expected.Clone();
        customProm[0xFF] = 0x5A;
        File.WriteAllBytes(Path.Join(fallbackValidDir, SolDebugTarget.NorthStarDump), customProm);
        JsonObject userLaunch = new() { ["roms"] = "auto", ["diskController"] = "northStar" };
        LaunchRoms.WithFolders(userLaunch, [partialDir, fallbackValidDir]);
        using (SolDebugTarget fromUserFallback = SolDebugTarget.Launch(userLaunch))
        {
            fromUserFallback.SdkCardProm.Should().BeFalse();
            ReadProm(fromUserFallback).Should().Equal(customProm);
        }

        // Wrong-size combined dump in a named folder is rejected.
        string badSizeDir = WriteSolosFolder("badsize-roms");
        File.WriteAllBytes(Path.Join(badSizeDir, SolDebugTarget.NorthStarDump), new byte[128]);
        Action badSizeNamed = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = badSizeDir,
            ["diskController"] = "northStar"
        });

        badSizeNamed.Should().Throw<ArgumentException>().WithMessage("*128 bytes*");

        // sol20/mdc-a4 nested layout is discovered too.
        string nestedDir = WriteSolosFolder("nested-roms");
        string nestedMdc = Directory.CreateDirectory(Path.Join(nestedDir, "sol20", "mdc-a4")).FullName;
        File.WriteAllBytes(Path.Join(nestedMdc, "LE8-20-3.BIN"), high);
        File.WriteAllBytes(Path.Join(nestedMdc, "RE8-20-3.BIN"), low);
        using SolDebugTarget fromNested = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = nestedDir,
            ["diskController"] = "northStar"
        });

        fromNested.SdkCardProm.Should().BeFalse();
        ReadProm(fromNested).Should().Equal(expected);
    }

    /// <summary>
    ///  <see cref="SolDebugTarget.AddSdkModules"/> maps <c>NorthStarBoot.asm</c> symbols (<c>Boot</c> at
    ///  <c>$E900</c> and <c>Transfer</c> at <c>$E91E</c>) when the MDS-A controller is fitted.
    /// </summary>
    [TestMethod]
    public void AddSdkModulesMapsNorthStarBootSymbols()
    {
        string romDir = WriteSolosFolder();
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Resolve("Boot", target).Should().Be(NorthStarController.BootAddress);
        debug.Resolve("Transfer", target).Should().Be(0xE91Eu);
    }

    /// <summary>
    ///  <see cref="MediaSpeedPolicy"/> controls <c>FastDisk</c> and reports <see cref="SolDebugTarget.ActiveDisk"/>
    ///  only while the MDS-A motor is running and busy with a populated drive.
    /// </summary>
    [TestMethod]
    public void MediaSpeedPolicyTracksActiveDiskAndFastDisk()
    {
        string romDir = WriteSolosFolder();
        string diskPath = WriteBlankDisk("speed.nsi");
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(diskPath),
            ["fastDisk"] = true
        });

        MediaSpeedPolicy policy = new(target);
        target.ActiveDisk.Should().BeNull();
        policy.Active(tape: false).Should().BeNull();

        NorthStarController card = Fitted(target.Machine);
        card.Read(0xEB90); // Motor on; counts as drive 1 wait when drive 1 holds a disk.
        card.Read(0xEB01); // Select drive 1.
        target.ActiveDisk.Should().BeSameAs(card.Drives[0]);
        policy.Active(tape: false).Should().BeSameAs(card.Drives[0]);
        target.Accelerated.Should().BeTrue();
        policy.DriveAccelerated.Should().BeTrue();

        policy.Set(tape: false, MediaSpeed.Normal);
        target.FastDisk.Should().BeFalse();
        target.Accelerated.Should().BeFalse();
        policy.DriveAccelerated.Should().BeFalse();

        policy.Set(tape: false, MediaSpeed.Fast);
        target.FastDisk.Should().BeTrue();
        target.Accelerated.Should().BeTrue();

        card.Read(0xEB02); // Select empty drive 2 -> no active disk I/O.
        target.ActiveDisk.Should().BeNull();

        // Launch with fastDisk: false must not be overridden by MediaSpeedPolicy.DriveAccelerated.
        using SolDebugTarget slowTarget = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(diskPath),
            ["fastDisk"] = false
        });

        MediaSpeedPolicy slowPolicy = new(slowTarget);
        NorthStarController slowCard = Fitted(slowTarget.Machine);
        slowCard.Read(0xEB90);
        slowCard.Read(0xEB01);
        slowTarget.ActiveDisk.Should().BeSameAs(slowCard.Drives[0]);
        slowTarget.FastDisk.Should().BeFalse();
        slowTarget.Accelerated.Should().BeFalse();
        slowPolicy.DriveAccelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Verifies the media lifecycle contract for mounted <c>.nsi</c> disks: atomic save, outside-edit conflict
    ///  detection, preserving the mounted disk on failed insert, write-protect toggling, and capture/restore.
    /// </summary>
    [TestMethod]
    public void MediaLifecycleHandlesSaveConflictFailedInsertWriteProtectAndCaptureRestore()
    {
        string romDir = WriteSolosFolder();
        string diskPath = WriteBlankDisk("lifecycle.nsi");
        byte[] original = File.ReadAllBytes(diskPath);
        string corruptPath = Path.Join(_folder, "corrupt.nsi");
        File.WriteAllBytes(corruptPath, [0x01, 0x02, 0x03]);

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(diskPath)
        });

        NorthStarDrive drive1 = Fitted(target.Machine).Drives[0];
        NorthStarDisk disk = drive1.Disk ?? throw new AssertFailedException("Expected disk in northStar1.");

        // Failed insert of a corrupt image must leave the existing mounted disk untouched.
        Action badInsert = () => target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "insert",
            ["path"] = corruptPath
        });

        badInsert.Should().Throw<InvalidDataException>();
        drive1.Disk.Should().BeSameAs(disk);
        drive1.Media?.Label.Should().Be(diskPath);

        // Toggle write protection via retro/media.
        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "writeProtect",
            ["writeProtected"] = true
        });

        drive1.Media?.WriteProtected.Should().BeTrue();
        JsonObject captured = MachineConfiguration.Capture(target);

        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "writeProtect",
            ["writeProtected"] = false
        });

        drive1.Media?.WriteProtected.Should().BeFalse();

        // Modify a sector and save atomically back to lifecycle.nsi.
        MutateSector(disk, track: 2, sector: 3, xor: 0xAA);
        disk.IsDirty.Should().BeTrue();
        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "save"
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeFalse();
        byte[] persisted = File.ReadAllBytes(diskPath);
        persisted[(2 * 10 + 3) * 256].Should().Be((byte)(original[(2 * 10 + 3) * 256] ^ 0xAA));

        // Simulate an external edit before another save: host must report conflict and leave external bytes intact.
        byte[] external = (byte[])persisted.Clone();
        external[0] ^= 0x55;
        File.WriteAllBytes(diskPath, external);
        MutateSector(disk, track: 2, sector: 4, xor: 0x77);
        JsonObject conflict = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "save"
        });

        conflict["outcome"]?.GetValue<string>().Should().Be("conflict");
        File.ReadAllBytes(diskPath)[0].Should().Be(external[0]);

        // Dirty-disk eject prompts ("changed"), rejects a stale mountGeneration, then confirmed discard returns "undo".
        JsonObject prompt = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "disk",
            ["drive"] = 1,
            ["action"] = "eject"
        });

        prompt["outcome"]?.GetValue<string>().Should().Be("changed");
        drive1.Disk.Should().BeSameAs(disk);

        Action stale = () => target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "eject",
            ["discard"] = true,
            ["mountGeneration"] = drive1.MountGeneration + 99
        });

        stale.Should().Throw<InvalidOperationException>().WithMessage("*changed*");
        drive1.Disk.Should().BeSameAs(disk);

        JsonObject discarded = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "eject",
            ["discard"] = true,
            ["mountGeneration"] = drive1.MountGeneration
        });

        discarded["outcome"]?.GetValue<string>().Should().Be("discarded");
        string undoToken = discarded["undo"]?.GetValue<string>()
            ?? throw new AssertFailedException("Expected undo token after discarding a dirty disk.");

        drive1.Disk.Should().BeNull();

        JsonObject undone = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "undo",
            ["medium"] = undoToken
        });

        undone["outcome"]?.GetValue<string>().Should().Be("undone");
        drive1.Disk.Should().BeSameAs(disk);
        disk.IsDirty.Should().BeTrue();

        // Capture & Restore brings back the mounted .nsi disk and its lock choice.
        using SolDebugTarget restored = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar"
        });

        MachineConfiguration.Restore(restored, captured).Should().BeEmpty();
        NorthStarDrive restoredDrive = Fitted(restored.Machine).Drives[0];
        restoredDrive.Media?.Label.Should().Be(diskPath);
        restoredDrive.Media?.WriteProtected.Should().BeTrue();
        // Catalog normalization, implied "northStar" for any Sol-20 disks entry, and no Altair MITS refusal on Sol-20.
        CatalogMachine sol20 = MachineCatalog.ById("sol20")
            ?? throw new AssertFailedException("Expected sol20 in MachineCatalog.");

        MachineChoice controllerChoice = sol20.Choices.Single(choice => choice.Option == "diskController");
        JsonObject solBool = new() { ["machine"] = "sol", ["model"] = "sol20", ["diskController"] = true };
        JsonObject solNone = new() { ["machine"] = "sol", ["model"] = "sol20", ["diskController"] = "none" };
        JsonObject solEmpty = new() { ["machine"] = "sol", ["model"] = "sol20", ["diskController"] = "" };
        MachineCatalog.Value(controllerChoice, solBool).Should().Be("northStar");
        MachineCatalog.Value(controllerChoice, solNone).Should().Be(expected: false);
        MachineCatalog.Value(controllerChoice, solEmpty).Should().Be(expected: false);

        JsonObject solZipDisk = new()
        {
            ["machine"] = "sol",
            ["model"] = "sol20",
            ["disks"] = new JsonArray("bundle.zip")
        };

        MachineCatalog.Value(controllerChoice, solZipDisk).Should().Be("northStar");
        MachineCatalog.Refusal(sol20.Label, solZipDisk, controllerChoice, "northStar").Should().BeNull();
        MachineCatalog.StartChoices(sol20).Single(choice => choice.Kind == StartKind.Disk).Detail
            .Should().Be("Puts it in drive 1 of the North Star MDS-A (EXEC E900), MDS-A-D (EXEC E800) for a double-density disk, or Helios II (.raw)");
    }

    /// <summary>
    ///  With staged Sol ROMs and media, confirms the real <c>mds-a-boot.bin</c> and split <c>mdc-a4</c> halves match
    ///  <c>NorthStarBoot.asm</c> byte for byte.
    /// </summary>
    [TestMethod]
    public void StagedMdcA4RomsMatchSdkNorthStarBoot()
    {
        string romDir = RequireStagedRoms();
        byte[] expected = AltairSdkModules.AssembleNorthStar().Sections[0].Bytes.ToArray();
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar"
        });

        target.SdkCardProm.Should().BeFalse();
        ReadProm(target).Should().Equal(expected);

        string splitOnly = Directory.CreateDirectory(Path.Join(_folder, "staged-split")).FullName;
        File.Copy(Path.Join(romDir, "solos.bin"), Path.Join(splitOnly, "solos.bin"));
        string mdcDest = Directory.CreateDirectory(Path.Join(splitOnly, "mdc-a4")).FullName;
        File.Copy(Path.Join(romDir, "mdc-a4", "LE8-20-3.BIN"), Path.Join(mdcDest, "LE8-20-3.BIN"));
        File.Copy(Path.Join(romDir, "mdc-a4", "RE8-20-3.BIN"), Path.Join(mdcDest, "RE8-20-3.BIN"));

        using SolDebugTarget fromHalves = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = splitOnly,
            ["diskController"] = "northStar"
        });

        fromHalves.SdkCardProm.Should().BeFalse();
        ReadProm(fromHalves).Should().Equal(expected);
    }

    /// <summary>
    ///  Boots Sol CP/M 2.2 (<c>CPM22b14-48K-SDC-SOL.NSI</c>) via <c>EXEC E900</c>, runs <c>DIR</c> and
    ///  <c>REN QQ.COM=PIP.COM</c>, and persists the modified disk via <c>retro/media</c> <c>save</c>.
    /// </summary>
    [TestMethod]
    public void SolCpm22BootsRenamesAndSaves()
    {
        string romDir = RequireStagedRoms();
        string source = RequireStagedMedia(CpmDiskRelativePath);
        string tempDisk = Path.Join(_folder, "cpm22-work.nsi");
        File.Copy(source, tempDisk);
        byte[] before = File.ReadAllBytes(tempDisk);

        using SolDebugTarget target = LaunchSolWithDisk(romDir, tempDisk);
        WaitForScreen(target.Machine, ">", seconds: 10);
        TypeText(target.Machine, "EXEC E900\r");
        WaitForScreen(target.Machine, "A>", seconds: 25);

        NorthStarDisk disk = MountedDisk(target);
        disk.IsDirty.Should().BeFalse();

        TypeText(target.Machine, "DIR\r");
        string directory = WaitForScreen(target.Machine, "USERSOL", seconds: 20);
        directory.Should().Contain("PIP");
        WaitForPromptCount(target.Machine, "A>", count: 2, seconds: 20);
        disk.IsDirty.Should().BeFalse();

        TypeText(target.Machine, "REN QQ.COM=PIP.COM\r");
        WaitForPromptCount(target.Machine, "A>", count: 3, seconds: 20);
        TypeText(target.Machine, "DIR QQ.*\r");
        WaitForScreen(target.Machine, "QQ", seconds: 20).Should().Contain("COM");
        disk.IsDirty.Should().BeTrue(Screen(target.Machine));

        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "save"
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeFalse();
        File.ReadAllBytes(tempDisk).Should().NotEqual(before);
    }

    /// <summary>
    ///  Boots <c>SOLGAMES1-SDC.NSI</c> via <c>EXEC E900</c> on a 48 KB Sol-20 and launches a game from <c>A&gt;</c>.
    /// </summary>
    [TestMethod]
    public void SolGames1BootsAndRunsAGame()
    {
        string romDir = RequireStagedRoms();
        string source = RequireStagedMedia(GamesDiskRelativePath);
        string tempDisk = Path.Join(_folder, "solgames1-work.nsi");
        File.Copy(source, tempDisk);

        using SolDebugTarget target = LaunchSolWithDisk(romDir, tempDisk);
        WaitForScreen(target.Machine, ">", seconds: 10);
        TypeText(target.Machine, "EXEC E900\r");
        WaitForScreen(target.Machine, "A>", seconds: 25);

        TypeText(target.Machine, "DIR\r");
        string listing = WaitForScreen(target.Machine, "AIRTRAF", seconds: 20);
        WaitForPromptCount(target.Machine, "A>", count: 2, seconds: 20);
        listing = Screen(target.Machine);
        string game = PickGame(listing);
        TypeText(target.Machine, $"{game}\r");
        Settle(target.Machine, seconds: 6);
        Screen(target.Machine).Should().NotBe(listing, $"expected {game} to run");
        Screen(target.Machine).Trim().Length.Should().BeGreaterThan(20);
    }

    /// <summary>
    ///  Extracts <c>NS DOS BASIC ser 5378.DSK</c> to a temp <c>.nsi</c>, applies the 31-byte MIT Sol console stub from
    ///  <c>docs/Sol.md</c> to the temp copy only, boots via <c>EXEC E900</c>, lists the disk, runs BASIC, evaluates
    ///  <c>PRINT 6*7</c>, saves a program to the disk, and persists via <c>retro/media</c> <c>save</c>.
    /// </summary>
    [TestMethod]
    public void NorthStarDosAndBasicBootWithSolConsoleStubAndSave()
    {
        string romDir = RequireStagedRoms();
        string archivePath = RequireStagedMedia(NsDosArchiveRelativePath);
        string tempDisk = Path.Join(_folder, "nsdos-sol-work.nsi");

        byte[] dosBytes;
        using (ZipArchive archive = ZipFile.OpenRead(archivePath))
        {
            ZipArchiveEntry entry = archive.GetEntry(NsDosEntryName)
                ?? throw new AssertFailedException($"Missing {NsDosEntryName} in {archivePath}.");

            using MemoryStream stream = new();
            using Stream entryStream = entry.Open();
            entryStream.CopyTo(stream);
            dosBytes = stream.ToArray();
        }

        // Apply the 31-byte MIT Sol console stub strictly to the temporary test copy (never in production code).
        s_solConsoleStub.CopyTo(dosBytes, 13 * 256); // Sector 13 -> $2900-$291E.
        dosBytes[0x040D] = 0xC3;
        dosBytes[0x040E] = 0x00;
        dosBytes[0x040F] = 0x29; // JMP COUT  ($2900)
        dosBytes[0x0410] = 0xC3;
        dosBytes[0x0411] = 0x07;
        dosBytes[0x0412] = 0x29; // JMP CIN   ($2907)
        dosBytes[0x0413] = 0xC3;
        dosBytes[0x0414] = 0x10;
        dosBytes[0x0415] = 0x29; // JMP TINIT ($2910)
        dosBytes[0x0416] = 0xC3;
        dosBytes[0x0417] = 0x11;
        dosBytes[0x0418] = 0x29; // JMP CONTC ($2911)
        File.WriteAllBytes(tempDisk, dosBytes);
        byte[] before = (byte[])dosBytes.Clone();

        using SolDebugTarget target = LaunchSolWithDisk(romDir, tempDisk);
        WaitForScreen(target.Machine, ">", seconds: 10);
        TypeText(target.Machine, "EXEC E900\r");
        WaitForScreen(target.Machine, "*", seconds: 25);

        TypeText(target.Machine, "LI\r");
        string listing = WaitForScreen(target.Machine, "BASIC", seconds: 15);
        listing.Should().Contain("DOS");
        WaitForPromptCount(target.Machine, "*", count: 2, seconds: 15);

        NorthStarDisk disk = MountedDisk(target);
        disk.IsDirty.Should().BeFalse();
        TypeText(target.Machine, "CR SOLTEST 4\r");
        WaitForPromptCount(target.Machine, "*", count: 3, seconds: 15);
        TypeText(target.Machine, "LI\r");
        WaitForScreen(target.Machine, "SOLTEST", seconds: 15);
        WaitForPromptCount(target.Machine, "*", count: 4, seconds: 15);

        TypeText(target.Machine, "GO BASIC\r");
        WaitForScreen(target.Machine, "READY", seconds: 25);
        TypeText(target.Machine, "PRINT 6*7\r");
        WaitForScreen(target.Machine, "42", seconds: 15);

        TypeText(target.Machine, "10 PRINT 123\r");
        TypeText(target.Machine, "SAVE SOLTEST\r");
        Settle(target.Machine, seconds: 5);
        disk.IsDirty.Should().BeTrue(Screen(target.Machine));

        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "save"
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeFalse();
        File.ReadAllBytes(tempDisk).Should().NotEqual(before);
    }

    /// <summary>
    ///  Sol-20 fits the North Star MDS-A-D controller with four drives, <c>$E800</c> boot PROM, SDK symbols,
    ///  <c>Hardware()</c> row, <c>ActiveDisk</c> pacing, <c>retro/media</c> lifecycle on drive 4, and dump/fallback
    ///  PROM loading.
    /// </summary>
    [TestMethod]
    public void LaunchFitsDoubleDensityControllerAndEnforcesFourDriveContract()
    {
        string romDir = WriteSolosFolder();
        string ddPath = WriteBlankDoubleDensityDisk("dd-work.nsi");
        byte[] ddOriginal = File.ReadAllBytes(ddPath);
        byte[] expectedProm = AltairSdkModules.AssembleNorthStarDoubleDensity().Sections[0].Bytes.ToArray();

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStarDoubleDensity"
        });

        target.ProgramCounter.Should().Be(0x0000u);
        target.Machine.Bus.IsPhantomActive.Should().BeTrue();
        target.SdkCardProm.Should().BeTrue();
        NorthStarDoubleDensityController card = FittedDoubleDensity(target.Machine);
        target.InstalledDevices.OfType<IDiskDrive>().Select(drive => drive.Id)
            .Should().Equal("northStar1", "northStar2", "northStar3", "northStar4");

        DebugRegion.At(target.Regions, 0xE800)?.Name.Should().Be("North Star PROM");
        DebugRegion.At(target.Regions, 0xE8FF)?.Length.Should().Be(NorthStarDoubleDensityController.PromSize);
        DebugRegion.At(target.Regions, 0xE900)?.Name.Should().Be("North Star I/O");
        DebugRegion.At(target.Regions, 0xEBFF)?.Length.Should().Be(0x300);

        HardwareRow diskRow = target.Hardware().Single(row => row.Id == "disk");
        diskRow.Name.Should().Be("North Star MDS-A-D");
        diskRow.Value.Should().Be("Floppy controller at $E800-$EBFF, 4 5.25-inch drives");
        diskRow.Description.Should().Contain("$E800").And.Contain("EXEC E800").And.Contain("from the SDK's source");
        diskRow.Devices.Should().Equal("northStar1", "northStar2", "northStar3", "northStar4");

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Resolve("Boot", target).Should().Be(NorthStarDoubleDensityController.BootAddress);
        debug.Resolve("ReadBootSector", target).Should().BeInRange(0xE800, 0xE8FF);

        // Insert, writeProtect, mutate, save, dirty-eject prompt, discard, and undo on drive 4.
        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "disk",
            ["drive"] = 4,
            ["action"] = "insert",
            ["path"] = ddPath
        });

        NorthStarDrive drive4 = card.Drives[3];
        NorthStarDisk disk = drive4.Disk ?? throw new AssertFailedException("Expected disk in northStar4.");
        disk.IsDoubleDensity.Should().BeTrue();

        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar4",
            ["action"] = "writeProtect",
            ["writeProtected"] = true
        });

        drive4.Media?.WriteProtected.Should().BeTrue();

        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar4",
            ["action"] = "writeProtect",
            ["writeProtected"] = false
        });

        // ActiveDisk tracks the selected populated drive while busy and motor on.
        target.ActiveDisk.Should().BeNull();
        card.Read(0xEB15); // Motor on
        card.Read(0xEA08); // Select drive 4
        target.ActiveDisk.Should().BeSameAs(drive4);

        MutateDoubleDensitySector(disk, track: 3, sector: 2, xor: 0xAA);
        disk.IsDirty.Should().BeTrue();
        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "disk",
            ["drive"] = 4,
            ["action"] = "save"
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeFalse();
        byte[] savedBytes = File.ReadAllBytes(ddPath);
        savedBytes.Should().HaveCount(NorthStarDisk.DoubleDensityImageBytes);
        savedBytes[(3 * 10 + 2) * 512].Should().Be((byte)(ddOriginal[(3 * 10 + 2) * 512] ^ 0xAA));

        MutateDoubleDensitySector(disk, track: 3, sector: 3, xor: 0x55);
        JsonObject prompt = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar4",
            ["action"] = "eject"
        });

        prompt["outcome"]?.GetValue<string>().Should().Be("changed");
        JsonObject discarded = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar4",
            ["action"] = "eject",
            ["discard"] = true,
            ["mountGeneration"] = drive4.MountGeneration
        });

        discarded["outcome"]?.GetValue<string>().Should().Be("discarded");
        string undoToken = discarded["undo"]?.GetValue<string>()
            ?? throw new AssertFailedException("Expected undo token for northStar4.");

        drive4.Disk.Should().BeNull();
        JsonObject undone = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar4",
            ["action"] = "undo",
            ["medium"] = undoToken
        });

        undone["outcome"]?.GetValue<string>().Should().Be("undone");
        drive4.Disk.Should().BeSameAs(disk);

        // Reject 5 drives and Sol-10.
        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStarDoubleDensity",
            ["disks"] = new JsonArray(ddPath, null, null, null, null)
        }).Should().Contain("4 drives");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10",
            ["diskController"] = "northStarDoubleDensity"
        }).Should().Contain("Sol-10");

        // Boot PROM dump loading: mds-a-d-boot.bin, dpgm-e8-1.bin, roms: dumps missing, wrong size, and roms: sdk.
        string promDir = WriteSolosFolder("dd-prom-roms");
        File.WriteAllBytes(Path.Join(promDir, SolDebugTarget.NorthStarDoubleDensityDump), expectedProm);
        using (SolDebugTarget fromDump = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = promDir,
            ["diskController"] = "northStarDoubleDensity"
        }))
        {
            fromDump.SdkCardProm.Should().BeFalse();
            ReadDoubleDensityProm(fromDump).Should().Equal(expectedProm);
        }

        string partDir = WriteSolosFolder("dd-part-roms");
        File.WriteAllBytes(Path.Join(partDir, "dpgm-e8-1.bin"), expectedProm);
        using (SolDebugTarget fromPart = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = partDir,
            ["diskController"] = "northStarDoubleDensity"
        }))
        {
            fromPart.SdkCardProm.Should().BeFalse();
            ReadDoubleDensityProm(fromPart).Should().Equal(expectedProm);
        }

        using (SolDebugTarget forcedSdk = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = promDir,
            ["roms"] = "sdk",
            ["diskController"] = "northStarDoubleDensity"
        }))
        {
            forcedSdk.SdkCardProm.Should().BeTrue();
            ReadDoubleDensityProm(forcedSdk).Should().Equal(expectedProm);
        }

        Action dumpsMissing = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["roms"] = "dumps",
            ["diskController"] = "northStarDoubleDensity"
        });

        dumpsMissing.Should().Throw<MissingRomsException>().WithMessage("*mds-a-d-boot.bin*");

        string badSizeDir = WriteSolosFolder("dd-badsize-roms");
        File.WriteAllBytes(Path.Join(badSizeDir, SolDebugTarget.NorthStarDoubleDensityDump), new byte[64]);
        Action badSize = () => SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = badSizeDir,
            ["diskController"] = "northStarDoubleDensity"
        });

        badSize.Should().Throw<ArgumentException>().WithMessage("*64 bytes*");
    }

    /// <summary>
    ///  Omitting <c>diskController</c> auto-selects MDS-A-D for a 179,200-byte <c>.nsi</c> image and MDS-A for an
    ///  89,600-byte image; MDS-A-D accepts single-density images while MDS-A refuses double-density ones.
    /// </summary>
    [TestMethod]
    public void AutoDetectsDoubleDensityControllerAndEnforcesDensityRules()
    {
        string romDir = WriteSolosFolder();
        string sdPath = WriteBlankDisk("auto-sd.nsi");
        string ddPath = WriteBlankDoubleDensityDisk("auto-dd.nsi");

        using (SolDebugTarget autoDd = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(ddPath)
        }))
        {
            FittedDoubleDensity(autoDd.Machine).Drives[0].Disk?.IsDoubleDensity.Should().BeTrue();
        }

        using (SolDebugTarget autoSd = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(sdPath)
        }))
        {
            Fitted(autoSd.Machine).Drives[0].Disk?.IsDoubleDensity.Should().BeFalse();
        }

        using (SolDebugTarget sdInDd = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStarDoubleDensity",
            ["disks"] = new JsonArray(sdPath)
        }))
        {
            FittedDoubleDensity(sdInDd.Machine).Drives[0].Disk?.IsDoubleDensity.Should().BeFalse();
        }

        // [null, ddPath], [sdPath, ddPath], [existing.zip, ddPath], and 4 SD disks all select MDS-A-D.
        string zipPath = Path.Join(_folder, "bundle.zip");
        File.WriteAllBytes(zipPath, [0x50, 0x4B, 0x05, 0x06, 0x00, 0x00]);
        using (SolDebugTarget secondSlotDd = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(null, ddPath)
        }))
        {
            FittedDoubleDensity(secondSlotDd.Machine).Drives[1].Disk?.IsDoubleDensity.Should().BeTrue();
        }

        using (SolDebugTarget mixedAuto = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["disks"] = new JsonArray(sdPath, ddPath)
        }))
        {
            FittedDoubleDensity(mixedAuto.Machine).Drives[1].Disk?.IsDoubleDensity.Should().BeTrue();
        }

        SolDebugTarget.ImpliedController([zipPath, ddPath]).Should().Be(SolDebugTarget.NorthStarDoubleDensity);
        SolDebugTarget.ImpliedController([sdPath, sdPath, sdPath, sdPath])
            .Should().Be(SolDebugTarget.NorthStarDoubleDensity);

        // StartFile routes 179,200-byte .nsi to sol20 and keeps 89,600-byte .nsi on altair.
        StartFile.Best(ddPath)?.Machine.Id.Should().Be("sol20");
        StartFile.Best(sdPath)?.Machine.Id.Should().Be("altair");

        // DiskRow copy when no controller is fitted mentions both EXEC E900 and EXEC E800.
        using (SolDebugTarget noController = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir }))
        {
            HardwareRow noneRow = noController.Hardware().Single(row => row.Id == "disk");
            noneRow.Value.Should().Be("none");
            noneRow.Description.Should().Contain("EXEC E900").And.Contain("EXEC E800");
        }

        // Runtime retro/media insert refuses a double-density disk on an MDS-A drive, leaving the SD disk mounted.
        using (SolDebugTarget singleTarget = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar",
            ["disks"] = new JsonArray(sdPath)
        }))
        {
            NorthStarDrive drive1 = Fitted(singleTarget.Machine).Drives[0];
            NorthStarDisk mountedSd = drive1.Disk ?? throw new AssertFailedException("Expected SD disk in northStar1.");
            Action insertDd = () => singleTarget.Requests["retro/media"](new JsonObject
            {
                ["device"] = "northStar1",
                ["action"] = "insert",
                ["path"] = ddPath
            });

            insertDd.Should().Throw<InvalidDataException>().WithMessage("*double density*");
            drive1.Disk.Should().BeSameAs(mountedSd);
        }

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["diskController"] = "northStar",
            ["disks"] = new JsonArray(ddPath)
        }).Should().Contain("double density");

        CatalogMachine sol20 = MachineCatalog.ById("sol20")
            ?? throw new AssertFailedException("Expected sol20 in MachineCatalog.");

        MachineChoice controllerChoice = sol20.Choices.Single(choice => choice.Option == "diskController");
        JsonObject ddConfig = new() { ["machine"] = "sol", ["model"] = "sol20", ["disks"] = new JsonArray(ddPath) };
        JsonObject sdConfig = new() { ["machine"] = "sol", ["model"] = "sol20", ["disks"] = new JsonArray(sdPath) };
        MachineCatalog.Value(controllerChoice, ddConfig).Should().Be("northStarDoubleDensity");
        MachineCatalog.Value(controllerChoice, sdConfig).Should().Be("northStar");

        // OffMachine.WithoutGoneImages preserves northStarDoubleDensity when another disk is DD or when the recovery
        // journal holds a 179,200-byte baseline for the deleted disk.
        string goneDdPath = Path.Join(_folder, "gone-dd.nsi");
        byte[] goneBaseline = new byte[NorthStarDisk.DoubleDensityImageBytes];
        new Random(1979).NextBytes(goneBaseline);
        File.WriteAllBytes(goneDdPath, goneBaseline);
        string journalId = $"test-sol-nsdd-{Guid.NewGuid():N}";
        try
        {
            RecoveryJournal journal = RecoveryJournal.Open(journalId, [])
                ?? throw new InvalidOperationException("The test journal is taken.");

            NorthStarDoubleDensityController tempCard = new(
                AltairSdkModules.AssembleNorthStarDoubleDensity().Sections[0].Bytes.Span,
                SolTiming.ClockHertz);

            NorthStarDrive tempDrive = tempCard.Drives[0];
            (NorthStarDisk tempDisk, NorthStarDiskCodec tempCodec) = NorthStarDiskCodec.LoadAny(goneBaseline);
            tempDrive.Insert(tempDisk, goneDdPath, tempCodec.Format);
            MediaActions.Register(tempDisk, goneDdPath, tempCodec, goneBaseline);
            MutateDoubleDensitySector(tempDisk, track: 1, sector: 0, xor: 0x3C);
            journal.Commit(MediaActions.Journal([tempDrive], journal), close: true);

            File.Delete(goneDdPath);
            List<string> problems = [];
            JsonObject withOtherDd = OffMachine.WithoutGoneImages(
                new JsonObject
                {
                    ["machine"] = "sol",
                    ["model"] = "sol20",
                    ["disks"] = new JsonArray(goneDdPath, ddPath)
                },
                [goneDdPath],
                problems);

            withOtherDd["disks"]?[0].Should().BeNull();
            withOtherDd["diskController"]?.GetValue<string>().Should().Be("northStarDoubleDensity");

            RecoveryJournal reopened = RecoveryJournal.Open(journalId, [])
                ?? throw new InvalidOperationException("The test journal is taken.");

            List<string> journalProblems = [];
            JsonObject fromJournal = OffMachine.WithoutGoneImages(
                new JsonObject
                {
                    ["machine"] = "sol",
                    ["model"] = "sol20",
                    ["disks"] = new JsonArray(goneDdPath)
                },
                reopened,
                journalProblems);

            fromJournal["disks"]?[0].Should().BeNull();
            fromJournal["diskController"]?.GetValue<string>().Should().Be("northStarDoubleDensity");
            reopened.Commit(MediaActions.Journal([tempDrive], reopened), close: true);
        }
        finally
        {
            string kept = Path.Join(RecoveryJournal.Root, journalId);
            if (Directory.Exists(kept)) { Directory.Delete(kept, recursive: true); }
        }
    }

    /// <summary>
    ///  Boots Sol double-density CP/M 2.23DQ (<c>CPM-223DQ-48K-SSDD.NSI</c>) with <c>roms: "sdk"</c> and
    ///  auto-detected MDS-A-D, runs every Altair CP/M check (<c>DIR</c>, clean idle, <c>REN</c>, <c>DIR QQ.*</c>,
    ///  dirty flag), and saves the 179,200-byte image back to disk.
    /// </summary>
    [TestMethod]
    public void SolDoubleDensityCpmBootsAndPassesAltairChecks()
    {
        string source = RequireStagedMedia(DoubleDensityCpmRelativePath);
        string tempDisk = Path.Join(_folder, "cpm223dq-work.nsi");
        File.Copy(source, tempDisk);
        byte[] before = File.ReadAllBytes(tempDisk);
        before.Should().HaveCount(NorthStarDisk.DoubleDensityImageBytes);

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["model"] = "sol20",
            ["ramKilobytes"] = 48,
            ["roms"] = "sdk",
            ["disks"] = new JsonArray(tempDisk)
        });

        target.SdkRoms.Should().BeTrue();
        target.SdkCardProm.Should().BeTrue();
        NorthStarDoubleDensityController card = FittedDoubleDensity(target.Machine);
        NorthStarDisk disk = card.Drives[0].Disk ?? throw new AssertFailedException("Expected disk in northStar1.");
        disk.IsDoubleDensity.Should().BeTrue();

        WaitForScreen(target.Machine, ">", seconds: 10);
        TypeText(target.Machine, "EXEC E800\r");
        WaitForScreen(target.Machine, "A>", seconds: 25);

        TypeText(target.Machine, "DIR\r");
        WaitForScreen(target.Machine, "PIP", seconds: 20).Should().Contain("COM");
        WaitForPromptCount(target.Machine, "A>", count: 2, seconds: 20);
        disk.IsDirty.Should().BeFalse();

        TypeText(target.Machine, "REN QQ.COM=PIP.COM\r");
        WaitForPromptCount(target.Machine, "A>", count: 3, seconds: 20);
        TypeText(target.Machine, "DIR QQ.*\r");
        WaitForScreen(target.Machine, "QQ", seconds: 20).Should().Contain("COM");
        disk.IsDirty.Should().BeTrue(Screen(target.Machine));

        JsonObject saved = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "northStar1",
            ["action"] = "save"
        });

        saved["outcome"]?.GetValue<string>().Should().Be("saved");
        disk.IsDirty.Should().BeFalse();
        byte[] after = File.ReadAllBytes(tempDisk);
        after.Should().HaveCount(NorthStarDisk.DoubleDensityImageBytes);
        after.Should().NotEqual(before);
    }

    private static SolDebugTarget LaunchSolWithDisk(string romDir, string diskPath) =>
        SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol20",
            ["ramKilobytes"] = 48,
            ["disks"] = new JsonArray(diskPath)
        });

    private static NorthStarController Fitted(SolMachine machine) =>
        machine.Cards.OfType<NorthStarController>().Single();

    private static NorthStarDoubleDensityController FittedDoubleDensity(SolMachine machine) =>
        machine.Cards.OfType<NorthStarDoubleDensityController>().Single();

    private static NorthStarDisk MountedDisk(SolDebugTarget target) =>
        Fitted(target.Machine).Drives[0].Disk ?? throw new AssertFailedException("Expected disk in northStar1.");

    private static byte[] ReadProm(SolDebugTarget target)
    {
        NorthStarController card = Fitted(target.Machine);
        byte[] prom = new byte[NorthStarController.PromSize];
        for (int index = 0; index < prom.Length; index++)
        {
            prom[index] = card.Peek((ushort)(NorthStarController.BootAddress + index));
        }

        return prom;
    }

    private static byte[] ReadDoubleDensityProm(SolDebugTarget target)
    {
        NorthStarDoubleDensityController card = FittedDoubleDensity(target.Machine);
        byte[] prom = new byte[NorthStarDoubleDensityController.PromSize];
        for (int index = 0; index < prom.Length; index++)
        {
            prom[index] = card.Peek((ushort)(NorthStarDoubleDensityController.BootAddress + index));
        }

        return prom;
    }

    private static void MutateSector(NorthStarDisk disk, int track, int sector, byte xor)
    {
        byte[] recording = new byte[NorthStarDisk.RecordedBytes];
        disk.ReadRecording(track, sector, recording);
        recording[16] ^= xor;
        recording[16 + 256] = NorthStarDisk.Check(recording.AsSpan(16, 256));
        disk.WriteRecording(track, sector, recording);
    }

    private static void MutateDoubleDensitySector(NorthStarDisk disk, int track, int sector, byte xor)
    {
        byte[] recording = new byte[NorthStarDisk.DoubleDensityRecordedBytes];
        disk.ReadRecording(track, sector, recording);
        recording[33] ^= xor;
        recording[33 + 512] = NorthStarDisk.Check(recording.AsSpan(33, 512));
        disk.WriteRecording(track, sector, recording);
    }

    private static string Refuse(JsonObject args)
    {
        Action launch = () => SolDebugTarget.Launch(args);
        return launch.Should().Throw<ArgumentException>().Which.Message;
    }

    private static string RequireStagedRoms()
    {
        string? romDir = Environment.GetEnvironmentVariable(SolDebugTarget.RomVariable);
        if (string.IsNullOrWhiteSpace(romDir) || !File.Exists(Path.Join(romDir, "solos.bin")))
        {
            Assert.Inconclusive($"Set {SolDebugTarget.RomVariable} to staged Sol ROM dumps.");
        }

        return romDir;
    }

    private static string RequireStagedMedia(string relativePath)
    {
        string? mediaDir = Environment.GetEnvironmentVariable(MediaVariable);
        if (string.IsNullOrWhiteSpace(mediaDir))
        {
            Assert.Inconclusive($"Set {MediaVariable} to staged Sol media.");
        }

        string full = Path.Join(mediaDir, relativePath);
        if (!File.Exists(full))
        {
            Assert.Inconclusive($"Missing staged Sol media file: {full}.");
        }

        return full;
    }

    private static string PickGame(string listing)
    {
        foreach (string candidate in (string[])["CHASE", "AIRTRAF", "ASTEROID", "TICTAC", "QUBIC", "HANGMAN"])
        {
            if (listing.Contains(candidate, StringComparison.OrdinalIgnoreCase))
            {
                return candidate;
            }
        }

        throw new AssertFailedException($"Could not find a known game in SOLGAMES1 directory:\n{listing}");
    }

    private static string WaitForPromptCount(SolMachine machine, string prompt, int count, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            string screen = Screen(machine);
            if (CountOccurrences(screen, prompt) >= count)
            {
                return screen;
            }

            machine.Run((ulong)(SolTiming.ClockHertz / 10));
        }

        string finalScreen = Screen(machine);
        CountOccurrences(finalScreen, prompt).Should().BeGreaterThanOrEqualTo(
            count,
            $"expected at least {count} occurrences of '{prompt}' on screen:\n{finalScreen}");

        return finalScreen;
    }

    private static int CountOccurrences(string text, string value)
    {
        int count = 0;
        int index = 0;
        while ((index = text.IndexOf(value, index, StringComparison.Ordinal)) >= 0)
        {
            count++;
            index += value.Length;
        }

        return count;
    }

    private static string Screen(SolMachine machine) =>
        string.Join('\n', Enumerable.Range(0, SolTiming.ActiveRows).Select(row => machine.Display.Line(row).TrimEnd()))
            .TrimEnd();

    private static string WaitForScreen(SolMachine machine, string text, int seconds)
    {
        for (int tenth = 0; tenth < seconds * 10; tenth++)
        {
            string screen = Screen(machine);
            if (screen.Contains(text, StringComparison.Ordinal))
            {
                return screen;
            }

            machine.Run((ulong)(SolTiming.ClockHertz / 10));
        }

        string finalScreen = Screen(machine);
        finalScreen.Should().Contain(text);
        return finalScreen;
    }

    private static void Settle(SolMachine machine, int seconds) =>
        machine.Run((ulong)SolTiming.ClockHertz * (ulong)seconds);

    private static void TypeText(SolMachine machine, string text)
    {
        foreach (char character in text)
        {
            machine.Keyboard.Type((byte)character);
            machine.Run((ulong)(SolTiming.ClockHertz / 5));
        }
    }

    private string WriteSolosFolder(string name = "roms")
    {
        string romDir = Directory.CreateDirectory(Path.Join(_folder, name)).FullName;
        File.WriteAllBytes(Path.Join(romDir, "solos.bin"), SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray());
        return romDir;
    }

    private string WriteBlankDisk(string fileName)
    {
        string path = Path.Join(_folder, fileName);
        byte[] image = new byte[NorthStarDisk.ImageBytes];
        new Random(1977).NextBytes(image);
        File.WriteAllBytes(path, image);
        return path;
    }

    /// <summary>
    ///  Verifies zipped double-density <c>.nsi</c> images infer MDS-A-D and <see cref="MachineCatalog.Refusal"/>
    ///  rejects switching to single-density MDS-A for double-density disks or more than three drives while still
    ///  allowing MDS-A-D for single-density disks.
    /// </summary>
    [TestMethod]
    public void ZippedDoubleDensityInfersMdsadAndRefusesMdsa()
    {
        string sdPath = WriteBlankDisk("sd-refusal.nsi");
        string ddPath = WriteBlankDoubleDensityDisk("dd-refusal.nsi");
        string zipPath = Path.Join(_folder, "dd-packed.zip");
        using (System.IO.Compression.ZipArchive archive = System.IO.Compression.ZipFile.Open(
            zipPath,
            System.IO.Compression.ZipArchiveMode.Create))
        {
            System.IO.Compression.ZipArchiveEntry entry = archive.CreateEntry("cpm-dd.nsi");
            using Stream stream = entry.Open();
            stream.Write(File.ReadAllBytes(ddPath));
        }

        CatalogMachine sol20 = MachineCatalog.Machines.Single(machine => machine.Id == "sol20");
        MachineChoice diskChoice = sol20.Choices.Single(choice => choice.Option == "diskController");

        JsonObject zipConfig = new() { ["machine"] = "sol", ["disks"] = new JsonArray(zipPath) };
        MachineCatalog.Implied(diskChoice, zipConfig).Should().Be(SolDebugTarget.NorthStarDoubleDensity);
        MachineCatalog.Refusal("Sol-20", zipConfig, diskChoice, AltairDebugTarget.NorthStar)
            .Should().Contain("MDS-A-D");

        JsonObject fourDriveConfig = new() { ["machine"] = "sol", ["disks"] = new JsonArray(sdPath, null, null, null) };
        MachineCatalog.Refusal("Sol-20", fourDriveConfig, diskChoice, AltairDebugTarget.NorthStar)
            .Should().Contain("MDS-A-D");

        JsonObject sdConfig = new() { ["machine"] = "sol", ["disks"] = new JsonArray(sdPath) };
        MachineCatalog.Refusal("Sol-20", sdConfig, diskChoice, SolDebugTarget.NorthStarDoubleDensity)
            .Should().BeNull();
    }

    private string WriteBlankDoubleDensityDisk(string fileName)
    {
        string path = Path.Join(_folder, fileName);
        byte[] image = new byte[NorthStarDisk.DoubleDensityImageBytes];
        new Random(1978).NextBytes(image);
        File.WriteAllBytes(path, image);
        return path;
    }
}
