// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Cpu.Alto;
using Retrocore.Cpu.M6800;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.W65C816;
using Retrocore.Machines.Alto;

namespace Retrocore.Perf;

/// <summary>
///  Per-cycle and per-frame throughput benchmarks for <see cref="AltoMachine"/>, <see cref="AltoDisplay"/>,
///  <see cref="M68000Processor{TBus}"/>, <see cref="W65C816Processor{TBus}"/>, and
///  <see cref="M6801Microcomputer{TBus, TPins}"/>.
/// </summary>
[MemoryDiagnoser]
public class CpuAndAltoBenchmarks :
    ISignaledBus<uint, ushort, M68000BusAccess>,
    ISignaledBus<uint, byte, W65C816BusAccess>,
    IM6801Pins
{
    private const int Operations = 100_000;

    private readonly byte[] _m68000Memory = new byte[0x10000];
    private readonly byte[] _w65Memory = new byte[0x10000];
    private readonly byte[] _altoRgba = new byte[AltoDisplay.Width * AltoDisplay.Height * 4];

    private AltoMachine? _alto;
    private M68000Processor<CpuAndAltoBenchmarks>? _m68000;
    private W65C816Processor<CpuAndAltoBenchmarks>? _w65c816;
    private M6801Microcomputer<RamBus, CpuAndAltoBenchmarks>? _m6801;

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

    /// <inheritdoc/>
    byte IM6801Pins.ReadPort(int port) => port == 2 ? (byte)0x07 : (byte)0xFF;

    /// <inheritdoc/>
    void IM6801Pins.WritePort(int port, byte value, byte driven)
    {
    }

    /// <inheritdoc/>
    void IM6801Pins.StrobeOutput()
    {
    }

    /// <summary>
    ///  Initializes all four CPU/machine workloads and warms one frame/batch to validate progress.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        SetupAlto();
        SetupM68000();
        SetupW65C816();
        SetupM6801();
    }

    /// <summary>
    ///  Verifies all four workloads made forward progress.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (_alto is null || _alto.Display.Fields < 2 || _alto.Memory.Bank(0)[0x0092] == 0)
        {
            throw new InvalidOperationException("Alto benchmark workload did not advance.");
        }

        if (_m68000 is null || _m68000.Clocks == 0)
        {
            throw new InvalidOperationException("M68000 benchmark workload did not advance.");
        }

        if (_w65c816 is null || _w65c816.CycleCount == 0 || _w65Memory[0x10] == 0)
        {
            throw new InvalidOperationException("W65C816 benchmark workload did not advance.");
        }

        if (_m6801 is null || _m6801.CycleCount == 0 || _m6801.Ram[0] == 0)
        {
            throw new InvalidOperationException("M6801 benchmark workload did not advance.");
        }
    }

    /// <summary>
    ///  Steps one full Xerox Alto II video frame (196,000 5.88 MHz microcycles) running Nova emulator memory/ALU code,
    ///  high- and low-resolution display scanout with cursor overlay, and an idle mounted Diablo disk pack, reported
    ///  per 5.88 MHz microcycle.
    /// </summary>
    /// <returns>The current display field count.</returns>
    [Benchmark(OperationsPerInvoke = AltoDisplay.CyclesPerFrame)]
    public long AltoMicrocycle()
    {
        AltoMachine alto = _alto ?? throw new InvalidOperationException("Benchmark setup was not run.");
        for (int i = 0; i < AltoDisplay.CyclesPerFrame; i++)
        {
            alto.Step();
        }

        return alto.Display.Fields;
    }

    /// <summary>
    ///  Expands the Xerox Alto's 606 × 808 1-bpp display buffer (489,648 pixels) to 32-bit RGBA.
    /// </summary>
    /// <returns>A sample byte from the rendered frame.</returns>
    [Benchmark]
    public byte AltoRenderFrame()
    {
        AltoMachine alto = _alto ?? throw new InvalidOperationException("Benchmark setup was not run.");
        alto.Display.Render(_altoRgba, scanned: false);
        return _altoRgba[0];
    }

    /// <summary>
    ///  Steps the Motorola 68000 through a memory, multi-bit shift/rotate (<c>ASL</c>, <c>LSR</c>, <c>ROXL</c>,
    ///  <c>ROR</c>), and <c>DIVS</c>/<c>DIVU</c> workload, reported per <see cref="M68000Processor{TBus}.Step"/>.
    /// </summary>
    /// <returns>The elapsed 68000 clock count.</returns>
    [Benchmark(OperationsPerInvoke = Operations)]
    public ulong M68000Step()
    {
        M68000Processor<CpuAndAltoBenchmarks> cpu =
            _m68000 ?? throw new InvalidOperationException("Benchmark setup was not run.");

        for (int i = 0; i < Operations; i++)
        {
            cpu.Step();
        }

        return cpu.Clocks;
    }

    /// <summary>
    ///  Steps the WDC 65C816 on a reference-type bus across ALU, direct-page, and indexed memory operations, reported
    ///  per PHI2 clock cycle.
    /// </summary>
    /// <returns>The elapsed PHI2 cycle count.</returns>
    [Benchmark(OperationsPerInvoke = Operations)]
    public ulong W65C816Cycle()
    {
        W65C816Processor<CpuAndAltoBenchmarks> cpu =
            _w65c816 ?? throw new InvalidOperationException("Benchmark setup was not run.");

        for (int i = 0; i < Operations; i++)
        {
            cpu.StepCycle();
        }

        return cpu.CycleCount;
    }

    /// <summary>
    ///  Steps the Motorola MC6801 single-chip microcomputer (CPU, internal RAM/ROM, free-running timer, and SCI),
    ///  reported per E-clock cycle.
    /// </summary>
    /// <returns>The elapsed E-cycle count.</returns>
    [Benchmark(OperationsPerInvoke = Operations)]
    public ulong M6801Cycle()
    {
        M6801Microcomputer<RamBus, CpuAndAltoBenchmarks> mcu =
            _m6801 ?? throw new InvalidOperationException("Benchmark setup was not run.");

        for (int i = 0; i < Operations; i++)
        {
            mcu.StepCycle();
        }

        return mcu.CycleCount;
    }

    private void SetupAlto()
    {
        AltoMachine alto = new();
        Span<ushort> memory = alto.Memory.Bank(0);

        // Page-0 Nova emulator loop at $0080: LDA 0,$90 / LDA 1,$91 / ADDR 1,0 / STA 0,$92 / JMP $80
        memory[0x0080] = 0x2090;
        memory[0x0081] = 0x2891;
        memory[0x0082] = 0xA680;
        memory[0x0083] = 0x4092;
        memory[0x0084] = 0x0080;
        memory[0x0090] = 0x1357;
        memory[0x0091] = 0x2468;

        alto.Engine.R[6] = 0x0080;
        alto.Engine.R[4] = 0;
        ICpuDebugView view = alto.Engine;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Rom0);
        view.TrySetRegister("PC", (uint)AltoMachine.EmulatorStart);

        // Mixed high-resolution and low-resolution display control blocks with sparse & dense bitmap words + cursor.
        Random random = new(1979);
        for (int i = 0; i < 38 * 200; i++)
        {
            memory[0x1000 + i] = (i & 3) == 0 ? (ushort)random.Next(0x10000) : (ushort)0;
        }

        for (int i = 0; i < 19 * 100; i++)
        {
            memory[0x3000 + i] = (i & 1) == 0 ? (ushort)random.Next(0x10000) : (ushort)0;
        }

        memory[0x0400] = 0x0404;
        memory[0x0401] = 38;
        memory[0x0402] = 0x1000;
        memory[0x0403] = 200;
        memory[0x0404] = 0;
        memory[0x0405] = 0xC000 | 19;
        memory[0x0406] = 0x3000;
        memory[0x0407] = 100;
        memory[0x0110] = 0x0400;
        memory[0x0116] = 160;
        memory[0x0117] = 120;
        for (int row = 0; row < 16; row++)
        {
            memory[0x0119 + row] = (ushort)(0x8001 | (0xFF00 >> (row & 7)));
        }

        // Mount an empty Diablo pack so AltoDiskController exercises idle mounted-pack bit cells.
        alto.Disk.Drives[0].Insert(new DiabloPack(), "bench.dsk", "dsk");

        for (int i = 0; i < AltoDisplay.CyclesPerFrame; i++)
        {
            alto.Step();
        }

        _alto = alto;
    }

    private void SetupM68000()
    {
        // Loop at $0400:
        //   MOVEQ #19, D1             (0x7213)
        //   MOVE.L #$12345678, D0     (0x203C, 0x1234, 0x5678)
        //   ASL.L D1, D0              (0xE3A0)
        //   LSR.L D1, D0              (0xE2A8)
        //   ROXL.L D1, D2             (0xE3B2)
        //   ROR.L D1, D2              (0xE2BA)
        //   MOVE.L #$0007ABCD, D3     (0x263C, 0x0007, 0xABCD)
        //   DIVS.W #37, D3            (0x87FC, 0x0025)
        //   MOVE.L #$0009DCBA, D4     (0x283C, 0x0009, 0xDCBA)
        //   DIVU.W #53, D4            (0x88FC, 0x0035)
        //   MOVE.L D3, ($1000).W      (0x21C3, 0x1000)
        //   JMP ($0400).W             (0x4EF8, 0x0400)
        ReadOnlySpan<ushort> program =
        [
            0x7213,
            0x203C, 0x1234, 0x5678,
            0xE3A0,
            0xE2A8,
            0xE3B2,
            0xE2BA,
            0x263C, 0x0007, 0xABCD,
            0x87FC, 0x0025,
            0x283C, 0x0009, 0xDCBA,
            0x88FC, 0x0035,
            0x21C3, 0x1000,
            0x4EF8, 0x0400,
        ];

        int addr = 0x0400;
        foreach (ushort word in program)
        {
            _m68000Memory[addr++] = (byte)(word >> 8);
            _m68000Memory[addr++] = (byte)word;
        }

        M68000Processor<CpuAndAltoBenchmarks> cpu = new(this);
        cpu.Registers = new()
        {
            D2 = 0xA5A5_5A5A,
            SupervisorStackPointer = 0x8000,
            ProgramCounter = 0x0400,
            StatusRegister = 0x2000,
        };

        for (int i = 0; i < 200; i++)
        {
            cpu.Step();
        }

        _m68000 = cpu;
    }

    private void SetupW65C816()
    {
        // Loop at $0200: CLC / LDA #$13 / ADC $10 / STA $11 / INX / LDA $0300,X / EOR $11 / STA $10 / JMP $0200
        ReadOnlySpan<byte> code =
        [
            0x18,
            0xA9, 0x13,
            0x65, 0x10,
            0x85, 0x11,
            0xE8,
            0xBD, 0x00, 0x03,
            0x45, 0x11,
            0x85, 0x10,
            0x4C, 0x00, 0x02,
        ];

        code.CopyTo(_w65Memory.AsSpan(0x0200));
        for (int i = 0; i < 256; i++)
        {
            _w65Memory[0x0300 + i] = (byte)((i * 37) ^ 0x5A);
        }

        W65C816Processor<CpuAndAltoBenchmarks> cpu = new(this);
        cpu.Registers = cpu.Registers with { ProgramCounter = 0x0200 };
        for (int i = 0; i < 200; i++)
        {
            cpu.StepCycle();
        }

        _w65c816 = cpu;
    }

    private void SetupM6801()
    {
        byte[] rom = new byte[M6801Microcomputer<RamBus, CpuAndAltoBenchmarks>.RomSize];
        // $F800: LDAA $80 (96 80) / ADDA #$05 (8B 05) / STAA $80 (97 80) / LDX #$0080 (CE 00 80) / INC 1,X (6C 01) / JMP $F800 (7E F8 00)
        ReadOnlySpan<byte> code = [0x96, 0x80, 0x8B, 0x05, 0x97, 0x80, 0xCE, 0x00, 0x80, 0x6C, 0x01, 0x7E, 0xF8, 0x00];
        code.CopyTo(rom);
        rom[0x7FE] = 0xF8;
        rom[0x7FF] = 0x00;

        M6801Microcomputer<RamBus, CpuAndAltoBenchmarks> mcu = new(new RamBus(new byte[0x10000]), this, rom);
        mcu.Reset();
        mcu.Run(200);
        _m6801 = mcu;
    }
}
