// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  The Mega ST's bit-block transfer processor, the BLiTTER: it moves a block of words from one place in memory to
///  another, shifted, masked, patterned and combined with what is there.
/// </summary>
/// <remarks>
///  <para>
///   Written from Atari's manual [1]. For each word of the destination it reads a source word into a 32-bit buffer, if
///   the halftone and logic operations use the source; takes 16 bits of the buffer as the skew says; reads the
///   destination, if an operation, an end mask or NFSR needs it; and writes the result. The bits that the end mask has
///   clear stay as they were.
///  </para>
///  <para>
///   The manual has the Y increments added at a line's last source fetch, and its text has the X count say which that
///   is. With NFSR, which leaves out the last fetch, its programming example needs the increment at the last fetch that
///   is made, and TOS 1.04 sets it for that, so that is what happens here. The Y count is 65,536 when written as 0, and
///   is 0 when a transfer is done, after which setting BUSY does nothing.
///  </para>
///  <para>
///   The sign of the source's X increment chooses the side of the buffer that words come in at, for one word too: TOS
///   1.04 makes it negative to shift a line of one word left without a second read.
///  </para>
///  <para>
///   The manual says that byte instructions can't be used on the word registers. Here such a write does nothing.
///  </para>
///  <para>
///   When the chip has the bus is the board's (<see cref="StBus"/>). A step (<see cref="Step"/>) is one bus cycle.
///  </para>
///  <para>
///   References: [1] <em>User Manual for the Atari ST Bit-Block Transfer Processor (BLiTTER)</em> (Atari, 17 June 1987,
///   and 25 January 1990).
///  </para>
/// </remarks>
public sealed class StBlitter
{
    private const int HalftoneWords = 16;
    private const int SourceXIncrementOffset = 0x20;
    private const int SourceYIncrementOffset = 0x22;
    private const int SourceAddressOffset = 0x24;
    private const int EndMaskOffset = 0x28;
    private const int DestinationXIncrementOffset = 0x2E;
    private const int DestinationYIncrementOffset = 0x30;
    private const int DestinationAddressOffset = 0x32;
    private const int XCountOffset = 0x36;
    private const int YCountOffset = 0x38;
    private const int OperationsOffset = 0x3A;
    private const int ControlOffset = 0x3C;

    private const int LargestCount = 0x1_0000;
    private const byte Busy = 0x80;
    private const byte Hog = 0x40;
    private const byte Smudge = 0x20;
    private const byte LineNumber = 0x0F;
    private const byte ExtraSourceRead = 0x80;
    private const byte NoFinalSourceRead = 0x40;
    private const byte Skew = 0x0F;
    private const ushort WholeWord = 0xFFFF;

    private readonly StBus _bus;
    private readonly ushort[] _halftone = new ushort[HalftoneWords];
    private readonly ushort[] _endMasks = new ushort[3];
    private short _sourceXIncrement;
    private short _sourceYIncrement;
    private uint _sourceAddress;
    private short _destinationXIncrement;
    private short _destinationYIncrement;
    private uint _destinationAddress;
    private int _xCount = LargestCount;
    private int _yCount;
    private int _wordsLeft = LargestCount;
    private byte _halftoneOperation;
    private byte _logicOperation;
    private byte _control;
    private byte _skew;

    // What is done of the current word: its line's extra read, its source, and its destination's read.
    private bool _primed;
    private bool _sourceDone;
    private bool _destinationRead;
    private uint _buffer;
    private ushort _destination;

    /// <summary>
    ///  Creates the chip, its registers 0 and its counts done.
    /// </summary>
    /// <param name="bus">The board, whose memory it moves.</param>
    internal StBlitter(StBus bus) => _bus = bus;

    /// <summary>
    ///  Gets whether a transfer is on: the BUSY bit, and the level of the chip's line to the 68901.
    /// </summary>
    public bool IsBusy => (_control & Busy) != 0;

    /// <summary>
    ///  Gets whether the chip keeps the bus until its transfer is done, rather than sharing it.
    /// </summary>
    public bool IsHog => (_control & Hog) != 0;

    /// <summary>
    ///  Stops a transfer, as the reset line does, and clears the rest of BUSY's byte. The manual doesn't say what a
    ///  reset clears; here the other registers stay, but a line in progress starts again.
    /// </summary>
    internal void Reset()
    {
        _control = 0;
        StartLine();
    }

