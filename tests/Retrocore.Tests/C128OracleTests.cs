// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics;
using System.Globalization;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Commodore.C128;
// An instruction's address with the registers before it; the B flag is left out, since MAME shows it set.
using Row = (ushort Pc, byte A, byte X, byte Y, byte P, byte S);

namespace Retrocore.Tests;

/// <summary>
///  The 128 against MAME's <c>c128</c>: from power-on the Z80's start-up and then the 8502's, through the kernal and
///  BASIC to <c>READY.</c> and the wait for a key, must run the same instructions with the same registers.
/// </summary>
/// <remarks>
///  <para>
///   MAME (<c>RETROCORE_MAME</c>, or <c>mame/mame.exe</c> in the test cache) runs <c>tools/C128Oracle.lua</c>, which
///   traces the Z80 (<c>:u10</c>) or the 8502 (<c>:u6</c>), with the serial bus's drive slot empty, from MAME's
///   <c>c128.zip</c> beside <c>RETROCORE_C128_ROMS</c> (the plans repository's
///   <c>RetroCore/assets/c128-roms/mame</c>). MAME's 1986 ROMs are its default BIOS, <c>r4</c>; its 1985 ROMs are
///   <c>r2</c>. MAME starts with the 40/80 key down, on the 80-column screen; a configuration file starts it up, on the
///   40-column screen.
///  </para>
///  <para>
///   What is happenstance is made MAME's: the registers at power-on, and the RAM's contents, which in MAME are 64
///   bytes of <c>$00</c> and 64 of <c>$FF</c> in turn, a byte out of step with the 64-byte boundaries (read from MAME:
///   the kernal's check for <c>CBM</c> at bank 1's <c>$FFF5</c>-<c>$FFF7</c> reads <c>$FFF7</c> before writing it).
///  </para>
///  <para>
///   What MAME doesn't model is left out of the comparison. MAME runs the Z80 at a full 4 MHz with no wait states, and
///   ours has none yet, so the Z80's trace compares its T-states exactly. MAME's VIC-IIe takes no cycles on bad lines,
///   so the 8502's cycles diverge from ours once the screen is on, and the 8502's trace compares only instructions and
///   registers, never cycles; and the kernal's wait for the raster's line 256 (<c>$E142</c>-<c>$E145</c>) loops a
///   different number of times; its rows are left out, as are the interrupts, from the vector's target to the RTI.
///   MAME's 8563 has its own frame and block timing, so the rows of the kernal's waits for the VDC to be ready (each
///   <c>BIT $D600</c> and the <c>BPL</c> back to it) are left out, the status's VBLANK bit that the kernal reads at
///   <c>$E17E</c> is masked, and the zero flag that a status read leaves is masked until an instruction sets it again.
///   MAME's 6526 starts a stopped one-shot timer when its high byte is written (see <see cref="C64OracleTests"/>), so
///   the start bit the kernal reads back at <c>$E5ED</c>, and the zero flag from the interrupt control register read at
///   <c>$E5F7</c>, are masked too. MAME reads colour RAM's high nibble as 0, where ours sets it, so it is masked where
///   the screen editor's read of colour RAM at <c>$CB5E</c> leaves it, in the rows of the next two instructions
///   (<c>$CB60</c> and <c>$CB62</c>). Each mask is keyed by the address of the instruction after the read, whose row
///   holds the registers the read left; the zero flag's masks last until an instruction sets the flag again. And MAME
///   reads the configuration register's bit 7 as 1 whatever was written (the documents give the register as read and
///   write); the script's memory taps give back the bit as written.
///  </para>
/// </remarks>
[TestClass]
public class C128OracleTests
{
    // MAME's frame at three seconds falls a hair before them on its clock, so the script is asked for that frame by a
    // time just before it.
    private const double MameEnd = 2.999;

    // The kernal's IRQ handler (at $FFFE in every configuration).
    private const ushort Irq = 0xFF17;

    // Rows left out: the wait for the raster's line 256.
    private static readonly HashSet<ushort> s_rasterWait = [0xE142, 0xE145];

