// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Perf;

/// <summary>
///  Measures per-cycle throughput of <see cref="KayproMachine"/> and <see cref="Trs80Model2Machine"/> (Z80 daisy
///  chain, <see cref="Z80Ctc"/>, <see cref="Z80Pio"/>), <see cref="Sid"/>, and <see cref="Pokey"/>, and per-sample
///  throughput of <see cref="Ym3812"/>.
/// </summary>
[MemoryDiagnoser]
public class ChipThroughputBenchmarks
{
    private const int CyclesPerOperation = 100_000;
    private const int AtariFrameCycles = 29_868;

    private KayproMachine? _kaypro;
    private Trs80Model2Machine? _model2;
    private Sid? _sidIdle;
    private Sid? _sidActive;
    private Pokey? _pokeyIdle;
    private Pokey? _pokeyAtariBasic;
    private Pokey? _pokeyActive;
    private Ym3812? _ym3812Idle;
    private Ym3812? _ym3812Active;
    private ulong _initialKayproTicks;
    private ulong _initialModel2Ticks;
    private ulong _kayproCalls;
    private ulong _model2Calls;
    private byte _lastSidEnv3;
    private float _lastPokeyOutput;
    private bool _ranSidActive;
    private bool _ranPokeyActive;

    /// <summary>
    ///  Initializes Z80 daisy-chain machine loops, idle and 3-voice active SID chips, and idle and 4-channel active
    ///  POKEY chips, including the Atari BASIC prompt configuration, and a silent YM3812 and one with nine channels.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        ReadOnlySpan<byte> bootLoader =
        [
            0x31, 0x00, 0x70,       // LD SP,$7000
            0x21, 0x20, 0x00,       // LD HL,$0020
            0x11, 0x00, 0x41,       // LD DE,$4100 (unbanked RAM on both Kaypro and Model II)
            0x01, 0x20, 0x00,       // LD BC,$0020
            0xED, 0xB0,             // LDIR
            0xC3, 0x00, 0x41        // JP $4100
        ];

        byte[] kayproMonitor = new byte[KayproRoms.MonitorSize];
        bootLoader.CopyTo(kayproMonitor);
        ReadOnlySpan<byte> kayproLoop =
        [
            0x3E, 0x0F,             // LD A,$0F (SystemPio port A control = port $1D, output mode)
            0xD3, 0x1D,             // OUT ($1D),A
            0xAF,                   // XOR A (bank ROM out)
            0xD3, 0x1C,             // OUT ($1C),A
            0x21, 0x00, 0x40,       // loop: LD HL,$4000
            0x06, 0x20,             // LD B,32
            0x34,                   // inner: INC (HL)
            0x10, 0xFD,             // DJNZ inner
            0x18, 0xF7              // JR loop
        ];

        kayproLoop.CopyTo(kayproMonitor.AsSpan(0x20));
        _kaypro = new(new(kayproMonitor, new byte[KayproRoms.CharacterGeneratorSize]));
        _kaypro.Run(1_000);
        _initialKayproTicks = _kaypro.Processor.CycleCount;
        _kayproCalls = 0;

        byte[] model2Boot = new byte[Trs80Model2Roms.BootSize];
        bootLoader.CopyTo(model2Boot);
        ReadOnlySpan<byte> model2Loop =
        [
            0xAF,                   // XOR A (disable boot ROM)
            0xD3, 0xF9,             // OUT ($F9),A
            0x3E, 0x07,             // LD A,$07 (CTC ch 0 timer /16, IRQ off, constant follows)
            0xD3, 0xF0,             // OUT ($F0),A
            0x3E, 0x40,             // LD A,64
            0xD3, 0xF0,             // OUT ($F0),A
            0x21, 0x00, 0x40,       // loop: LD HL,$4000
            0x06, 0x20,             // LD B,32
            0x34,                   // inner: INC (HL)
            0x10, 0xFD,             // DJNZ inner
            0x18, 0xF7              // JR loop
        ];

        model2Loop.CopyTo(model2Boot.AsSpan(0x20));
        _model2 = new(new(), new(model2Boot, new byte[Trs80Model2Roms.CharacterGeneratorSize]));
        _model2.Run(1_000);
        _initialModel2Ticks = _model2.Processor.CycleCount;
        _model2Calls = 0;