    /// <summary>
    ///  Reads a register's word. Reading has no effects.
    /// </summary>
    /// <param name="offset">The register's even offset from <c>$FF8A00</c>.</param>
    /// <returns>The word, the bits no register has 0.</returns>
    internal ushort Read(int offset) => offset switch
    {
        < SourceXIncrementOffset => _halftone[offset >> 1],
        SourceXIncrementOffset => (ushort)_sourceXIncrement,
        SourceYIncrementOffset => (ushort)_sourceYIncrement,
        SourceAddressOffset => (ushort)(_sourceAddress >> 16),
        SourceAddressOffset + 2 => (ushort)_sourceAddress,
        < DestinationXIncrementOffset => _endMasks[(offset - EndMaskOffset) >> 1],
        DestinationXIncrementOffset => (ushort)_destinationXIncrement,
        DestinationYIncrementOffset => (ushort)_destinationYIncrement,
        DestinationAddressOffset => (ushort)(_destinationAddress >> 16),
        DestinationAddressOffset + 2 => (ushort)_destinationAddress,
        XCountOffset => (ushort)_wordsLeft,
        YCountOffset => (ushort)_yCount,
        OperationsOffset => (ushort)((_halftoneOperation << 8) | _logicOperation),
        ControlOffset => (ushort)((_control << 8) | _skew),
        _ => 0
    };

    /// <summary>
    ///  Writes a register's word, or a byte of one.
    /// </summary>
    /// <param name="offset">The register's even offset from <c>$FF8A00</c>.</param>
    /// <param name="value">The word.</param>
    /// <param name="upper">Whether the high byte is written.</param>
    /// <param name="lower">Whether the low byte is.</param>
    /// <returns>Whether this set the BUSY bit, which has the chip ask for the bus.</returns>
    internal bool Write(int offset, ushort value, bool upper, bool lower)
    {
        if (offset >= OperationsOffset) { return WriteBytes(offset, value, upper, lower); }
        if (!upper || !lower) { return false; }
        short increment = (short)(value & ~1);
        switch (offset)
        {
            case < SourceXIncrementOffset:
                _halftone[offset >> 1] = value;
                break;
            case SourceXIncrementOffset:
                _sourceXIncrement = increment;
                break;
            case SourceYIncrementOffset:
                _sourceYIncrement = increment;
                break;
            case SourceAddressOffset:
                _sourceAddress = WithHigh(_sourceAddress, value);
                break;
            case SourceAddressOffset + 2:
                _sourceAddress = WithLow(_sourceAddress, value);
                break;
            case < DestinationXIncrementOffset:
                _endMasks[(offset - EndMaskOffset) >> 1] = value;
                break;
            case DestinationXIncrementOffset:
                _destinationXIncrement = increment;
                break;
            case DestinationYIncrementOffset:
                _destinationYIncrement = increment;
                break;
            case DestinationAddressOffset:
                _destinationAddress = WithHigh(_destinationAddress, value);
                break;
            case DestinationAddressOffset + 2:
                _destinationAddress = WithLow(_destinationAddress, value);
                break;
            case XCountOffset:
                _xCount = value == 0 ? LargestCount : value;
                StartLine();
                break;
            case YCountOffset:
                _yCount = value == 0 ? LargestCount : value;
                break;
        }

        return false;
    }

    /// <summary>
    ///  Does the transfer's next bus cycle.
    /// </summary>
    internal void Step()
    {
        if (UsesSource)
        {
            // The extra read a line starts with.
            if (!_primed && (_skew & ExtraSourceRead) != 0)
            {
                _primed = true;
                Fetch(isLast: _wordsLeft == 1 && !FetchesLast);
                return;
            }

            if (!_sourceDone)
            {
                _sourceDone = true;
                if (_wordsLeft != 1 || FetchesLast)
                {
                    Fetch(isLast: _wordsLeft == (FetchesLast ? 1 : 2));
                    return;
                }

                // Without the last read the buffer's halves still move.
                Shift(0);
            }
        }

        ushort mask = _wordsLeft == _xCount ? _endMasks[0] : _endMasks[_wordsLeft == 1 ? 2 : 1];
        if (!_destinationRead && (mask != WholeWord || UsesDestination || (_wordsLeft == 1 && !FetchesLast)))
        {
            _destinationRead = true;
            _destination = _bus.BlitterRead(_destinationAddress);
            return;
        }

        ushort result = Combine(Patterned(), _destination);
        _bus.BlitterWrite(_destinationAddress, (ushort)((result & mask) | (_destination & ~mask)));
        EndWord();
    }

