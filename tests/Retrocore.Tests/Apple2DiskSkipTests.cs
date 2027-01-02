// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Skip for the Apple II's 5.25-inch disks: the same transfers as at Fast, with the same results and errors, but for
///  the waits.
/// </summary>
[TestClass]
public class Apple2DiskSkipTests
{
    private const int Start = 0x4000;
    private const int ProgramTrack = 18;

    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  A boot and a BLOAD leave the same memory in a fraction of the time; and DOS then saves, and reads back, what
    ///  the other speeds read too.
    /// </summary>
    /// <param name="model">The machine: a model, or a IIc by its ROM's name.</param>
    /// <param name="year">The DOS 3.3.</param>
    [TestMethod]
    [DataRow("IIPlus", 1983)]
    [DataRow("IIeEnhanced", 1980)]
    [DataRow("apple2c", 1983)]
    [DataRow("apple2cp", 1983)]
    public void SkipOnlyTakesTheWaitsOut(string model, int year)
    {
        byte[] program = Program();
        (Apple2DebugTarget Target, ulong Boot, ulong Load) fast = Load(MediaSpeed.Fast);
        (Apple2DebugTarget Target, ulong Boot, ulong Load) skip = Load(MediaSpeed.Skip);
        skip.Boot.Should().BeLessThan(fast.Boot * 2 / 3);
        skip.Load.Should().BeLessThan(fast.Load / 2);
        byte[] left = Memory(fast.Target);
        byte[] memory = Memory(skip.Target);
        memory.AsSpan(Start, program.Length).ToArray().Should().Equal(program);

        // The Monitor's RNDL and RNDH count while it waits for a key. DOS counts the motor's time in MotorTime, and down
        // the address fields that pass in RetriesLeft. Most of the stack's page is what
        // finished calls left.
        int[] timed = [0x46, 0x47, 0x4E, 0x4F, 0x0578];
        Enumerable.Range(0, 0xC000)
            .Where(at => memory[at] != left[at] && !timed.Contains(at) && at is < 0x0100 or >= 0x01F0)
            .Select(at => $"{at:X4}: {left[at]:X2} {memory[at]:X2}")
            .Should().BeEmpty();

        WozDisk disk = Drive(skip.Target);
        disk.IsWriteProtected = false;
        Type(skip.Target, MediaSpeed.Skip, $"BSAVE COPY,A${Start:X},L{program.Length}\r");
        Type(skip.Target, MediaSpeed.Skip, "POKE 16384,0\r");
        Type(skip.Target, MediaSpeed.Skip, "BLOAD COPY\r");
        Memory(skip.Target).AsSpan(Start, program.Length).ToArray().Should().Equal(program);
        byte[] saved = SectorDiskReader.Decode(disk, proDosOrder: false).Bytes;
        DosFiles.Find(saved, "COPY").Should().StartWith([0, Start >> 8, (byte)program.Length, (byte)(program.Length >> 8), .. program]);

        (Apple2DebugTarget, ulong, ulong) Load(MediaSpeed speed)
        {
            Apple2DebugTarget target = Machine(model, Disk(program, year));
            ulong boot = Until(target, speed, expectSkip: speed == MediaSpeed.Skip);
            return (target, boot, Type(target, speed, "BLOAD PROG\r", expectSkip: speed == MediaSpeed.Skip));
        }
    }

    /// <summary>
    ///  A sector that can't be read is DOS's I/O ERROR, as at Fast, whichever of its fields is damaged.
    /// </summary>
    /// <param name="field">The field: <c>address</c> or <c>data</c>.</param>
    [TestMethod]
    [DataRow("address")]
    [DataRow("data")]
    public void DamagedSectorsAreStillErrors(string field)
    {
        string[] screens = [.. new[] { MediaSpeed.Fast, MediaSpeed.Skip }.Select(speed =>
        {
            WozDisk disk = Disk(Program(), year: 1983);
            Damage(Track(disk, ProgramTrack), field);
            Apple2DebugTarget target = Machine("IIeEnhanced", disk);
            Until(target, speed);
            Type(target, speed, "BLOAD PROG\r");
            return Screen(target);
        })];

        screens[1].Should().Be(screens[0]).And.Contain("I/O ERROR");
    }

    /// <summary>
    ///  ProDOS boots in Skip to the same screen, with its loader's, its driver's and its motor's waits out of the way.
    /// </summary>
    /// <param name="model">The machine: a model, or a IIc by its ROM's name.</param>
    [TestMethod]
    [DataRow("IIeEnhanced")]
    [DataRow("apple2c4")]
    public void ProDosStartsSooner(string model)
    {
        string path = TestMedia.PathOf("apple2gs-disks", "prodos-2.4.dsk");
        if (!File.Exists(path)) { Assert.Inconclusive($"The ProDOS disk ({path}) is missing."); }
        ulong fast = Start(MediaSpeed.Fast);
        Start(MediaSpeed.Skip).Should().BeLessThan(fast / 2);

        ulong Start(MediaSpeed speed)
        {
            WozDisk disk = SectorDiskConverter.Convert(File.ReadAllBytes(path), proDosOrder: false);
            Apple2DebugTarget target = Machine(model, disk);
            return Until(target, speed, done: () => Screen(target).Contains("RETURN:SELECT"), expectSkip: speed == MediaSpeed.Skip);
        }
    }

