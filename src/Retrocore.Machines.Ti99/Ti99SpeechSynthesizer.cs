// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Solid State Speech Synthesizer on the console's I/O port: a TMS 5220 and its two TMS 6100 speech ROMs, with
///  the Peripheral Expansion System, when there is one, plugged in behind it.
/// </summary>
/// <remarks>
///  <para>
///   The module answers SBE, the console's speech select: reads in <c>&gt;9000</c>-<c>&gt;93FF</c> read the
///   synthesizer and writes in <c>&gt;9000</c>-<c>&gt;97FF</c> write it, as the console decodes them; programs use
///   <c>&gt;9000</c> and <c>&gt;9400</c> (<i>Editor/Assembler</i> §22.1.2). It holds the port's READY as the
///   TMS 5220 holds its own (TMS5220 data manual §3.2, Appendix C). It passes every other cycle, and the interrupt
///   line, through to what is plugged in behind it, as the expansion box's cable plugs into the module's back. Its
///   audio goes to the console's audio input on the port (TI-99/4A Console and Peripheral Expansion System Technical
///   Data, A.2).
///  </para>
///  <para>
///   The two speech ROMs answer as banks 0 and 1, so the vocabulary is the 32 KB from speech address 0 on, the
///   model's reading of how the ROMs' chip selects are set; the <i>Editor/Assembler</i> manual reads the
///   vocabulary from address 0, whose byte, <c>&gt;55</c> in the ROM, Read Byte gives as <c>&gt;AA</c>
///   (§22.1.6).
///   The module has its own clock; the model counts
///   the synthesizer's ticks (160 kHz, 20 to each 8 kHz sample) in the processor's 3 MHz clocks. Its audio is the
///   DAC's swing from its resting level, at half of full scale, the model's own level beside the sound chip's (a
///   full-volume tone is a quarter).
///  </para>
/// </remarks>
public sealed class Ti99SpeechSynthesizer : ITi99IoPort
{
    /// <summary>
    ///  The bytes of one speech ROM.
    /// </summary>
    public const int RomSize = Tms6100.Size;

    private const long ProcessorHz = 3_000_000;
    private const float AudioLevel = 0.5f;

    private long _remainder;

    // The READY ticks of an instruction's earlier accesses, and those of them the next Advance has yet to pass over.
    private long _waitTicks;
    private long _ranAhead;

    /// <summary>
    ///  Creates the module.
    /// </summary>
    /// <param name="vocabulary">The speech ROMs' contents, up to 32 KB: the first 16 KB the first ROM's.</param>
    /// <exception cref="ArgumentException">The contents are over 32 KB.</exception>
    public Ti99SpeechSynthesizer(ReadOnlySpan<byte> vocabulary)
    {
        if (vocabulary.Length > 2 * RomSize)
        {
            throw new ArgumentException(
                $"The speech ROMs hold {2 * RomSize} bytes, not {vocabulary.Length}.",
                nameof(vocabulary));
        }

        int split = Math.Min(vocabulary.Length, RomSize);
        Synthesizer = new([new Tms6100(vocabulary[..split], bank: 0), new Tms6100(vocabulary[split..], bank: 1)]);
    }

    /// <summary>
    ///  Gets the TMS 5220.
    /// </summary>
    public Tms5220 Synthesizer { get; }

    /// <summary>
    ///  Gets or sets what is plugged in behind the module, or null for nothing.
    /// </summary>
    public ITi99IoPort? Through { get; set; }

    /// <inheritdoc/>
    public float Audio =>
        ((Synthesizer.Output - Tms5220.RestingOutput) / 128f * AudioLevel) + (Through?.Audio ?? 0);

    /// <inheritdoc/>
    public bool Interrupt => Through?.Interrupt ?? false;

    /// <inheritdoc/>
    public byte? ReadMemory(ushort address) => Through?.ReadMemory(address);

    /// <inheritdoc/>
    public byte? PeekMemory(ushort address) => Through?.PeekMemory(address);

    /// <inheritdoc/>
    public void WriteMemory(ushort address, byte value) => Through?.WriteMemory(address, value);

    /// <inheritdoc/>
    public byte? ReadSpeech()
    {
        CatchUp();
        return Synthesizer.Read();
    }

    /// <inheritdoc/>
    public void WriteSpeech(byte value)
    {
        CatchUp();
        Synthesizer.Write(value);
    }

    /// <inheritdoc/>
    public bool? ReadCru(ushort bitAddress) => Through?.ReadCru(bitAddress);

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value) => Through?.WriteCru(bitAddress, value);

    /// <inheritdoc/>
    public void Advance(long clocks)
    {
        _remainder += clocks * Tms5220.TicksPerSecond;
        long ticks = _remainder / ProcessorHz;
        _remainder -= ticks * ProcessorHz;
        long skip = Math.Min(ticks, _ranAhead);
        _ranAhead -= skip;
        Synthesizer.Clock((int)(ticks - skip));
        Through?.Advance(clocks);
    }

    /// <inheritdoc/>
    public long TakeReadyClocks()
    {
        // A tick is 18.75 processor clocks; the wait rounds up to whole clocks.
        long ticks = _waitTicks + Synthesizer.TakeWaitTicks();
        long clocks = (ticks * ProcessorHz + Tms5220.TicksPerSecond - 1) / Tms5220.TicksPerSecond;
        _waitTicks = 0;
        return clocks + (Through?.TakeReadyClocks() ?? 0);
    }

    /// <summary>
    ///  Runs the synthesizer through the READY that an earlier access of the same instruction held, so this one waits
    ///  only for what is left. The next <see cref="Advance"/> passes over those ticks, so the samples made in them are
    ///  not heard; the last access's wait is left to <see cref="Advance"/>, which plays through it.
    /// </summary>
    private void CatchUp()
    {
        int ticks = Synthesizer.TakeWaitTicks();
        Synthesizer.Clock(ticks);
        _waitTicks += ticks;
        _ranAhead += ticks;
    }
}
