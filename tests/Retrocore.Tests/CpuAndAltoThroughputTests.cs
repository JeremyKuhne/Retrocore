// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Cpu.M6800;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Alto;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, edge-case, exception-safety, and zero-allocation regression tests for the optimized
///  <see cref="M68000Processor{TBus}"/>, <see cref="AltoEngine{THost}"/>, <see cref="AltoDisplay"/>,
///  <see cref="AltoDiskController"/>, <see cref="W65C816Processor{TBus}"/>, and
///  <see cref="M6801Microcomputer{TBus, TPins}"/> hot paths.
/// </summary>
[TestClass]
public sealed class CpuAndAltoThroughputTests :
    ISignaledBus<uint, ushort, M68000BusAccess>,
    ISignaledBus<uint, byte, W65C816BusAccess>
{
    private readonly byte[] _m68000Memory = new byte[0x10000];
    private readonly byte[] _w65Memory = new byte[0x10000];

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, M68000BusAccess>.Read(uint address, M68000BusAccess access, out ushort value)
    {
        int offset = (int)(address & 0xFFFE);
        value = (ushort)((_m68000Memory[offset] << 8) | _m68000Memory[offset + 1]);
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, ushort, M68000BusAccess>.Write(uint address, M68000BusAccess access, ushort value)
    {
        int offset = (int)(address & 0xFFFE);
        if ((access.Strobes & M68000DataStrobes.Upper) != 0) { _m68000Memory[offset] = (byte)(value >> 8); }
        if ((access.Strobes & M68000DataStrobes.Lower) != 0) { _m68000Memory[offset + 1] = (byte)value; }
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, byte, W65C816BusAccess>.Read(uint address, W65C816BusAccess access, out byte value)
    {
        value = _w65Memory[address & 0xFFFF];
        return BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    BusResponse ISignaledBus<uint, byte, W65C816BusAccess>.Write(uint address, W65C816BusAccess access, byte value)
    {
        _w65Memory[address & 0xFFFF] = value;
        return BusResponse.Acknowledged;
    }

    /// <summary>
    ///  Exhaustively verifies <see cref="M68000Processor{TBus}"/>'s closed-form shift and rotate operations across
    ///  all eight operations (<c>ASL</c>, <c>ASR</c>, <c>LSL</c>, <c>LSR</c>, <c>ROXL</c>, <c>ROXR</c>, <c>ROL</c>,
    ///  <c>ROR</c>), all three operand sizes, all register shift counts <c>0..63</c>, both initial <c>X</c> states,
    ///  and boundary values against a bit-by-bit reference oracle, plus <c>DIVS</c>/<c>DIVU</c> exact cycle counts,
    ///  flags, and zero-allocation stepping.
    /// </summary>
    [TestMethod]
    public void M68000ClosedFormShiftAndDivideMatchBitByBitReferenceWithZeroAllocations()
    {
        M68000TestBus bus = new(0x10000);
        M68000Processor<M68000TestBus> cpu = new(bus);

        ReadOnlySpan<uint> patterns =
        [
            0x0000_0000u,
            0x0000_0001u,
            0x0000_007Fu,
            0x0000_0080u,
            0x0000_0081u,
            0x0000_00FFu,
            0x0000_7FFFu,
            0x0000_8000u,
            0x0000_C001u,
            0x0000_FFFFu,
            0x5555_AAAAu,
            0x7FFF_FFFFu,
            0x8000_0000u,
            0x8000_0001u,
            0xC000_0000u,
            0xFFFF_FFFEu,
            0xFFFF_FFFFu,
        ];

        // Program at $0400: shift D1->D0 opcode at $0400, followed by NOPs for prefetch.
        bus.Load(0x0402, 0x4E71, 0x4E71, 0x4E71);

        for (int type = 0; type < 4; type++)
        {
            for (int leftInt = 0; leftInt <= 1; leftInt++)
            {
                bool left = leftInt != 0;
                for (int size = 0; size < 3; size++)
                {
                    // 1110_ccc_d_ss_i_tt_rrr with ccc=001 (D1), i=1 (register count), rrr=000 (D0).
                    ushort opcode = (ushort)(0xE220 | (leftInt << 8) | (size << 6) | (type << 3));
                    bus.Load(0x0400, opcode);

                    for (int count = 0; count < 64; count++)
                    {
                        for (int xInt = 0; xInt <= 1; xInt++)
                        {
                            bool initialX = xInt != 0;
                            ushort initialSr =
                                (ushort)(M68000StatusBits.Supervisor | (initialX ? M68000StatusBits.Extend : 0));

                            foreach (uint pattern in patterns)
                            {
                                cpu.Registers = new()
                                {
                                    D0 = pattern,
                                    D1 = (uint)count,
                                    SupervisorStackPointer = 0x8000,
                                    ProgramCounter = 0x0400,
                                    StatusRegister = initialSr,
                                };

                                bus.Cycles.Clear();
                                RunOneInstruction(cpu);

                                (uint expectedD0, ushort expectedSr) =
                                    ReferenceShift(pattern, count, type, left, size, initialSr);

                                M68000Registers actual = cpu.Registers;
                                actual.D0.Should().Be(
                                    expectedD0,
                                    $"D0 type={type} left={left} size={size} count={count} X={initialX} val=0x{pattern:X8}");

                                actual.StatusRegister.Should().Be(
                                    expectedSr,
                                    $"SR type={type} left={left} size={size} count={count} X={initialX} val=0x{pattern:X8}");
                            }
                        }
                    }
                }
            }
        }

        // DIVS.W D1, D0 (0x81C1) across signs, bit-0 quotient parity, int.MinValue, and early/late word overflow,
        // verifying exact quotient, remainder, flags, AND Jorge Cwik cycle counts (2 prefetch = 8 clocks + DIVS).
        ReadOnlySpan<(int Numerator, short Denominator, bool Overflow, short Quotient, short Remainder)> signedCases =
        [
            (100_000, 300, false, 333, 100),   // Quotient bit 0 == 1 (333 = 0x014D)
            (99_600, 300, false, 332, 0),      // Quotient bit 0 == 0 (332 = 0x014C)
            (-100_000, 300, false, -333, -100),
            (100_000, -300, false, -333, 100),
            (-100_000, -300, false, 333, -100),
            (0, -7, false, 0, 0),
            (0x4000_0000, 2, true, 0, 0),      // Early overflow: (absN >> 16) >= absD
            (int.MinValue, -1, true, 0, 0),    // Early overflow on int.MinValue
            (int.MinValue, short.MinValue, true, 0, 0),
            (32768 * 3, 3, true, 0, 0),        // Late overflow: quotient 32768 > short.MaxValue
            (-32769 * 3, 3, true, 0, 0),       // Late overflow: quotient -32769 < short.MinValue
            (-32768 * 3, 3, false, -32768, 0),
        ];

        bus.Load(0x0400, 0x81C1, 0x4E71, 0x4E71);
        foreach ((int num, short den, bool ovf, short q, short r) in signedCases)
        {
            ulong beforeClocks = cpu.Clocks;
            cpu.Registers = new()
            {
                D0 = (uint)num,
                D1 = (ushort)den,
                SupervisorStackPointer = 0x8000,
                ProgramCounter = 0x0400,
                StatusRegister = M68000StatusBits.Supervisor | M68000StatusBits.Carry,
            };

            RunOneInstruction(cpu);
            ulong instructionClocks = cpu.Clocks - beforeClocks - 8; // Subtract 2-word refill (8 clocks).
            instructionClocks.Should().Be(
                ReferenceDivsClocks(num, den),
                $"DIVS clocks for {num} / {den}");

            M68000Registers regs = cpu.Registers;
            if (ovf)
            {
                regs.D0.Should().Be((uint)num);
                (regs.StatusRegister & M68000StatusBits.Overflow).Should().NotBe(0);
            }
            else
            {
                regs.D0.Should().Be((((uint)(ushort)r) << 16) | (ushort)q);
                (regs.StatusRegister & (M68000StatusBits.Overflow | M68000StatusBits.Carry)).Should().Be(0);
            }
        }

        // DIVU.W D1, D0 (0x80C1) across normal division, zero dividend, and unsigned word overflow.
        ReadOnlySpan<(uint Numerator, ushort Denominator, bool Overflow, ushort Quotient, ushort Remainder)> unsignedCases =
        [
            (100_000u, 300, false, 333, 100),
            (0u, 17, false, 0, 0),
            (0xFFFF_0000u, 0xFFFF, true, 0, 0),
            (0xFFFE_FFFFu, 0xFFFF, false, 0xFFFF, 0xFFFE),
        ];

        bus.Load(0x0400, 0x80C1, 0x4E71, 0x4E71);
        foreach ((uint num, ushort den, bool ovf, ushort q, ushort r) in unsignedCases)
        {
            cpu.Registers = new()
            {
                D0 = num,
                D1 = den,
                SupervisorStackPointer = 0x8000,
                ProgramCounter = 0x0400,
                StatusRegister = M68000StatusBits.Supervisor | M68000StatusBits.Carry,
            };

            RunOneInstruction(cpu);
            M68000Registers regs = cpu.Registers;
            if (ovf)
            {
                regs.D0.Should().Be(num);
                (regs.StatusRegister & M68000StatusBits.Overflow).Should().NotBe(0);
            }
            else
            {
                regs.D0.Should().Be(((uint)r << 16) | q);
                (regs.StatusRegister & (M68000StatusBits.Overflow | M68000StatusBits.Carry)).Should().Be(0);
            }
        }

        // Verify M68000BusAccess unchecked factories match public validated factories for all valid function codes.
        ReadOnlySpan<M68000FunctionCode> validCodes =
        [
            M68000FunctionCode.UserData,
            M68000FunctionCode.UserProgram,
            M68000FunctionCode.SupervisorData,
            M68000FunctionCode.SupervisorProgram,
            M68000FunctionCode.CpuSpace,
        ];

        foreach (M68000FunctionCode code in validCodes)
        {
            M68000BusAccess.CreateWordUnchecked(code).Should().Be(M68000BusAccess.ForWord(code));
            M68000BusAccess.CreateByteUnchecked(code, 0, readModifyWrite: false)
                .Should().Be(M68000BusAccess.ForByte(code, 0, readModifyWrite: false));

            M68000BusAccess.CreateByteUnchecked(code, 1, readModifyWrite: true)
                .Should().Be(M68000BusAccess.ForByte(code, 1, readModifyWrite: true));
        }

        // Execute zero-allocation hot loop on non-recording bus (MOVEQ #19,D1 / ASL.L D1,D0 / DIVS.W #7,D2 / JMP $0500).
        ReadOnlySpan<ushort> hotLoop = [0x7213, 0xE3A0, 0x243C, 0x0001, 0x2345, 0x85FC, 0x0007, 0x4EF8, 0x0500];
        int hotAddr = 0x0500;
        foreach (ushort word in hotLoop)
        {
            _m68000Memory[hotAddr++] = (byte)(word >> 8);
            _m68000Memory[hotAddr++] = (byte)word;
        }

        M68000Processor<CpuAndAltoThroughputTests> fastCpu = new(this);
        fastCpu.Registers = new()
        {
            D0 = 0x1234_5678,
            SupervisorStackPointer = 0x8000,
            ProgramCounter = 0x0500,
            StatusRegister = M68000StatusBits.Supervisor,
        };

        void StepM68000()
        {
            for (int i = 0; i < 4_000; i++)
            {
                fastCpu.Step();
            }
        }

        StepM68000();
        Allocations.During(StepM68000).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="AltoControlProms"/> pre-decoded dispatch, <see cref="AltoEngine{THost}"/> exception
    ///  recovery when a host throws mid-step, <see cref="AltoDisplay"/> word-unpacked scanlines and branchless RGBA
    ///  rendering, and zero heap allocations during steady-state stepping and rendering.
    /// </summary>
    [TestMethod]
    public void AltoEngineAndDisplayPreserveExactnessExceptionSafetyAndZeroAllocations()
    {
        for (int high = 0; high < 128; high++)
        {
            ushort ir = (ushort)(high << 8);
            AltoControlProms.DispatchBuiltIn(acSource: false, ir)
                .Should().Be(AltoControlProms.DispatchFor(AltoControlProms.Dispatch, acSource: false, ir));

            AltoControlProms.DispatchBuiltIn(acSource: true, ir)
                .Should().Be(AltoControlProms.DispatchFor(AltoControlProms.Dispatch, acSource: true, ir));
        }

        for (int previous = 0; previous < 16; previous++)
        {
            for (int sample = 0; sample < 16; sample++)
            {
                int expected = 0;
                for (int line = 0; line < 4; line++)
                {
                    int bit = 3 - line;
                    expected |= ((sample >> bit) & 1) << (2 * line);
                    expected |= ((previous >> bit) & 1) << ((2 * line) + 1);
                }

                AltoMouseProm.Address(previous, sample).Should().Be(expected);
            }
        }

        // Verify AltoEngine.Step() catch-recovery clears _inStep and drops _resetPending if a host throws.
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0] = AltoMicroinstruction.Create(
            0, 0, AltoBusSource.None, AltoFunction1.StartFunction, 0, loadT: false, loadL: false, 1).Value;

        rom[1] = AltoMicroinstruction.Create(
            0, 0, AltoBusSource.None, 0, 0, loadT: false, loadL: false, 1).Value;

        ushort[] constants = [.. Enumerable.Repeat((ushort)0xFFFF, AltoEngine<AltoTestHost>.ConstantRomSize)];
        AltoTestHost host = new();
        AltoEngine<AltoTestHost> engine = new(AltoControlStoreConfiguration.OneKRam, rom, [], constants, host);
        host.TaskExecute = (_, _) =>
        {
            engine.Reset();
            throw new InvalidOperationException("Simulated host failure.");
        };

        engine.Invoking(e => e.Step()).Should().Throw<InvalidOperationException>();
        ((ICpuDebugView)engine).IsInstructionBoundary.Should().BeTrue();
        host.TaskExecute = null;
        engine.Reset();
        engine.InstructionAddress.Should().Be(0);

        // Verify zero allocations on AltoMachine.Step() and AltoDisplay.Render() with high-res, low-res, and cursor.
        AltoMachine alto = AltoDisplayTests.StartIdle();
        Span<ushort> memory = alto.Memory.Bank(0);
        memory[0x0400] = 0x0404;
        memory[0x0401] = 38;          // Full 38-word high-res line (20 lines/field = 40 scanlines: y = 0..39)
        memory[0x0402] = 0x1000;
        memory[0x0403] = 20;
        memory[0x0404] = 0;
        memory[0x0405] = 0xC000 | 19; // Full 19-word low-res inverse-polarity line (y = 40..79)
        memory[0x0406] = 0x1800;
        memory[0x0407] = 20;
        memory[0x1000 + 37] = 0xAAAA;
        memory[0x1800 + 18] = 0x5555;
        memory[0x0116] = 598;         // Cursor clipped against right edge Width = 606 on y = 10..25
        memory[0x0117] = 10;
        memory[0x0119] = 0xFFFF;
        memory[0x0110] = 0x0400;
        alto.Disk.Drives[0].Insert(new DiabloPack(), "test.dsk", "dsk");

        AltoDisplayTests.RunFor(alto, AltoDisplay.CyclesPerFrame);

        byte[] pixels = new byte[AltoDisplay.Width * AltoDisplay.Height * 4];
        alto.Display.Render(pixels, scanned: false);

        // High-res word 37 (0xAAAA) 14-bit partial tail at x=592..605 on scanline y=0.
        for (int bit = 0; bit < 14; bit++)
        {
            bool expectedBlack = ((0xAAAA >> (15 - bit)) & 1) != 0;
            alto.Display.IsBlack(592 + bit, 0).Should().Be(expectedBlack);
        }

        // Low-res word 18 (0x5555, inverse polarity) 30-pixel clipped tail at x=576..605 on scanline y=40.
        for (int p = 0; p < 30; p++)
        {
            bool dataBit = ((0x5555 >> (15 - (p >> 1))) & 1) != 0;
            alto.Display.IsBlack(576 + p, 40).Should().Be(!dataBit);
        }

        // Right-edge clipped cursor at x=598..605 on line 10 must render black (0x00, 0x00, 0x00, 0xFF).
        for (int x = 598; x < AltoDisplay.Width; x++)
        {
            alto.Display.IsBlack(x, 10).Should().BeTrue();
            int rgbaOffset = ((10 * AltoDisplay.Width) + x) * 4;
            pixels[rgbaOffset].Should().Be(0);
            pixels[rgbaOffset + 3].Should().Be(0xFF);
        }

        void StepAndRender()
        {
            for (int i = 0; i < 4_000; i++)
            {
                alto.Step();
            }

            alto.Display.Render(pixels, scanned: false);
        }

        StepAndRender();
        Allocations.During(StepAndRender).Should().Be(0);
    }

    /// <summary>
    ///  Verifies <see cref="W65C816Processor{TBus}"/> with a reference-type bus and
    ///  <see cref="M6801Microcomputer{TBus, TPins}"/> cached signal updates (including direct
    ///  <see cref="M6800Processor{TBus}.RestoreState"/> healing) preserve cycle-exact execution and interrupt delivery
    ///  with zero heap allocations.
    /// </summary>
    [TestMethod]
    public void W65C816ReferenceBusAndM6801SignalCacheRunWithZeroAllocations()
    {
        // W65C816 program at $0200: LDA #$01 / ADC $10 / STA $10 / INX / JMP $0200; NMI handler at $0300: INC $20 / RTI.
        byte[] w65Code = [0x18, 0xA9, 0x01, 0x65, 0x10, 0x85, 0x10, 0xE8, 0x4C, 0x00, 0x02];
        w65Code.CopyTo(_w65Memory, 0x0200);
        _w65Memory[0x0300] = 0xE6;
        _w65Memory[0x0301] = 0x20;
        _w65Memory[0x0302] = 0x40;
        _w65Memory[0xFFFA] = 0x00;
        _w65Memory[0xFFFB] = 0x03;

        W65C816Processor<CpuAndAltoThroughputTests> w65 = new(this);
        w65.Registers = w65.Registers with { ProgramCounter = 0x0200 };

        for (int i = 0; i < 200; i++) { w65.StepCycle(); }
        w65.NmiAsserted = true;
        for (int i = 0; i < 40; i++) { w65.StepCycle(); }
        w65.NmiAsserted = false;
        for (int i = 0; i < 40; i++) { w65.StepCycle(); }
        _w65Memory[0x20].Should().Be(1, "falling NMI edge on running fast path latched and serviced NMI");

        void StepW65()
        {
            for (int i = 0; i < 4_000; i++) { w65.StepCycle(); }
        }

        StepW65();
        Allocations.During(StepW65).Should().Be(0);

        // MC6801 single-chip mode 7: CLI / loop incrementing $80, with timer output compare IRQ2 handler at $F900.
        byte[] rom = new byte[M6801Microcomputer<RamBus, M6801TestPins>.RomSize];
        byte[] boot =
        [
            0x8E, 0x00, 0xFF,
            0x0E,
            0x86, 0x08, 0x97, 0x08,
            0xCE, 0x00, 0x20, 0xDF, 0x0B,
            0x7C, 0x00, 0x80, 0x20, 0xFB,
        ];

        boot.CopyTo(rom, 0);
        byte[] irq = [0x96, 0x08, 0xDF, 0x0B, 0x7C, 0x00, 0x81, 0x3B];
        irq.CopyTo(rom, 0x100);
        rom[0x7FE] = 0xF8;
        rom[0x7FF] = 0x00;
        rom[0x7F4] = 0xF9;
        rom[0x7F5] = 0x00;

        M6801TestPins pins = new();
        pins.Inputs[2] = 0x07; // Mode 7 (single-chip)
        M6801Microcomputer<RamBus, M6801TestPins> mcu = new(new RamBus(new byte[0x10000]), pins, rom);
        mcu.Reset();
        M6800Snapshot earlySnapshot = mcu.Processor.CaptureState();
        mcu.Run(500);
        mcu.Ram[0].Should().BeGreaterThan(0);
        mcu.Ram[1].Should().Be(1, "timer output compare interrupt vector $FFF4 fired and cleared via _signalKey cache");

        // Verify direct Processor.RestoreState heals _cpu.Signals / InternalInterruptVector on the very next cycle.
        mcu.Signals = M6800Signals.InterruptRequest;
        mcu.Processor.RestoreState(earlySnapshot);
        mcu.StepCycle();
        mcu.Processor.Signals.Should().Be(M6800Signals.InterruptRequest);
        mcu.Signals = M6800Signals.None;

        void StepMcu()
        {
            mcu.Run(4_000);
        }

        StepMcu();
        Allocations.During(StepMcu).Should().Be(0);
    }

    private static void RunOneInstruction(M68000Processor<M68000TestBus> cpu)
    {
        do
        {
            cpu.Step();
        }
        while (!cpu.IsInstructionBoundary || cpu.Sequence == M68000Sequence.Refill);
    }

    private static ulong ReferenceDivsClocks(int numerator, short denominator)
    {
        long absNum = Math.Abs((long)numerator);
        long absDen = Math.Abs((long)denominator);
        if ((absNum >> 16) >= absDen)
        {
            // 4 clocks for DIVS prefetchLast + (14 or 12) idle clocks.
            return (ulong)(4 + (numerator < 0 ? 14 : 12));
        }

        int steps = 61 + (numerator < 0 ? 1 : 0) + (denominator >= 0 ? (numerator >= 0 ? -1 : 1) : 0);
        uint bits = (uint)(absNum / absDen);
        for (int index = 0; index < 15; index++)
        {
            if ((short)bits >= 0) { steps++; }
            bits <<= 1;
        }

        return (ulong)(4 + (2 * steps - 4));
    }

    private static (uint D0, ushort Status) ReferenceShift(
        uint data,
        int count,
        int type,
        bool left,
        int size,
        ushort initialStatus)
    {
        int bits = size == 0 ? 8 : size == 1 ? 16 : 32;
        ulong mask = (1UL << bits) - 1;
        ulong sign = 1UL << (bits - 1);
        ulong value = data & mask;
        int clearedFlags =
            M68000StatusBits.Negative | M68000StatusBits.Zero | M68000StatusBits.Overflow | M68000StatusBits.Carry;

        int flags = initialStatus & ~clearedFlags;
        bool extend = (initialStatus & M68000StatusBits.Extend) != 0;
        bool carry = false;
        bool overflow = false;

        for (int index = 0; index < count; index++)
        {
            bool outgoing = left ? (value & sign) != 0 : (value & 1) != 0;
            ulong incoming = type switch
            {
                0 when !left => value & sign,
                2 => extend ? (left ? 1UL : sign) : 0,
                3 => outgoing ? (left ? 1UL : sign) : 0,
                _ => 0,
            };

            ulong before = value;
            value = left ? ((value << 1) & mask) | incoming : (value >> 1) | incoming;
            if (type == 0 && left && ((before ^ value) & sign) != 0) { overflow = true; }
            carry = outgoing;
            if (type != 3) { extend = outgoing; }
        }

        if (count == 0) { carry = type == 2 && extend; }
        if ((value & sign) != 0) { flags |= M68000StatusBits.Negative; }
        if (value == 0) { flags |= M68000StatusBits.Zero; }
        if (overflow) { flags |= M68000StatusBits.Overflow; }
        if (carry) { flags |= M68000StatusBits.Carry; }
        if (type != 3 && count != 0)
        {
            flags = extend ? flags | M68000StatusBits.Extend : flags & ~M68000StatusBits.Extend;
        }

        uint result = (data & ~(uint)mask) | (uint)value;
        return (result, (ushort)flags);
    }
}
