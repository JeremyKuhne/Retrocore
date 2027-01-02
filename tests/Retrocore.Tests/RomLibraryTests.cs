// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The ROM library: the known ROMs and sets, the places their files are found in, and the person's own sets.
/// </summary>
[TestClass]
public sealed class RomLibraryTests
{
    private const string Enhanced = "apple2-iie-enhanced";
    private const string Original = "apple2-iie-original";

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-roms-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Every set of Retrocore's own catalog fills its hardware's sockets with ROMs that fit them, and Retrocore's SDK
    ///  builds each ROM with exactly the hash the catalog gives.
    /// </summary>
    [TestMethod]
    public void TheSdkBuildsEveryKnownRom()
    {
        RomCatalog catalog = RomCatalog.BuiltIn;
        foreach (RomHardware hardware in catalog.Hardware)
        {
            catalog.TryGetSet(hardware.DefaultSet, out _).Should().BeTrue(hardware.Id);
            foreach (RomSet set in catalog.SetsFor(hardware))
            {
                foreach (RomSocket socket in hardware.Sockets)
                {
                    string id = catalog.RomOf(set, socket.Id)?.Id ?? "";
                    if (id.Length == 0 && socket.IsOptional) { continue; }
                    catalog.RomsFor(hardware, socket).Should().Contain(rom => rom.Id == id, $"{set.Id} has it in {socket.Id}");
                }
            }
        }

        foreach ((string model, string set) in ((string, string)[])[("iie", Original), ("iie-enhanced", Enhanced)])
        {
            // The IIe's own set, and both of the Disk II's, which only the SDK is there for.
            foreach (string disk in (string[])["disk2-16", "disk2-13"])
            {
                JsonObject roms = new() { ["sets"] = new JsonObject { ["disk2"] = disk } };
                using Apple2DebugTarget target = Launch(roms, [new(Path: null)], model);
                target.RomSelections.Should().HaveCount(2);
                target.RomSelections[0].Set.Id.Should().Be(set);
                foreach (RomSelection selection in target.RomSelections)
                {
                    foreach (RomChip chip in selection.Chips)
                    {
                        RomKey.Of(selection.Read(chip.Socket.Id)).Should().Be(chip.Rom?.Key, $"{selection.Key} {chip.Socket.Id}");
                    }
                }
            }
        }
    }

    /// <summary>
    ///  A ROM is found by its size and bytes, whatever its file is called, in a folder below or in a <c>.zip</c>; a file
    ///  that changes is no longer that ROM.
    /// </summary>
    [TestMethod]
    public void AFileIsFoundByItsBytes()
    {
        byte[] first = Bytes(0x11), second = Bytes(0x22);
        RomScanner scanner = new(new HashSet<int> { first.Length });
        string below = Path.Join(_folder, "below");
        Directory.CreateDirectory(below);
        string plain = Path.Join(below, "anything.xyz");
        File.WriteAllBytes(plain, first);
        File.WriteAllBytes(Path.Join(_folder, "other-size.bin"), new byte[first.Length + 1]);
        string zip = Path.Join(_folder, "pack.zip");
        using (ZipArchive archive = ZipFile.Open(zip, ZipArchiveMode.Create))
        {
            using Stream entry = archive.CreateEntry("deep/second.rom").Open();
            entry.Write(second);
        }

        scanner.Scan(_folder).Should().HaveCount(2);
        scanner.Find(_folder, RomKey.Of(first))?.Path.Should().Be(plain);
        RomFile packed = scanner.Find(_folder, RomKey.Of(second)) ?? throw new AssertFailedException("The .zip's ROM wasn't found.");
        packed.Entry.Should().Be("deep/second.rom");
        RomScanner.ReadBytes(packed).Should().Equal(second);

        File.WriteAllBytes(plain, second);
        File.SetLastWriteTimeUtc(plain, File.GetLastWriteTimeUtc(plain).AddMinutes(1));
        scanner.Find(_folder, RomKey.Of(first)).Should().BeNull();

        // One added since is found without another look being asked for.
        File.WriteAllBytes(Path.Join(_folder, "added.bin"), first);
        scanner.Find(_folder, RomKey.Of(first)).Should().NotBeNull();
    }