        _sidIdle = new(SidModel.Mos6581, 985_248) { AudioSink = new NullAudioSink() };
        _sidIdle.Write(24, 0x0F);
        for (int i = 0; i < 1_000; i++) { _sidIdle.Tick(); }

        _sidActive = new(SidModel.Mos6581, 985_248) { AudioSink = new NullAudioSink() };
        _sidActive.Write(0, 0x20);
        _sidActive.Write(1, 0x11);
        _sidActive.Write(3, 0x08);
        _sidActive.Write(5, 0x00);
        _sidActive.Write(6, 0xF0);
        _sidActive.Write(4, 0x41);
        _sidActive.Write(7, 0x40);
        _sidActive.Write(8, 0x08);
        _sidActive.Write(12, 0x00);
        _sidActive.Write(13, 0xC0);
        _sidActive.Write(11, 0x21);
        _sidActive.Write(14, 0x80);
        _sidActive.Write(15, 0x25);
        _sidActive.Write(19, 0x00);
        _sidActive.Write(20, 0xE0);
        _sidActive.Write(18, 0x81);
        _sidActive.Write(22, 0x50);
        _sidActive.Write(23, 0x23);
        _sidActive.Write(24, 0x1F);
        for (int i = 0; i < 4_000; i++) { _sidActive.Tick(); }

        _pokeyIdle = new();
        _pokeyIdle.Write(15, 0x03);
        for (int i = 0; i < 1_000; i++) { _pokeyIdle.Tick(); }

        _pokeyAtariBasic = new();
        _pokeyAtariBasic.Write(15, 0x13);
        _pokeyAtariBasic.Write(8, 0x28);

        _pokeyActive = new();
        _pokeyActive.Write(15, 0x03);
        _pokeyActive.Write(0, 45);
        _pokeyActive.Write(1, 0xA8);
        _pokeyActive.Write(2, 90);
        _pokeyActive.Write(3, 0xC8);
        _pokeyActive.Write(4, 30);
        _pokeyActive.Write(5, 0x86);
        _pokeyActive.Write(6, 120);
        _pokeyActive.Write(7, 0x26);
        _pokeyActive.Write(9, 0);
        for (int i = 0; i < 1_000; i++) { _pokeyActive.Tick(); }

        _ym3812Idle = new();
        _ym3812Active = new();
        for (int register = 0x20; register < 0x36; register++)
        {
            Write(register, 0x21);
            Write(register + 0x20, 0x10);
            Write(register + 0x40, 0xF0);
            Write(register + 0x60, 0x0F);
        }

        for (int channel = 0; channel < Ym3812.Channels; channel++)
        {
            Write(0xA0 + channel, (byte)(0x40 + (channel * 20)));
            Write(0xC0 + channel, 0x04);
            Write(0xB0 + channel, 0x32);
        }

