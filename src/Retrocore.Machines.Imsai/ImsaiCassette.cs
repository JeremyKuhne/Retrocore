// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.S100;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The MIO board's cassette recorder interface (CRI), and the recorder on it.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the <i>IMSAI MIO User Manual</i> (1977): its theory of operation (pages 1-14 to 1-17), its user
///   guide (2-9 to 2-33), and the read and write programs of its appendices B and C. The interface writes and reads
///   a clocked stream of bits, a byte's highest first, at the rate its jumpers give: 1500 bits a second is Tarbell's
///   standard. The tape holds the bytes, so its bits are always whole, and the bits that the interface shifts out
///   between one byte and a late next one are not kept.
///  </para>
///  <para>
///   While the read or the write circuit is on, the ready signal comes after 8 bits, or by bits after each one,
///   and the last 8 bits read are in the data port. Using the data port ends the signal and starts the count again, so a
///   program finds the sync byte by bits and then reads bytes from there.
///  </para>
///  <para>
///   The board has no motor control. The recorder's operator is taken to press PLAY as a program turns the read circuit
///   on, and to stop the tape once a tenth of a second passes with a byte not read, so a program that reads one file
///   leaves the tape before the next. Writing the control port or reading the data starts it again.
///  </para>
/// </remarks>
public sealed class ImsaiCassette : S100Cassette
{
    private const byte WriteEnable = 0x10;
    private const byte ReadEnable = 0x20;
    private const byte ReadyByBit = 0x40;

    // The bit rate divides a clock that is a sixteenth of the CPU's, as the presets of the manual's table 11 have it.
    private const int BitClock = ImsaiTiming.ClockHertz / 16;

    private const int PausesAfter = ImsaiTiming.ClockHertz / 10;

    private readonly int _cyclesPerBit;
    private byte _control;
    private byte _shift;
    private byte _next;
    private int _nextBits;
    private int _bits;
    private int _cycles;
    private int _untaken;

    /// <summary>
    ///  Creates the interface with an empty recorder.
    /// </summary>
    /// <param name="bitRate">The bits a second its jumpers give.</param>
    /// <param name="basePort">The board's first port.</param>
    internal ImsaiCassette(int bitRate, byte basePort)
        : base($"the MIO, ports ${basePort:X2} and ${basePort + 3:X2}") => _cyclesPerBit = (BitClock + (bitRate / 2)) / bitRate * 16;

    /// <summary>
    ///  Gets whether a byte, or a bit, is ready to read or can be written.
    /// </summary>
    public bool Ready { get; private set; }

    /// <summary>
    ///  Gets whether a program is reading or recording the tape.
    /// </summary>
    public bool Moving => _untaken < PausesAfter && (Writes ? Records : Reads && HasMore);

    /// <summary>
    ///  Gets the data port's value: the last 8 bits read.
    /// </summary>
    public byte Data => _shift;

    /// <inheritdoc/>
    protected override bool Turns => Moving;

    /// <summary>
    ///  Takes the control port's value, whose bits 4 to 6 are the interface's.
    /// </summary>
    /// <param name="value">The value.</param>
    internal void Control(byte value)
    {
        int before = _control;
        _control = value;
        _untaken = 0;
        if (((before ^ value) & (WriteEnable | ReadEnable)) != 0) { Restart(); }
    }

    /// <summary>
    ///  Reads the data port.
    /// </summary>
    /// <returns>The last 8 bits read.</returns>
    internal byte Read()
    {
        Taken();
        return _shift;
    }

    /// <summary>
    ///  Writes the data port, which records a byte while the write circuit is on.
    /// </summary>
    /// <param name="value">The byte.</param>
    internal void Write(byte value)
    {
        if (!Writes) { return; }
        Append(value);
        Taken();
        _cycles = 0;
    }

    /// <summary>
    ///  Advances one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        if (!Writes && !Reads) { return; }
        if (Ready && _untaken < PausesAfter) { _untaken++; }
        if (Reads && !Moving) { return; }
        if (++_cycles < _cyclesPerBit) { return; }
        _cycles = 0;
        if (Reads) { ShiftIn(); }
        if (++_bits < 8 && (_control & ReadyByBit) == 0) { return; }
        _bits = 0;
        Ready = true;
    }

    /// <summary>
    ///  Resets the board's control register.
    /// </summary>
    internal void Reset()
    {
        _control = 0;
        Restart();
    }

    /// <inheritdoc/>
    protected override void Loaded()
    {
        _nextBits = 0;
        Restart();
    }

    private bool Writes => (_control & WriteEnable) != 0;

    // The manual has a program turn one circuit on at a time; with both on, this records.
    private bool Reads => !Writes && (_control & ReadEnable) != 0;

    private bool HasMore => _nextBits > 0 || HasNext;

    private void ShiftIn()
    {
        if (_nextBits == 0)
        {
            _next = Next();
            _nextBits = 8;
        }

        _nextBits--;
        _shift = (byte)((_shift << 1) | ((_next >> _nextBits) & 1));
    }

    private void Taken()
    {
        Ready = false;
        _bits = 0;
        _untaken = 0;
    }

    private void Restart()
    {
        Taken();
        _cycles = 0;
    }
}
