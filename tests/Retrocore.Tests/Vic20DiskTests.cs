// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The VIC-20 with a 1541 or 1540 on its serial bus, through the kernal's and the drive's own DOS.
/// </summary>
/// <remarks>
///  <para>
///   The drives' ROMs are MAME's <c>c1541</c> and <c>c1540</c> sets, unzipped beside the VIC-20's, or the SDK's builds
///   without them; the disks are its <c>vic1001_flop</c> list, under
///   <c>vic20-media\extract</c> (<see cref="TestMedia"/>). The tests that need the disks are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class Vic20DiskTests
{
    /// <summary>
    ///  An idle drive catches up to the same cycle as a stepped drive, including when a serial edge wakes it.
    /// </summary>
    [TestMethod]
    public void SleepingDriveTakesSerialEdgesAtTheRightCycle()
    {
        Cbm1541Roms roms = Cbm1541SdkModules.BuildRoms("1541");
        SerialBus[] buses = [new(), new()];
        Cbm1541[] units = [new(roms, buses[0]), new(roms, buses[1]) { IdleSleepEnabled = false }];
        SerialPort[] hosts = [buses[0].Attach(), buses[1].Attach()];
        Via6522 timer = units[1].Via2;
        long time = 0;
        Run(1_000_000);

        foreach ((SerialLines line, int offset) in (ReadOnlySpan<(SerialLines, int)>)
            [(SerialLines.Clock, 1), (SerialLines.Data, 37), (SerialLines.Atn, 467), (SerialLines.Srq, 1283)])
        {
            int cycles = 0;
            while (units[0].IsAsleep && cycles++ < 50_000) { Run(1); }
            while (cycles++ < 50_000)
            {
                Run(1);
                if (units[0].IsAsleep && timer.NextEventCycle - (time / 2) > offset + 1) { break; }
                while (units[0].IsAsleep && cycles++ < 50_000) { Run(1); }
            }

            units[0].IsAsleep.Should().BeTrue();
            Run(offset);
            units[0].IsAsleep.Should().BeTrue();

            // Stamp the edge after the next cycle's sample (as the C64 can), then take two cycles.
            for (int side = 0; side < 2; side++)
            {
                buses[side].Time = time + 2;
                hosts[side].Pull(line, low: true);
            }

            Run(1);
            units[0].ActivityLight.Should().Be(units[1].ActivityLight);
            Run(1);
            units[0].IsAsleep.Should().BeFalse("a sampled bus transition invalidates the repeat");
            CheckDriveState(units[0], units[1]);
            foreach (SerialPort host in hosts) { host.Pull(line, low: false); }
            units[0].IdleSleepEnabled = true;
            Run(30_000);
        }

        Processor<Cbm1541Bus> debuggerView = units[0].Processor;
        debuggerView.CycleCount.Should().Be(units[1].Processor.CycleCount);
        Run(20_000);
        units[0].IsAsleep.Should().BeFalse("a retained debugger view must stay current");
        debuggerView.CycleCount.Should().Be(units[1].Processor.CycleCount);

        void Run(int cycles)
        {
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                time += 2;
                for (int side = 0; side < 2; side++)
                {
                    buses[side].Time = time;
                    buses[side].ReadTime = time - 1;
                    units[side].StepCycle();
                }

                if (buses[0].Low != buses[1].Low || !SameDriveLines(units[0], units[1]))
                {
                    Assert.Fail($"Serial output differs at {time}.");
                }
            }
        }
    }

    /// <summary>
    ///  A drive that sleeps during idle reads a directory and executes a DOS command like a never-sleeping drive.
    /// </summary>
    [TestMethod]
    public void SleepingDriveKeepsUpWithLoadAndCommands()
    {
        Cbm1541Roms roms = Cbm1541SdkModules.BuildRoms("1541");
        Vic20Machine[] machines = [Vic20MachineTests.Machine(), Vic20MachineTests.Machine()];
        Cbm1541[] units = [machines[0].AddDisk(roms), machines[1].AddDisk(roms)];
        units[1].IdleSleepEnabled = false;
        bool slept = false;
        Run(2_000_000);
        slept.Should().BeTrue();
        Observe();
        for (int cycle = 0; cycle < 50_000 && !units[0].IsAsleep; cycle++) { Run(1); }

        units[0].IsAsleep.Should().BeTrue();
        Run(123);
        units[0].IsAsleep.Should().BeTrue("insertion must wake a drive with deferred cycles");
        byte[] disk = CbmDosDisk.Format("SLEEPTEST", "ST").ToD64();
        foreach (Cbm1541 unit in units) { unit.Drive.Insert(D64Format.Read(disk), "sleep.d64", "D64"); }

        Run(1);
        units[0].IsAsleep.Should().BeFalse("mounting a disk invalidates the repeat");
        Observe();
        Type("LOAD\"$\",8\r");
        Run(3_000_000);
        Observe();
        Type("LIST\r");
        Run(1_000_000);
        Observe();
        machines[0].ReadTextScreen().Should().Contain(line => line.Contains("SLEEPTEST", StringComparison.Ordinal));

        Type("NEW\r10 OPEN15,8,15,\"I\":INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\rRUN\r");
        for (int second = 0; second < 20; second++)
        {
            Run(1_000_000);
            if (machines[0].ReadTextScreen().Any(line => line.Contains("RESULT 0 OK", StringComparison.Ordinal)))
            {
                break;
            }
        }

        Observe();
        machines[0].ReadTextScreen().Should().Contain(line => line.Contains("RESULT 0 OK", StringComparison.Ordinal));

        void Type(string text)
        {
            foreach (Vic20Machine machine in machines)
            {
                foreach (char key in text) { machine.Keyboard.Type((byte)key).Should().BeTrue(); }
            }
        }

        void Observe()
        {
            machines[0].Processor.Registers.Should().Be(machines[1].Processor.Registers);
            machines[0].ReadTextScreen().Should().Equal(machines[1].ReadTextScreen());
            CheckDriveState(units[0], units[1]);
            units[0].IdleSleepEnabled = true;
        }

        void Run(int cycles)
        {
            for (int cycle = 0; cycle < cycles; cycle++)
            {
                machines[0].StepCycle();
                machines[1].StepCycle();
                slept |= units[0].IsAsleep;
                if (machines[0].Bus.Serial.Low != machines[1].Bus.Serial.Low || !SameDriveLines(units[0], units[1]))
                {
                    Assert.Fail($"Serial output differs at {machines[0].Processor.CycleCount}.");
                }
            }
        }
    }

    private static bool SameDriveLines(Cbm1541 first, Cbm1541 second) =>
        first.Port.Low == second.Port.Low && first.Port.AtnAcknowledge == second.Port.AtnAcknowledge;

    private static void CheckDriveState(Cbm1541 actual, Cbm1541 expected)
    {
        actual.Processor.CycleCount.Should().Be(expected.Processor.CycleCount);
        actual.Processor.Registers.Should().Be(expected.Processor.Registers);
        actual.Processor.Signals.Should().Be(expected.Processor.Signals);
        actual.Processor.IsTakingInterrupt.Should().Be(expected.Processor.IsTakingInterrupt);
        actual.Processor.IsInstructionBoundary.Should().Be(expected.Processor.IsInstructionBoundary);
        actual.Processor.LastCycle.Should().Be(expected.Processor.LastCycle);
        actual.Ram.SequenceEqual(expected.Ram).Should().BeTrue();
        ViaState(actual.Via1).Should().Be(ViaState(expected.Via1));
        ViaState(actual.Via2).Should().Be(ViaState(expected.Via2));
        GateState(actual.GateArray).Should().Be(GateState(expected.GateArray));
        (actual.Port.Low, actual.Port.AtnAcknowledge).Should().Be((expected.Port.Low, expected.Port.AtnAcknowledge));
        (actual.Drive.Head, actual.Drive.Angle, actual.Drive.Activity).Should()
            .Be((expected.Drive.Head, expected.Drive.Angle, expected.Drive.Activity));

        static Via6522.State ViaState(Via6522 via)
        {
            _ = via.Peek(4);
            Via6522.State state = via.CaptureState();
            state.OutputVersion = 0;
            return state;
        }

        static object GateState(Cbm1541GateArray gate) => (gate.WriteData, gate.Zone, gate.ReadSelect, gate.ByteReadyEnabled,
            gate.Sync, gate.ByteReady, gate.ByteReadyChanges, gate.ReadData, gate.ByteData, gate.WriteProtect);
    }

    /// <summary>
    ///  Both serial drive models unpace only while the mounted mechanism runs.
    /// </summary>
    /// <param name="model">The drive model.</param>
    [TestMethod]
    [DataRow("1540")]
    [DataRow("1541")]
    public void MediaSpeedTracksTheSerialMechanism(string model)
    {
        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]));
        Cbm1541 unit = machine.AddDisk(new Cbm1541Roms(new byte[0x2000], new byte[0x2000], model));
        unit.Drive.Insert(CommodoreDisk.Blank(), "blank", "D64");
        MediaSpeedPolicy speed = new(new Vic20DebugTarget(machine));
        speed.Apply((MediaSpeed.Fast, MediaSpeed.Fast));

        // The motor runs from power-on until the DOS sets VIA 2 up, which these empty ROMs never do.
        unit.Drive.Motor = false;
        speed.Accelerated.Should().BeFalse();
        unit.Drive.Motor = true;
        unit.Drive.Activity.Should().NotBe(DeviceActivity.Idle);
        speed.Active(tape: false).Should().BeSameAs(unit.Drive);
        speed.Accelerated.Should().BeTrue();
        speed.Set(tape: false, MediaSpeed.Normal);
        speed.Accelerated.Should().BeFalse();
        speed.Set(tape: false, MediaSpeed.Skip);
        speed.Accelerated.Should().BeTrue();
        unit.Drive.Motor = false;
        speed.Active(tape: false).Should().BeNull();
        speed.Accelerated.Should().BeFalse();
    }

    /// <summary>
    ///  Makes a machine with a drive as device 8, at power-on, on the dumps or the SDK's builds.
    /// </summary>
    /// <param name="model">The drive, <c>1541</c> or <c>1540</c>.</param>
    /// <param name="standard">The video standard.</param>
    /// <returns>The machine, and its drive.</returns>
    internal static (Vic20Machine Machine, Cbm1541 Drive) Machine(string model = "1541", VicVideoStandard standard = VicVideoStandard.Ntsc)
    {
        Vic20Machine machine = Vic20MachineTests.Machine(standard);
        return (machine, machine.AddDisk(CbmDriveRoms.Load(Path.Join(Vic20MachineTests.RomRoot, "c" + model), model)));
    }

    /// <summary>
    ///  <c>LOAD "$",8</c> reads a disk's directory as a program, which LIST shows, down to its blocks free.
    /// </summary>
    /// <param name="model">The drive.</param>
    [TestMethod]
    [DataRow("1541")]
    [DataRow("1540")]
    public void DirectoryLists(string model)
    {
        (Vic20Machine machine, Cbm1541 drive) = Machine(model);
        drive.Drive.Insert(D64Format.Read(Image("data20dm")), "data20.d64", "D64");
        Vic20MachineTests.RunToReady(machine);
        Vic20MachineTests.Type(machine, "LOAD\"$\",8\r");
        Vic20TapeTests.WaitForReady(machine);
        Vic20MachineTests.Type(machine, "LIST\r");
        Shows(machine, drive, "BLOCKS FREE.");
    }

    /// <summary>
    ///  Two drives, as devices 8 and 9, each list their own disk; a disk swapped in drive 8 is read again, as the
    ///  write protect sensor tells the DOS it changed; and a protected disk refuses a write.
    /// </summary>
    [TestMethod]
    public void DrivesListTheirOwnDisksAndSeeAChange()
    {
        (Vic20Machine machine, Cbm1541 first) = Machine();
        Cbm1541 second = machine.AddDisk(CbmDriveRoms.Load(Path.Join(Vic20MachineTests.RomRoot, "c1541")), 9);
        machine.Disks.Select(unit => unit.Address).Should().Equal(8, 9);
        machine.Devices.Should().Equal(machine.Cassette, first.Drive, second.Drive);

        byte[] data20 = Image("data20dm");
        byte[] speakez = Image("speakez");
        first.Drive.Insert(D64Format.Read(data20), "data20.d64", "D64");
        second.Drive.Insert(D64Format.Read(speakez), "speakeasy.d64", "D64");
        Vic20MachineTests.RunToReady(machine);

        ListsDisk(machine, first, 8, data20);
        ListsDisk(machine, second, 9, speakez);

        first.Drive.Eject();
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        first.Drive.Insert(D64Format.Read(speakez), "speakeasy.d64", "D64");
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        ListsDisk(machine, first, 8, speakez);

        first.Drive.SetWriteProtected(writeProtected: true);
        Command(machine, "S0:TONGUES").Should().Contain("RESULT 26 WRITE PROTECT ON");
    }

    // LOAD "$" from a device and LIST, which must show the disk's blocks free, as its BAM counts them.
    private static void ListsDisk(Vic20Machine machine, Cbm1541 drive, int device, byte[] image)
    {
        // The BAM is track 18 sector 0; each track's free count is at 4 × track, and track 18's is not counted.
        int bam = 17 * 21 * 256;
        int free = Enumerable.Range(1, 35).Where(track => track != 18).Sum(track => image[bam + (4 * track)]);
        string name = $"{free} BLOCKS FREE.";
        Vic20MachineTests.Type(machine, $"NEW\rLOAD\"$\",{device}\r");
        Vic20TapeTests.WaitForReady(machine);
        Vic20MachineTests.Type(machine, "LIST\r");
        Shows(machine, drive, name);
    }

    /// <summary>
    ///  The gate array reads a track as its image holds it: after each sync, every byte, counted from the bit after
    ///  the sync's last one, with BYTE READY falling for each.
    /// </summary>
    [TestMethod]
    public void GateArrayReadsEveryByteAfterSync()
    {
        (Vic20Machine _, Cbm1541 unit) = Machine();
        CommodoreDisk disk = D64Format.Read(Image("data20dm"));
        const int position = 34;
        unit.Drive.Insert(disk, "data20.d64", "D64");
        unit.Drive.Motor = true;
        for (int phase = 1; unit.Drive.Position < position; phase++) { unit.Drive.Step(phase & 3); }

        Cbm1541GateArray gate = unit.GateArray;
        gate.ReadSelect = true;
        gate.ByteReadyEnabled = true;
        gate.Zone = disk.Zone(position);
        List<List<byte>> runs = [];
        bool wasSync = true;

        // A turn is 200,000 microseconds.
        for (int microsecond = 0; microsecond < 200_000; microsecond++)
        {
            gate.Advance(16);
            if (!gate.Sync && wasSync) { runs.Add([]); }
            wasSync = gate.Sync;
            bool fell = gate.ByteReadyChanges > 0 && (!gate.ByteReady || gate.ByteReadyChanges > 1);
            if (fell && runs.Count > 0) { runs[^1].Add(gate.ByteData); }
        }

        // Where each sync ends in the image: the first 0 after ten or more 1s.
        List<int> starts = [];
        int ones = 0;
        for (int bit = 0; bit < disk.BitCount(position); bit++)
        {
            bool one = disk.Read(position, bit);
            if (!one && ones >= 10) { starts.Add(bit); }
            ones = one ? ones + 1 : 0;
        }

        runs.Count.Should().BeGreaterThanOrEqualTo(starts.Count - 1, "each sync on the track was seen");
        for (int run = 0; run + 1 < starts.Count; run++)
        {
            // The bytes before the next sync's ones begin.
            int count = ((starts[run + 1] - starts[run]) / 8) - 6;
            byte[] expected = new byte[count];
            for (int i = 0; i < count * 8; i++)
            {
                if (disk.Read(position, starts[run] + i)) { expected[i / 8] |= (byte)(0x80 >> (i % 8)); }
            }

            runs[run].Take(count).Should().Equal(expected, $"the bytes after sync {run} are the image's");
        }
    }

    /// <summary>
    ///  A blank disk formatted with <c>N</c> takes a program with SAVE, which LOAD brings back and VERIFY finds the same;
    ///  then <c>R</c> renames it, <c>S</c> scratches it, <c>V</c> validates the disk and <c>I</c> initializes it,
    ///  each answering on the command channel. The disk saves as a D64 that holds what was written, and once it is
    ///  protected it cannot be formatted again.
    /// </summary>
    /// <param name="model">The drive.</param>
    [TestMethod]
    [DataRow("1541")]
    [DataRow("1540")]
    public void FormatSaveLoadAndCommands(string model)
    {
        (Vic20Machine machine, Cbm1541 drive) = Machine(model);
        CommodoreDisk disk = CommodoreDisk.Blank();
        drive.Drive.Insert(disk, "blank", "G64", changed: true);
        Vic20MachineTests.RunToReady(machine);

        Command(machine, "N0:RETROCORE,RC").Should().Contain("RESULT 0 OK");
        Vic20MachineTests.Type(machine, "NEW\r10 PRINT \"DISK\";6*7\r");
        Vic20MachineTests.Type(machine, "SAVE\"PROG\",8\r");
        Vic20TapeTests.WaitForReady(machine);
        Vic20MachineTests.Type(machine, "NEW\rLOAD\"PROG\",8\r");
        Vic20TapeTests.WaitForReady(machine);
        Vic20MachineTests.Type(machine, "RUN\r");
        Shows(machine, drive, "DISK 42");
        Vic20MachineTests.Type(machine, "VERIFY\"PROG\",8\r");
        Vic20TapeTests.WaitForReady(machine);
        machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "OK", Screen(machine));

        (byte[] image, IReadOnlyList<string> unreadable) = D64Format.Write(disk);
        unreadable.Should().BeEmpty();
        // The first directory sector, track 18 sector 1, after tracks 1-17's 21 sectors each.
        image.AsSpan(((17 * 21) + 1) * 256, 256).IndexOf("PROG"u8).Should().BePositive("the directory names the file");

        Command(machine, "R0:RENAMED=PROG").Should().Contain("RESULT 0 OK");
        Command(machine, "S0:RENAMED").Should().Contain("RESULT 1 FILES SCRATCHED");
        Command(machine, "V0").Should().Contain("RESULT 0 OK");
        Command(machine, "I0").Should().Contain("RESULT 0 OK");

        // A protected disk: the format job ends in WRITE PROTECT ON after its retries, but DOS 2.6 answers N with READ
        // ERROR, as MAME's 1541 does. A scratch answers WRITE PROTECT ON (DrivesListTheirOwnDisksAndSeeAChange).
        drive.Drive.SetWriteProtected(writeProtected: true);
        Command(machine, "N0:REFUSED,RF").Should().Contain("RESULT 21 READ ERROR");
    }

    /// <summary>
    ///  The disks of MAME's list load: Speakeasy's, a D64, and VIC File, VIC Writer and Simplicalc, G64s. (The Data 20
    ///  demo, whose directory <see cref="DirectoryLists"/> reads, needs the Video Pak cartridge to run.)
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    [TestMethod]
    [DataRow("vicfile")]
    [DataRow("vicwrite")]
    [DataRow("simpcalc")]
    [DataRow("speakez")]
    public void MameDiskLoads(string software)
    {
        (Vic20Machine machine, Cbm1541 drive) = Machine();
        (CommodoreDisk disk, CommodoreDiskCodec codec) = CommodoreDiskCodec.Load(Image(software));
        drive.Drive.Insert(disk, software, codec.Format);
        Vic20MachineTests.RunToReady(machine);
        Vic20MachineTests.Type(machine, "LOAD\"*\",8\r");
        Vic20TapeTests.WaitForReady(machine);

        Shows(machine, drive, "LOADING");
        if (Screen(machine).Contains("ERROR", StringComparison.Ordinal)) { Assert.Fail(DriveState(machine, drive)); }
        (machine.Bus.Peek(0x2D) | (machine.Bus.Peek(0x2E) << 8)).Should().BeGreaterThan(0x1010, "a program loaded");
    }

    // Fails with the screen and the drive's state, which reading the command channel adds, unless the screen shows the
    // text.
    private static void Shows(Vic20Machine machine, Cbm1541 drive, string text)
    {
        if (!Screen(machine).Contains(text, StringComparison.Ordinal))
        {
            Assert.Fail($"No {text}:\n{DriveState(machine, drive)}");
        }
    }

    // Sends a command to the drive's command channel and prints its answer: RESULT, the number and the message.
    private static string Command(Vic20Machine machine, string command)
    {
        Vic20MachineTests.Type(machine, $"NEW\r10 OPEN15,8,15,\"{command}\":INPUT#15,A,B$:PRINT\"RESULT\";A;B$:CLOSE15\rRUN\r");
        Vic20TapeTests.WaitForReady(machine);
        return string.Concat(machine.ReadTextScreen());
    }

    private static string DriveState(Vic20Machine machine, Cbm1541 drive)
    {
        Vic20MachineTests.Type(machine, "NEW\r10 OPEN15,8,15:INPUT#15,A,B$,C,D:PRINTA;B$;C;D\rRUN\r");
        Vic20TapeTests.WaitForReady(machine);
        string jobs = string.Join(' ', Enumerable.Range(0, 8).Select(i => drive.Ram[i].ToString("X2")));
        string state = $"pos {drive.Drive.Position} motor {drive.Drive.Motor} jobs {jobs}";
        return $"{Screen(machine)}\n{state} pc {drive.Processor.Registers.ProgramCounter:X4} sync {drive.GateArray.Sync}";
    }

    /// <summary>
    ///  Reads a disk image from MAME's <c>vic1001_flop</c> list.
    /// </summary>
    /// <param name="software">The list's name for the disk.</param>
    /// <returns>The image.</returns>
    internal static byte[] Image(string software)
    {
        string zip = TestMedia.PathOf("vic20-media", "extract", "vic1001_flop", "vic1001_flop", software + ".zip");
        if (!File.Exists(zip))
        {
            Assert.Inconclusive("MAME's vic1001_flop list is missing; see vic20-media's README.");
        }

        using ZipArchive archive = ZipFile.OpenRead(zip);
        using MemoryStream stream = new();
        using (Stream entry = archive.Entries[0].Open()) { entry.CopyTo(stream); }
        return stream.ToArray();
    }

    private static string Screen(Vic20Machine machine) => string.Join('\n', machine.ReadTextScreen());
}