    /// <summary>
    ///  A drive that turns with none of the known code reading it is reported as running at Fast.
    /// </summary>
    [TestMethod]
    public void OtherReadersFallBack()
    {
        Apple2DebugTarget target = Machine("IIeEnhanced", Disk(Program(), year: 1983));
        Until(target, MediaSpeed.Skip);
        MediaSpeedPolicy policy = new(target);
        policy.Apply((Tape: null, Disk: MediaSpeed.Skip));
        target.Machine.Bus.Read(0xC0E9);
        policy.RunCycles(1000).Should().BeNull();
        policy.FallBack(tape: false).Should().BeSameAs(target.Machine.Drives[0]);
    }

    /// <summary>
    ///  A 5.25-inch drive that has just started may still skip, and for a tenth of a second isn't reported as falling back;
    ///  a drive of another kind never skips.
    /// </summary>
    [TestMethod]
    public void OnlyTheseDrivesArePending()
    {
        Apple2DebugTarget target = Machine("IIeEnhanced", Disk(Program(), year: 1983));
        Apple2DiskSkip skip = new(new Apple2DiskHost(target));
        skip.MaySkip.Should().BeFalse();
        target.Machine.Bus.Read(0xC0E9);
        skip.MaySkip.Should().BeTrue();
        skip.IsPending(target.Machine.Drives[0]).Should().BeTrue();
        target.RunCycles(200_000);
        skip.IsPending(target.Machine.Drives[0]).Should().BeFalse();

        target = Machine("apple2cp", Disk(Program(), year: 1983));
        skip = new(new Apple2DiskHost(target));
        skip.MaySkip.Should().BeFalse();
        skip.IsPending(target.Machine.Devices.OfType<DiskPort35Drive>().First()).Should().BeFalse();
    }

    /// <summary>
    ///  A disk turns to a sector's address field, not to one the track hasn't got or one damaged, nor while the card writes.
    /// </summary>
    [TestMethod]
    public void TheDiskTurnsToASector()
    {
        WozDisk disk = Disk(Program(), year: 1983);
        disk.IsWriteProtected = false;
        Apple2Machine machine = Machine("IIeEnhanced", disk).Machine;
        Apple2FloppyDrive drive = machine.Drives[0];
        drive.TurnTo(5).Should().BeFalse("the motor is off");
        machine.Bus.Read(0xC0E9);
        drive.TurnTo(5).Should().BeTrue();
        int there = machine.Bus.DiskII.State(drive: 1).BitPosition;
        drive.TurnTo(5).Should().BeFalse("it is there");
        drive.TurnTo(16).Should().BeFalse("there are 16 sectors");
        drive.TurnTo(6).Should().BeTrue();
        machine.Bus.Read(0xC0EF);
        drive.TurnTo(5).Should().BeFalse("the card writes");
        machine.Bus.Read(0xC0EE);
        drive.TurnTo(5).Should().BeTrue();
        machine.Bus.DiskII.State(drive: 1).BitPosition.Should().Be(there);

        drive.TurnTo(6).Should().BeTrue();
        Damage(Track(disk, 0), "address");
        drive.TurnTo(5).Should().BeFalse("no address field is good");
    }

    /// <summary>
    ///  The debugger stops once where RWTS looks for a sector, and its client hears of a load's skips once.
    /// </summary>
    [TestMethod]
    [Timeout(120_000)]
    public void DebuggerStopsWhereASkipStarts()
    {
        const string TryAddress = "BDC1";
        string image = Path.Join(Path.GetTempPath(), Path.GetRandomFileName() + ".dsk");
        try
        {
            File.WriteAllBytes(image, Image(Program(), year: 1983));
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "apple2e",
                ["sdkRoms"] = BasicNames.Inputs,
                ["diskImage"] = image,
                ["diskWriteMode"] = "session",
                ["sound"] = "off",
                ["speed"] = "max",
                ["stopOnEntry"] = true,
                ["diskSpeed"] = "skip"
            });