        void Write(int register, byte value)
        {
            _ym3812Active.Write(0, (byte)register);
            _ym3812Active.Write(1, value);
        }
    }

    /// <summary>
    ///  Verifies benchmarked chips advanced the exact expected cycle counts and produced valid outputs.
    /// </summary>
    [GlobalCleanup]
    public void Cleanup()
    {
        if (_kaypro is not null && _kaypro.Processor.CycleCount != _initialKayproTicks + (_kayproCalls * CyclesPerOperation))
        {
            throw new InvalidOperationException("Kaypro benchmark cycle count mismatch.");
        }

        if (_model2 is not null && _model2.Processor.CycleCount != _initialModel2Ticks + (_model2Calls * CyclesPerOperation))
        {
            throw new InvalidOperationException("TRS-80 Model II benchmark cycle count mismatch.");
        }

        if (_ranSidActive && _lastSidEnv3 != 0xEE)
        {
            throw new InvalidOperationException($"Unexpected SID active ENV3: 0x{_lastSidEnv3:X2}.");
        }

        if (_ranPokeyActive && _lastPokeyOutput is < 0f or > 60f)
        {
            throw new InvalidOperationException($"Unexpected POKEY output level: {_lastPokeyOutput}.");
        }
    }

    /// <summary>
    ///  Steps <see cref="KayproMachine"/> executing from RAM (reports per-T-state latency).
    /// </summary>
    /// <returns>The updated Z80 cycle count.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public ulong KayproTState()
    {
        KayproMachine machine = _kaypro ?? throw new InvalidOperationException("Setup was not run.");
        machine.Run(CyclesPerOperation);
        _kayproCalls++;
        return machine.Processor.CycleCount;
    }

    /// <summary>
    ///  Steps <see cref="Trs80Model2Machine"/> executing from RAM with an active CTC timer (reports per-T-state latency).
    /// </summary>
    /// <returns>The updated Z80 cycle count.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public ulong Trs80Model2TState()
    {
        Trs80Model2Machine machine = _model2 ?? throw new InvalidOperationException("Setup was not run.");
        machine.Run(CyclesPerOperation);
        _model2Calls++;
        return machine.Processor.CycleCount;
    }

    /// <summary>
    ///  Steps <see cref="Sid"/> at 1 MHz with an audio sink attached and silent envelopes (reports per-cycle latency).
    /// </summary>
    /// <returns>The <c>ENV3</c> reading.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public byte SidIdleCycle()
    {
        Sid sid = _sidIdle ?? throw new InvalidOperationException("Setup was not run.");
        for (int i = 0; i < CyclesPerOperation; i++)
        {
            sid.Tick();
        }

        return sid.Peek(0x1C);
    }

    /// <summary>
    ///  Steps <see cref="Sid"/> at 1 MHz with three active voices (filtered pulse, sawtooth, noise; reports per-cycle latency).
    /// </summary>
    /// <returns>The <c>ENV3</c> reading.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public byte SidActiveThreeVoicesCycle()
    {
        Sid sid = _sidActive ?? throw new InvalidOperationException("Setup was not run.");
        for (int i = 0; i < CyclesPerOperation; i++)
        {
            sid.Tick();
        }

        _ranSidActive = true;
        _lastSidEnv3 = sid.Peek(0x1C);
        return _lastSidEnv3;
    }

    /// <summary>
    ///  Steps <see cref="Pokey"/> at 1.79 MHz in normal post-initialization keyboard-scan state (reports per-cycle latency).
    /// </summary>
    /// <returns>The <c>RANDOM</c> reading.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public byte PokeyIdleCycle()
    {
        Pokey pokey = _pokeyIdle ?? throw new InvalidOperationException("Setup was not run.");
        for (int i = 0; i < CyclesPerOperation; i++)
        {
            pokey.Tick();
        }

        return pokey.Read(10);
    }

    /// <summary>
    ///  Steps POKEY with the Atari OS's idle SIO settings and one POTGO write per NTSC frame.
    /// </summary>
    /// <returns>The <c>RANDOM</c> reading.</returns>
    [Benchmark(OperationsPerInvoke = AtariFrameCycles)]
    public byte PokeyAtariBasicCycle()
    {
        Pokey pokey = _pokeyAtariBasic ?? throw new InvalidOperationException("Setup was not run.");
        pokey.Write(11, 0);
        for (int i = 0; i < AtariFrameCycles; i++)
        {
            pokey.Tick();
        }

        return pokey.Read(10);
    }

    /// <summary>
    ///  Steps <see cref="Pokey"/> at 1.79 MHz with four active 64 kHz audio/noise channels (reports per-cycle latency).
    /// </summary>
    /// <returns>The <c>RANDOM</c> reading.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public byte PokeyActiveAudioCycle()
    {
        Pokey pokey = _pokeyActive ?? throw new InvalidOperationException("Setup was not run.");
        for (int i = 0; i < CyclesPerOperation; i++)
        {
            pokey.Tick();
        }

        _ranPokeyActive = true;
        _lastPokeyOutput = pokey.Output;
        return pokey.Read(10);
    }

    /// <summary>
    ///  Runs a silent <see cref="Ym3812"/> (reports per-sample latency, 49,716 of which make a second).
    /// </summary>
    /// <returns>The last sample.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public float Ym3812IdleSample() => RunYm3812(_ym3812Idle);

    /// <summary>
    ///  Runs a <see cref="Ym3812"/> with nine sounding channels with feedback (reports per-sample latency).
    /// </summary>
    /// <returns>The last sample.</returns>
    [Benchmark(OperationsPerInvoke = CyclesPerOperation)]
    public float Ym3812ActiveSample() => RunYm3812(_ym3812Active);

    private static float RunYm3812(Ym3812? chip)
    {
        if (chip is null) { throw new InvalidOperationException("Setup was not run."); }
        for (int i = 0; i < CyclesPerOperation; i++) { chip.Sample(); }
        return chip.Output;
    }
}
