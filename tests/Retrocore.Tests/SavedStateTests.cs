// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.States;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  An Apple II's state through its file: a machine that loads it runs on exactly as the one it was taken from, with
///  its disks as they were; and a state that does not fit, or is damaged, is refused.
/// </summary>
[TestClass]
public sealed class SavedStateTests
{
    private static string s_root = "";

    /// <summary>
    ///  Makes the tests' folder.
    /// </summary>
    /// <param name="context">The test context.</param>
    [ClassInitialize]
    public static void Initialize(TestContext context)
    {
        _ = context;
        s_root = Path.Join(Path.GetTempPath(), $"retrocore-saved-states-{Environment.ProcessId}");
        Directory.CreateDirectory(s_root);
    }

    /// <summary>
    ///  Removes the tests' folder.
    /// </summary>
    [ClassCleanup]
    public static void Cleanup() => Directory.Delete(s_root, recursive: true);

    /// <summary>
    ///  Saved as a program writes to the disk, the state loads in another machine, and both then hold the same after
    ///  the same cycles. The image file is not changed.
    /// </summary>
    /// <param name="cards">The machine's cards, as JSON.</param>
    [TestMethod]
    [DataRow("{}")]
    [DataRow("""{"model":"iie-enhanced"}""")]
    [DataRow("""{"model":"ii"}""")]
    [DataRow("""{"model":"iiplus"}""")]
    [DataRow("""{"mockingboard":true}""")]
    [DataRow("""{"grapplerCards":[{"slot":1}],"superSerialCards":[{"slot":2}]}""")]
    [DataRow("""{"softCard":4}""")]
    [DataRow("""{"mouse":4}""")]
    [DataRow("""{"model":"iiplus","videoterm":true}""")]
    [DataRow("""{"model":"iic"}""")]
    public void ALoadedMachineRunsOnAsTheSavedOne(string cards)
    {
        string image = Disk();
        byte[] original = File.ReadAllBytes(image);
        JsonObject configuration = Configuration(image, cards);
        IDebugTarget saved = OffMachine.Build(configuration);
        WriteToDisk(saved);

        string path = Save(saved);
        SavedState state = SavedState.Read(path);
        IDebugTarget loaded = OffMachine.Build(configuration);
        MachineConfiguration.Restore(loaded, state.Saved).Should().BeEmpty();
        state.Load(loaded);

        Bus(loaded).Read(0x0800).Should().Be(0xA2, "the program is there");
        Values(Save(loaded)).Should().Equal(Values(path));
        for (int run = 0; run < 20; run++)
        {
            saved.RunCycles(50_000);
            loaded.RunCycles(50_000);
        }

        loaded.CycleCount.Should().Be(saved.CycleCount);
        string later = Save(saved);
        string loadedLater = Save(loaded);
        Values(loadedLater).Should().Equal(Values(later));
        Entry(loadedLater, "disks/0").Should().Equal(Entry(later, "disks/0")).And.NotEqual(Entry(path, "disks/0"));
        File.ReadAllBytes(image).Should().Equal(original);
    }