    // The halftone operation 2 or 3 passes the source on, as smudge does by choosing the pattern's word with it, and
    // the logic operations 0, 5, 10 and 15 are the same whatever it is.
    private bool UsesSource
    {
        get
        {
            bool passes = _halftoneOperation >= 2 || (_halftoneOperation == 1 && (_control & Smudge) != 0);
            return passes && ((_logicOperation ^ (_logicOperation >> 2)) & 3) != 0;
        }
    }

    // The logic operations 0, 3, 12 and 15 are the same whatever the destination is.
    private bool UsesDestination => ((_logicOperation ^ (_logicOperation >> 1)) & 5) != 0;

    private bool FetchesLast => (_skew & NoFinalSourceRead) == 0;

    private bool WriteBytes(int offset, ushort value, bool upper, bool lower)
    {
        byte high = (byte)(value >> 8);
        if (offset == OperationsOffset)
        {
            if (upper) { _halftoneOperation = (byte)(high & 3); }
            if (lower) { _logicOperation = (byte)(value & 0xF); }
            return false;
        }

        if (offset != ControlOffset) { return false; }
        if (lower) { _skew = (byte)(value & (ExtraSourceRead | NoFinalSourceRead | Skew)); }
        if (!upper) { return false; }
        _control = (byte)(high & (Busy | Hog | Smudge | LineNumber));
        if (_yCount == 0) { _control &= unchecked((byte)~Busy); }
        return IsBusy;
    }

    private void Fetch(bool isLast)
    {
        Shift(_bus.BlitterRead(_sourceAddress));
        _sourceAddress = Moved(_sourceAddress, isLast ? _sourceYIncrement : _sourceXIncrement);
    }

    // Moves a word into the buffer, from the right, or from the left when the source is read right to left.
    private void Shift(ushort word) =>
        _buffer = _sourceXIncrement < 0 ? (_buffer >> 16) | ((uint)word << 16) : (_buffer << 16) | word;

    // The word the halftone operation makes.
    private ushort Patterned()
    {
        ushort source = (ushort)(_buffer >> (_skew & Skew));
        int line = (_control & Smudge) != 0 ? source : _control;
        ushort halftone = _halftone[line & LineNumber];
        return _halftoneOperation switch
        {
            0 => WholeWord,
            1 => halftone,
            2 => source,
            _ => (ushort)(source & halftone)
        };
    }

    // The logic operation's four bits are its results for a source and a destination bit of 1 and 1, 1 and 0, 0 and 1,
    // and 0 and 0, from the lowest.
    private ushort Combine(ushort source, ushort destination)
    {
        int result = 0;
        if ((_logicOperation & 1) != 0) { result |= source & destination; }
        if ((_logicOperation & 2) != 0) { result |= source & ~destination; }
        if ((_logicOperation & 4) != 0) { result |= ~source & destination; }
        if ((_logicOperation & 8) != 0) { result |= ~source & ~destination; }
        return (ushort)result;
    }

    private void EndWord()
    {
        _sourceDone = _destinationRead = false;
        bool endsLine = _wordsLeft == 1;
        _destinationAddress = Moved(_destinationAddress, endsLine ? _destinationYIncrement : _destinationXIncrement);
        if (!endsLine)
        {
            _wordsLeft--;
            return;
        }

        StartLine();
        int line = _control + (_destinationYIncrement < 0 ? -1 : 1);
        _control = (byte)((_control & ~LineNumber) | (line & LineNumber));
        if (--_yCount == 0) { _control &= unchecked((byte)~Busy); }
    }

    private void StartLine()
    {
        _wordsLeft = _xCount;
        _primed = _sourceDone = _destinationRead = false;
    }

    private static uint WithHigh(uint address, ushort value) => ((uint)(value & 0xFF) << 16) | (address & 0xFFFF);

    private static uint WithLow(uint address, ushort value) => (address & 0xFF_0000) | (value & 0xFFFEu);

    private static uint Moved(uint address, short increment) => (uint)(address + increment) & 0xFF_FFFE;
}
