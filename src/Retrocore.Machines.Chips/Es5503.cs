// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  The Ensoniq 5503 Digital Oscillator Chip: up to 32 oscillators, served in turn, that each step through a table of
///  eight-bit samples in the chip's own memory.
/// </summary>
/// <remarks>
///  <para>
///   Each eighth clock serves one oscillator, and two more services end a scan of those enabled. A service adds the
///   oscillator's frequency to its 24-bit accumulator and plays the byte the accumulator and the table's page address
///   [1, "The Frequency High and Frequency Low registers", Figure 5-7]. The first service of an oscillator that starts
///   adds nothing, so that it "begins at the beginning of the wavetable" [1]. A sample is played as its difference
///   from <c>$80</c>, times the volume, and held until the oscillator's next service: the chip gives each its share of
///   the scan, which the filter after it evens out.
///  </para>
///  <para>
///   At its table's end, or at a sample of 0, an oscillator interrupts if its control register says so [2, "Control
///   register"]. A free-running one goes on past the end from the table's start, a one-shot one halts, and one in swap
///   mode halts and starts the other of its pair. A 0 halts an oscillator in any mode [1]. The even one of a pair in
///   sync mode goes on, and starts the odd one again with itself. When the odd one of a pair hands over to the even
///   one, that has to wait for the next scan, which is the gap [3] describes.
///  </para>
///  <para>
///   Three behaviors are taken from MAME 0.289's <c>es5503.cpp</c> (BSD-3-Clause, R. Belmont, whose license
///   THIRD-PARTY-NOTICES carries), read after this was written from the documents. The highest oscillator enabled
///   sounds through the scan's two more services too. An even oscillator in one-shot mode plays again, rather than
///   halt, while its mate is in swap mode; that a sample of 0 has it start its table again is this model's reading.
///   And an oscillator that a program halts, with one-shot or swap mode in the value written, interrupts if it could
///   before and still can, and starts its mate if it was in swap mode; [2] gives only the mate's start.
///  </para>
///  <para>
///   The interrupt register shows one interrupt at a time. Here it takes one from the first oscillator served that has
///   one waiting, and reading it clears it. The documents do not say how a second is kept. For each interrupt Apple's
///   ROM reads the register twice, as the machine's reads come one late, and would lose an interrupt that came
///   between, so this model lets none come for the time of <see cref="HoldOffServices"/>.
///  </para>
///  <para>
///   Not modeled: the pins of the channel in the control register's high four bits, the amplitude modulation that [2]
///   names with sync mode without describing it, and an input to the converter, which reads as silence.
///  </para>
///  <para>
///   References, as no data sheet was found: [1] <em>Apple IIGS Hardware Reference</em>, second edition (Apple, 1989),
///   chapter 5; [2] <em>Apple IIGS Toolbox Reference</em>, volume 3 (Apple, beta draft, 1989), chapter 47; [3]
///   <em>Apple IIGS Technical Note</em> #11, "Ensoniq DOC Swap-Mode Anomaly" (Apple, 1988).
///  </para>
/// </remarks>
public sealed class Es5503
{
    /// <summary>
    ///  The clocks in which one oscillator is served.
    /// </summary>
    public const int ServiceClocks = 8;

    /// <summary>
    ///  The size of the memory the samples are in.
    /// </summary>
    public const int MemorySize = 0x1_0000;

    /// <summary>
    ///  The services after a read that clears an interrupt in which no new interrupt shows: more than fit in the
    ///  longest instruction Apple's ROM reads it again with, five cycles at 1 MHz.
    /// </summary>
    public const int HoldOffServices = 6;

    private const int Oscillators = 32;
    private const int IdleServices = 2;
    private const byte InterruptRegister = 0xE0;
    private const byte EnableRegister = 0xE1;
    private const byte ConverterRegister = 0xE2;
    private const byte Halted = 0x01;
    private const byte ModeMask = 0x06;
    private const byte SyncMode = 0x04;
    private const byte OneShotMode = 0x02;
    private const byte InterruptEnable = 0x08;
    private const byte Silence = 0x80;
    private readonly byte[] _memory = new byte[MemorySize];
    private readonly ushort[] _frequencies = new ushort[Oscillators];
    private readonly byte[] _volumes = new byte[Oscillators];
    private readonly byte[] _samples = new byte[Oscillators];
    private readonly byte[] _pages = new byte[Oscillators];
    private readonly byte[] _controls = new byte[Oscillators];
    private readonly byte[] _sizes = new byte[Oscillators];
    private readonly uint[] _accumulators = new uint[Oscillators];
    private readonly bool[] _starting = new bool[Oscillators];
    private readonly bool[] _waiting = new bool[Oscillators];
    private readonly int[] _levels = new int[Oscillators];
    private byte _enable;
    private byte _interrupt;
    private int _service;
    private int _holdOff;
    private int _sum;

