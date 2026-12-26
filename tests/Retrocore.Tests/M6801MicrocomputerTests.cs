// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The MC6801's on-chip modes, ports, timer and SCI, as the MC6801 Reference Manual (second edition, 1983)
///  describes them.
/// </summary>
[TestClass]
public class M6801MicrocomputerTests
{
    /// <summary>
    ///  The mode comes from P20-P22 at reset, and port 2's data register shows it in bits 5-7.
    /// </summary>
    [TestMethod]
    public void ModeIsLatchedFromPort2()
    {
        // LDAA $03; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create([0x96, 0x03, 0x20, 0xFE], port2: 0x07 | 0x10);
        mcu.Mode.Should().Be(7);
        mcu.StepInstruction();
        mcu.Processor.Registers.A.Should().Be(0xF7);
        pins.Inputs[2] = 0x02;
        mcu.Reset();
        mcu.Mode.Should().Be(2);
    }

    /// <summary>
    ///  Mode 7 answers only its registers, RAM and ROM; other addresses read $FF and ignore writes.
    /// </summary>
    [TestMethod]
    public void SingleChipModeMapsRegistersRamAndRom()
    {
        // LDAA #$5A; STAA $80; LDAB $80; STAA $4000; LDX $4000; LDAA $F800; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create(
            [0x86, 0x5A, 0x97, 0x80, 0xD6, 0x80, 0xB7, 0x40, 0x00, 0xFE, 0x40, 0x00, 0xB6, 0xF8, 0x00, 0x20, 0xFE]);

