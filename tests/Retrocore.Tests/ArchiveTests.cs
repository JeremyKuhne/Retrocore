// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Archive and shared libraries: a machine that saves an archive's disk gets a copy of its own, which it takes from
///  then on when the disk is put in again, and never writes the archive; a shared library's disk is written in place.
/// </summary>
[TestClass]
[DoNotParallelize]
public sealed class ArchiveTests
{
    // The Disk II drive the disks go in.
    private const string Drive = "disk1";

    private string _root = "";
    private string? _dataBefore;
    private string? _localBefore;

    /// <summary>
    ///  Makes the test's data folder and local data, which the process's places are for the test, and an archive and a
    ///  shared library.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-archive-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Data", "Software"));
        Directory.CreateDirectory(Path.Join(_root, "Local"));
        Directory.CreateDirectory(Path.Join(Archive, "Quest"));
        Directory.CreateDirectory(Shared);
        File.WriteAllText(Path.Join(Archive, MediaLibrary.FileName), """{ "format": 1, "name": "Games", "archive": true }""");
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(Archive, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Shared, ReadOnly: false, Read: null));
        locations.Save(Path.Join(_root, "Local", "locations.json"));
        _dataBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.DataFolderVariable);
        _localBefore = Environment.GetEnvironmentVariable(RetrocorePlaces.LocalDataVariable);
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, Path.Join(_root, "Data"));
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, Path.Join(_root, "Local"));
    }

    /// <summary>
    ///  Puts the process's places back and removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        Environment.SetEnvironmentVariable(RetrocorePlaces.DataFolderVariable, _dataBefore);
        Environment.SetEnvironmentVariable(RetrocorePlaces.LocalDataVariable, _localBefore);
        EnumerationOptions unlinked = new()
        {
            RecurseSubdirectories = true,
            AttributesToSkip = FileAttributes.ReparsePoint,
        };

        foreach (string file in Directory.EnumerateFiles(_root, "*", unlinked))
        {
            File.SetAttributes(file, FileAttributes.Normal);
        }

        Directory.Delete(_root, recursive: true);
    }

    private string Archive => Path.Join(_root, "Games");

    private string Shared => Path.Join(_root, "Work disks");

    /// <summary>
    ///  In the desktop app, a quick start's disk from an archive loads unlocked though its file is marked read-only; its
    ///  save makes the machine's own copy and leaves the original; and the original put in again is the copy, in this
    ///  session and the next, after a reset too, unless the original itself is asked for.
    /// </summary>
    [TestMethod]
    public void AQuickStartSavesItsOwnCopy()
    {
        string original = Woz(Path.Join(Archive, "Quest", "side 1.woz"));
        File.SetAttributes(original, FileAttributes.ReadOnly);
        byte[] bytes = File.ReadAllBytes(original);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        string file;
        string copy;
        using (MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original)))
        {
            Quiet(session);
            file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            copy = Path.Join(Path.GetDirectoryName(file), "Disks", "side 1.woz");
            DeviceState loaded = State(session);
            (loaded.Media?.WriteProtected).Should().BeFalse("its changes have somewhere to go");
            (loaded.Archive, loaded.KeepsCopies).Should().Be(("Games", true));

            Change(session);
            JsonObject saved = session.Device(Drive, "save", []) ?? throw new InvalidOperationException("No answer.");
            (saved.String("outcome"), saved.String("copy")).Should().Be(("saved", copy));
            (saved["notes"]?[0]?.GetValue<string>()).Should().Contain("own copy").And.Contain("Games");
            (State(session).Media?.Label, State(session).Media?.Changed).Should().Be((copy, false));
            File.ReadAllBytes(original).Should().Equal(bytes);
            File.ReadAllBytes(copy).Should().NotEqual(bytes);

            // Later saves write the copy.
            Change(session);
            session.Device(Drive, "save", [])?.String("outcome").Should().Be("saved");
            Directory.GetFiles(Path.GetDirectoryName(copy) ?? "").Should().Equal(copy);

            session.Device(Drive, "eject", []);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(copy);
            Insert(session, original, itself: true);
            State(session).Media?.Label.Should().Be(original);

            // The original changed again is another copy, which is then the one put in.
            Change(session);
            string second = Path.Join(Path.GetDirectoryName(file), "Disks", "side 1 2.woz");
            session.Device(Drive, "save", [])?.String("copy").Should().Be(second);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(second);
            File.Delete(second);
            Insert(session, original);
            State(session).Media?.Label.Should().Be(copy, "the newest copy that is there");
            session.TakeOutputNotes().Should().BeEmpty();
        }

        JsonNode? of = MachineFile.Read(file).State?["copies"]?[0]?["of"];
        (of?["library"]?.GetValue<string>(), of?["path"]?.GetValue<string>()).Should().Be(("Games", "Quest/side 1.woz"));
        (MachineFile.Read(file).State?.ToJsonString()).Should().NotContain(
            Path.GetFileName(_root), "its copies are named in its folder and the library");

        using (MachineSession next = new(user.Settings, user.Machines, open: file))
        {
            Quiet(next);
            State(next).Media?.Label.Should().Be(copy);
            Insert(next, original);
            State(next).Media?.Label.Should().Be(copy);
            next.ResetSaved();
            Insert(next, original);
            State(next).Media?.Label.Should().Be(copy, "a reset forgets no saved game");

            // Another disk saved over the copy is no copy of the original.
            Insert(next, Woz(Path.Join(_root, "other.woz")));
            string hash = Convert.ToHexStringLower(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(copy)));
            byte[] kept = File.ReadAllBytes(copy);
            JsonObject over = new() { ["path"] = copy };
            over["overwrite"] = new JsonObject { ["sha256"] = hash };
            next.Device(Drive, "save", over)?.String("outcome").Should().Be("saved");
            Insert(next, original);
            State(next).Media?.Label.Should().Be(original);
            File.WriteAllBytes(copy, kept);
        }

        // Ten newer quick starts leave it, as its copies are the only ones.
        MachineLibrary machines = new(RetrocorePlaces.Current, _ => false);
        for (int count = 0; count <= MachineLibrary.RecentCount; count++)
        {
            machines.Create(new JsonObject
            {
                ["name"] = $"Start {count}",
                ["machine"] = "apple2-iiplus",
                ["recent"] = true,
            });
        }

        File.Exists(copy).Should().BeTrue();
        File.Exists(file).Should().BeTrue();
    }

    /// <summary>
    ///  A compressed image in an archive starts, is referred to and is saved as any other of its images is: the machine's
    ///  file names it in the library, and its save makes the machine's own copy, which is not compressed.
    /// </summary>
    [TestMethod]
    public void ACompressedImageIsTheArchives()
    {
        string plain = Woz(Path.Join(_root, "side 1.woz"));
        string original = Path.Join(Archive, "Quest", "side 1.woz.gz");
        PackedImage.CopyAs(plain, original);
        string taken = ArchivedImages.TakeOnly(original) ?? "";
        byte[] bytes = File.ReadAllBytes(original);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        string file;
        string copy;
        string unpacked;
        using (MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, taken)))
        {
            Quiet(session);
            file = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
            unpacked = State(session).Media?.Label ?? "";
            unpacked.Should().StartWith(Path.Join(_root, "Local")).And.EndWith("side 1.woz");
            (State(session).Archive, State(session).KeepsCopies).Should().Be(("Games", true));
        }

        JsonNode? medium = MachineFile.Read(file).State?["media"]?[Drive];
        (medium?["library"]?.GetValue<string>(), medium?["path"]?.GetValue<string>()).Should().Be(("Games", "Quest/side 1.woz.gz"));
        medium?["sha256"]?.GetValue<string>().Should().Be(ImageHashes.Of(plain), "the hash is the image's");
        using (MachineSession session = new(user.Settings, user.Machines, open: file))
        {
            Quiet(session);
            State(session).Media?.Label.Should().Be(unpacked);
            Change(session);
            copy = session.Device(Drive, "save", [])?.String("copy") ?? "";
            copy.Should().Be(Path.Join(Path.GetDirectoryName(file), "Disks", "side 1.woz"));
            File.ReadAllBytes(unpacked).Should().Equal(File.ReadAllBytes(plain));
            Insert(session, original);
            State(session).Media?.Label.Should().Be(copy);
            Insert(session, original, itself: true);
            State(session).Media?.Label.Should().Be(unpacked);
        }

        File.ReadAllBytes(original).Should().Equal(bytes);
        JsonNode? of = MachineFile.Read(file).State?["copies"]?[0]?["of"];
        of?["path"]?.GetValue<string>().Should().Be("Quest/side 1.woz.gz");

        // One put in later is in the drive again when the machine is opened.
        string later;
        using (MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, Woz(Path.Join(_root, "first.woz")))))
        {
            Quiet(session);
            later = session.MachineFile ?? "";
            Insert(session, original);
        }

        MachineFile.Read(later).State?["media"]?[Drive]?["path"]?.GetValue<string>().Should().Be("Quest/side 1.woz.gz");
        using (MachineSession session = new(user.Settings, user.Machines, open: later))
        {
            Quiet(session);
            session.Problems.Should().BeEmpty();
            State(session).Media?.Label.Should().Be(unpacked);
        }

        // The archive is compressed, or unpacked, after the machine made its copy, which is still the image's.
        File.Move(plain, Path.Join(Archive, "Quest", "side 1.woz"));
        File.Move(original, $"{original}.aside");
        using (MachineSession session = new(user.Settings, user.Machines, open: file))
        {
            Quiet(session);
            Insert(session, Path.Join(Archive, "Quest", "side 1.woz"));
            State(session).Media?.Label.Should().Be(copy);
            ImageFacts.Of(copy, session.Host.OriginalOf).File.Should().Be(Path.Join(Archive, "Quest", "side 1.woz"));
        }

        File.Move(Path.Join(Archive, "Quest", "side 1.woz"), plain);
        File.Move($"{original}.aside", original);
        ImageFacts.Of(unpacked, _ => null).File.Should().Be(original);

        // A launch that names the compressed file has one disk to check out, not two.
        JsonObject named = MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, taken);
        LaunchMedia.ChangePaths(named, _ => original);
        using (MachineSession session = new(user.Settings, user.Machines, named: named))
        {
            Quiet(session);
            session.OutsideMedia().Should().Equal(unpacked);
            session.BringMedia().Should().BeEmpty();
            session.OutsideMedia().Should().BeEmpty();
            State(session).Media?.Label.Should().Be(Path.Join(Path.GetDirectoryName(session.MachineFile), "Disks", "side 1.woz"));
        }

        // One checked out is unpacked.
        ImageCopy checkedOut = ImageCopy.To(Path.Join(_root, "Out"), original);
        Path.GetFileName(checkedOut.Path).Should().Be("side 1.woz");
        File.ReadAllBytes(checkedOut.Path).Should().Equal(File.ReadAllBytes(plain));
    }

    /// <summary>
    ///  A quick start saved as a machine has its own copies in its drives from its new folder, one with changes that are
    ///  not saved too.
    /// </summary>
    /// <param name="shown">Whether the machine saved is the one shown, or one set aside.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ASavedQuickStartTakesItsCopiesAlong(bool shown)
    {
        string original = Woz(Path.Join(Archive, "quest.woz"));
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        using MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original));

        Quiet(session);
        Change(session);
        session.Device(Drive, "save", [])?.String("outcome").Should().Be("saved");
        Change(session);
        string start = session.MachineFile ?? throw new InvalidOperationException("No machine file.");
        if (!shown)
        {
            session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "c64")));
        }

        string kept = session.SaveAsMachine(start, "Quest");
        if (!shown) { session.Show(kept); }
        string copy = Path.Join(Path.GetDirectoryName(kept), "Disks", "quest.woz");
        (State(session).Media?.Label, State(session).Media?.Changed).Should().Be((copy, true));
        session.Device(Drive, "save", [])?.String("outcome").Should().Be("saved");
        Insert(session, original);
        State(session).Media?.Label.Should().Be(copy);

        // An editor that knows only of cards and media changes the machine: its copies stay known.
        new MachineLibrary(RetrocorePlaces.Current).Update(new JsonObject
        {
            ["path"] = kept,
            ["machineState"] = new JsonObject { ["media"] = new JsonObject { [Drive] = null } },
        });

        MachineFile.Read(kept).State?["copies"]?.AsArray().Count.Should().Be(1);
    }

    /// <summary>
    ///  A machine's folder is renamed with it though a disk read from it is still watched, as one set aside's is until
    ///  the disk is collected.
    /// </summary>
    [TestMethod]
    public void ARenamedMachineTakesItsCopiesAlong()
    {
        MachineLibrary library = new(RetrocorePlaces.Current);
        string file = library.Create(new JsonObject
        {
            ["name"] = "Quest",
            ["machine"] = "apple2-iie-enhanced",
        }).String("path") ?? throw new InvalidOperationException("No machine made.");

        string disks = Path.Join(Path.GetDirectoryName(file), "Disks");
        Directory.CreateDirectory(disks);
        string copy = Woz(Path.Join(disks, "quest.woz"));
        byte[] bytes = File.ReadAllBytes(copy);
        LoadedDisk loaded = DiskIIImage.Load(bytes, ".woz", writable: true);
        MediaActions.Register(loaded.Disk, copy, loaded.Codec, bytes);

        string renamed = library.Update(new JsonObject
        {
            ["path"] = file,
            ["name"] = "Second quest",
        }).String("path") ?? "";

        Path.GetFileName(Path.GetDirectoryName(renamed)).Should().Be("Second quest");
        File.ReadAllBytes(Path.Join(Path.GetDirectoryName(renamed), "Disks", "quest.woz")).Should().Equal(bytes);
        Directory.Exists(Path.GetDirectoryName(file)).Should().BeFalse();
        GC.KeepAlive(loaded.Disk);
    }

    /// <summary>
    ///  Under the debug adapter, a machine file's machine saves an archive's disk as its own copy, named in its file;
    ///  and a launch with no machine file, which has nowhere for one, is refused and offered Save As.
    /// </summary>
    [TestMethod]
    public void ADebugSessionSavesItsOwnCopy()
    {
        string original = Woz(Path.Join(Archive, "Quest", "boot.woz"));
        byte[] bytes = File.ReadAllBytes(original);
        string file = new MachineLibrary(RetrocorePlaces.Current).Create(new JsonObject
        {
            ["name"] = "Quest",
            ["machine"] = "apple2-iie-enhanced",
            ["run"] = new JsonObject { ["kind"] = "disk", ["path"] = original },
        }).String("path") ?? throw new InvalidOperationException("No machine made.");

        string copy = Path.Join(Path.GetDirectoryName(file), "Disks", "boot.woz");
        using (DapTestClient client = new())
        {
            client.Request("initialize", []);
            client.Request("launch", new JsonObject { ["machineFile"] = file, ["stopOnEntry"] = true });
            JsonObject source = Source(client.Request("retro/devices", []));
            (source.String("archive"), source.String("readOnly")).Should().Be(("Games", null));
            client.Request("retro/device", Request("writeProtect", ("writeProtected", true)));
            client.Request("retro/device", Request("save")).String("outcome").Should().Be("saved");
            JsonObject back = client.Request("retro/device", Request("insert", ("path", original)));
            Source(back).String("path").Should().Be(copy);
            client.Request("disconnect", []);
        }

        File.ReadAllBytes(original).Should().Equal(bytes);
        JsonObject state = MachineFile.Read(file).State ?? throw new InvalidOperationException("No state.");
        (state["media"]?[Drive]?["path"]?.GetValue<string>()).Should().Be("Disks/boot.woz");
        (state["copies"]?[0]?["path"]?.GetValue<string>()).Should().Be("Disks/boot.woz");

        // Off, as the Drives view changes it: the copy is put in again, and the original only when asked for.
        JsonObject configuration = new() { ["machineFile"] = file };
        JsonObject off = OffMachine.Change(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["request"] = "device",
            ["arguments"] = Request("insert", ("path", original), ("original", true)),
        });

        Source(off).String("path").Should().Be(original);
        off = OffMachine.Change(new JsonObject
        {
            ["configuration"] = configuration.DeepClone(),
            ["request"] = "device",
            ["arguments"] = Request("insert", ("path", original)),
        });

        Source(off).String("path").Should().Be(copy);

        using DapTestClient plain = new();
        plain.Request("initialize", []);
        plain.Request("launch", new JsonObject { ["machine"] = "apple2", ["diskImage"] = original });
        Source(plain.Request("retro/devices", [])).String("readOnly").Should().Be("archive");
        plain.Request("retro/device", Request("writeProtect", ("writeProtected", true)));
        JsonObject refused = plain.Request("retro/device", Request("save"));
        (refused.String("outcome"), refused.String("reason")).Should().Be(("readOnly", "archive"));
        plain.Request("disconnect", []);
        File.ReadAllBytes(original).Should().Equal(bytes);
    }

    /// <summary>
    ///  Checking out copies the drives' disks into the machine's folder, an archive's and a shared library's; the
    ///  archive's put in again is the copy, while the shared library's is the one its machines share, and is saved in
    ///  place.
    /// </summary>
    [TestMethod]
    public void CheckingOutMakesTheCopiesAtOnce()
    {
        string original = Woz(Path.Join(Archive, "quest.woz"));
        File.SetAttributes(original, FileAttributes.ReadOnly);
        string shared = Woz(Path.Join(Shared, "work.woz"));
        byte[] before = File.ReadAllBytes(shared);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        using MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original));

        Quiet(session);
        string folder = Path.Join(Path.GetDirectoryName(session.MachineFile), "Disks");
        session.BringMedia().Should().BeEmpty();
        State(session).Media?.Label.Should().Be(Path.Join(folder, "quest.woz"));
        File.GetAttributes(Path.Join(folder, "quest.woz")).HasFlag(FileAttributes.ReadOnly).Should().BeFalse();
        Insert(session, shared);
        session.BringMedia().Should().BeEmpty();
        State(session).Media?.Label.Should().Be(Path.Join(folder, "work.woz"));

        Insert(session, original);
        State(session).Media?.Label.Should().Be(Path.Join(folder, "quest.woz"));
        Insert(session, shared);
        State(session).Media?.Label.Should().Be(shared);
        Change(session);
        JsonObject saved = session.Device(Drive, "save", []) ?? throw new InvalidOperationException("No answer.");
        (saved.String("outcome"), saved.String("copy")).Should().Be(("saved", null));
        File.ReadAllBytes(shared).Should().NotEqual(before);
    }

    /// <summary>
    ///  Images are checked out into the folder of a machine that runs, beside its disk, without inserting them: an
    ///  archive's is known as its copy after, in the machine's file too, and is not copied twice. None goes into an
    ///  archive's own folder.
    /// </summary>
    [TestMethod]
    public void ARunningMachineChecksImagesOut()
    {
        string original = Woz(Path.Join(Archive, "quest.woz"));
        string second = Woz(Path.Join(Archive, "side 2.woz"));
        string shared = Woz(Path.Join(Shared, "work.woz"));
        File.SetAttributes(second, FileAttributes.ReadOnly);
        DesktopUser user = new(DesktopSettings.Load(Path.Join(_root, "settings.json")), RetrocorePlaces.Current);
        using MachineSession session = new(
            user.Settings, user.Machines, named: MachineCatalog.Configuration(MachineCatalog.Machines[0], StartKind.Disk, original));

        Quiet(session);
        session.CanCheckOut.Should().BeTrue();
        session.Start();
        string folder = Path.Join(Path.GetDirectoryName(session.MachineFile), "Disks");
        string copy = Path.Join(folder, "side 2.woz");
        session.CheckOut([second, shared]).Should().Equal(copy, Path.Join(folder, "work.woz"));
        File.GetAttributes(copy).HasFlag(FileAttributes.ReadOnly).Should().BeFalse();
        File.ReadAllBytes(copy).Should().Equal(File.ReadAllBytes(second));
        session.Host.OwnCopyOf(second).Should().Be(copy);
        (session.Host.OriginalOf(copy) is { } source && source["path"] is not null).Should().BeTrue("the copy is of an archive's image");
        session.Host.OriginalOf(second).Should().BeNull("an original is no copy");
        session.Host.OwnCopyOf(shared).Should().BeNull();
        session.CheckOut([second]).Should().Equal(copy);
        State(session).Media?.Label.Should().Be(original);
        session.Stop();
        File.ReadAllText(session.MachineFile ?? "").Should().Contain("side 2.woz");

        Action into = () => MachinePane.CopyTo(Path.Join(Archive, "Quest"), [shared]);
        into.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A machine makes no recording, blank disk or Save As in an archive, and serves no folder of one; an archive whose
    ///  name another library has, or whose items cannot be understood, is still one; and an archive in a shared library
    ///  is one, as a shared library in an archive is shared.
    /// </summary>
    [TestMethod]
    public void NothingOfAMachinesGoesIntoAnArchive()
    {
        string inside = Path.Join(Archive, "new.woz");
        Action record = () => MediaLibraries.RefuseNew(inside, "record somewhere else");
        record.Should().Throw<ArgumentException>().WithMessage("*Games, an archive*record somewhere else*");
        MediaLibraries.RefuseNew(Path.Join(Shared, "new.woz"), "record somewhere else");

        Directory.CreateDirectory(Path.Join(Archive, "Mine"));
        Directory.CreateDirectory(Path.Join(Shared, "Old"));
        File.WriteAllText(Path.Join(Archive, "Mine", MediaLibrary.FileName), """{ "format": 1, "name": "Mine" }""");
        File.WriteAllText(Path.Join(Shared, "Old", MediaLibrary.FileName), """{ "format": 1, "name": "games", "archive": true, "items": [] }""");
        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(Archive, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Shared, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Path.Join(Archive, "Mine"), ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(Path.Join(Shared, "Old"), ReadOnly: false, Read: null));
        locations.Save(RetrocorePlaces.Current.LocationsFile);

        MediaLibraries.ArchiveOf(inside)?.Name.Should().Be("Games");
        MediaLibraries.ArchiveOf(Path.Join(Archive, "Mine", "a.woz")).Should().BeNull();
        MediaLibraries.ArchiveOf(Path.Join(Shared, "a.woz")).Should().BeNull();
        MediaLibraries.ArchiveOf(Path.Join(Shared, "Old", "a.woz"))?.Name.Should().Be("games", "it is an archive though its name is taken");
        MediaLibraries.List([])["libraries"]?.AsArray()
            .Select(library => (library.String("name"), library.Bool("archive")))
            .Should().Equal(("Software", false), ("Games", true), ("Work disks", false), ("Mine", false));
    }

    /// <summary>
    ///  A drive serves no folder of an archive, whose files the machine would write; memory a battery keeps is not
    ///  kept in one; and a machine file in one has nowhere to keep copies.
    /// </summary>
    [TestMethod]
    public void ALaunchWritesNothingIntoAnArchive()
    {
        foreach (string option in (string[])["tpdd", "ramImage"])
        {
            string path = option == "tpdd" ? Archive : Path.Join(Archive, "ram.bin");
            Action launch = () => Trs80Model100DebugTarget.Launch(new JsonObject { [option] = path });
            launch.Should().Throw<ArgumentException>().WithMessage("*Games, an archive*", option);
        }

        string file = Path.Join(Archive, "Quest", "Quest.machine.retrocore");
        File.Copy(new MachineLibrary(RetrocorePlaces.Current).Create(new JsonObject
        {
            ["name"] = "Quest",
            ["machine"] = "apple2-iiplus",
        }).String("path") ?? "", file);

        MachineFileStart.From(new JsonObject
        {
            ["machineFile"] = file
        }, RetrocorePlaces.Current.Folders).Home.Should().BeNull();
    }

    /// <summary>
    ///  A library whose file a slip left no JSON is an archive while its text says so, as is one that cannot be told
    ///  apart, and an archive listed through a link is one wherever its images are reached from. Archives of one name
    ///  keep their copies apart.
    /// </summary>
    [TestMethod]
    public void AnArchiveIsOneHoweverItIsReached()
    {
        File.WriteAllText(Path.Join(Archive, MediaLibrary.FileName), """{ "name": "Games", "archive": true, }""");
        File.WriteAllText(Path.Join(Shared, MediaLibrary.FileName), """{ "name": "Work", }""");
        MediaLibrary.Read(Archive, "Games", readOnly: false, []).Archive.Should().BeTrue();
        MediaLibrary.Read(Shared, "Work", readOnly: false, []).Archive.Should().BeFalse();

        string second = Path.Join(_root, "Second");
        Directory.CreateDirectory(second);
        File.WriteAllText(Path.Join(Archive, MediaLibrary.FileName), """{ "name": "Games", "archive": true }""");
        File.WriteAllText(Path.Join(second, MediaLibrary.FileName), """{ "name": "Games", "archive": true }""");
        string link = Path.Join(_root, "Linked");
        string file = Path.Join(_root, "loose.woz");
        try
        {
            Directory.CreateSymbolicLink(link, Archive);
            Directory.CreateSymbolicLink(Path.Join(_root, "Folder"), Path.GetDirectoryName(Archive) ?? "");
            File.CreateSymbolicLink(file, Path.Join(link, "a.woz"));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Assert.Inconclusive($"This system will not make a link: {exception.Message}");
        }

        Locations locations = new();
        locations.Libraries.Add(new LibraryLocation(link, ReadOnly: false, Read: null));
        locations.Libraries.Add(new LibraryLocation(second, ReadOnly: false, Read: null));
        locations.Save(RetrocorePlaces.Current.LocationsFile);
        foreach (string path in (string[])[Path.Join(link, "a.woz"), Path.Join(Archive, "a.woz"), file, Path.Join(_root, "Folder", "Games", "a.woz")])
        {
            (MediaLibraries.InArchive(path)?.Inside).Should().Be("a.woz", path);
        }

        MachineHome home = new(Path.Join(_root, "Machine"), state: null);
        string mine = Path.Join(home.Folder, "a.woz");
        Directory.CreateDirectory(home.Folder);
        File.WriteAllText(mine, "");
        home.Add(mine, Path.Join(second, "a.woz"), sha256: "");
        home.CopyOf(Path.Join(second, "a.woz")).Should().Be(mine);
        home.CopyOf(file).Should().BeNull("the other archive of that name has it");
    }

    /// <summary>
    ///  A tape recorded over the machine's copy of an archive's tape is no copy of it, in the machine's file too.
    /// </summary>
    [TestMethod]
    public void ARecordingOverACopyIsNoCopy()
    {
        string original = Path.Join(Archive, "adventure.cas");
        string copy = Path.Join(_root, "Machine", "Tapes", "adventure.cas");
        Directory.CreateDirectory(Path.GetDirectoryName(copy) ?? "");
        MachineHome home = new(Path.Join(_root, "Machine"), state: null);
        home.Copies.Should().BeNull();
        home.Add(copy, original, sha256: "");
        Trs80DebugTarget target = Trs80DebugTarget.Launch([]);
        MediaActions.HomeOf(target.Devices.Installed, home);
        IDevice recorder = target.Devices.Installed.First(device => device.Kind == DeviceKind.TapeDrive);
        JsonObject args = new() { ["path"] = copy };
        MediaActions.ForgetCopy(recorder, "record", args, answer: null);
        home.Copies?.Count.Should().Be(1, "nothing was recorded");

        target.Devices.DeviceAction(recorder, "record", args);
        File.Exists(copy).Should().BeTrue();
        MediaActions.ForgetCopy(recorder, "record", args, new JsonObject { ["outcome"] = "conflict" });
        home.CopyOf(original).Should().Be(copy, "the person was only asked");
        MediaActions.ForgetCopy(recorder, "record", args, answer: null);
        home.CopyOf(original).Should().BeNull();
        (MachineConfiguration.Capture(target)["copies"]?.AsArray().Count).Should().Be(0, "an empty list replaces the file's");
    }

    private static void Quiet(MachineSession session)
    {
        session.Host.SoundOn = false;
        session.Changed += (_, _) => session.Host.SoundOn = false;
    }

    private static DeviceState State(MachineSession session) =>
        session.Host.DeviceStates().FirstOrDefault(device => device.Id == Drive) ?? throw new InvalidOperationException("No first drive.");

    // A WOZ keeps its lock, so turning it is a change to save.
    private static void Change(MachineSession session)
    {
        bool locked = State(session).Media?.WriteProtected == true;
        session.Device(Drive, "writeProtect", new JsonObject { ["writeProtected"] = !locked });
        (State(session).Media?.Changed).Should().BeTrue();
    }

    private static void Insert(MachineSession session, string path, bool itself = false)
    {
        JsonObject args = new() { ["path"] = path };
        if (itself) { args["original"] = true; }
        session.Device(Drive, "insert", args);
    }

    private static JsonObject Request(string action, params (string Key, JsonNode? Value)[] args)
    {
        JsonObject request = new() { ["id"] = Drive, ["action"] = action };
        foreach ((string key, JsonNode? value) in args) { request[key] = value; }
        return request;
    }

    private static JsonObject Source(JsonObject devices) =>
        (devices["devices"] as JsonArray ?? []).OfType<JsonObject>().First(device => device.String("id") == Drive)["media"]?["source"] as JsonObject
            ?? throw new InvalidOperationException("The drive is empty.");

    private static string Woz(string path)
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(path.Length).NextBytes(bytes);
        WozDisk disk = DiskIIImage.Load(bytes, "dsk").Disk;
        disk.IsWriteProtected = false;
        File.WriteAllBytes(path, disk.Export());
        return path;
    }
}
