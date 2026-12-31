// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;
// An instruction's address with the registers before it; the B flag is left out, since MAME shows it set.
using Row = (ushort Pc, byte A, byte X, byte Y, byte P, byte S);
// A trace split into the main program and the interrupt handlers' passes.
using Streams = (
    System.Collections.Generic.List<(ushort Pc, byte A, byte X, byte Y, byte P, byte S)> Main,
    System.Collections.Generic.List<System.Collections.Generic.List<(ushort Pc, byte A, byte X, byte Y, byte P, byte S)>> Handlers);

namespace Retrocore.Tests;

/// <summary>
///  The 1571's DOS 3.0 against MAME's <c>c1571</c> on its <c>c128</c>: the drive must run the same instructions, with
///  the same registers until the DOS first reads its ports, compared as <see cref="Vic20DiskOracleTests"/> compares
///  the 1541's.
/// </summary>
/// <remarks>
///  <para>
///   MAME runs <c>tools/Pet4040Oracle.lua</c> with the drive's 6502 (<c>:iec8:c1571:u1</c>) as the one traced, from
///   MAME's <c>c128.zip</c> and <c>c1571.zip</c> beside <c>RETROCORE_C128_ROMS</c> (the plans repository's
///   <c>RetroCore/assets/c128-roms/mame</c>), with MAME's default BIOS (the 1986 ROMs) and its 40/80 key down, as
///   <see cref="C128OracleTests"/> runs it. Ours takes the same DOS from MAME's set unzipped as <c>c1571</c> under
///   <c>RETROCORE_C128_ROMS</c>.
///  </para>
///  <para>
///   No disk is read: on MAME's c1571 the DOS's first jobs after it starts the motor (the seek, then a read, for
///   <c>LOAD "$",8</c> in C128 mode) end with <c>$03</c>, no sync found, and the DOS retries until a read succeeds,
///   where ours succeed at once after the same instructions. The DOS's wait for the motor has run its course on both,
///   so MAME's mechanism is not yet giving flux; no document here gives the 1571 motor's start time, so ours is left
///   as it is.
///  </para>
///  <para>
///   MAME's 128 sends its fast byte, which turns the DOS to the 1571 mode, about six of the DOS's timer interrupts
///   (90 ms) before ours; the passes are compared as the 1541's are, skipping where one side takes a step sooner.
///  </para>
/// </remarks>
[TestClass]
public class C128DiskOracleTests
{
    private const string Tag = ":iec8:c1571:u1";

    // DOS 3.0's controller and where its interrupt handlers' calls of it return. The reset points the handler's vector
    // at $02A9 to $9D88 ($FF82), whose calls of $F2B0 return to $9DCD for the timer and $9DD8 after a BRK; the 1571
    // mode points it to $9DDE, whose calls of $92BA return to $9E0B after a BRK and $9E14 for the timer. The
    // 1541-style handler at $FE6A, whose call returns to $FE7F, is not used.
    private static readonly HashSet<ushort> s_controllers = [0xF2B0, 0x92BA];
    private static readonly HashSet<ushort> s_controllerReturns = [0x9DCD, 0x9DD8, 0x9E0B, 0x9E14];

    // Where the 1571 mode's controller, about to step the head outward, starts to look at the track 0 sensor.
    private const ushort TrackZeroLook = 0x9A5C;

    /// <summary>
    ///  From power-on, the DOS's RAM and ROM tests and its start-up, through the 128's start-up and its fast byte, to
    ///  the wait for the computer, with no disk.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void PowerOnMatchesMame() => Compare(seconds: 3);

    private static void Compare(int seconds)
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        string roms = Path.Join(Path.GetDirectoryName(C128MachineTests.RomRoot), "mame");
        if (!File.Exists(mame) || !File.Exists(Path.Join(roms, "c1571.zip")) || !File.Exists(Path.Join(roms, "c128.zip")))
        {
            Assert.Inconclusive("MAME or the c128 and c1571 ROM sets are missing.");
        }

