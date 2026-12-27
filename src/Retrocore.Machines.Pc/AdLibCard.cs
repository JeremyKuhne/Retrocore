// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The Ad Lib Music Synthesizer Card: a <see cref="Ym3812"/> at ports <c>388h</c> and <c>389h</c>, its converter and
///  the filter after that.
/// </summary>
/// <remarks>
///  <para>
///   The wiring is that of the 1990 card, from Eric Schlaepfer's schematic of a reproduction of it (CC BY 4.0), which
///   THIRD-PARTY-NOTICES lists, and the ports' use is from Ad Lib's <i>Programmer's Manual</i> (1987). The chip runs
///   at a quarter of the bus's 14.31818 MHz, so a sample takes 288 of those dots on every machine. The card holds no
///   cycle, and its interrupt goes nowhere without a jumper.
///  </para>
///  <para>
///   Nothing here needs a clock. The machine's sound calls <see cref="Sample"/> each <see cref="DotsPerSample"/> as it
///   sends its own level, and <see cref="CatchUp"/> has it do so before a port is used.
///  </para>
///  <para>
///   The real card has a jack of its own and a volume knob. Here it joins the machine's sound, with one slot at its
///   loudest swinging as far as the PC's speaker.
///  </para>
/// </remarks>
public sealed class AdLibCard : IPcCard
{
    /// <summary>
    ///  The first of the card's two ports.
    /// </summary>
    public const int FirstPort = 0x388;

    /// <summary>
    ///  The dots of the bus's 14.31818 MHz that a sample takes.
    /// </summary>
    internal const int DotsPerSample = 4 * Ym3812.ClocksPerSample;

    // The samples after which the filter has nothing left of a sound.
    private const int FilterLength = 32;

    // Levels are multiples of this, so that the sums of a sound sent in runs of any length are the same.
    private const double Precision = 1 / 8388608.0;

    private double _first1;
    private double _first2;
    private double _second1;
    private double _second2;
    private int _silentSamples;

    /// <summary>
    ///  Gets the chip.
    /// </summary>
    public Ym3812 Chip { get; } = new();

    /// <summary>
    ///  Gets the filter's level for the last sample, about -1 to 1.
    /// </summary>
    public float Level { get; private set; }

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <summary>
    ///  Sets what makes the samples that are due.
    /// </summary>
    internal Action? CatchUp { private get; set; }

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3FE) == FirstPort;

    /// <summary>
    ///  Reads a port: the chip's status at <c>388h</c>. No manual says what <c>389h</c> gives; here it is <c>FFh</c>.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <returns>The byte.</returns>
    public byte ReadPort(int port)
    {
        if ((port & 1) != 0) { return 0xFF; }
        CatchUp?.Invoke();
        return Chip.Status;
    }

    /// <summary>
    ///  Writes a port: a register's address at <c>388h</c>, and its value at <c>389h</c>.
    /// </summary>
    /// <param name="port">The port.</param>
    /// <param name="value">The byte.</param>
    public void WritePort(int port, byte value)
    {
        CatchUp?.Invoke();
        Chip.Write(port & 1, value);
    }

    /// <inheritdoc/>
    public void Clock()
    {
    }

    /// <inheritdoc/>
    public void Reset()
    {
        CatchUp?.Invoke();
        Chip.Reset();
    }

    /// <summary>
    ///  Makes the next sample.
    /// </summary>
    internal void Sample()
    {
        Chip.Sample();
        float input = Chip.Output;
        if (input != 0)
        {
            _silentSamples = 0;
        }
        else if (_silentSamples == FilterLength)
        {
            return;
        }
        else if (++_silentSamples == FilterLength)
        {
            _first1 = _first2 = _second1 = _second2 = 0;
            Level = 0;
            return;
        }

        // Two active stages of 2.2K and 4,700 pF with gains of 2.2 and 1.15, which are close to a Butterworth filter
        // that cuts from 15.4 kHz. The coefficients are fitted to their loss, 9.8 dB at 20 kHz, within 0.03 dB up to
        // there, and the gain at low frequencies is 1.
        double middle = (0.833261 * input) + _first1;
        _first1 = (0.519209 * input) - (0.310323 * middle) + _first2;
        _first2 = (0.187119 * input) - (0.229265 * middle);
        double output = (0.744847 * middle) + _second1;
        _second1 = (0.921588 * middle) - (0.793923 * output) + _second2;
        _second2 = (0.285067 * middle) - (0.157578 * output);
        Level = (float)(Math.Round(output / Precision) * Precision);
    }
}