    /// <summary>
    ///  Creates the chip as a reset leaves it.
    /// </summary>
    public Es5503() => Reset();

    /// <summary>
    ///  Gets the memory the samples are in.
    /// </summary>
    public Span<byte> Memory => _memory;

    /// <summary>
    ///  Gets how many oscillators are served, 1 to 32: one more than bits 1 to 5 of register <c>$E1</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   [1] has the register hold twice the number, up to 64, and [2] a number up to 31. Apple's ROM writes
    ///   <c>$3E</c>, twice 31, for all 32.
    ///  </para>
    /// </remarks>
    public int EnabledOscillators => ((_enable >> 1) & 0x1F) + 1;

    /// <summary>
    ///  Gets whether the chip requests an interrupt.
    /// </summary>
    public bool InterruptRequest => (_interrupt & 0x80) == 0;

    /// <summary>
    ///  Gets the sound's level: -1 is every service of a scan at full volume and the lowest sample.
    /// </summary>
    public float Level
    {
        get
        {
            int services = EnabledOscillators + IdleServices;
            int highest = _levels[EnabledOscillators - 1];
            return (_sum + (highest * IdleServices)) / (float)(0x80 * 0xFF * services);
        }
    }

    /// <summary>
    ///  Halts the oscillators, clears the interrupts and enables one oscillator, keeping the memory.
    /// </summary>
    public void Reset()
    {
        for (int i = 0; i < Oscillators; i++)
        {
            _controls[i] |= Halted;
            _waiting[i] = false;
            _levels[i] = 0;
        }

        _enable = 0;
        _interrupt = 0xFF;
        _service = 0;
        _holdOff = 0;
        _sum = 0;
    }

    /// <summary>
    ///  Reads a register, changing nothing.
    /// </summary>
    /// <param name="register">The register's number.</param>
    /// <returns>The value.</returns>
    public byte Peek(byte register)
    {
        int oscillator = register & 0x1F;
        return (register >> 5) switch
        {
            0 => (byte)_frequencies[oscillator],
            1 => (byte)(_frequencies[oscillator] >> 8),
            2 => _volumes[oscillator],
            3 => _samples[oscillator],
            4 => _pages[oscillator],
            5 => _controls[oscillator],
            6 => _sizes[oscillator],
            _ => register switch
            {
                InterruptRegister => _interrupt,
                EnableRegister => _enable,
                ConverterRegister => Silence,
                _ => 0xFF
            }
        };
    }

    /// <summary>
    ///  Reads a register. Reading <c>$E0</c> clears the interrupt it shows.
    /// </summary>
    /// <param name="register">The register's number.</param>
    /// <returns>The value.</returns>
    public byte Read(byte register)
    {
        byte value = Peek(register);
        if (register == InterruptRegister && InterruptRequest)
        {
            _interrupt |= 0x80;
            _holdOff = HoldOffServices;
        }

        return value;
    }

    /// <summary>
    ///  Writes a register. Clearing an oscillator's halt bit starts it at its table's beginning, and setting it halts
    ///  it.
    /// </summary>
    /// <param name="register">The register's number.</param>
    /// <param name="value">The value.</param>
    public void Write(byte register, byte value)
    {
        int oscillator = register & 0x1F;
        switch (register >> 5)
        {
            case 0:
                _frequencies[oscillator] = (ushort)((_frequencies[oscillator] & 0xFF00) | value);
                break;
            case 1:
                _frequencies[oscillator] = (ushort)((value << 8) | (_frequencies[oscillator] & 0xFF));
                break;
            case 2:
                _volumes[oscillator] = value;
                break;
            case 4:
                _pages[oscillator] = value;
                break;
            case 5:
                WriteControl(oscillator, value);
                break;
            case 6:
                // Bit 7 is not kept: the ROM's self-test leaves it out [$FF7E7F in ROM 01].
                _sizes[oscillator] = (byte)(value & 0x7F);
                break;
            case 7 when register == EnableRegister:
                _enable = value;
                for (int i = EnabledOscillators; i < Oscillators; i++) { SetLevel(i, level: 0); }
                break;
        }
    }

