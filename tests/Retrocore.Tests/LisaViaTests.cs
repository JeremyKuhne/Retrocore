// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Lisa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa I/O board's two VIAs: where their registers answer, their clock, and the interrupt levels they request.
/// </summary>
[TestClass]
public class LisaViaTests
{
    private static readonly M68000BusAccess s_word = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);
    private static readonly M68000BusAccess s_lower = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);
    private static readonly M68000BusAccess s_upper = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);

    /// <summary>
    ///  The keyboard VIA's registers are two bytes apart from <c>$DD81</c> and the parallel VIA's eight apart from
    ///  <c>$D901</c>, on the low byte, and end their cycles with VPA; an access to the high byte alone doesn't reach
    ///  the VIA. Each VIA answers through its block, the parallel VIA's <c>$D800</c>-<c>$DBFF</c> and the keyboard
    ///  VIA's <c>$DC00</c>-<c>$DFFF</c>, its registers repeating; below them, <c>$D400</c>-<c>$D7FF</c>, is a bus
    ///  error.
    /// </summary>
    [TestMethod]
    public void RegistersAnswerAtTheirAddresses()
    {
        LisaBus bus = MappedBus();

        // DDRA, register 3, of each.
        Write(bus, 0xDD87, 0x5A).Ending.Should().Be(BusEnding.Peripheral);
        bus.KeyboardVia.Read(3).Should().Be(0x5A);
        Write(bus, 0xD919, 0xA5).Ending.Should().Be(BusEnding.Peripheral);
        bus.ParallelVia.Read(3).Should().Be(0xA5);

        bus.Read(0xFC_DD86, s_word, out ushort value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0x5A);
        bus.Read(0xFC_D918, s_lower, out value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0xA5);

        bus.Write(0xFC_DD86, s_upper, 0x1111).Ending.Should().Be(BusEnding.Peripheral);
        bus.KeyboardVia.Read(3).Should().Be(0x5A, "the high byte doesn't reach the VIA");

        // IER, register 14, of the parallel VIA is at $D971.
        Write(bus, 0xD971, 0xC0);
        bus.ParallelVia.Read(14).Should().Be(0xC0);

        // DDRA again, 32 bytes on in the keyboard VIA's block and 128 on in the parallel VIA's.
        bus.Read(0xFC_DDA6, s_lower, out value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0x5A);
        bus.Read(0xFC_DC06, s_lower, out value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0x5A);
        bus.Read(0xFC_D998, s_lower, out value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0xA5);
        bus.Read(0xFC_D818, s_lower, out value).Ending.Should().Be(BusEnding.Peripheral);
        (value & 0xFF).Should().Be(0xA5);

        bus.Read(0xFC_D400, s_word, out _).Should().Be(BusResponse.BusError);
        bus.Read(0xFC_D7FE, s_word, out _).Should().Be(BusResponse.BusError);
    }

    /// <summary>
    ///  A VIA's cycle ends with the first fall of E, a multiple of ten clocks, at least ten after the memory cycle it starts
    ///  with, and the boards run to the start of E's last cycle in it.
    /// </summary>
    /// <param name="clock">The clock the cycle starts at.</param>
    /// <param name="wait">The clocks it waits.</param>
    [TestMethod]
    [DataRow(0, 6)]
    [DataRow(1, 15)]
    [DataRow(8, 8)]
    [DataRow(10, 16)]
    [DataRow(13, 13)]
    [DataRow(20, 6)]
    public void CyclesEndWithTheEClock(int clock, int wait)
    {
        LisaBus bus = MappedBus();
        bus.RunTo((ulong)clock);
        bus.Read(0xFC_DD86, s_word, out _).WaitClocks.Should().Be((byte)wait);
        bus.ViaClock.Cycles.Should().Be((clock + wait + 4) / 10 - 1);
    }

    /// <summary>
    ///  The VIAs count once every ten 68000 clocks. Timer 1 of the keyboard VIA requests level 2, of the parallel VIA
    ///  level 1, and the keyboard VIA wins over the parallel VIA; reset clears both.
    /// </summary>
    [TestMethod]
    public void TimersInterruptAtTheirLevels()
    {
        LisaBus bus = MappedBus();
        StartTimer(bus, 0xD901, spacing: 8, count: 20);
        bus.RunTo(10 * LisaBus.ClocksPerViaCycle);
        bus.ViaClock.Cycles.Should().Be(10);
        bus.InterruptLevel.Should().Be(0);
        bus.RunTo(30 * LisaBus.ClocksPerViaCycle);
        bus.InterruptLevel.Should().Be(1);

        StartTimer(bus, 0xDD81, spacing: 2, count: 20);
        bus.RunTo(60 * LisaBus.ClocksPerViaCycle);
        bus.InterruptLevel.Should().Be(2);

        bus.Reset();
        bus.InterruptLevel.Should().Be(0);
    }

    /// <summary>
    ///  A timer's interrupt is from the VIAs' last cycle's end, and one that an edge on a pin brings from the step's end.
    /// </summary>
    [TestMethod]
    public void InterruptsAreFromACyclesEndOrAPinsEdge()
    {
        LisaBus bus = MappedBus();
        bus.KeyboardVia.Write(14, 0x82);
        bus.RunTo(1004);
        bus.KeyboardVia.CA1 = !bus.KeyboardVia.CA1;
        bus.KeyboardVia.CA1 = !bus.KeyboardVia.CA1;
        bus.InterruptLevel.Should().Be(2);
        bus.InterruptClock(1000 - 4).Should().Be(1004);

        bus.KeyboardVia.Write(13, 0x7F);
        StartTimer(bus, start: 0xDD81, spacing: 2, count: 3);
        while (bus.InterruptLevel == 0) { bus.RunTo(bus.Video.Clock + 1); }
        ulong raised = bus.Video.Clock;
        (raised % LisaBus.ClocksPerViaCycle).Should().Be(0);
        bus.RunTo(raised + 3);
        bus.InterruptClock(raised - 1).Should().Be(raised);
    }

    /// <summary>
    ///  A boot program points the level 2 autovector at a handler, starts the keyboard VIA's timer 1 free-running
    ///  and stops; the handler counts and clears each underflow, so the count follows the timer.
    /// </summary>
    [TestMethod]
    public void ProgramTakesTheKeyboardViaInterrupt()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                        .cpu M68000
                        .org 0
                        .dbyt $0000, $8000
                        .dbyt $0000, Start
                Start:  JMP [Mapped + $FE0000].L
                Mapped: MOVE.W #$0700,[$008000].L    ; segment 0: memory
                        MOVE.W #$0000,[$008008].L
                        MOVE.W #$0900,[$FC8000].L    ; segment 126: I/O
                        MOVE.W #$0000,[$FC8008].L
                        MOVE.W #$0F00,[$FE8000].L    ; segment 127: special I/O
                        MOVE.W #$0000,[$FE8008].L
                        TST.W [$FCE012].L            ; leave setup mode
                        LEA [Timer + $FE0000].L,A0
                        MOVE.L A0,[$0068].L          ; the level 2 autovector
                        MOVE.B #$40,[$FCDD97].L      ; ACR: timer 1 free-running
                        MOVE.B #$C0,[$FCDD9D].L      ; IER: timer 1
                        MOVE.B #$E6,[$FCDD89].L      ; timer 1: 998, a period of 1,000 cycles
                        MOVE.B #$03,[$FCDD8B].L
                Wait:   STOP #$2000
                        BRA Wait
                Timer:  ADDQ.L #1,D7
                        TST.B [$FCDD89].L            ; clear the flag
                        RTE
                """),
            new AssemblyOptions(M68000Isa.Name, 0, LisaBus.BootRomSize));

        result.Diagnostics.Should().BeEmpty();
        byte[] rom = new byte[LisaBus.BootRomSize];
        result.Sections[0].Bytes.Span.CopyTo(rom);

        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        M68000Processor<LisaBus> processor = new(bus);
        processor.Reset();
        while (processor.Clocks < 10_500 * LisaBus.ClocksPerViaCycle)
        {
            bus.RunTo(processor.Clocks);
            processor.InterruptLevel = bus.InterruptLevel;
            processor.Step();
        }

        processor.Registers.D7.Should().Be(10u);
    }

    private static LisaBus MappedBus()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        bus.Mmu.WriteOrigin(126, 0);
        bus.Mmu.WriteLimit(126, 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }

    private static BusResponse Write(LisaBus bus, uint offset, byte value) =>
        bus.Write(0xFC_0000 | (offset & ~1u), s_lower, value);

    // Enables timer 1's interrupt and starts it one-shot from the VIA at `start` with registers `spacing` apart.
    private static void StartTimer(LisaBus bus, uint start, uint spacing, ushort count)
    {
        Write(bus, start + (14 * spacing), 0xC0);
        Write(bus, start + (4 * spacing), (byte)count);
        Write(bus, start + (5 * spacing), (byte)(count >> 8));
    }
}
