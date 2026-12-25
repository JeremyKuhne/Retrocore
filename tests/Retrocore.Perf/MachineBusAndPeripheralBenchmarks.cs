// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Lisa;
using Retrocore.Machines.Ti99;
using Retrocore.Media;

namespace Retrocore.Perf;

/// <summary>
///  Measures the machine bus, scheduler, timer, and peripheral hot paths across <see cref="Tms9901"/>,
///  <see cref="Ti99Console"/>/<see cref="Ti99TapeDeck"/>/<see cref="Ti99Keyboard"/>, <see cref="LisaMachine"/>,
///  and <see cref="C128Machine"/>.
/// </summary>
[MemoryDiagnoser]
public class MachineBusAndPeripheralBenchmarks
{
    private const int PollIterations = 2_000;
    private const int Ti99Steps = 2_000;
    private const int LisaClocks = 20_000;
    private const int CommodoreCycles = 10_000;

    private Tms9901? _psi;
    private Ti99Keyboard? _tiKeyboard;
    private Ti99Console? _tiConsole;
    private LevelTape? _tiTape;
    private LisaMachine? _lisa;
    private C128Machine? _c128;

    /// <summary>
    ///  Initializes self-contained deterministic workloads for each machine and chip hot path.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        // 1. TMS9901 + TI-99 keyboard scan with active 14-bit interval timer and shared P7..P10 output pins.
        _psi = new Tms9901();
        _psi.WriteBit(0, value: true);
        _psi.WriteBit(1, value: true);
        _psi.WriteBit(5, value: true);
        _psi.WriteBit(9, value: true);
        _psi.WriteBit(0, value: false);
        _psi.WriteBit(2, value: true); // Mask INT2 (VDP) enabled, pins high (inactive)
        _psi.WriteBit(16 + 2, value: true);
        _psi.WriteBit(16 + 6, value: true);
        _psi.WriteBit(16 + 8, value: true);
        _tiKeyboard = new Ti99Keyboard();
        _tiKeyboard.SetKey(Ti99Key.Space, down: true);

        // 2. TI-99/4A console executing a tight loop in scratchpad RAM while CS1 plays a long tape.
        byte[] tiRom = new byte[Ti99Bus.RomSize];
        BinaryPrimitives.WriteUInt16BigEndian(tiRom.AsSpan(0), 0x8300);
        BinaryPrimitives.WriteUInt16BigEndian(tiRom.AsSpan(2), 0x8320);
        _tiConsole = new Ti99Console(tiRom, []);
        BinaryPrimitives.WriteUInt16BigEndian(_tiConsole.Bus.Ram.Slice(0x20, 2), 0x0580); // INC R0
        BinaryPrimitives.WriteUInt16BigEndian(_tiConsole.Bus.Ram.Slice(0x22, 2), 0x10FE); // JMP >8320
        _tiConsole.Reset();
        _tiConsole.Step();
        _tiConsole.Bus.Psi.WriteBit(0, value: true);
        _tiConsole.Bus.Psi.WriteBit(8, value: true);
        _tiConsole.Bus.Psi.WriteBit(0, value: false);
        _tiConsole.Bus.Psi.WriteBit(16 + Ti99Cassette.Cs1MotorPort, value: true);
        byte[] tapeSnapshot = new byte[16 + (250_000 * 8)];
        BinaryPrimitives.WriteInt32LittleEndian(tapeSnapshot, LevelTape.RecordingRate);
        BinaryPrimitives.WriteInt64LittleEndian(tapeSnapshot.AsSpan(4), 250_000L * 64);
        BinaryPrimitives.WriteInt32LittleEndian(tapeSnapshot.AsSpan(12), 1);
        tapeSnapshot.AsSpan(16).Fill(0xAA);
        _tiTape = LevelTape.FromSnapshot(tapeSnapshot);
        _tiConsole.Cassette.Cs1.Play(_tiTape);
        _tiConsole.Cassette.Cs1.PressPlay();

