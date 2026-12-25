// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Lisa;
using Retrocore.Machines.Ti99;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, boundary, and zero-allocation regression tests for the optimized <see cref="Tms9901"/>,
///  <see cref="Ti99Keyboard"/>, <see cref="Ti99TapeDeck"/>, <see cref="LisaBus"/>, <see cref="LisaCops"/>,
///  <see cref="LisaFloppyController"/>, <see cref="LisaSonyDrive"/>, <see cref="C128Bus"/>, and <see cref="C128Mmu"/>
///  hot paths.
/// </summary>
[TestClass]
public sealed class MachineBusAndPeripheralPerfTests
{
    /// <summary>
    ///  Verifies <see cref="Tms9901"/>'s closed-form <see cref="Tms9901.Advance"/> against single-clock stepping across
    ///  disabled and enabled periods (including <c>1</c>, <c>2</c>, <c>3</c>, <c>15,625</c>, and <c>0x3FFF</c>, clock
    ///  mode hold vs. interrupt mode read-register tracking, and cleared interrupt latch at decrementer zero), plus
    ///  bit-parallel shared port/interrupt priority, <c>RST2</c>, and <see cref="Ti99Keyboard.Apply"/>.
    /// </summary>
    [TestMethod]
    public void Tms9901ClosedFormTimerBitParallelPinsAndKeyboardApplyMatchHardwareSemantics()
    {
        ReadOnlySpan<int> periods = [0, 1, 2, 3, 17, 15_625, 0x3FFF];
        ReadOnlySpan<long> jumps = [0, 1, 19, 45, 63, 64, 65, 128, 191, 192, 4_096, 100_007, 1_048_579];

        foreach (int period in periods)
        {
            foreach (bool holdClockMode in (ReadOnlySpan<bool>)[false, true])
            {
                Tms9901 bulk = new();
                ConfigureClock(bulk, period, enableLevel3Mask: true, leaveInClockMode: holdClockMode);
                int oraclePrescaler = 0;
                int oracleDecrementer = period;
                int oracleReadRegister = 0;
                bool oracleClockInterrupt = false;

                foreach (long jump in jumps)
                {
                    bulk.Advance(jump);
                    StepReferenceTimerClocks(
                        period,
                        holdClockMode,
                        jump,
                        ref oraclePrescaler,
                        ref oracleDecrementer,
                        ref oracleReadRegister,
                        ref oracleClockInterrupt);

                    byte? expectedInterrupt = period != 0 && oracleClockInterrupt ? (byte)Tms9901.ClockLevel : null;
                    bulk.Decrementer.Should().Be(oracleDecrementer, $"period={period} hold={holdClockMode} jump={jump}");
                    bulk.InterruptLevel.Should().Be(expectedInterrupt, $"irq period={period} jump={jump}");
                    AssertReadRegisterEqual(bulk, oracleReadRegister, holdClockMode);
                }

                // When period >= 2 and decrementer reaches 0, clearing mask bit 3 clears the clock interrupt latch;
                // advancing one more decrement from 0 reloads (period - 1) > 0 without re-latching the interrupt.
                if (period >= 2)
                {
                    ConfigureClock(bulk, period, enableLevel3Mask: true, leaveInClockMode: false);
                    bulk.Advance((long)period * Tms9901.ClocksPerDecrement);
                    bulk.Decrementer.Should().Be(0);
                    bulk.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);

                    bulk.WriteBit(Tms9901.ClockLevel, value: true);
                    bulk.InterruptLevel.Should().BeNull();

                    bulk.Advance(Tms9901.ClocksPerDecrement);
                    bulk.Decrementer.Should().Be(period - 1);
                    bulk.InterruptLevel.Should().BeNull();

                    bulk.Advance((long)(period - 1) * Tms9901.ClocksPerDecrement);
                    bulk.Decrementer.Should().Be(0);
                    bulk.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);

                    if (period >= 3)
                    {
                        // Multi-period advance starting directly from Decrementer == 0 with cleared interrupt latch.
                        bulk.WriteBit(Tms9901.ClockLevel, value: true);
                        bulk.InterruptLevel.Should().BeNull();
                        bulk.Advance(((2L * period) + 1) * Tms9901.ClocksPerDecrement);
                        bulk.Decrementer.Should().Be(period - 1);
                        bulk.InterruptLevel.Should().Be((byte)Tms9901.ClockLevel);
                    }
                }
            }
        }

        // Shared pins P7..P15 <-> INT15..INT7 (port = 22 - pin) and RST2 returning output ports to external inputs.
        Tms9901 psi = new();
        for (int port = 7; port <= 15; port++)
        {
            int sharedInt = 22 - port;
            psi.WriteBit(sharedInt, value: true); // Enable mask
            psi.SetInterruptPin(sharedInt, high: true);
            psi.InterruptLevel.Should().BeNull();

            // Driving shared port low triggers the active-low interrupt on (22 - port).
            psi.WriteBit(16 + port, value: false);
            psi.InterruptLevel.Should().Be((byte)sharedInt);
            psi.ReadBit(sharedInt).Should().BeFalse();

            // Driving shared port high deasserts the interrupt even if external pin is pulled low.
            psi.SetInterruptPin(sharedInt, high: false);
            psi.WriteBit(16 + port, value: true);
            psi.InterruptLevel.Should().BeNull();

            // RST2 (write 0 to bit 15 in clock mode) returns port to input, exposing external low pin again.
            psi.WriteBit(0, value: true);
            psi.WriteBit(15, value: false);
            psi.WriteBit(0, value: false);
            psi.InterruptLevel.Should().Be((byte)sharedInt);

            psi.SetInterruptPin(sharedInt, high: true);
            psi.WriteBit(sharedInt, value: false);
        }

        // Ti99Keyboard.SelectedLine & Apply across all 8 lines, AlphaLock, and floating vs driven P5.
        Ti99Keyboard keyboard = new();
        keyboard.SetKey(Ti99Key.Enter, down: true); // Line 0, row 2 -> INT5
        keyboard.SetJoystick(1, Ti99Joystick.Fire | Ti99Joystick.Up); // Line 6, rows 0 & 4 -> INT3 & INT7
        keyboard.AlphaLock = true;

        Tms9901 kbdPsi = new();
        kbdPsi.SetInterruptPin(1, high: false); // INT1 outside INT3..INT10 must be preserved by Apply.
        kbdPsi.SetInterruptPin(12, high: false); // INT12 outside INT3..INT10 must be preserved by Apply.

        for (int line = 0; line < 8; line++)
        {
            kbdPsi.WriteBit(16 + 2, (line & 1) != 0);
            kbdPsi.WriteBit(16 + 3, (line & 2) != 0);
            kbdPsi.WriteBit(16 + 4, (line & 4) != 0);
            Ti99Keyboard.SelectedLine(kbdPsi).Should().Be(line);

            // P5 high -> AlphaLock not read; P5 low -> AlphaLock pulls row 4 (INT7) low on every line.
            kbdPsi.WriteBit(16 + 5, value: true);
            keyboard.Apply(kbdPsi);
            kbdPsi.ReadBit(1).Should().BeFalse();
            kbdPsi.ReadBit(12).Should().BeFalse();
            kbdPsi.ReadBit(5).Should().Be(line != 0);
            kbdPsi.ReadBit(3).Should().Be(line != 6);
            kbdPsi.ReadBit(7).Should().Be(line != 6);

            kbdPsi.WriteBit(16 + 5, value: false);
            keyboard.Apply(kbdPsi);
            kbdPsi.ReadBit(7).Should().BeFalse("P5 low enables AlphaLock on INT7");
        }
    }

    /// <summary>
    ///  Verifies <see cref="Ti99TapeDeck"/>'s incremental frame accumulator matches exact 128-bit division across
    ///  uneven instruction step sizes and large multi-billion-clock jumps during both recording and playback, and
    ///  allocates zero bytes on steady-state <see cref="Ti99Console.Step"/> execution.
    /// </summary>
    [TestMethod]
    public void Ti99TapeDeckMatchesExactInt128FramePositionAndRunsConsoleZeroAlloc()
    {
        LevelTape recorded = new();
        Ti99TapeDeck recorder = new();
        recorder.Record(recorded);

        long totalClocks = 0;
        for (int step = 0; step < 5_000; step++)
        {
            long clocks = 10 + ((step * 37) % 117);
            bool level = (step & 4) == 0;
            recorder.Advance(clocks, level);
            totalClocks += clocks;
            long expectedFrames = (long)((Int128)totalClocks * recorded.SampleRate / Ti99Console.ProcessorHz);
            recorded.Frames.Should().Be(expectedFrames);
            recorder.Position.Should().Be(expectedFrames);
        }

        // Also test the > 1_000_000_000L overflow-safe fallback path on playback.
        Ti99TapeDeck player = new();
        player.Play(recorded);
        player.PressPlay();

        long playClocks = 0;
        for (int step = 0; step < 5_000; step++)
        {
            long clocks = 14 + ((step * 53) % 97);
            player.Advance(clocks, output: false);
            playClocks += clocks;
            long expectedFrame = (long)((Int128)playClocks * recorded.SampleRate / Ti99Console.ProcessorHz);
            player.Position.Should().Be(Math.Min(expectedFrame, recorded.Frames));
            player.Input.Should().Be(recorded.Level(expectedFrame));
        }

        player.Advance(1_500_000_000L, output: false);
        player.AtEnd.Should().BeTrue();
        player.Input.Should().BeTrue();

        // Zero-allocation check on Ti99Console.Step() with active playing tape, 9901 timer, and keyboard scan.
        byte[] rom = new byte[Ti99Bus.RomSize];
        BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(0), 0x8300); // Reset WP = >8300
        BinaryPrimitives.WriteUInt16BigEndian(rom.AsSpan(2), 0x8320); // Reset PC = >8320
        Ti99Console console = new(rom, []);
        BinaryPrimitives.WriteUInt16BigEndian(console.Bus.Ram.Slice(0x20, 2), 0x0580); // INC R0
        BinaryPrimitives.WriteUInt16BigEndian(console.Bus.Ram.Slice(0x22, 2), 0x10FE); // JMP >8320
        console.Reset();
        console.Step(); // Run RESET vector load

        // Enable CS1 motor (P6 = CRU bit 22 high), timer period 500, and play a long tape.
        LevelTape consoleTape = new();
        consoleTape.Append(200_000, high: true);
        consoleTape.Append(200_000, high: false);
        console.Bus.Psi.WriteBit(0, value: true);
        console.Bus.Psi.WriteBit(5, value: true);
        console.Bus.Psi.WriteBit(0, value: false);
        console.Bus.Psi.WriteBit(16 + Ti99Cassette.Cs1MotorPort, value: true);
        console.Cassette.Cs1.Play(consoleTape);
        console.Cassette.Cs1.PressPlay();

        void RunConsoleSteps()
        {
            for (int i = 0; i < 2_000; i++)
            {
                console.Step();
            }
        }

        RunConsoleSteps();
        Allocations.During(RunConsoleSteps).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="LisaBus"/> parity fast/slow paths, <see cref="LisaCops.NextCycleClock"/> and
    ///  <see cref="LisaFloppyController.NextCycleClock"/> exact division equivalence (including external 6504 stepping
    ///  resync), <see cref="LisaFloppyController.Step"/> non-idle PROM preservation, <see cref="LisaSonyDrive"/>
    ///  cached speed and single-entry track write-back, and zero steady-state allocations.
    /// </summary>
    [TestMethod]
    public void LisaBusSchedulersAndFloppyPreserveParityAndTimingWithZeroAllocations()
    {
        byte[] bootRom = new byte[LisaBus.BootRomSize];
        BinaryPrimitives.WriteUInt32BigEndian(bootRom.AsSpan(0), 0x0000_8000);
        BinaryPrimitives.WriteUInt32BigEndian(bootRom.AsSpan(4), 0x00FE_0008);

        // Program at $FE0008: map segment 0 (128K R/W RAM), segment 126 (I/O), segment 127 (Special I/O), leave setup,
        // then tight RAM read/write loop at $0400: ADDQ.L #1,($1000).W / BRA.S loop.
        ReadOnlySpan<ushort> bootWords =
        [
            0x33FC, 0x0700, 0x0000, 0x8000,
            0x33FC, 0x0000, 0x0000, 0x8008,
            0x33FC, 0x0900, 0x00FC, 0x8000,
            0x33FC, 0x0000, 0x00FC, 0x8008,
            0x33FC, 0x0F00, 0x00FE, 0x8000,
            0x33FC, 0x0000, 0x00FE, 0x8008,
            0x4AB9, 0x00FC, 0xE012,
            0x31FC, 0x5290, 0x0400, // MOVE.W #$5290,($0400).W -> ADDQ.L #1,(A0)
            0x31FC, 0x60FC, 0x0402, // MOVE.W #$60FC,($0402).W -> BRA.S -4
            0x307C, 0x1000,         // MOVEA.W #$1000,A0
            0x4EF8, 0x0400,         // JMP ($0400).W
        ];

        for (int i = 0; i < bootWords.Length; i++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(bootRom.AsSpan(8 + (i * 2)), bootWords[i]);
        }

        LisaMachine lisa = new(
            bootRom,
            LisaVideoProms.Synthetic,
            LisaVideoProms.PowerOnCop,
            LisaVideoProms.IdleFloppy,
            LisaVideoProms.IdleFloppyState);

        // Verify incremental NextCycleClock matches exact integer division across 20,000 steps and external 6504 step.
        for (int i = 0; i < 5_000; i++)
        {
            lisa.Step();
            ulong expectedCop = (((lisa.Bus.Cops.Cycles + 1) * 2_653UL) + 127UL) / 128UL;
            lisa.Bus.Cops.NextCycleClock.Should().Be(expectedCop);

            ulong floppyNumerator = ((lisa.Bus.Floppy.Cycles + 1) * 39_795UL) + 15_624UL;
            ulong expectedFloppy = floppyNumerator / 15_625UL;
            lisa.Bus.Floppy.NextCycleClock.Should().Be(expectedFloppy);
        }

        // Direct external Processor.StepCycle() must resync NextCycleClock cleanly.
        lisa.Bus.Floppy.Processor.StepCycle();
        lisa.Bus.Floppy.Processor.StepCycle();
        ulong resyncNumerator = ((lisa.Bus.Floppy.Cycles + 1) * 39_795UL) + 15_624UL;
        ulong resyncedExpected = resyncNumerator / 15_625UL;
        lisa.Bus.Floppy.NextCycleClock.Should().Be(resyncedExpected);

        // Parity error injection via DiagnosticTwo + HardErrorDetect, then clean recovery back to _badBytes == 0 fast path.
        M68000BusAccess supervisorWord = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);
        M68000BusAccess supervisorUpper = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);
        M68000BusAccess supervisorLower = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);

        lisa.Bus.Read(0xFCE006, supervisorWord, out _);  // DIAG2 on
        lisa.Bus.Read(0xFCE01E, supervisorWord, out _);  // HardErrorDetect on
        lisa.Bus.Write(0x2000, supervisorUpper, 0xAB00); // Bad parity on upper byte $2000
        lisa.Bus.HardError.Should().BeFalse();
        lisa.Bus.Read(0x2000, supervisorLower, out _);   // Lower byte $2001 is clean -> no HardError
        lisa.Bus.HardError.Should().BeFalse();
        lisa.Bus.Read(0x2000, supervisorUpper, out ushort readBack);
        (readBack >> 8).Should().Be(0xAB);
        lisa.Bus.HardError.Should().BeTrue("reading bad-parity byte triggers HardError");

        // Clear DIAG2, overwrite $2000 cleanly, clear HardError via $FCE01C, and re-enable HardErrorDetect via $FCE01E.
        lisa.Bus.Read(0xFCE004, supervisorWord, out _);  // DIAG2 off
        lisa.Bus.Write(0x2000, supervisorWord, 0xCD12);  // Clears bad parity -> _badBytes == 0 again
        lisa.Bus.Read(0xFCE01C, supervisorWord, out _);  // Clear latched HardError
        lisa.Bus.Read(0xFCE01E, supervisorWord, out _);  // Re-enable HardErrorDetect
        lisa.Bus.HardError.Should().BeFalse();
        lisa.Bus.Read(0x2000, supervisorWord, out ushort cleanWord);
        cleanWord.Should().Be(0xCD12);
        lisa.Bus.HardError.Should().BeFalse();

        // Non-zero _sequencer[1] PROM must NOT be skipped by idle state-machine guard.
        byte[] activeIdleProm = new byte[0x100];
        activeIdleProm[0x10] = 0x1D; // Maps to _sequencer[1]: state 0x10, action 13 ((DataLatch << 1) | 1)
        activeIdleProm[0x30] = 0x1D; // Maps to _sequencer[0x11]: second clock in Step() keeps shifting 1
        LisaBus customPromBus = new(
            bootRom,
            LisaVideoProms.Synthetic,
            LisaVideoProms.IdleCop,
            LisaVideoProms.IdleFloppy,
            activeIdleProm);

        customPromBus.Floppy.Step();
        customPromBus.Floppy.DataLatch.Should().NotBe(0);

        // LisaSonyDrive cached speed updates across 400K Speed changes and 800K zone stepping, plus written-track bits.
        LisaSonyDrive drive = lisa.Bus.Floppy.Drive;
        DiskCopyImage blank400 = (DiskCopyImage)drive.CreateBlank("400K", size: null);
        drive.Insert(blank400, "blank.dc42", "dc42");
        drive.SetLines(0x2, select: false);
        drive.SetLines(0xA, select: false); // Strobe register 2 -> motor on
        drive.IsMotorOn.Should().BeTrue();

        // Measure tachometer half-period on register $B (phases = 3, select = true) at Speed $00 vs slower Speed $C0.
        drive.SetLines(0x3, select: true);
        drive.Speed = 0x00;
        int fastHalfPeriod = CountTicksUntilTachometerEdge(drive);
        drive.Speed = 0xC0;
        int slowHalfPeriod = CountTicksUntilTachometerEdge(drive);
        slowHalfPeriod.Should().BeGreaterThan(fastHalfPeriod, "larger 400K speed byte slows cached _turnSpeed");

        // Write alternating flux transitions across 64 bit cells (512 clocks), step to track 1 and back to track 0,
        // and verify the written track bits persisted in _writtenTracks.
        for (int cell = 0; cell < 64; cell++)
        {
            for (int sub = 0; sub < 8; sub++)
            {
                drive.Tick(writing: true, flux: sub == 3);
            }
        }

        drive.Media.Should().Be(new MediaState("blank.dc42", "dc42", WriteProtected: false, Changed: true));
        StepTrack(drive, inward: true, steps: 1);
        drive.Track.Should().Be(1);
        StepTrack(drive, inward: false, steps: 1);
        drive.Track.Should().Be(0);

        int transitionsRead = 0;
        for (int tick = 0; tick < 512; tick++)
        {
            if (drive.Tick(writing: false, flux: false))
            {
                transitionsRead++;
            }
        }

        transitionsRead.Should().BeGreaterThan(0);
        drive.Eject();

        // 800K double-sided mode ignores Speed and updates cached _turnSpeed across zone boundaries (track 0 vs 16).
        drive.IsDoubleSided = true;
        DiskCopyImage blank800 = (DiskCopyImage)drive.CreateBlank("800K", size: null);
        drive.Insert(blank800, "blank800.dc42", "dc42");
        drive.SetLines(0x2, select: false);
        drive.SetLines(0xA, select: false);
        drive.SetLines(0x3, select: true); // Register $B (tachometer)
        int zone0HalfPeriod = CountTicksUntilTachometerEdge(drive);
        StepTrack(drive, inward: true, steps: 16);
        drive.Track.Should().Be(16);
        drive.SetLines(0x3, select: true);
        int zone1HalfPeriod = CountTicksUntilTachometerEdge(drive);
        zone1HalfPeriod.Should().BeLessThan(zone0HalfPeriod, "800K zone 1 (429 rpm) spins faster than zone 0 (394 rpm)");
        drive.Eject();
        drive.IsDoubleSided = false;

        void RunLisaSlice()
        {
            lisa.RunTo(lisa.Clock + 10_000);
        }

        RunLisaSlice();
        Allocations.During(RunLisaSlice).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="C128Bus"/> and <see cref="C128Mmu"/> single-lookup PLA/MMU decoding across MMU
    ///  configurations (including ROM bleed-through writes, page 0/1 relocation swap vs. non-swap, common RAM sizes,
    ///  <c>$FF00-$FF04</c> registers, and C64 mode) with zero steady-state allocations.
    /// </summary>
    [TestMethod]
    public void C128BusAndMmuPreserveBankingAndBleedThroughWithZeroAllocations()
    {
        byte[] basicLow = new byte[0x4000];
        byte[] basicHigh = new byte[0x4000];
        byte[] kernal = new byte[0x4000];
        byte[] chars = new byte[0x2000];
        byte[] c64 = new byte[0x4000];
        basicLow.AsSpan().Fill(0x41);
        basicHigh.AsSpan().Fill(0x81);
        kernal.AsSpan().Fill(0xC1);
        chars.AsSpan(0, 0x1000).Fill(0x64);
        chars.AsSpan(0x1000, 0x1000).Fill(0x28);
        c64.AsSpan(0, 0x2000).Fill(0xA4);
        c64.AsSpan(0x2000, 0x2000).Fill(0xE4);

        C128Bus c128 = new(new C128Roms(basicLow, basicHigh, kernal, chars, c64));

        // Relocate page 0 to $40 (inside BASIC low ROM when bit 1 == 0, or RAM when bit 1 == 1).
        c128.Mmu.WriteIo(0x08, 0x00); // Page 0 bank 0
        c128.Mmu.WriteIo(0x07, 0x40); // Page 0 -> $4000

        // Configuration $01 (NoIo, ROMs at $4000-$FFFF): write to $4010 bleeds through BASIC low ROM without swapping
        // back to true page 0 ($0010), because readBank at $4010 is BasicLow, not Ram!
        c128.Mmu.WriteHigh(0, C128Pla.NoIo);
        c128.Read(0x4010).Should().Be(0x41);
        c128.Write(0x4010, 0x99);
        c128.Ram[0x4010].Should().Be(0x99);
        c128.Ram[0x0010].Should().Be(0x00);

        // Configuration $03 (NoIo | LowRam -> $4000-$7FFF is RAM): write to $4010 swaps back to true page 0 ($0010)!
        c128.Mmu.WriteHigh(0, C128Pla.NoIo | C128Pla.LowRam);
        c128.Write(0x4010, 0x77);
        c128.Ram[0x0010].Should().Be(0x77);
        c128.Read(0x4010).Should().Be(0x77);

        // Verify $FF00-$FF04 MMU high registers always answer reads and writes in C128 mode, while $FF05 hits ROM/RAM.
        c128.Mmu.WriteIo(0x01, 0x3F); // PCR A = $3F (all RAM, no I/O)
        c128.Read(0xFF01).Should().Be(0x3F);
        c128.Write(0xFF01, 0x00);     // LCR A loads PCR A into CR
        c128.Mmu.Configuration.Should().Be(0x3F);
        c128.Write(0xFF05, 0x5A);
        c128.Read(0xFF05).Should().Be(0x5A);

        // Verify C128Mmu.Common across all 4 sizes (1K, 4K, 8K, 16K) and bottom/top combinations.
        ReadOnlySpan<int> expectedSizes = [0x400, 0x1000, 0x2000, 0x4000];
        for (int idx = 0; idx < 4; idx++)
        {
            c128.Mmu.WriteIo(0x06, (byte)idx);
            c128.Mmu.Common(0x0000).Should().BeFalse();
            c128.Mmu.Common(0xFFFF).Should().BeFalse();

            c128.Mmu.WriteIo(0x06, (byte)(0x04 | idx)); // Bottom common only
            c128.Mmu.Common(expectedSizes[idx] - 1).Should().BeTrue();
            c128.Mmu.Common(expectedSizes[idx]).Should().BeFalse();
            c128.Mmu.Common(0xFFFF).Should().BeFalse();

            c128.Mmu.WriteIo(0x06, (byte)(0x08 | idx)); // Top common only
            c128.Mmu.Common(0x0000).Should().BeFalse();
            c128.Mmu.Common(0x10000 - expectedSizes[idx]).Should().BeTrue();
            c128.Mmu.Common(0x10000 - expectedSizes[idx] - 1).Should().BeFalse();
        }

        // Verify C64 mode reads and ROM bleed-through writes via C64Pla.ProcessorMap, plus zero-allocation stepping.
        c128.Reset();
        c128.Write(0x00, 0x2F);
        c128.Write(0x01, 0x37); // Standard C64 lines: BASIC + I/O + KERNAL
        c128.Mmu.WriteIo(0x05, C128Mmu.Mcr8502 | C128Mmu.McrC64 | C128Mmu.McrGame | C128Mmu.McrExRom);
        c128.Read(0xA000).Should().Be(0xA4);
        c128.Write(0xA000, 0x33);
        c128.Ram[0xA000].Should().Be(0x33);

        C128Machine machine = new(new C128Roms(basicLow, basicHigh, kernal, chars, c64));
        for (int i = 0; i < 200; i++)
        {
            machine.Step();
        }

        void RunC128Slice()
        {
            for (int i = 0; i < 4_000; i++)
            {
                machine.Step();
            }
        }

        RunC128Slice();
        Allocations.During(RunC128Slice).Should().Be(0);
    }

    private static void ConfigureClock(Tms9901 psi, int period, bool enableLevel3Mask, bool leaveInClockMode)
    {
        psi.Reset();
        if (enableLevel3Mask)
        {
            psi.WriteBit(Tms9901.ClockLevel, value: true);
        }

        psi.WriteBit(0, value: true);
        if (period != 0)
        {
            for (int bit = 0; bit < 14; bit++)
            {
                psi.WriteBit(1 + bit, ((period >> bit) & 1) != 0);
            }
        }

        if (!leaveInClockMode)
        {
            psi.WriteBit(0, value: false);
        }
    }

    private static void StepReferenceTimerClocks(
        int period,
        bool holdClockMode,
        long clocks,
        ref int prescaler,
        ref int decrementer,
        ref int readRegister,
        ref bool clockInterrupt)
    {
        for (long i = 0; i < clocks; i++)
        {
            if (++prescaler < Tms9901.ClocksPerDecrement)
            {
                continue;
            }

            prescaler = 0;
            if (period == 0)
            {
                decrementer = (decrementer - 1) & 0x3FFF;
            }
            else
            {
                decrementer = decrementer == 0 ? period - 1 : decrementer - 1;
                if (decrementer == 0)
                {
                    clockInterrupt = true;
                }
            }

            if (!holdClockMode)
            {
                readRegister = decrementer;
            }
        }
    }

    private static void AssertReadRegisterEqual(Tms9901 actual, int expectedReadRegister, bool leaveInClockMode)
    {
        actual.WriteBit(0, value: true);
        for (int bit = 1; bit <= 14; bit++)
        {
            bool expectedBit = ((expectedReadRegister >> (bit - 1)) & 1) != 0;
            actual.ReadBit(bit).Should().Be(expectedBit);
        }

        if (!leaveInClockMode)
        {
            actual.WriteBit(0, value: false);
        }
    }

    private static int CountTicksUntilTachometerEdge(LisaSonyDrive drive)
    {
        bool initial = drive.Sense;
        int ticks = 0;
        while (drive.Sense == initial)
        {
            drive.Tick(writing: false, flux: false);
            ticks++;
        }

        initial = drive.Sense;
        ticks = 0;
        while (drive.Sense == initial)
        {
            drive.Tick(writing: false, flux: false);
            ticks++;
        }

        return ticks;
    }

    private static void StepTrack(LisaSonyDrive drive, bool inward, int steps)
    {
        int dir = inward ? 0x0 : 0x4;
        drive.SetLines(dir, select: false);
        drive.SetLines(dir | 0x8, select: false);
        drive.SetLines(0x0, select: false);
        for (int i = 0; i < steps; i++)
        {
            drive.SetLines(0x1, select: false);
            drive.SetLines(0x9, select: false);
            drive.SetLines(0x1, select: false);
        }
    }
}