        C128Machine machine = C128MachineTests.Machine();
        machine.Mmu.Key4080Down = true;
        Cbm1571 unit = machine.AddDisk(Cbm1571Tests.Roms());
        List<string> arguments = ["c128", "-iec8", "c1571"];
        Dictionary<string, string> environment = new() { ["RETRO_CPU"] = Tag };
        ushort irq = (ushort)(unit.Bus.Peek(0xFFFE) | (unit.Bus.Peek(0xFFFF) << 8));
        Streams expected = Vic20DiskOracleTests.Split(
            PetOracleTests.RunMame(mame, arguments, roms, seconds, "Pet4040Oracle.lua", environment),
            irq,
            unit.Bus.Peek,
            s_controllers,
            s_controllerReturns);

        Streams actual = Vic20DiskOracleTests.Split(
            Run(machine, unit, seconds),
            irq,
            unit.Bus.Peek,
            s_controllers,
            s_controllerReturns);

        unit.FastMode.Should().BeTrue("the 128's fast byte turned the DOS to the 1571 mode");
        expected.Main.Count.Should().BeGreaterThan(300, "MAME traced the DOS");
        expected.Handlers.Count.Should().BeGreaterThan(10, "the controller ran its passes");
        int main = Math.Min(expected.Main.Count, actual.Main.Count);
        Pet4040OracleTests.Match("the main program", expected.Main[..main], actual.Main[..main], registers: true);
        Vic20DiskOracleTests.MatchPasses(expected.Handlers, actual.Handlers);
        Math.Abs(expected.Handlers.Count - actual.Handlers.Count).Should().BeLessThanOrEqualTo(
            expected.Handlers.Count / 50,
            "the DOS takes as many interrupts");
    }

    // Each instruction the drive starts, with the registers before it, for the seconds given from power-on: in the
    // 1571 mode two of its cycles run each microsecond.
    private static List<Row> Run(C128Machine machine, Cbm1571 unit, int seconds)
    {
        // The registers' power-on contents are happenstance; take MAME's once the reset sequence is done.
        while (!unit.Processor.IsInstructionBoundary) { machine.Step(); }
        ProcessorRegisters start = unit.Processor.Registers;
        start.Accumulator = 0;
        start.X = 0x80;
        start.Y = 0;
        start.StackPointer = 0xFD;
        start.Status = StatusRegister.IRQBDisable | StatusRegister.Zero | (StatusRegister)0x20;
        unit.Processor.Registers = start;

        // The head stays where it was left at power off. In MAME a step moves it from there whichever phase holds it,
        // and the 1571 mode's first three looks find it off track 0, all later ones on it. Ours goes to the half track
        // that the phase holds, so it takes more steps, and the phases draw it off its stop again. From the fourth look
        // on, keep it where MAME's is.
        unit.Drive.Position = 2;
        int looks = 0;

        List<Row> rows = [Row(unit)];
        bool boundary = true;
        unit.ProcessorCycled = () =>
        {
            if (!unit.Processor.IsInstructionBoundary)
            {
                boundary = false;
            }
            else if (!boundary)
            {
                if (unit.Processor.Registers.ProgramCounter == TrackZeroLook && unit.FastMode && ++looks > 3)
                {
                    unit.Drive.Position = 0;
                }

                rows.Add(Row(unit));
                boundary = true;
            }
        };

        machine.RunUntil(static _ => false, (ulong)(seconds * machine.Vic.CpuHertz));

        unit.ProcessorCycled = null;
        return rows;
    }

    private static Row Row(Cbm1571 unit)
    {
        ProcessorRegisters r = unit.Processor.Registers;
        return (r.ProgramCounter, r.Accumulator, r.X, r.Y, (byte)((byte)r.Status & 0xEF), r.StackPointer);
    }
}