    /// <summary>
    ///  The same with a 3.5-inch disk, whose own program writes its blocks through the firmware without end, in each kind
    ///  of drive: an Apple IIc Plus's own, a UniDisk 3.5 and those of the 3.5 Disk Controller Card.
    /// </summary>
    /// <param name="machine">The machine, as JSON, with the disk as <c>$</c>.</param>
    [TestMethod]
    [DataRow("""{"model":"iic-plus","diskImage":"$"}""")]
    [DataRow("""{"model":"iic","uniDiskImages":["$"]}""")]
    [DataRow("""{"model":"iie-enhanced","disk35":7,"disk35Images":["$"],"disk35Mode":"hardware"}""")]
    [DataRow("""{"model":"iie-enhanced","disk35":7,"disk35Images":["$"],"disk35Mode":"simple"}""")]
    public void ALoadedMachineGoesOnWritingA35InchDisk(string machine)
    {
        string image = Path.Join(s_root, $"{Guid.NewGuid():N}.po");
        byte[] disk = new byte[800 * 1024];

        // The boot block: it finds the slot's driver from X, then writes $1000-$11FF, which counts, to one block after another.
        byte[] program =
        [
            0x01,
            0x86, 0x43,                         // STX $43        the unit
            0x8A, 0x4A, 0x4A, 0x4A, 0x4A,       // TXA, LSR x 4
            0x09, 0xC0, 0x85, 0x11,             // ORA #$C0, STA $11
            0xA0, 0x00, 0x84, 0x10,             // LDY #0, STY $10
            0x88, 0xB1, 0x10, 0x85, 0x10,       // DEY, LDA ($10),Y, STA $10
            0xA9, 0x00, 0x85, 0x46, 0x85, 0x47, // LDA #0, STA $46, STA $47
            0xEE, 0x00, 0x10, 0xE6, 0x46,       // INC $1000, INC $46
            0xA9, 0x02, 0x85, 0x42,             // LDA #2, STA $42    write
            0xA9, 0x00, 0x85, 0x44,             // LDA #0, STA $44
            0xA9, 0x10, 0x85, 0x45,             // LDA #$10, STA $45
            0x20, 0x32, 0x08,                   // JSR $0832
            0x4C, 0x1B, 0x08,                   // JMP $081B
            0x6C, 0x10, 0x00,                   // JMP ($0010)
        ];

        program.CopyTo(disk, 0);
        File.WriteAllBytes(image, disk);
        JsonObject configuration = Configuration(image, machine.Replace("$", image, StringComparison.Ordinal));
        if (!machine.Contains("\"diskImage\"", StringComparison.Ordinal)) { configuration.Remove("diskImage"); }
        IDebugTarget saved = OffMachine.Build(configuration);
        for (int run = 0; run < 1000 && Bus(saved).Peek(0x1000) < 3; run++) { saved.RunCycles(20_000); }
        Bus(saved).Peek(0x1000).Should().BeInRange(3, 200, "the program runs");

        // At several points, some of which are within a write.
        for (int point = 0; point < 5; point++)
        {
            saved.RunCycles(37_123);
            string path = Save(saved);
            SavedState state = SavedState.Read(path);
            IDebugTarget loaded = OffMachine.Build(configuration);
            MachineConfiguration.Restore(loaded, state.Saved).Should().BeEmpty();
            state.Load(loaded);
            Values(Save(loaded)).Should().Equal(Values(path));
            for (int run = 0; run < 20; run++)
            {
                saved.RunCycles(50_000);
                loaded.RunCycles(50_000);
            }

            string later = Save(saved);
            string loadedLater = Save(loaded);
            Values(loadedLater).Should().Equal(Values(later));
            Entry(loadedLater, "disks/0").Should().Equal(Entry(later, "disks/0"));
        }

        File.ReadAllBytes(image).Should().Equal(disk);
    }

    /// <summary>
    ///  A machine that loads a state is silent until its program clicks the speaker, whichever level it was left at.
    /// </summary>
    /// <param name="high">The speaker's level.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ALoadDoesNotPop(bool high)
    {
        JsonObject configuration = Configuration(Disk(), "{}");
        IDebugTarget saved = OffMachine.Build(configuration);
        WriteToDisk(saved);
        if (Bus(saved).Speaker != high) { Bus(saved).Read(0xC030); }

        IDebugTarget loaded = OffMachine.Build(configuration);
        SavedState.Read(Save(saved)).Load(loaded);
        Bus(loaded).Speaker.Should().Be(high);
        Loudest(loaded).Should().Be(0);
        Bus(loaded).Read(0xC030);
        Loudest(loaded).Should().BeGreaterThan(1000);

        static int Loudest(IDebugTarget target)
        {
            target.RunCycles(50_000);
            target.Audio[0].Take(out PcmBlock audio).Should().BeTrue();
            int loudest = 0;
            foreach (short sample in audio.Samples) { loudest = Math.Max(loudest, Math.Abs((int)sample)); }
            return loudest;
        }
    }