    /// <summary>
    ///  Runs the eight clocks of one service.
    /// </summary>
    public void Service()
    {
        int oscillator = _service;
        int enabled = EnabledOscillators;
        if (oscillator < enabled) { Serve(oscillator); }
        if (_holdOff > 0) { _holdOff--; }
        _service = oscillator + 1 >= enabled + IdleServices ? 0 : oscillator + 1;
    }

    private void WriteControl(int oscillator, byte value)
    {
        byte old = _controls[oscillator];
        bool wasHalted = (old & Halted) != 0;
        _controls[oscillator] = value;
        if ((value & Halted) == 0)
        {
            if (wasHalted) { Start(oscillator); }
            return;
        }

        SetLevel(oscillator, level: 0);
        if (wasHalted || (value & OneShotMode) == 0) { return; }
        if ((old & InterruptEnable) != 0) { Interrupt(oscillator); }
        if ((old & ModeMask) == ModeMask) { StartMate(oscillator); }
    }

    private void Serve(int oscillator)
    {
        if ((_controls[oscillator] & Halted) == 0) { Step(oscillator); }
        if (_waiting[oscillator] && !InterruptRequest && _holdOff == 0)
        {
            _waiting[oscillator] = false;

            // Bits 6 and 0 are reserved [1, Table 5-3] and taken to be ones.
            _interrupt = (byte)(0x41 | (oscillator << 1));
        }
    }

    private void Step(int oscillator)
    {
        // The table's address is the accumulator's bits from 9 + resolution - size, eight and size of them, so its end
        // is a carry out of bit 16 + resolution.
        int resolution = _sizes[oscillator] & 7;
        int size = (_sizes[oscillator] >> 3) & 7;
        uint accumulator = _accumulators[oscillator];
        if (_starting[oscillator]) { _starting[oscillator] = false; }
        else
        {
            accumulator += _frequencies[oscillator];
            uint length = 1u << (17 + resolution);
            if (accumulator >= length)
            {
                accumulator &= length - 1;
                if (!EndTable(oscillator)) { return; }
            }
        }

        _accumulators[oscillator] = accumulator;
        int offset = (int)(accumulator >> (9 + resolution - size));
        int page = _pages[oscillator] & (0xFF << size);
        byte sample = _memory[((page << 8) | offset) & 0xFFFF];
        _samples[oscillator] = sample;
        if (sample == 0)
        {
            if (Repeats(oscillator))
            {
                Interrupt(oscillator);
                Start(oscillator);
                SetLevel(oscillator, level: 0);
            }
            else { Halt(oscillator); }

            return;
        }

        SetLevel(oscillator, (sample - Silence) * _volumes[oscillator]);
    }

    // The end of a table; returns whether the oscillator goes on.
    private bool EndTable(int oscillator)
    {
        // Swap mode has the one-shot mode's bit too.
        if ((_controls[oscillator] & OneShotMode) != 0 && !Repeats(oscillator))
        {
            Halt(oscillator);
            return false;
        }

        Interrupt(oscillator);
        if ((_controls[oscillator] & ModeMask) == SyncMode && (oscillator & 1) == 0) { Start(oscillator + 1); }
        return true;
    }

    // Whether a one-shot oscillator plays again, as the even one of a pair whose other is in swap mode.
    private bool Repeats(int oscillator) =>
        (oscillator & 1) == 0
            && (_controls[oscillator] & ModeMask) == OneShotMode
            && (_controls[oscillator + 1] & ModeMask) == ModeMask;

    // One-shot mode, or swap mode, which starts the pair's other oscillator, at the table's end, or any mode at a
    // sample of 0.
    private void Halt(int oscillator)
    {
        _controls[oscillator] |= Halted;
        SetLevel(oscillator, level: 0);
        Interrupt(oscillator);
        if ((_controls[oscillator] & ModeMask) == ModeMask) { StartMate(oscillator); }
    }

    private void StartMate(int oscillator)
    {
        int mate = oscillator ^ 1;
        _controls[mate] &= unchecked((byte)~Halted);
        Start(mate);
    }

    private void Start(int oscillator)
    {
        _accumulators[oscillator] = 0;
        _starting[oscillator] = true;
    }

    private void Interrupt(int oscillator)
    {
        if ((_controls[oscillator] & InterruptEnable) != 0) { _waiting[oscillator] = true; }
    }

    private void SetLevel(int oscillator, int level)
    {
        _sum += level - _levels[oscillator];
        _levels[oscillator] = level;
    }
}