    /// <summary>
    ///  Each ROM comes from the first place in the list that has it, and a place that is off isn't looked in.
    /// </summary>
    [TestMethod]
    public void PlacesAreLookedInInOrder()
    {
        byte[] system = SdkModules.BuildRoms(Apple2Model.IIeEnhanced).System.ToArray();
        string file = Path.Join(_folder, "ef.bin");
        File.WriteAllBytes(file, system[0x2000..]);
        RomPlace own = new(_folder), sdk = new(Path: null);

        Sources([own, sdk]).Should().Equal(RomSdkSource.DisplayName, _folder, RomSdkSource.DisplayName);
        Sources([sdk, own]).Should().AllBe(RomSdkSource.DisplayName);
        Sources([new(_folder, IsOn: false), sdk]).Should().AllBe(RomSdkSource.DisplayName);

        Action without = () => Sources([own, new(Path: null, IsOn: false)]);
        string message = without.Should().Throw<MissingRomsException>().Which.Message;
        message.Should().Contain("is missing 2 ROMs").And.Contain("342-0304-A").And.Contain("SHA-256 F5255E59").And.Contain(_folder);
        message.Should().NotContain("342-0303-A");

        IEnumerable<string?> Sources(RomPlace[] places)
        {
            using Apple2DebugTarget target = Launch(roms: null, places);
            return [.. target.RomSelections[0].Chips.Select(chip => chip.Found?.Source)];
        }
    }