    /// <summary>
    ///  The Apple keys and the mouse's button held as the state was saved, as Alt is for Alt+F4, are not held after a load.
    /// </summary>
    [TestMethod]
    public void HeldButtonsAreLetGo()
    {
        JsonObject configuration = Configuration(Disk(), """{"mouse":4}""");
        IDebugTarget saved = OffMachine.Build(configuration);
        Bus(saved).SetButton(0, pressed: true);
        Bus(saved).Mouse.Button = true;
        IDebugTarget loaded = OffMachine.Build(configuration);
        SavedState.Read(Save(saved)).Load(loaded);
        (Bus(saved).Read(0xC061) & 0x80).Should().Be(0x80);
        (Bus(loaded).Read(0xC061) & 0x80).Should().Be(0);
        Bus(loaded).Mouse.Button.Should().BeFalse();
    }

    /// <summary>
    ///  A disk saved as its sectors has other gaps and sync once it is read from its image again. It is the same disk, so
    ///  a closed machine carries on with it, still saved; but not once the image has changed.
    /// </summary>
    /// <param name="imageChanges">Whether the image changes before the machine is opened again.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void ASavedDisksOwnBitsCarryOn(bool imageChanges)
    {
        string image = Disk();
        JsonObject configuration = Configuration(image, "{}");
        IDebugTarget saved = OffMachine.Build(configuration);
        string path = StatePath();
        SavedState.Of(saved, machine: null, MachineConfiguration.Capture(saved), screen: default, place: true).Write(path);

        // The disk with one bit other than the image's encoding gives, as a program's own gap would have.
        byte[] disk = Entry(path, "disks/0");
        disk.AsSpan(8, 4).Clear();
        disk[2000] ^= 1;
        using (ZipArchive zip = ZipFile.Open(path, ZipArchiveMode.Update))
        {
            using (Stream stream = (zip.GetEntry("disks/0") ?? throw new InvalidOperationException("No disk.")).Open())
            {
                stream.Write(disk);
            }

            ZipArchiveEntry entry = zip.GetEntry("state.json") ?? throw new InvalidOperationException("No facts.");
            using Stream json = entry.Open();
            JsonNode facts = JsonNode.Parse(json) ?? throw new InvalidOperationException("No facts.");
            JsonObject drive = facts["drives"]?.AsArray().OfType<JsonObject>().First(one => one["entry"] is not null)
                ?? throw new InvalidOperationException("No drive.");

            drive["sha256"] = Convert.ToHexStringLower(SHA256.HashData(disk));
            json.SetLength(0);
            json.Write(Encoding.UTF8.GetBytes(facts.ToJsonString()));
        }

        if (imageChanges)
        {
            byte[] bytes = File.ReadAllBytes(image);
            bytes[0] ^= 0xFF;
            File.WriteAllBytes(image, bytes);
        }

        IDebugTarget loaded = OffMachine.Build(configuration);
        SavedState state = SavedState.Read(path);
        if (imageChanges)
        {
            state.Invoking(one => one.Load(loaded)).Should().Throw<SaveStateException>().WithMessage("*changed*");
            return;
        }

        state.Load(loaded);
        (loaded.Devices.Installed.First(device => device.Media is not null).Media?.Changed).Should().BeFalse();
        Entry(Save(loaded), "disks/0")[2000].Should().Be(disk[2000]);
    }

