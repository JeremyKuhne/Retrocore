// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Apple3;
using Retrocore.Media;
using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  Apple III Pascal 1.0, 1.1 and 1.2 on the Apple III, from Apple's disks: it boots, its Filer lists the boot disk, and a program
///  is edited, compiled with a listing, and run.
/// </summary>
/// <remarks>
///  <para>
///   The disks (<c>Apple3Pascal1.1Disk1.dsk</c> and <c>Disk2.dsk</c>) are with the other Apple III disks
///   (<c>RETROCORE_APPLE3_DISKS</c>), and the ROMs are MAME's <c>apple3</c> set, as for <see cref="Apple3SosTests"/>.
///  </para>
/// </remarks>
[TestClass]
public class Apple3PascalTests
{
    // Each version's first disk, with SOS and the system, and second, with the Editor and Compiler. 1.0's first disk is
    // known for a damaged Filer, which lists its directory all the same. 1.2 is built from 1.1's disks and the update.
    private static string System(string version) => version == "1.0" ? "Apple3Pascal1.0Disk1BadFiler.dsk" : $"Apple3Pascal{version}Disk1.dsk";

    private static string Tools(string version) => $"Apple3Pascal{version}Disk2.dsk";

    /// <summary>
    ///  Builds Apple III Pascal 1.2's two disks, as its update disks say: 1.1's first disk with 1.2's interpreter and
    ///  system, and 1.1's second with 1.2's Editor and Compiler.
    /// </summary>
    /// <returns>
    ///  /PASCAL1, with SOS, the interpreter, the system and its settings; and /PASCAL2, with the Filer, Editor, Compiler
    ///  and library, which 1.2's larger system leaves no room for on the first.
    /// </returns>
    internal static (byte[] System, byte[] Tools) Pascal12()
    {
        SosVolume pascal1 = SosVolumeTests.Volume("Apple3Pascal1.1Disk1.dsk");
        SosVolume update1 = SosVolumeTests.Volume("Apple3Pascal1.2UpdateDisk1.dsk");
        SosVolume update2 = SosVolumeTests.Volume("Apple3Pascal1.2UpdateDisk2.dsk");

        SosVolumeBuilder system = new("PASCAL1");
        system.BootFrom(pascal1);
        system.Add(pascal1, "SOS.KERNEL");
        system.Add(pascal1, "SOS.DRIVER");
        system.Add(update1, "SOS.INTERP");
        system.Add(update1, "SYSTEM.PASCAL");
        system.Add(pascal1, "SYSTEM.MISCINFO");

        SosVolumeBuilder tools = new("PASCAL2");
        tools.Add(pascal1, "SYSTEM.FILER");
        tools.Add(update1, "SYSTEM.EDITOR");
        tools.Add(update1, "SYSTEM.SYNTAX");
        tools.Add(update2, "SYSTEM.COMPILER");
        tools.Add(pascal1, "SYSTEM.LIBRARY");
        return (system.Build(proDosOrder: false), tools.Build(proDosOrder: false));
    }

    // A version's disks: its first, and its second when asked for.
    private static Apple3Machine Boot(string version, bool tools)
    {
        if (version != "1.2") { return tools ? Boot(System(version), Tools(version)) : Boot(System(version)); }

        (byte[] system, byte[] second) = Pascal12();
        return tools ? Boot(("PASCAL1.dsk", system), ("PASCAL2.dsk", second)) : Boot(("PASCAL1.dsk", system));
    }