            client.Request("setInstructionBreakpoints", new JsonObject
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{TryAddress}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            JsonObject skipped = client.Event("retro/mediaSpeed");
            skipped.String("effective").Should().Be("skip");
            skipped.String("device").Should().Be("disk1");
            byte? before = null;
            for (int stop = 0; stop < 3; stop++)
            {
                client.Event("stopped", TimeSpan.FromSeconds(60)).String("reason").Should().Be("instruction breakpoint");
                Evaluate("PC").Should().StartWith($"${TryAddress}");

                // BOOT 2 reads a page at a time, downwards, so each stop is for another sector.
                string? data = client.Request(
                    "readMemory",
                    new JsonObject { ["memoryReference"] = "0xB7F1", ["count"] = 1 }).String("data");

                byte page = Convert.FromBase64String(data ?? "")[0];

                page.Should().NotBe(before);
                before = page;
                client.Request("continue", new JsonObject { ["threadId"] = 1 });
            }

            string Evaluate(string expression) =>
                client.Request("evaluate", new JsonObject { ["expression"] = expression }).String("result") ?? "";
        }
        finally
        {
            File.Delete(image);
        }
    }

    private static byte[] Program() => [.. Enumerable.Range(0, 20 * 256).Select(at => (byte)((at * 7) + (at >> 8)))];

    private static byte[] Image(byte[] program, int year)
    {
        byte[] dos = SdkModules.AssembleDos(SdkModules.DosPath("Dos33.asm", s_inputs), master: false, year)
            .Sections[0]
            .Bytes
            .ToArray();

        return DosDisk.Create(DosDisk.Dos33Tracks(dos), [DosFile.Binary("PROG", Start, program)]);
    }

    private static WozDisk Disk(byte[] program, int year) => SectorDiskConverter.Convert(Image(program, year), proDosOrder: false);

    private static Apple2DebugTarget Machine(string name, WozDisk disk)
    {
        Apple2Model model = name switch
        {
            "apple2cp" => Apple2Model.IIcPlus,
            _ when name.StartsWith("apple2c", StringComparison.Ordinal) => Apple2Model.IIc,
            _ => Enum.Parse<Apple2Model>(name)
        };

        Apple2Machine machine = new(
            model,
            name.StartsWith("apple2c", StringComparison.Ordinal) ? Apple2cRoms.Build(name) : SdkModules.BuildRoms(model, s_inputs));

        if (machine.Bus.Ports is null)
        {
            machine.Bus.DiskII.SetFirmware(SdkModules.BuildDiskII(sectors: 16, s_inputs));
        }

        ((IMediumSlot)machine.Devices.First(Is525)).Mount(disk, "DISK", "DSK");
        machine.Reset();
        return new(machine, model);
    }

    private static bool Is525(IDevice device) => device is Apple2FloppyDrive or DiskPort525Drive;

    private static WozDisk Drive(Apple2DebugTarget target) =>
        ((IMediumSlot)target.Machine.Devices.First(Is525)).Medium as WozDisk ?? throw new AssertFailedException("No disk.");

    private static DiskTrack Track(WozDisk disk, int track) =>
        disk.Track(track * 4) ?? throw new AssertFailedException($"No track {track}.");

    /// <summary>
    ///  Makes one cell of each field of a kind wrong, just after its mark.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <param name="field"><c>address</c> or <c>data</c>.</param>
    internal static void Damage(DiskTrack track, string field)
    {
        uint mark = field == "address" ? 0xD5AA96u : 0xD5AAADu;
        uint window = 0;
        for (int i = 0; i < track.BitCount - 20; i++)
        {
            window = ((window << 1) | (track.ReadBit(i) ? 1u : 0)) & 0xFFFFFF;
            if (window == mark) { track.WriteBit(i + 11, !track.ReadBit(i + 11)); }
        }
    }

    private static ulong Type(Apple2DebugTarget target, MediaSpeed speed, string line, bool expectSkip = false)
    {
        foreach (char key in line) { target.Machine.Bus.QueueKey((byte)key); }
        return Until(target, speed, expectSkip: expectSkip);
    }

    // Runs to a prompt, or as told, and gets the cycles it took.
    private static ulong Until(Apple2DebugTarget target, MediaSpeed speed, Func<bool>? done = null, bool expectSkip = false)
    {
        MediaSpeedPolicy policy = new(target);
        policy.Apply((Tape: null, Disk: speed));
        done ??= () => target.Machine.Bus.KeysWaiting == 0
            && target.Devices.Installed.All(device => device.Activity == DeviceActivity.Idle)
            && Screen(target).TrimEnd().EndsWith("\n]", StringComparison.Ordinal);

        ulong start = target.CycleCount;
        int skips = 0;
        for (int look = 0; !done(); look++)
        {
            look.Should().BeLessThan(40 * 60, Screen(target));
            for (int batch = 0; batch < 4; batch++)
            {
                if (policy.RunCycles(4096) is { } drive)
                {
                    skips++;
                    drive.Should().BeAssignableTo<IDiskDrive>();
                }
            }

            // The IIc Plus's ROM first looks, in its own time, for whether there is a drive at all.
            if (speed == MediaSpeed.Skip && (skips != 0 || target.Machine.Bus.Model != Apple2Model.IIcPlus))
            {
                policy.FallBack(tape: false).Should().BeNull("the drive is at work on a load that skips");
            }
        }

        if (expectSkip) { skips.Should().Be(1, "a run of sectors is reported once"); }
        else if (speed == MediaSpeed.Fast) { skips.Should().Be(0); }
        return target.CycleCount - start;
    }

    private static string Screen(Apple2DebugTarget target) => StartupRun.ScreenText(target.StartDisplay);

    private static byte[] Memory(Apple2DebugTarget target) =>
        [.. Enumerable.Range(0, 0xC000).Select(at => target.Machine.Bus.Peek((ushort)at))];
}