    /// <summary>
    ///  A Videoterm's picture is there again, with the keys typed but not yet read.
    /// </summary>
    [TestMethod]
    public void AVideotermsPictureComesBack()
    {
        JsonObject configuration = Configuration(Disk(), """{"model":"iiplus","videoterm":true}""");
        IDebugTarget saved = OffMachine.Build(configuration);
        Apple2Bus bus = Bus(saved);

        // Past the Monitor's reset, which switches to the Apple's own picture.
        saved.RunCycles(1_000_000);

        // What the card's firmware does: a 6845 set up for 80 by 24, a few characters, and the switch to the card.
        byte[] registers = [123, 80, 94, 0x2F, 27, 8, 24, 25, 0, 8, 0xE0, 8, 0, 0, 0, 3];
        for (int register = 0; register < registers.Length; register++)
        {
            bus.Write(0xC0B0, (byte)register);
            bus.Write(0xC0B1, registers[register]);
        }

        bus.Read(0xC300);
        foreach ((int place, char character) in "Hi!".Index()) { bus.Write((ushort)(0xCC00 + place), (byte)character); }
        bus.Read(0xC051);
        bus.Read(0xC059);
        saved.RunCycles(50_000);
        bus.QueueKey((byte)'A');
        bus.QueueKey((byte)'b');

        IDebugTarget loaded = OffMachine.Build(configuration);
        SavedState.Read(Save(saved)).Load(loaded);
        Apple2DebugTarget target = (Apple2DebugTarget)loaded;
        target.VideoSize.Should().Be((720, 216));
        byte[] picture = target.RenderVideo().ToArray();
        picture.Should().Equal(((Apple2DebugTarget)saved).RenderVideo().ToArray());
        picture.Distinct().Should().HaveCountGreaterThan(2);
        Bus(loaded).KeysWaiting.Should().Be(bus.KeysWaiting);
        (Bus(loaded).Read(0xC063) & 128).Should().Be(bus.Read(0xC063) & 128, "the shift wire is as the last key left it");
    }

    /// <summary>
    ///  A state is refused by another model, and by a machine without the cards it was saved with.
    /// </summary>
    /// <param name="cards">The other machine's cards, as JSON.</param>
    [TestMethod]
    [DataRow("""{"model":"iie-enhanced"}""")]
    [DataRow("""{"mockingboard":true}""")]
    public void AnotherMachineRefusesIt(string cards)
    {
        string image = Disk();
        string path = Save(OffMachine.Build(Configuration(image, "{}")));
        IDebugTarget other = OffMachine.Build(Configuration(image, cards));
        SavedState.Read(path).Invoking(state => state.Load(other)).Should().Throw<SaveStateException>();
    }

    /// <summary>
    ///  A file that is no state, is cut short, or has a changed disk is refused as damaged.
    /// </summary>
    [TestMethod]
    public void ADamagedFileIsRefused()
    {
        string path = Save(OffMachine.Build(Configuration(Disk(), "{}")));
        string changed = Copy();
        using (ZipArchive zip = ZipFile.Open(changed, ZipArchiveMode.Update))
        {
            using Stream disk = (zip.GetEntry("disks/0") ?? throw new InvalidOperationException("No disk.")).Open();
            disk.Position = 1000;
            int was = disk.ReadByte();
            disk.Position = 1000;
            disk.WriteByte((byte)~was);
        }

        string cut = Copy();
        using (FileStream file = new(cut, FileMode.Open)) { file.SetLength(file.Length / 2); }
        string text = Copy();
        File.WriteAllText(text, "Not a state");
        foreach (string damaged in new[] { changed, cut, text })
        {
            damaged.Invoking(file => SavedState.Read(file)).Should().Throw<SaveStateException>().WithMessage("*damaged*");
        }

        string Copy()
        {
            string copy = StatePath();
            File.Copy(path, copy);
            return copy;
        }
    }

    /// <summary>
    ///  Values cut short are refused, and so are some left over.
    /// </summary>
    [TestMethod]
    public void ValuesThatDoNotFitAreRefused()
    {
        StateWriter writer = new();
        writer.Values<byte>([1, 2, 3, 4]);
        byte[] cut = writer.Written[..^1].ToArray();
        new StateReader(cut).Invoking(reader => reader.Values<byte>()).Should().Throw<SaveStateException>();
        new StateReader(writer.Written).Invoking(reader => reader.Into(new byte[3])).Should().Throw<SaveStateException>();

        writer = new();
        writer.Value(-7);
        new StateReader(writer.Written).Invoking(reader => reader.Values<byte>()).Should().Throw<SaveStateException>();
    }