    /// <summary>
    ///  Pascal boots to its command line, and the Filer lists /PASCAL1.
    /// </summary>
    /// <param name="version">Apple III Pascal's version: 1.1 or 1.2, as 1.0's first disk has a damaged Filer.</param>
    [TestMethod]
    [DataRow("1.1")]
    [DataRow("1.2")]
    public void PascalBootsAndTheFilerListsItsDisk(string version)
    {
        // 1.2's Filer is on its second disk.
        Apple3Machine machine = Boot(version, tools: version == "1.2");
        RunUntil(machine, "Based on  U.C.S.D. Pascal II.1", seconds: 60);
        Type(machine, "\r");
        RunUntil(machine, "Command: E(dit, R(un, F(ile", seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));
        Type(machine, "F");
        RunUntil(machine, "Filer: L(dir", seconds: 30);
        Type(machine, "L");
        RunUntil(machine, "List what directory", seconds: 10);
        Type(machine, "*\r");
        RunUntil(machine, version == "1.2" ? "5 files listed" : "7 files listed", seconds: 30);
        Screen(machine).Should().Contain("SYSTEM.PASCAL");
    }

    /// <summary>
    ///  A program typed into the Editor (ending its insertion with CONTROL-C), saved to /PASCAL2, compiled with a
    ///  listing and run prints what it should, and its code file and listing read back from the disk.
    /// </summary>
    /// <param name="version">Apple III Pascal's version, 1.0, 1.1 or 1.2.</param>
    [TestMethod]
    [DataRow("1.0")]
    [DataRow("1.1")]
    [DataRow("1.2")]
    public void PascalCompilesAndRunsAProgram(string version)
    {
        Apple3Machine machine = Boot(version, tools: true);
        RunUntil(machine, "Based on  U.C.S.D. Pascal II.1", seconds: 60);
        Type(machine, "\r");
        RunUntil(machine, "Command: E(dit, R(un, F(ile", seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));

        CompileHello(machine);

        Type(machine, "X");
        RunUntil(machine, "Execute what file?", seconds: 30);
        Type(machine, "/PASCAL2/HELLO\r");
        RunUntil(machine, "\n21 ", seconds: 60);
        Screen(machine).Should().MatchRegex(@"\n7 +\n14 +\n21 ");

        WozDisk disk = machine.Drives[1].Eject() ?? throw new InvalidOperationException("The disk left the drive.");
        SosVolume volume = SosVolume.Read(SectorDiskReader.Read(disk, proDosOrder: false), proDosOrder: false);
        PascalSegment segment = PascalCodeFile.Read(volume.ReadFile("HELLO.CODE")).Segments.Should().ContainSingle().Subject;
        segment.Name.Should().Be("HELLO");
        segment.Version.Should().Be(version switch { "1.0" => 3, "1.1" => 4, _ => 6 });
        string[] show = [.. PcodeDisassembler.Disassemble(segment, segment.Procedures.Single(procedure => procedure.Index == 2)).Select(instruction => instruction.ToString())];
        show.Should().StartWith(["LOD 2, 3", "SLDL1", "SLDC 7", "MPI"]);

        if (version == "1.0") { return; }
        string listing = PascalTextFile.Read(volume.ReadFile("HELLO.LST.TEXT"));
        listing.Should().Contain("    9   1    1:2    13 SHOW(I)");
    }

    /// <summary>
    ///  At the interpreter's fetch in a procedure of a running program, the p-machine's frames read as the procedure,
    ///  its caller in the program, and the system below them.
    /// </summary>
    /// <param name="version">Apple III Pascal's version, 1.0, 1.1 or 1.2.</param>
    [TestMethod]
    [DataRow("1.0")]
    [DataRow("1.1")]
    [DataRow("1.2")]
    public void FramesReadFromTheMarkStack(string version)
    {
        Apple3Machine machine = Boot(version, tools: true);
        RunUntil(machine, "Based on  U.C.S.D. Pascal II.1", seconds: 60);
        Type(machine, "\r");
        RunUntil(machine, "Command: E(dit, R(un, F(ile", seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));
        CompileHello(machine);

        Type(machine, "X");
        RunUntil(machine, "Execute what file?", seconds: 30);
        Type(machine, "/PASCAL2/HELLO\r");
        IPascalMemory memory = new Retrocore.Hosting.Apple3PascalMemory(machine.Bus);
        ushort? fetch = null;
        PascalFrame? top = null;
        for (long step = 0; step < 50_000_000 && top is not { SegmentNumber: 1, Procedure: 2 }; step++)
        {
            machine.StepInstruction();
            ushort pc = machine.Processor.Registers.ProgramCounter;

            // Pascal 1.2's interpreter has more than one fetch, so the frame is read at whichever one runs.
            if (PascalInterpreter.IsFetch(machine.Bus.Peek, pc))
            {
                fetch = pc;
                top = PascalMachine.Top(memory, new PascalInterpreter("III", pc, 0x1A00, Extended: true));
            }
        }

        fetch.Should().NotBeNull();
        top.Should().NotBeNull();
        IReadOnlyList<PascalFrame> frames = PascalMachine.Frames(memory, new PascalInterpreter("III", fetch.GetValueOrDefault(), 0x1A00, Extended: true));
        frames.Select(frame => (frame.SegmentNumber, frame.Procedure)).Should().StartWith([(1, 2), (1, 1)]);
        frames[0].Offset.Should().Be(0);
        frames[1].Offset.Should().Be(0x10, "SHOW returns to the p-code after CLP 2, at 13 + 3");
        PascalMachine.Word(memory, frames[0].Local(1)).Should().Be(1, "N is 1 on the first call");
        frames.Should().HaveCountGreaterThan(2);
        frames[^1].SegmentNumber.Should().Be(0);
    }

    // Types HELLO into the Editor, saves it to /PASCAL2 and compiles it with a listing, ending at the command line.
    private static void CompileHello(Apple3Machine machine)
    {
        Type(machine, "E");

        // 1.2's Editor asks for a file where 1.1's says there is no workfile; RETURN starts an empty one either way.
        RunUntil(machine, "No workfile is present", seconds: 60, orElse: "Edit what file?");
        machine.RunFor(TimeSpan.FromSeconds(0.5));
        Type(machine, "\r");
        RunUntil(machine, ">Edit: A(djst", seconds: 30);
        Type(machine, "I");
        RunUntil(machine, ">Insert:", seconds: 10);
        Type(machine, "PROGRAM HELLO;\rVAR I: INTEGER;\rPROCEDURE SHOW(N: INTEGER);\rBEGIN\rWRITELN(N*7)\rEND;\r");
        Type(machine, "BEGIN\rFOR I := 1 TO 3 DO\rSHOW(I)\rEND.\r\u0003");
        RunUntil(machine, ">Edit: A(djst", seconds: 30);
        Type(machine, "Q");
        RunUntil(machine, "W(rite to a new file name", seconds: 10);
        Type(machine, "W");
        RunUntil(machine, "Name of output file", seconds: 10, orElse: "Write to what file?");
        Type(machine, "/PASCAL2/HELLO\r");
        RunUntil(machine, "bytes long", seconds: 60);
        Type(machine, "E");
        RunUntil(machine, "Command: E(dit, R(un, F(ile", seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));

        Type(machine, "C");
        RunUntil(machine, "Compile what text?", seconds: 60);
        Type(machine, "/PASCAL2/HELLO\r");
        RunUntil(machine, "To what codefile?", seconds: 10);
        Type(machine, "/PASCAL2/HELLO\r");
        // 1.0's Compiler asks for no listing.
        RunUntil(machine, "Listing file", seconds: 60, orElse: "Smallest available space");
        if (!Screen(machine).Contains("Smallest available space", StringComparison.Ordinal))
        {
            Type(machine, "/PASCAL2/HELLO.LST.TEXT\r");
        }

        RunUntil(machine, "Smallest available space", seconds: 120);
        RunUntil(machine, "Command: E(dit, R(un, F(ile", seconds: 30);
        machine.RunFor(TimeSpan.FromSeconds(1));
        machine.RunFor(TimeSpan.FromSeconds(1));
    }

    private static Apple3Machine Boot(params string[] disks)
    {
        (string, byte[])[] images = new (string, byte[])[disks.Length];
        for (int drive = 0; drive < disks.Length; drive++)
        {
            string path = Path.Join(SosVolumeTests.Disks, disks[drive]);
            if (!File.Exists(path))
            {
                Assert.Inconclusive($"Set RETROCORE_APPLE3_DISKS to a folder with {disks[drive]}.");
            }

            images[drive] = (disks[drive], File.ReadAllBytes(path));
        }

        return Boot(images);
    }

    private static Apple3Machine Boot(params (string Name, byte[] Image)[] disks)
    {
        Apple3Machine machine = Apple3MachineTests.Machine();
        for (int drive = 0; drive < disks.Length; drive++)
        {
            // A converted image is read-only; a writable copy takes the Editor's and Compiler's writes.
            WozDisk media = SectorDiskConverter.Convert(disks[drive].Image, proDosOrder: false);
            machine.Drives[drive].Insert(media.Writable(), disks[drive].Name, "DSK");
        }

        return machine;
    }

    private static void Type(Apple3Machine machine, string keys)
    {
        foreach (char key in keys) { machine.Bus.QueueKey((byte)key); }
    }

    private static string Screen(Apple3Machine machine) => string.Join('\n', machine.ReadTextScreen());

    private static void RunUntil(Apple3Machine machine, string text, int seconds, string? orElse = null)
    {
        Apple3DebugTarget target = new(machine);
        MediaRun.Until(target, Done, (ulong)target.ClockHertz * (ulong)seconds, $"Apple III Pascal screen containing '{text}'");

        bool Done()
        {
            string screen = Screen(machine);
            return screen.Contains(text, StringComparison.Ordinal) || (orElse is not null && screen.Contains(orElse, StringComparison.Ordinal));
        }
    }
}