    /// <summary>
    ///  The Z80's start-up from the BIOS to the hand-over to the 8502, instruction by instruction and cycle by cycle.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    /// <param name="bios">MAME's BIOS with those ROMs.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(1986, "r4")]
    [DataRow(1985, "r2")]
    public void Z80StartUpMatchesMame(int year, string bios)
    {
        string mame = MameOrSkip();
        C128Machine machine = Machine(year, eightyColumns: true);
        List<ColecoTraceRow> actual = [ColecoMameTraces.Row(0, machine.Z80.Registers)];
        machine.ProcessorCycled = () =>
        {
            if (machine.Mmu.Z80Enabled && machine.Z80.IsInstructionBoundary)
            {
                actual.Add(ColecoMameTraces.Row(machine.Z80.CycleCount, machine.Z80.Registers));
            }
        };

        machine.RunUntil(static m => m.ProcessorStarted, 100_000).Should().BeTrue("the Z80 hands over");
        List<ColecoTraceRow> expected = ColecoMameTraces.Parse(RunMame(mame, ":u10", bios, eightyColumns: true, 0.05));

        expected.Count.Should().BeGreaterThan(100, "MAME ran");
        ColecoMameTraces.ShouldMatch(expected, actual);
        actual.Should().HaveCount(expected.Count);
    }