    /// <summary>
    ///  A machine that prints without end goes on with its page from where it was, and the pages from before are in the
    ///  files it is saved to later.
    /// </summary>
    /// <param name="machine">The machine with its printer, as JSON.</param>
    /// <param name="slot">The slot of what the printer is on.</param>
    [TestMethod]
    [DataRow("""{"grapplerCards":[{"slot":1,"printer":"mx80"}]}""", 1)]
    [DataRow("""{"grapplerCards":[{"slot":1,"printer":"ml83a"}]}""", 1)]
    [DataRow("""{"superSerialCards":[{"slot":1,"imageWriter":true}]}""", 1)]
    [DataRow("""{"model":"iic","printer":"imagewriter"}""", 1)]
    [DataRow("""{"model":"iic","printer":"fx80"}""", 1)]
    public void ALoadedMachineGoesOnPrinting(string machine, int slot)
    {
        // A boot sector that turns the printer on with PR#, then prints counting characters with a return after 70.
        byte[] disk = new byte[35 * 16 * 256];
        byte[] program =
        [
            0x01,
            0xA9, (byte)slot, 0x20, 0x95, 0xFE, // LDA #slot, JSR OUTPORT
            0xA2, 0x46,                         // LDX #70
            0xEE, 0x00, 0x10,                   // INC $1000
            0xAD, 0x00, 0x10, 0x29, 0x3F,       // LDA $1000, AND #$3F
            0x18, 0x69, 0xA0,                   // CLC, ADC #$A0
            0x8E, 0x01, 0x10,                   // STX $1001
            0x20, 0xED, 0xFD,                   // JSR COUT
            0xAE, 0x01, 0x10, 0xCA,             // LDX $1001, DEX
            0xD0, 0xE9,                         // BNE the next character
            0xA9, 0x8D, 0x20, 0xED, 0xFD,       // LDA #$8D, JSR COUT
            0x4C, 0x06, 0x08,                   // JMP the next line
        ];

        program.CopyTo(disk, 0);
        string image = Path.Join(s_root, $"{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(image, disk);
        JsonObject configuration = Configuration(image, machine);
        IDebugTarget saved = OffMachine.Build(configuration);
        for (int point = 0; point < 4; point++)
        {
            saved.RunCycles(7_654_321);
            string path = Save(saved);
            SavedState state = SavedState.Read(path);
            IDebugTarget loaded = OffMachine.Build(configuration);
            MachineConfiguration.Restore(loaded, state.Saved).Should().BeEmpty();
            state.Load(loaded);
            Values(Save(loaded)).Should().Equal(Values(path));
            Pages(loaded).Should().Equal(Pages(saved));
            for (int run = 0; run < 20; run++)
            {
                saved.RunCycles(100_000);
                loaded.RunCycles(100_000);
            }

            Values(Save(loaded)).Should().Equal(Values(Save(saved)));
            Pages(loaded).Should().Equal(Pages(saved));
        }

        Pages(saved)[1].Should().Contain("ABCDEFGH");

        // The head's place, and the text and the dots of each sheet, those that came out first.
        static List<string> Pages(IDebugTarget target)
        {
            PrinterJob job = target.Devices.Installed.OfType<OutputDevice>().Select(device => device.Job).OfType<PrinterJob>().First();
            PaperWatch watch = job.Watch();
            List<string> pages = [$"{watch.HeadPosition}"];
            foreach (PrintedSheet? sheet in watch.Sheets)
            {
                pages.Add(string.Concat(sheet?.Text.Select(text => text.Character.ToString()) ?? []));
                pages.Add(sheet is null ? "" : Convert.ToHexString(SHA256.HashData(sheet.Draw())));
            }

            watch.Stop();
            return pages;
        }
    }

    /// <summary>
    ///  What a printer card with no printer holds until a file is named is in the state too.
    /// </summary>
    [TestMethod]
    public void WhatNoFileHasIsKept()
    {
        JsonObject configuration = Configuration(Disk(), """{"grapplerCards":[{"slot":1}]}""");
        IDebugTarget saved = OffMachine.Build(configuration);
        Output(saved).Send((byte)'A');
        Output(saved).Send((byte)'B');
        SavedState state = SavedState.Read(Save(saved));
        IDebugTarget loaded = OffMachine.Build(configuration);
        MachineConfiguration.Restore(loaded, state.Saved).Should().BeEmpty();
        state.Load(loaded);
        Output(loaded).Held.ToArray().Should().Equal("AB"u8.ToArray());

        static OutputDevice Output(IDebugTarget target) => target.Devices.Installed.OfType<OutputDevice>().First();
    }

    // The machine set up as the app would, with the disk in its first drive.
    private static JsonObject Configuration(string image, string cards)
    {
        JsonObject configuration = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple2-iie"));
        configuration["diskImage"] = image;
        foreach ((string name, JsonNode? value) in JsonNode.Parse(cards)?.AsObject() ?? [])
        {
            configuration[name] = value?.DeepClone();
        }

        return configuration;
    }

    private static string Disk()
    {
        byte[] bytes = new byte[35 * 16 * 256];
        new Random(1).NextBytes(bytes);
        string path = Path.Join(s_root, $"{Guid.NewGuid():N}.dsk");
        File.WriteAllBytes(path, bytes);
        return path;
    }

    private static string StatePath() => Path.Join(s_root, Guid.NewGuid().ToString("N") + SavedState.Extension);

    private static string Save(IDebugTarget target)
    {
        string path = StatePath();
        SavedState.Of(target, machine: null, MachineConfiguration.Capture(target), screen: default).Write(path);
        return path;
    }

    private static byte[] Values(string path) => Entry(path, "values");

    private static byte[] Entry(string path, string name)
    {
        using ZipArchive zip = ZipFile.OpenRead(path);
        using Stream stream = (zip.GetEntry(name) ?? throw new InvalidOperationException($"No {name}.")).Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        return bytes.ToArray();
    }

    private static Apple2Bus Bus(IDebugTarget target) => ((Apple2DebugTarget)target).Machine.Bus;

    // Starts the boot, then a program that switches drive 1's motor on and writes to its track without end.
    private static void WriteToDisk(IDebugTarget target)
    {
        for (int run = 0; run < 50; run++) { target.RunCycles(20_000); }
        Apple2Machine machine = ((Apple2DebugTarget)target).Machine;
        byte[] program =
        [
            0xA2, 0x60,                         // LDX #$60
            0xBD, 0x89, 0xC0,                   // LDA $C089,X   the motor, on
            0xBD, 0x8D, 0xC0, 0xBD, 0x8E, 0xC0, // LDA $C08D,X, LDA $C08E,X
            0xA9, 0xD5,                         // LDA #$D5
            0x9D, 0x8F, 0xC0, 0xDD, 0x8C, 0xC0, // STA $C08F,X, CMP $C08C,X   writing
            0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA, 0xEA,
            0x49, 0x43,                         // EOR #$43
            0x9D, 0x8D, 0xC0, 0x1D, 0x8C, 0xC0, // STA $C08D,X, ORA $C08C,X
            0x4C, 0x16, 0x08,                   // JMP $0816
        ];

        for (int index = 0; index < program.Length; index++)
        {
            machine.Bus.Write((ushort)(0x0800 + index), program[index]);
        }

        while (!machine.Processor.IsInstructionBoundary) { target.RunCycles(1); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = 0x0800 };
        target.RunCycles(51_003);
        target.Devices.Installed.First(device => device.Media is not null).Activity.Should().Be(DeviceActivity.Writing);
    }
}