        Run(mcu, 6);
        mcu.Processor.Registers.B.Should().Be(0x5A);
        mcu.Ram[0].Should().Be(0x5A);
        mcu.Bus.Memory[0x4000].Should().Be(0);
        mcu.Processor.Registers.X.Should().Be(0xFFFF);
        mcu.Processor.Registers.A.Should().Be(0x86);
    }

    /// <summary>
    ///  Mode 2 runs from the external bus, with the internal RAM over $80-$FF and port 3 and 4's registers outside.
    /// </summary>
    [TestMethod]
    public void MultiplexedModeUsesTheExternalBus()
    {
        byte[] memory = new byte[0x10000];

        // LDAA #$11; STAA $80; STAA $06; STAA $0200; LDAB $80; BRA *
        byte[] program = [0x86, 0x11, 0x97, 0x80, 0x97, 0x06, 0xB7, 0x02, 0x00, 0xD6, 0x80, 0x20, 0xFE];
        program.CopyTo(memory, 0x1000);
        memory[0xFFFE] = 0x10;
        memory[0xFFFF] = 0x00;
        M6801TestPins pins = new();
        pins.Inputs[2] = 0x02;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(memory), pins, []);
        mcu.Reset();
        Run(mcu, 6);

        mcu.Mode.Should().Be(2);
        mcu.Processor.Registers.B.Should().Be(0x11);
        memory[0x80].Should().Be(0, "the internal RAM answers $80");
        memory[0x06].Should().Be(0x11, "port 3's data register is external in mode 2");
        memory[0x0200].Should().Be(0x11);
    }

    /// <summary>
    ///  Mode 4 mirrors RAM over the top of memory, mode 5 maps the ROM there, and mode 1 keeps external vectors.
    /// </summary>
    [TestMethod]
    public void RomReadsFollowModeChanges()
    {
        byte[] memory = new byte[0x10000];
        memory[0xFFF0] = 0x38;
        byte[] rom = new byte[M6801Microcomputer<RamBus, M6801TestPins>.RomSize];
        rom[0x7EF] = 0x45;
        rom[0x7F0] = 0x50;
        M6801TestPins pins = new();
        pins.Inputs[2] = 4;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(memory), pins, rom);
        mcu.Ram[0x70] = 0x26;

        mcu.Processor.Bus.Read(0xFFF0).Should().Be(0x26);
        mcu.Processor.Bus.Write(0x03, 0x20);
        mcu.Processor.Bus.Read(0xFFF0).Should().Be(0x50);

        pins.Inputs[2] = 1;
        mcu.Reset();
        mcu.Processor.Bus.Read(0xFFEF).Should().Be(0x45);
        mcu.Processor.Bus.Read(0xFFF0).Should().Be(0x38);
    }

    /// <summary>
    ///  Ports drive the bits their direction registers set, and read the pins elsewhere.
    /// </summary>
    [TestMethod]
    public void PortsFollowTheirDirectionRegisters()
    {
        // LDAA #$0F; STAA $00; LDAA #$A5; STAA $02; LDAB $02; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [0x86, 0x0F, 0x97, 0x00, 0x86, 0xA5, 0x97, 0x02, 0xD6, 0x02, 0x20, 0xFE]);

        pins.Inputs[1] = 0x3C;
        Run(mcu, 6);
        pins.Driven[1].Should().Be(0x0F);
        pins.Outputs[1].Should().Be(0x05);
        mcu.Processor.Registers.B.Should().Be(0x35);
    }

    /// <summary>
    ///  A write to the counter presets it to $FFF8, so an immediate double read gives $FFFB (manual section 7.2.1).
    /// </summary>
    [TestMethod]
    public void CounterWritePresets()
    {
        // LDX #$1234; STX $09; LDX $09; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0xCE, 0x12, 0x34, 0xDF, 0x09, 0xDE, 0x09, 0x20, 0xFE]);
        Run(mcu, 4);
        mcu.Processor.Registers.X.Should().Be(0xFFFB);
    }

    /// <summary>
    ///  TOF sets at $FFFF and clears only after a TCSR read that saw it and then a read of the counter's high byte.
    /// </summary>
    [TestMethod]
    public void OverflowFlagClearsAfterTcsrThenCounterRead()
    {
        // STX $09; NOP x6; LDAB $09; LDAA $08; LDAB $09; LDAA $08; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create(
            [0xDF, 0x09, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0xD6, 0x09, 0x96, 0x08, 0xD6, 0x09, 0x96, 0x08, 0x20, 0xFE]);

        Run(mcu, 9);
        (mcu.Processor.Registers.A & 0x20).Should().Be(0x20, "the first read of the counter came before the TCSR read");
        Run(mcu, 2);
        (mcu.Processor.Registers.A & 0x20).Should().Be(0);
    }

    /// <summary>
    ///  An output compare sets OCF, puts OLVL on P21, and interrupts through $FFF4 when enabled.
    /// </summary>
    [TestMethod]
    public void OutputCompareInterrupts()
    {
        // LDAA #$02; STAA $01; LDAA #$09; STAA $08; LDX #$0100; STX $0B; CLI; BRA *
        byte[] program = [0x86, 0x02, 0x97, 0x01, 0x86, 0x09, 0x97, 0x08, 0xCE, 0x01, 0x00, 0xDF, 0x0B, 0x0E, 0x20, 0xFE];
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(program, handler: 0xFFF4);
        RunUntil(mcu, 0xFC00);
        pins.Outputs[2].Should().Be(0x02);
    }

    /// <summary>
    ///  An edge of the IEDG polarity on P20 captures the counter on the second cycle after it and sets ICF.
    /// </summary>
    [TestMethod]
    public void InputCaptureTakesTheCounter()
    {
        // LDAA #$00; STAA $08 (falling edge); loop: LDAA $08; BPL loop; LDX $0D; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [0x86, 0x00, 0x97, 0x08, 0x96, 0x08, 0x2A, 0xFC, 0xDE, 0x0D, 0x20, 0xFE]);

        Run(mcu, 5);
        ushort before = mcu.Counter;
        pins.Inputs[2] &= 0xFE;
        mcu.StepCycle();
        RunUntil(mcu, 0xF80A);
        mcu.Processor.Registers.X.Should().Be((ushort)(before + 2));
    }

    /// <summary>
    ///  A byte sent at E/16 in NRZ comes back through a loop from P24 to P23, with TDRE and RDRF following it.
    /// </summary>
    [TestMethod]
    public void SerialLoopback()
    {
        // LDAA #$04; STAA $10 (NRZ, E/16); LDAA #$0A; STAA $11 (TE, RE); LDAA $11; LDAA #$C3; STAA $13;
        // loop: LDAA $11; BPL loop; LDAB $12; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [
                0x86, 0x04, 0x97, 0x10, 0x86, 0x0A, 0x97, 0x11, 0x96, 0x11, 0x86, 0xC3, 0x97, 0x13,
                0x96, 0x11, 0x2A, 0xFC, 0xD6, 0x12, 0x20, 0xFE
            ]);

        pins.Loopback = true;
        RunUntil(mcu, 0xF814);
        mcu.Processor.Registers.B.Should().Be(0xC3);
        (pins.Driven[2] & 0x10).Should().Be(0x10, "TE makes P24 an output");
    }

    /// <summary>
    ///  Wake-up counts ten bit times of 1s from when the receiver is enabled (manual 6.5.1): set on a line that has
    ///  already idled that long, it clears at the next sub-interval; held low, the line leaves it set.
    /// </summary>
    [TestMethod]
    public void WakeUpClearsOnAnIdleLine()
    {
        // LDAA #$04; STAA $10 (NRZ, E/16); LDAA #$08; STAA $11 (RE); LDX #$0040; wait: DEX; BNE wait;
        // LDAA #$09; STAA $11 (RE, WU); loop: LDAA $11; BITA #$01; BNE loop; BRA *
        byte[] program =
        [
            0x86, 0x04, 0x97, 0x10, 0x86, 0x08, 0x97, 0x11, 0xCE, 0x00, 0x40, 0x09, 0x26, 0xFD,
            0x86, 0x09, 0x97, 0x11, 0x96, 0x11, 0x85, 0x01, 0x26, 0xFA, 0x20, 0xFE
        ];

        (M6801Microcomputer<RamBus, M6801TestPins> idle, _) = Create(program, port2: 0x0F);
        RunUntil(idle, 0xF812);
        Run(idle, 6);
        idle.Processor.Registers.PC.Should().Be(0xF818, "WU clears within two passes of the loop");

        (M6801Microcomputer<RamBus, M6801TestPins> low, _) = Create(program, port2: 0x07);
        RunUntil(low, 0xF812);
        Run(low, 300);
        low.Processor.Registers.PC.Should().BeInRange(0xF812, 0xF817, "WU stays set");
    }

    /// <summary>
    ///  Without a TRCSR read first, a write to the transmit data register leaves TDRE set and sends nothing.
    /// </summary>
    [TestMethod]
    public void TransmitNeedsTrcsrReadFirst()
    {
        // LDAA #$04; STAA $10; LDAA #$02; STAA $11 (TE); LDAA #$00; STAA $13; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [0x86, 0x04, 0x97, 0x10, 0x86, 0x02, 0x97, 0x11, 0x86, 0x00, 0x97, 0x13, 0x20, 0xFE]);

        Run(mcu, 300);
        pins.LowSeen.Should().BeFalse();
    }

    /// <summary>
    ///  IS3 latches port 3 when LE is set, sets the IS3 flag, and with its enable interrupts through IRQ1's vector;
    ///  a read of port 3 pulses OS3 when OSS is clear.
    /// </summary>
    [TestMethod]
    public void Port3Handshake()
    {
        // LDAA #$48; STAA $0F (IS3 IRQ enable, latch); CLI; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [0x86, 0x48, 0x97, 0x0F, 0x0E, 0x20, 0xFE], handler: 0xFFF8);

        Run(mcu, 5);
        pins.Inputs[3] = 0x77;
        mcu.StrobeInput();
        pins.Inputs[3] = 0x00;
        RunUntil(mcu, 0xFC00);

        // The handler at $FC00: LDAA $0F; LDAB $06; LDAA $0F.
        Run(mcu, 3);
        mcu.Processor.Registers.B.Should().Be(0x77);
        (mcu.Processor.Registers.A & 0x80).Should().Be(0);
        pins.Strobes.Should().Be(1);
    }

    /// <summary>
    ///  A latched read of port 3 gives the input levels at the strobe and the output levels now (manual 3.2.3), and
    ///  a read of its write-only direction register reads its data instead, leaving the latch as it is (3.1.8).
    /// </summary>
    [TestMethod]
    public void Port3LatchKeepsTheOutputsCurrent()
    {
        // LDAA #$F0; STAA $04; LDAA #$A0; STAA $06; LDAA #$08; STAA $0F (latch); LDAA $04;
        // LDAA #$50; STAA $06; LDAA $04; LDAB $06; BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, M6801TestPins pins) = Create(
            [0x86, 0xF0, 0x97, 0x04, 0x86, 0xA0, 0x97, 0x06, 0x86, 0x08, 0x97, 0x0F, 0x96, 0x04,
             0x86, 0x50, 0x97, 0x06, 0x96, 0x04, 0xD6, 0x06, 0x20, 0xFE]);

        Run(mcu, 7);
        mcu.Processor.Registers.A.Should().Be(0xA0);
        pins.Inputs[3] = 0x05;
        mcu.StrobeInput();
        pins.Inputs[3] = 0x0A;
        Run(mcu, 4);
        mcu.Processor.Registers.A.Should().Be(0x55);
        mcu.Processor.Registers.B.Should().Be(0x55);
    }

    /// <summary>
    ///  <see cref="M6801Microcomputer{TBus, TPins}.FetchedOpcode"/> and
    ///  <see cref="M6800Processor{TBus}.FetchedOpcode"/> match <see cref="ProcessorCycle.IsOpcodeFetch"/> on every E
    ///  cycle.
    /// </summary>
    [TestMethod]
    public void FetchedOpcodeMatchesLastCycleAcrossInstructions()
    {
        // LDAA #$55; STAA $80; NOP
        (M6801Microcomputer<RamBus, M6801TestPins> mcu, _) = Create([0x86, 0x55, 0x97, 0x80, 0x01]);
        int fetches = 0;
        int nonFetches = 0;
        for (int cycle = 0; cycle < 7; cycle++)
        {
            mcu.StepCycle();
            bool expected = mcu.LastCycle.IsOpcodeFetch;
            mcu.FetchedOpcode.Should().Be(expected);
            FetchedThroughView(mcu).Should().Be(expected);
            mcu.Processor.FetchedOpcode.Should().Be(expected);
            if (expected) { fetches++; }
            else { nonFetches++; }
        }

        fetches.Should().Be(3);
        nonFetches.Should().Be(4);

        static bool FetchedThroughView(IM6801View view) => view.FetchedOpcode;
    }

    /// <summary>
    ///  Disabling capture on a constant P20 leaves the timer, ports and SCI unchanged across register writes.
    /// </summary>
    /// <param name="port2">P20 low (mode 6) or high (mode 7) at reset.</param>
    [TestMethod]
    [DataRow(6)]
    [DataRow(7)]
    public void FixedCapturePinMatchesTheSampledPin(int port2)
    {
        // BRA *
        (M6801Microcomputer<RamBus, M6801TestPins> sampled, M6801TestPins sampledPins) = Create([0x20, 0xFE], port2);
        (M6801Microcomputer<RamBus, M6801TestPins> fixedPin, M6801TestPins fixedPins) = Create(
            [0x20, 0xFE], port2, hasCaptureInput: false);

        Random random = new(6801);
        for (int index = 0; index < 256; index++)
        {
            // P22 and P23 may change even though P20 is fixed.
            byte inputs = (byte)((port2 & 1) | (random.Next(8) << 1));
            sampledPins.Inputs[2] = fixedPins.Inputs[2] = inputs;
            ushort register = (ushort)random.Next(0x15);
            byte value = (byte)random.Next(256);
            sampled.Processor.Bus.Write(register, value);
            fixedPin.Processor.Bus.Write(register, value);

            int cycles = random.Next(1, 40);
            sampled.Run((ulong)cycles);
            fixedPin.Run((ulong)cycles);
            sampled.LastCycle.Should().Be(fixedPin.LastCycle);
            sampled.Counter.Should().Be(fixedPin.Counter);
            for (ushort address = 0; address < 0x15; address++)
            {
                byte expected = sampled.Processor.Bus.Read(address);
                fixedPin.Processor.Bus.Read(address).Should().Be(expected);
            }

            fixedPins.Outputs.Should().Equal(sampledPins.Outputs);
            fixedPins.Driven.Should().Equal(sampledPins.Driven);
            fixedPins.Strobes.Should().Be(sampledPins.Strobes);
        }
    }

    private static void RunUntil(M6801Microcomputer<RamBus, M6801TestPins> mcu, ushort address)
    {
        for (int index = 0; index < 2000 && mcu.Processor.Registers.PC != address; index++)
        {
            mcu.StepInstruction();
        }

        mcu.Processor.Registers.PC.Should().Be(address);
    }

    private static void Run(M6801Microcomputer<RamBus, M6801TestPins> mcu, int instructions)
    {
        for (int index = 0; index < instructions; index++)
        {
            mcu.StepInstruction();
        }
    }

    // A mode 7 part with the program at $F800, reset there, and an optional interrupt vector to $FC00, where the
    // handler reads port 3's control and status register, its data, and the register again: LDAA $0F; LDAB $06;
    // LDAA $0F; BRA *.
    private static (M6801Microcomputer<RamBus, M6801TestPins>, M6801TestPins) Create(
        byte[] program, int port2 = 0x07, int handler = 0, bool hasCaptureInput = true)
    {
        byte[] rom = new byte[M6801Microcomputer<RamBus, M6801TestPins>.RomSize];
        program.CopyTo(rom, 0);
        byte[] routine = [0x96, 0x0F, 0xD6, 0x06, 0x96, 0x0F, 0x20, 0xFE];
        routine.CopyTo(rom, 0x400);
        rom[0x7FE] = 0xF8;
        rom[0x7FF] = 0x00;
        if (handler != 0)
        {
            rom[handler - 0xF800] = 0xFC;
            rom[handler - 0xF800 + 1] = 0x00;
        }

        M6801TestPins pins = new() { HasCaptureInput = hasCaptureInput };
        pins.Inputs[2] = (byte)port2;
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(new byte[0x10000]), pins, rom);
        mcu.Reset();
        mcu.StepInstruction();
        mcu.Processor.Registers.PC.Should().Be(0xF800);
        return (mcu, pins);
    }
}