    /// <summary>
    ///  The 8502 from the hand-over through the kernal's start-up, BASIC's banner and <c>READY.</c> to the wait for a
    ///  key, on either screen.
    /// </summary>
    /// <param name="year">The ROMs' year.</param>
    /// <param name="bios">MAME's BIOS with those ROMs.</param>
    /// <param name="eightyColumns">Whether the 40/80 key is down, for the 80-column screen.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DataRow(1986, "r4", true)]
    [DataRow(1986, "r4", false)]
    [DataRow(1985, "r2", true)]
    [DataRow(1985, "r2", false)]
    public void BootMatchesMame(int year, string bios, bool eightyColumns)
    {
        string mame = MameOrSkip();
        C128Machine machine = Machine(year, eightyColumns);
        List<Row> ours = TraceMachine(machine, seconds: 3);
        List<Row> mames = ParseRows(RunMame(mame, ":u6", bios, eightyColumns, MameEnd));

        List<Row> expected = Normalize(mames, machine);
        List<Row> actual = Normalize(ours, machine);
        expected.Count.Should().BeGreaterThan(100_000, "MAME reached READY.");
        int count = Math.Min(expected.Count, actual.Count);
        for (int i = 0; i < count; i++)
        {
            if (expected[i] != actual[i])
            {
                string context = string.Join(
                    '\n',
                    Enumerable.Range(Math.Max(0, i - 8), Math.Min(12, count - Math.Max(0, i - 8)))
                        .Select(j => $"{PetOracleTests.Show(expected[j])}    {PetOracleTests.Show(actual[j])}"));

                Assert.Fail($"Instruction {i} of {count} differs (MAME, then ours):\n{context}");
            }
        }

        // Both end in the same loop, each counted once.
        Math.Abs(expected.Count - actual.Count).Should().BeLessThan(16);
        string[] screen = eightyColumns ? machine.Bus.Vdc.ReadTextScreen() : machine.ReadTextScreen();
        screen.Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));
    }

    private static string MameOrSkip()
    {
        string mame = Environment.GetEnvironmentVariable("RETROCORE_MAME")
            ?? Path.Join(ExternalTestData.Root, "mame", "mame.exe");

        if (!File.Exists(mame) || !File.Exists(Path.Join(MameRoms, "c128.zip")))
        {
            Assert.Inconclusive("MAME or its c128 set is missing.");
        }

        return mame;
    }

    private static string MameRoms => Path.Join(Path.GetDirectoryName(C128MachineTests.RomRoot), "mame");

    // The machine at power-on with what is happenstance made MAME's.
    private static C128Machine Machine(int year, bool eightyColumns)
    {
        C128Machine machine = C128MachineTests.Machine(year);
        machine.Mmu.Key4080Down = eightyColumns;
        for (int address = 0; address < machine.Bus.Ram.Length; address++)
        {
            machine.Bus.Ram[address] = ((address - 1) & 0x40) != 0 ? (byte)0xFF : (byte)0x00;
        }

        Z80Registers z80 = machine.Z80.Registers;
        z80.AF = 0x0040;
        z80.IX = 0xFFFF;
        z80.IY = 0xFFFF;
        z80.SP = 0x0000;
        machine.Z80.Registers = z80;
        return machine;
    }

    // Each instruction the 8502 starts, with the registers before it, for the seconds given from power-on.
    private static List<Row> TraceMachine(C128Machine machine, int seconds)
    {
        List<Row> rows = [];
        bool started = false;
        ulong last = 0;
        machine.ProcessorCycled = () =>
        {
            if (machine.Mmu.Z80Enabled || !machine.Processor.IsInstructionBoundary)
            {
                return;
            }

            ProcessorRegisters r = machine.Processor.Registers;
            if (!started)
            {
                // The registers' power-on contents are happenstance; take MAME's.
                started = true;
                r.Accumulator = 0;
                r.X = 0x80;
                r.Y = 0;
                r.StackPointer = 0xFD;
                r.Status |= StatusRegister.Zero;
                machine.Processor.Registers = r;
            }

            // A boundary held by RDY is the same instruction still to start.
            ulong cycle = machine.Processor.CycleCount;
            bool held = rows.Count != 0 && rows[^1].Pc == r.ProgramCounter && cycle - last <= 1;
            last = cycle;
            if (!held)
            {
                rows.Add((r.ProgramCounter, r.Accumulator, r.X, r.Y, (byte)((byte)r.Status & 0xEF), r.StackPointer));
            }
        };

        machine.RunUntil(static _ => false, (ulong)(seconds * machine.Vic.CpuHertz));
        machine.ProcessorCycled = null;
        return rows;
    }

    // Leaves out the interrupts and the waits, masks what MAME models otherwise, and counts loops once.
    private static List<Row> Normalize(List<Row> rows, C128Machine machine)
    {
        List<Row> kept = [];
        bool zeroUnknown = false;
        foreach (Row original in PetOracleTests.WithoutInterrupts(rows, Irq, machine.Bus.Peek))
        {
            Row row = original;
            if (s_rasterWait.Contains(row.Pc))
            {
                continue;
            }

            if (IsVdcWait(row.Pc, machine.Bus.Peek))
            {
                zeroUnknown = true;
                continue;
            }

            row = row.Pc switch
            {
                // LDA $D600 read the VDC's status: its VBLANK bit.
                0xE181 => row with { A = (byte)(row.A & ~0x20) },
                // LDA $DC0E read CIA 1's control register A: MAME's start bit.
                0xE5F0 => row with { A = (byte)(row.A & ~0x01) },
                // LDA ($E2),Y at $CB5E read colour RAM; its high nibble, and the N and Z flags it set, stay through
                // STA $F2 at $CB60 until LDA ($E0),Y at $CB62.
                0xCB60 or 0xCB62 => row with { A = (byte)(row.A & 0x0F), P = (byte)(row.P & ~0x82) },
                _ => row
            };

            if (zeroUnknown)
            {
                row = row with { P = (byte)(row.P & ~0x02) };
            }

            kept.Add(row);
            if (SetsZero(machine.Bus.Peek(row.Pc)))
            {
                zeroUnknown = false;
            }

            // BIT $DC0D read CIA 1's interrupt control register, which MAME's started timer has flagged.
            if (row.Pc == 0xE5F7)
            {
                zeroUnknown = true;
            }
        }

        return PetOracleTests.Collapse(kept);
    }

    // Whether an instruction is part of a wait for the VDC to be ready: BIT $D600, or the BPL after it.
    private static bool IsVdcWait(ushort pc, Func<ushort, byte> peek)
    {
        return IsBitStatus(pc) || (peek(pc) == 0x10 && IsBitStatus((ushort)(pc - 3)));

        bool IsBitStatus(ushort at) =>
            peek(at) == 0x2C && peek((ushort)(at + 1)) == 0x00 && peek((ushort)(at + 2)) == 0xD6;
    }

    // Whether an opcode sets the zero flag: all but the stores, branches, jumps, JSR, RTS, pushes, flag
    // instructions, NOP, TXS and BRK.
    private static bool SetsZero(byte opcode) => opcode switch
    {
        0x81 or 0x85 or 0x8D or 0x91 or 0x95 or 0x99 or 0x9D or 0x86 or 0x8E or 0x96 or 0x84 or 0x8C or 0x94 => false,
        0x10 or 0x30 or 0x50 or 0x70 or 0x90 or 0xB0 or 0xD0 or 0xF0 => false,
        0x4C or 0x6C or 0x20 or 0x60 or 0x00 => false,
        0x18 or 0x38 or 0x58 or 0x78 or 0xB8 or 0xD8 or 0xF8 => false,
        0x48 or 0x08 or 0x9A or 0xEA => false,
        _ => true
    };

    // Runs MAME with the tracing script and returns its trace's lines.
    private static List<string> RunMame(string mame, string cpu, string bios, bool eightyColumns, double seconds)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-mame").FullName;
        try
        {
            string output = Path.Join(work, "trace.log");
            if (!eightyColumns)
            {
                // The 40/80 key is a toggle MAME keeps in its configuration; up is 1.
                File.WriteAllText(
                    Path.Join(work, "c128.cfg"),
                    """
                    <?xml version="1.0"?>
                    <mameconfig version="10">
                        <system name="c128">
                            <input>
                                <port tag=":40_80" type="KEYBOARD" mask="1" defvalue="0" value="1" />
                            </input>
                        </system>
                    </mameconfig>
                    """);
            }

            ProcessStartInfo start = new(mame)
            {
                WorkingDirectory = work,
                UseShellExecute = false,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };

            string[] arguments =
            [
                "c128", "-bios", bios, "-iec8", "", "-rompath", MameRoms, "-cfg_directory", work,
                "-nvram_directory", work, "-video", "none", "-sound", "none", "-nothrottle", "-skip_gameinfo",
                "-debug", "-debugger", "none",
                "-seconds_to_run", ((int)Math.Ceiling(seconds) + 5).ToString(CultureInfo.InvariantCulture),
                "-autoboot_script", PetOracleTests.FindTool("C128Oracle.lua"), "-autoboot_delay", "0"
            ];

            foreach (string argument in arguments)
            {
                start.ArgumentList.Add(argument);
            }

            start.Environment["RETRO_CPU"] = cpu;
            start.Environment["RETRO_END"] = seconds.ToString(CultureInfo.InvariantCulture);
            start.Environment["RETRO_OUT"] = output;
            PetOracleTests.RunToExit(start);
            File.Exists(output).Should().BeTrue("the Lua script traces");
            return [.. File.ReadLines(output)];
        }
        finally
        {
            Directory.Delete(work, recursive: true);
        }
    }

    // "cycles a x y p sp|PC: disassembly", the stack pointer with MAME's page.
    private static List<Row> ParseRows(List<string> lines)
    {
        List<Row> rows = [];
        foreach (string line in lines)
        {
            int bar = line.IndexOf('|', StringComparison.Ordinal);
            if (bar < 0 || line.Length < bar + 5)
            {
                continue;
            }

            string[] fields = line[..bar].Split(' ');
            rows.Add((
                ushort.Parse(line.AsSpan(bar + 1, 4), NumberStyles.HexNumber, CultureInfo.InvariantCulture),
                Hex(fields[1]),
                Hex(fields[2]),
                Hex(fields[3]),
                (byte)(Hex(fields[4]) & 0xEF),
                (byte)(int.Parse(fields[5], NumberStyles.HexNumber, CultureInfo.InvariantCulture) & 0xFF)));
        }

        return rows;

        static byte Hex(string text) => byte.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
    }
}