        // 3. Apple Lisa 68000 executing a tight RAM read/write loop while LisaBus.RunTo steps VIA, COPs, and idle 6504.
        byte[] lisaRom = new byte[LisaBus.BootRomSize];
        BinaryPrimitives.WriteUInt32BigEndian(lisaRom.AsSpan(0), 0x0000_8000);
        BinaryPrimitives.WriteUInt32BigEndian(lisaRom.AsSpan(4), 0x00FE_0008);
        ReadOnlySpan<ushort> lisaBoot =
        [
            0x33FC, 0x0700, 0x0000, 0x8000,
            0x33FC, 0x0000, 0x0000, 0x8008,
            0x33FC, 0x0900, 0x00FC, 0x8000,
            0x33FC, 0x0000, 0x00FC, 0x8008,
            0x33FC, 0x0F00, 0x00FE, 0x8000,
            0x33FC, 0x0000, 0x00FE, 0x8008,
            0x4AB9, 0x00FC, 0xE012,
            0x31FC, 0x5290, 0x0400, // ADDQ.L #1,(A0)
            0x31FC, 0x5258, 0x0402, // ADDQ.W #1,(A0)+
            0x31FC, 0x5548, 0x0404, // SUBQ.W #2,A0
            0x31FC, 0x60F8, 0x0406, // BRA.S $0400
            0x307C, 0x1000,
            0x4EF8, 0x0400,
        ];

        for (int i = 0; i < lisaBoot.Length; i++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(lisaRom.AsSpan(8 + (i * 2)), lisaBoot[i]);
        }

        byte[] videoProm = BuildSyntheticLisaVideoProm();
        byte[] powerOnCop = new byte[LisaCops.RomSize];
        ((ReadOnlySpan<byte>)[0x33, 0x81, 0x33, 0x3E, 0xC4]).CopyTo(powerOnCop);
        byte[] idleFloppy = new byte[0x1000];
        idleFloppy[0] = 0x4C; // JMP $1000
        idleFloppy[1] = 0x00;
        idleFloppy[2] = 0x10;
        idleFloppy[0xFFC] = 0x00;
        idleFloppy[0xFFD] = 0x10;
        byte[] idleFloppyState = new byte[0x100];

        _lisa = new LisaMachine(lisaRom, videoProm, powerOnCop, idleFloppy, idleFloppyState);
        _lisa.RunTo(5_000);
        if (!_lisa.IsRunning || _lisa.Processor.IsHalted)
        {
            throw new InvalidOperationException("Lisa benchmark workload failed to enter steady-state loop.");
        }

        // 4. Commodore 128 8502 running in C128 mode (1K bottom common RAM, ROMs mapped): RAM R/W + ROM bleed-through write.
        byte[] c128BasicLow = new byte[0x4000];
        byte[] c128BasicHigh = new byte[0x4000];
        byte[] c128Kernal = new byte[0x4000];
        byte[] c128Chars = new byte[0x2000];

        // Z80 BIOS at kernal[$1000] ($0000 in Z80 bank 0): write 8502 loop code at $1400 (outside $1000-$13FF colour RAM),
        // set 8502 reset vector in kernal[$3FFC..$3FFD] = $1400, set RCR ($D506) = $04, and MCR ($D505) = $B1 (8502 master).
        ReadOnlySpan<byte> loop8502 =
        [
            0xA5, 0x20,       // LDA $20
            0x69, 0x01,       // ADC #$01
            0x85, 0x20,       // STA $20
            0x8D, 0x00, 0x20, // STA $2000 (RAM write)
            0x8D, 0x00, 0x40, // STA $4000 (ROM bleed-through write under BASIC low ROM)
            0xAD, 0x00, 0x20, // LDA $2000 (RAM read)
            0x4C, 0x00, 0x14, // JMP $1400
        ];

        List<byte> z80Boot = [];
        for (int i = 0; i < loop8502.Length; i++)
        {
            ushort target = (ushort)(0x1400 + i);
            z80Boot.AddRange([0x3E, loop8502[i], 0x32, (byte)target, (byte)(target >> 8)]); // LD A,n / LD (nn),A
        }

        z80Boot.AddRange([0x01, 0x06, 0xD5, 0x3E, 0x04, 0xED, 0x79]); // LD BC,$D506 / LD A,$04 / OUT (C),A
        z80Boot.AddRange([0x01, 0x05, 0xD5, 0x3E, 0xB1, 0xED, 0x79]); // LD BC,$D505 / LD A,$B1 / OUT (C),A
        z80Boot.AddRange([0x18, 0xFE]); // JR $
        z80Boot.CopyTo(c128Kernal, 0x1000);
        c128Kernal[0x3FFC] = 0x00;
        c128Kernal[0x3FFD] = 0x14;

        _c128 = new C128Machine(new C128Roms(c128BasicLow, c128BasicHigh, c128Kernal, c128Chars));
        for (int i = 0; i < 2_000; i++)
        {
            _c128.Step();
        }