    /// <summary>
    ///  A machine's own set and single chips come before the default, a file of the wrong size is refused, and a set or a
    ///  ROM that isn't in the library is missing rather than replaced.
    /// </summary>
    [TestMethod]
    public void AMachineChoosesItsSetAndChips()
    {
        RomSelector selector = Selector(new()
        {
            ["sets"] = new JsonObject
            {
                [Enhanced] = Original,
                ["disk2@5"] = "disk2-13",
            },
            ["chips"] = new JsonObject { [$"{Enhanced}/video"] = "342-0265-A" },
        });

        RomSelection board = selector.Select(Enhanced);
        board.Set.Id.Should().Be(Original);
        board.IsForOther.Should().BeTrue("the set is for the unenhanced IIe");
        board.IsDefault.Should().BeFalse();
        board.Chips.Select(chip => chip.Rom?.Id).Should().Equal("342-0135-B", "342-0134-A", "342-0265-A");
        board.Chips.Select(chip => chip.IsOverride).Should().Equal(false, false, true);
        selector.Select("disk2", slot: 5).Set.Id.Should().Be("disk2-13");
        selector.Select("disk2", slot: 6).Set.Id.Should().Be("disk2-16");

        string tooSmall = Path.Join(_folder, "small.bin");
        File.WriteAllBytes(tooSmall, [1, 2, 3]);
        RomSelection small = Selector(Chips(new JsonObject { ["file"] = tooSmall })).Select(Enhanced);
        small.Missing().Should().Contain("3 bytes").And.Contain("takes 8,192");

        Selector(Chips("no-such-rom")).Select(Enhanced).Missing().Should().Contain("no-such-rom isn't in the ROM library");
        string taken = Path.Join(_folder, "gone.bin");
        Selector(Chips(new JsonObject { ["file"] = taken })).Select(Enhanced).Missing().Should().Contain("is gone");
        JsonObject gone = new() { [Enhanced] = "gone" };
        Selector(new() { ["sets"] = gone }).Select(Enhanced).Missing().Should().Contain("isn't in your ROM library");
        Action unknown = () => selector.Select("toaster");
        unknown.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A set of the person's own takes what it doesn't name from the one it is based on, can be the default, and leaves
    ///  the default to the original when it is deleted.
    /// </summary>
    [TestMethod]
    public void OwnSetsAreKeptAndCanBeTheDefault()
    {
        string path = Path.Join(_folder, "settings", RomSetFile.FileName);
        RomSetFile file = new(path);
        RomCatalog.With(path).Should().BeSameAs(RomCatalog.BuiltIn);
        RomEntry rom = new("mine-ef", RomKey.Of(Bytes(0x33)), "Mine", Description: null, ["apple2-iie/ef"], ["mine.bin"], Sdk: null, []);
        Dictionary<string, RomChoice> chosen = new()
        {
            ["ef"] = new("mine-ef", IsLive: false),
            ["video"] = new("my-fixes/video", IsLive: true),
        };

        RomSet made = new(RomSetFile.NewId(RomCatalog.BuiltIn, "My Set!"), "My Set!", "Fixes", [Enhanced], Enhanced, chosen);
        made.Id.Should().Be("my-my-set");
        file.Save(made, [rom]);

        RomCatalog catalog = RomCatalog.With(path);
        RomSetFile.NewId(catalog, "My Set!").Should().Be("my-my-set-2");
        catalog.TryGetSet(made.Id, out RomSet? read).Should().BeTrue();
        read.Should().NotBeNull();
        if (read is null) { return; }
        (read.Name, read.Description, read.IsOwn).Should().Be(("My Set!", "Fixes", true));
        catalog.RomOf(read, "cd").Should().Be(new RomChoice("342-0304-A", IsLive: false), "it comes from the set it is based on");
        catalog.RomOf(read, "ef").Should().Be(new RomChoice("mine-ef", IsLive: false));
        catalog.RomOf(read, "video").Should().Be(new RomChoice("my-fixes/video", IsLive: true));
        catalog.Identify(rom.Key, out _)?.Id.Should().Be("mine-ef");

        file.MakeDefault(read, catalog);
        file.Rename(made.Id, "Renamed");
        catalog = RomCatalog.With(path);
        RomHardware hardware = catalog.Hardware.Single(each => each.Id == Enhanced);
        catalog.DefaultOf(hardware).Should().Be(made.Id);
        new RomSelector(catalog, roms: null, []).Select(Enhanced).Set.Name.Should().Be("Renamed");

        file.Delete(made.Id);
        RomCatalog.With(path).DefaultOf(hardware).Should().Be(Enhanced);

        // A file changed by hand can have a set based on one that is gone, which is left out.
        file.Save(made with { BasedOn = "gone" }, []);
        RomCatalog.With(path).TryGetSet(made.Id, out _).Should().BeFalse();

        File.WriteAllText(path, "{ not a catalog");
        RomCatalog.With(path).Should().BeSameAs(RomCatalog.BuiltIn);
        file.Invoking(each => each.Save(made, [])).Should().Throw<InvalidDataException>();
        File.ReadAllText(path).Should().Be("{ not a catalog");
    }

    /// <summary>
    ///  Sets that are based on each other, or on one that isn't there, say so instead of looping.
    /// </summary>
    [TestMethod]
    public void ASetBasedOnItselfIsRefused()
    {
        RomCatalog catalog = RomCatalog.Parse("""
            { "sets": {
                "a": { "name": "A", "hardware": [], "basedOn": "b" },
                "b": { "name": "B", "hardware": [], "basedOn": "a" },
                "c": { "name": "C", "hardware": [], "basedOn": "gone" } } }
            """, "test");

        RomOf("a").Should().Throw<InvalidDataException>().WithMessage("*based on itself*");
        RomOf("c").Should().Throw<InvalidDataException>().WithMessage("*gone*");

        Action RomOf(string id)
        {
            catalog.TryGetSet(id, out RomSet? set).Should().BeTrue();
            return () => catalog.RomOf(set ?? throw new AssertFailedException(id), "ef");
        }
    }

    /// <summary>
    ///  A launch takes the list of places, and the person's sets and defaults, from where the Desktop keeps them.
    /// </summary>
    [TestMethod]
    public void ALaunchUsesTheSharedLibrary()
    {
        RetrocorePlaces places = DesktopUser.In(_folder).Places;
        Locations locations = new();
        locations.RomPlaces.Clear();
        locations.RomPlaces.AddRange([new(_folder), new(Path: null, IsOn: false)]);
        locations.Save(places.LocationsFile);
        Locations.Load(places.LocationsFile).RomPlaces.Should().Equal(locations.RomPlaces);
        RomCatalog.BuiltIn.TryGetSet(Original, out RomSet? original).Should().BeTrue();
        RomSet mine = (original ?? throw new AssertFailedException("No set.")) with { Hardware = [Enhanced] };
        new RomSetFile(RomSetFile.For(places)).MakeDefault(mine, RomCatalog.BuiltIn);

        JsonObject args = [];
        LaunchRoms.WithLibrary(args, places);
        LaunchRoms.Places(args).Select(place => place.Path).Should().Equal(_folder);
        RomCatalog catalog = LaunchRoms.Catalog(args);
        catalog.DefaultOf(catalog.Hardware.Single(each => each.Id == Enhanced)).Should().Be(Original);

        // A value of the wrong kind counts as none.
        File.WriteAllText(places.LocationsFile, """{ "romPlaces": [ { "path": 5 }, 7, { "sdk": true, "off": "yes" } ] }""");
        Locations.Load(places.LocationsFile).RomPlaces.Should().Equal(new RomPlace(Path: null));

        // One that can't be read is no reason to refuse a launch.
        File.WriteAllText(places.LocationsFile, "{");
        LaunchRoms.WithLibrary(args, places).Should().Contain("looks only in the SDK");
        LaunchRoms.Places(args).Should().Equal(new RomPlace(Path: null));
    }

    /// <summary>
    ///  A launch with its own copy of the SDK runs the ROMs that copy builds, whatever it has changed.
    /// </summary>
    [TestMethod]
    public void ALaunchsOwnSdkRunsAsItIs()
    {
        RomEntry rom = RomCatalog.BuiltIn.Roms.Single(each => each.Id == "342-0303-A");
        byte[] changed = Bytes(0x44);
        RomSelection own = new RomSelector(RomCatalog.BuiltIn, roms: null, [new RomSdkSource(_ => changed, isOwn: true)]).Select(Enhanced);
        own.Read("ef").Should().Equal(changed);
        RomSelection ours = new RomSelector(RomCatalog.BuiltIn, roms: null, [new RomSdkSource(_ => changed)]).Select(Enhanced);
        ours.Invoking(each => each.Read("ef")).Should().Throw<InvalidDataException>().WithMessage($"*{rom.Id}*");
    }

    /// <summary>
    ///  A card for 16-sector disks doesn't get the 13-sector ROMs when those are the default, and a card whose ROMs are
    ///  missing isn't added unless the machine was saved with it.
    /// </summary>
    [TestMethod]
    public void ADiskIIHasItsOwnDisksRoms()
    {
        RetrocorePlaces places = DesktopUser.In(_folder).Places;
        RomCatalog.BuiltIn.TryGetSet("disk2-13", out RomSet? sectors13).Should().BeTrue();
        new RomSetFile(RomSetFile.For(places)).MakeDefault(sectors13 ?? throw new AssertFailedException("No set."), RomCatalog.BuiltIn);
        JsonObject args = new() { ["model"] = "iie-enhanced" };
        LaunchRoms.WithLibrary(args, places);
        using Apple2DebugTarget target = Apple2DebugTarget.Launch(args);
        target.HardwareAction("slot6", "addDiskII", new JsonObject { ["sectors"] = 16 });
        target.HardwareAction("slot5", "addDiskII", new JsonObject { ["sectors"] = 13 });
        RomsOf(target).Should().Equal("disk2-13", "disk2-16");

        // The board's ROMs are found, and the card's are not.
        JsonObject file = new() { ["file"] = Path.Join(_folder, "gone.bin") };
        JsonObject chips = new() { ["disk2@5/p5"] = file };
        using Apple2DebugTarget missing = Launch(new() { ["chips"] = chips }, [new(Path: null)]);
        missing.Invoking(each => each.HardwareAction("slot5", "addDiskII", [])).Should().Throw<MissingRomsException>().WithMessage("*gone*");

        // A saved one is kept, so that the machine isn't saved without it, and says what is missing.
        JsonObject saved = new() { ["5"] = "diskII16" };
        missing.RestoreCards(saved).Should().ContainSingle().Which.Should().Contain("gone");
        RomsOf(missing).Should().HaveCount(2);

        static IEnumerable<string> RomsOf(Apple2DebugTarget target) =>
            ((IRomHost)target).RomSelections.Where(roms => roms.Hardware.Id == "disk2").Select(roms => roms.Set.Id);
    }

    /// <summary>
    ///  The usual dump of the 13-sector sequencer, which was read in another socket, works as a chosen file too.
    /// </summary>
    [TestMethod]
    public void AChosenDumpIsPutInTheChipsOrder()
    {
        byte[] chip = SdkModules.AssembleDiskIIChip(13, boot: false);
        string file = Path.Join(_folder, "p6.bin");

        // The other socket swaps lines, so doing it again gives the chip's own.
        File.WriteAllBytes(file, RomOrders.Restore(RomOrders.DiskIIBootSocket, chip));
        RomKey.Of(File.ReadAllBytes(file)).Sha256.Should().StartWith("383C55F5");
        JsonObject chips = new() { ["disk2/p6"] = new JsonObject { ["file"] = file } };
        Selector(new() { ["chips"] = chips }).Select("disk2").Read("p6").Should().Equal(chip);
    }

    private static byte[] Bytes(byte value) => [.. Enumerable.Repeat(value, 8192)];

    private static JsonObject Chips(JsonNode chip)
    {
        JsonObject chips = new() { [$"{Enhanced}/ef"] = chip };
        return new() { ["chips"] = chips };
    }

    private static RomSelector Selector(JsonObject roms) => new(RomCatalog.BuiltIn, roms, []);

    private static Apple2DebugTarget Launch(JsonObject? roms, RomPlace[] places, string model = "iie-enhanced")
    {
        JsonObject args = new()
        {
            ["model"] = model,
            ["roms"] = roms,
            ["diskController"] = "diskII",
        };

        LaunchRoms.WithPlaces(args, places);
        return Apple2DebugTarget.Launch(args);
    }
}