        if (_c128.Mmu.Z80Enabled || _c128.Bus.Ram[0x4000] == 0)
        {
            throw new InvalidOperationException("C128 8502 benchmark workload failed to enter steady-state loop.");
        }
    }

    /// <summary>
    ///  Validates that every machine stayed in its active steady-state loop without faulting.
    /// </summary>
    [GlobalCleanup]
    public void Validate()
    {
        if (_lisa is { } lisa && (!lisa.IsRunning || lisa.Processor.IsHalted))
        {
            throw new InvalidOperationException("Lisa faulted during benchmark execution.");
        }

        if (_c128 is { } c128 && c128.Mmu.Z80Enabled)
        {
            throw new InvalidOperationException("C128 fell out of 8502 mode during benchmark execution.");
        }
    }

    /// <summary>
    ///  Polls <see cref="Ti99Keyboard.Apply"/>, <see cref="Tms9901.InterruptLevel"/>, and <see cref="Tms9901.Advance"/>.
    /// </summary>
    /// <returns>The final decrementer state.</returns>
    [Benchmark(OperationsPerInvoke = PollIterations)]
    public int Tms9901AndKeyboardPoll()
    {
        Tms9901 psi = _psi ?? throw new InvalidOperationException("Setup not run.");
        Ti99Keyboard keyboard = _tiKeyboard ?? throw new InvalidOperationException("Setup not run.");
        int acc = 0;
        for (int i = 0; i < PollIterations; i++)
        {
            keyboard.Apply(psi);
            acc += psi.InterruptLevel ?? 0;
            psi.Advance(14);
        }

        return acc + psi.Decrementer;
    }

    /// <summary>
    ///  Runs <see cref="Ti99Console.Step"/> while a cassette tape plays on CS1.
    /// </summary>
    /// <returns>The elapsed processor clocks.</returns>
    [Benchmark(OperationsPerInvoke = Ti99Steps)]
    public ulong Ti99ConsoleWithPlayingTape()
    {
        Ti99Console console = _tiConsole ?? throw new InvalidOperationException("Setup not run.");
        if (console.Cassette.Cs1.AtEnd)
        {
            LevelTape tape = _tiTape ?? throw new InvalidOperationException("Setup not run.");
            console.Cassette.Cs1.Play(tape);
            console.Cassette.Cs1.PressPlay();
        }

        for (int i = 0; i < Ti99Steps; i++)
        {
            console.Step();
        }

        return console.Processor.Clocks;
    }

    /// <summary>
    ///  Runs <see cref="LisaMachine.RunTo"/> over a 68000 RAM read/write loop and I/O scheduler ticks.
    /// </summary>
    /// <returns>The elapsed 68000 clocks.</returns>
    [Benchmark(OperationsPerInvoke = LisaClocks)]
    public ulong LisaMemoryAndSchedulerLoop()
    {
        LisaMachine lisa = _lisa ?? throw new InvalidOperationException("Setup not run.");
        lisa.RunTo(lisa.Clock + LisaClocks);
        return lisa.Clock;
    }

    /// <summary>
    ///  Runs <see cref="C128Machine.Step"/> over an 8502 C128-mode RAM read/write and ROM bleed-through loop.
    /// </summary>
    /// <returns>The elapsed 1 MHz bus cycles.</returns>
    [Benchmark(OperationsPerInvoke = CommodoreCycles)]
    public ulong C128MemoryMapReadWriteLoop()
    {
        C128Machine c128 = _c128 ?? throw new InvalidOperationException("Setup not run.");
        for (int i = 0; i < CommodoreCycles; i++)
        {
            c128.Step();
        }

        return c128.Cycles;
    }

    private static byte[] BuildSyntheticLisaVideoProm()
    {
        byte[] prom = new byte[256];
        for (int count = 0; count < 64; count++)
        {
            byte end = count >= 55 ? (byte)0x01 : (byte)0x00;
            byte shown = count < 45 ? (byte)0x36 : (byte)0x32;
            if (count == 9)
            {
                shown |= 0x80;
            }

            prom[count] = prom[0x40 | count] = (byte)(shown | end);
            prom[0x80 | count] = (byte)((count < 45 ? 0x04 : 0x00) | end);
            prom[0xC0 | count] = count >= 55 ? (byte)0x09 : (byte)0x04;
        }

        return prom;
    }
}
