// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A Z80 DMA: moves bytes between two ports, A and B, each memory or I/O, incrementing, decrementing or fixed, when
///  its RDY input is active, as the TRS-80 Model II's disk controller's DRQ drives it.
/// </summary>
/// <remarks>
///  <para>
///   The program writes its registers through one port. WR0 (bit 7 clear, bits 0-1 not zero) sets the operation
///   (bits 0-1: 01 transfer, 10 search, 11 search and transfer), the direction (bit 2 set moves A to B) and, as its
///   bits 3-6 say, port A's address and the block length; WR1 and WR2 (bits 0-2 <c>100</c> and <c>000</c>) port A's
///   and B's kind (bit 3 I/O) and step (bits 4-5: 00 down, 01 up, 1x fixed); WR3 (bits 0-1 <c>00</c>, bit 7 set) stop
///   on match (bit 2), the mask and match bytes (bits 3 and 4, in that order), the interrupt enable (bit 5) and DMA
///   enable (bit 6); WR4 (bits 0-1 <c>01</c>) the mode (bits 5-6: byte, continuous, burst), port B's address and the
///   interrupt control; WR5 (bits 0-2 <c>010</c>) RDY's polarity (bit 3 active high) and auto restart (bit 5); WR6
///   (bits 0-1 <c>11</c>) commands.
///   A block moves one byte more than its length, as Zilog's chip does, and a length of 0 moves 65,537. At the end
///   of a block the byte counter reads the length and the destination address the last one written, as the
///   peripherals manual's Table 11 gives them for a transfer (UM008101-0601, Address and Byte Counting, page 76).
///  </para>
///  <para>
///   A search only reads each byte from the source and writes nothing: TRSDOS on the Model II checks a sector it has
///   written by reading it back through a search whose port A is its own code, which a write would overwrite.
///   Searching, each byte is compared with the match byte, ignoring the bits the mask byte sets. A match clears the
///   status byte's bit 4 until a reset or Reinitialize Status Byte and, with stop on match, ends the operation. When a
///   search only stops on byte M, the byte counter reads M; when a search and transfer does, M - 1, as the byte that
///   matched does not count (Table 12, which gives byte mode's counts, as this DMA's modes count alike). A match on the
///   block's last byte ends the block too, and the counter reads the length (Table 11). The interrupt control byte's
///   bit 0 interrupts on a match in the block when the operation stops, on the match or at the end of the block; a
///   vector that status affects takes its cause from the block, though the status byte keeps an earlier block's match
///   (UM008101-0601: the search class, page 59; the transfer and search of one byte, page 62; Write Register 3, Figure
///   43; Write Register 4's interrupt control byte, Figure 44; the status byte, Figure 47). Force ready stays forced
///   when the DMA stops, where Zilog's ends it.
///  </para>
///  <para>
///   It models what moves, not the bus: each tick, at most one in four clocks, reads a byte and writes it at once,
///   while the CPU keeps the bus. There is no BUSREQ or BUSACK, the mode is kept but does not decide when the DMA
///   would hold the bus, and the read and write cycles have no programmable timing.
///  </para>
/// </remarks>
public sealed class Z80Dma : IZ80DaisyDevice
{
    // WR0's operation bits: a transfer writes the destination and a search compares, each or both.
    private const int Transfer = 0x01;
    private const int Search = 0x02;

    private readonly Func<ushort, byte> _readMemory;
    private readonly Action<ushort, byte> _writeMemory;
    private readonly Func<ushort, byte> _readPort;
    private readonly Action<ushort, byte> _writePort;
    private readonly Queue<Action<byte>> _follow = new();
    private readonly Queue<byte> _readBack = new();

    private int _operation = Transfer;
    private bool _aToB;
    private ushort _portAStart;
    private ushort _portBStart;
    private ushort _length;
    private bool _portAIo;
    private bool _portBIo;
    private int _portAStep;
    private int _portBStep;
    private byte _wr3;
    private byte _mask;
    private byte _match;
    private int _mode;
    private byte _interruptControl;
    private byte _vector;
    private bool _readyHigh;
    private bool _autoRestart;
    private byte _readMask = 0x7F;
    private bool _forceReady;
    private bool _interruptsEnabled;

    private ushort _addressA;
    private ushort _addressB;
    private ushort _counter;
    private bool _lastByte;
    private bool _destinationStarted;
    private byte _status = 0x38;
    private bool _pending;
    private int _cause;
    private bool _matched;
    private bool _inService;
    private int _cooldown;

    /// <summary>
    ///  Creates the DMA.
    /// </summary>
    /// <param name="readMemory">Reads memory.</param>
    /// <param name="writeMemory">Writes memory.</param>
    /// <param name="readPort">Reads an I/O port.</param>
    /// <param name="writePort">Writes an I/O port.</param>
    public Z80Dma(
        Func<ushort, byte> readMemory,
        Action<ushort, byte> writeMemory,
        Func<ushort, byte> readPort,
        Action<ushort, byte> writePort)
    {
        _readMemory = readMemory;
        _writeMemory = writeMemory;
        _readPort = readPort;
        _writePort = writePort;
    }

    /// <summary>
    ///  Gets whether the DMA is enabled to transfer.
    /// </summary>
    public bool Enabled { get; private set; }

    /// <summary>
    ///  Gets or sets the RDY input's level.
    /// </summary>
    public bool Ready { get; set; }

    /// <summary>
    ///  Gets port A's current address.
    /// </summary>
    public ushort AddressA => _addressA;

    /// <summary>
    ///  Gets port B's current address.
    /// </summary>
    public ushort AddressB => _addressB;

    /// <summary>
    ///  Gets the byte counter, 16 bits: it counts each byte the block moves but the last, so at the block's end it
    ///  reads the length (Table 11), and a length of 0 is reached when it wraps. A byte that stops a search and
    ///  transfer on its match does not count either, where a search only counts it (Table 12) unless it is the block's
    ///  last, when the length holds.
    /// </summary>
    public int Counter => _counter;

    /// <summary>
    ///  Reads the next byte of the read sequence, or the status byte.
    /// </summary>
    /// <returns>The byte.</returns>
    public byte Read()
    {
        if (_readBack.Count == 0) { StartReadSequence(); }
        return _readBack.Count > 0 ? _readBack.Dequeue() : _status;
    }

    /// <summary>
    ///  Writes a register byte.
    /// </summary>
    /// <param name="value">The value.</param>
    public void Write(byte value)
    {
        if (_follow.TryDequeue(out Action<byte>? next))
        {
            next(value);
            return;
        }

        if ((value & 0x80) == 0)
        {
            if ((value & 0x03) != 0) { WriteZero(value); }
            else if ((value & 0x07) == 0x04) { WritePortKind(value, portA: true); }
            else if ((value & 0x07) == 0x00) { WritePortKind(value, portA: false); }

            return;
        }

        switch (value & 0x03)
        {
            case 0x00:
                _wr3 = value;
                if ((value & 0x08) != 0) { _follow.Enqueue(b => _mask = b); }
                if ((value & 0x10) != 0) { _follow.Enqueue(b => _match = b); }
                if ((value & 0x20) != 0) { _interruptsEnabled = true; }
                if ((value & 0x40) != 0) { Enabled = true; }
                break;
            case 0x01:
                _mode = (value >> 5) & 0x03;
                if ((value & 0x04) != 0) { _follow.Enqueue(b => _portBStart = Low(_portBStart, b)); }
                if ((value & 0x08) != 0) { _follow.Enqueue(b => _portBStart = High(_portBStart, b)); }
                if ((value & 0x10) != 0) { _follow.Enqueue(InterruptControl); }
                break;
            case 0x02 when (value & 0x07) == 0x02:
                _readyHigh = (value & 0x08) != 0;
                _autoRestart = (value & 0x20) != 0;
                break;
            case 0x03:
                Command(value);
                break;
        }
    }

    /// <summary>
    ///  Moves a byte when enabled and ready, at most one every four clocks.
    /// </summary>
    public void Tick()
    {
        if (_cooldown > 0) { _cooldown--; }
        if (!Enabled || _cooldown > 0 || !(_forceReady || Ready == _readyHigh)) { return; }
        _cooldown = 4;
        byte value;
        if (_aToB)
        {
            value = _portAIo ? _readPort(_addressA) : _readMemory(_addressA);
            _addressA = (ushort)(_addressA + _portAStep);
        }
        else
        {
            value = _portBIo ? _readPort(_addressB) : _readMemory(_addressB);
            _addressB = (ushort)(_addressB + _portBStep);
        }

        if ((_operation & Transfer) != 0) { WriteDestination(value); }

        // A search compares the byte, ignoring the bits the mask sets.
        bool matched = (_operation & Search) != 0 && (value | _mask) == (_match | _mask);
        if (matched)
        {
            _matched = true;
            _status &= unchecked((byte)~0x10);
        }

        bool stopOnMatch = matched && (_wr3 & 0x04) != 0;

        // The byte counter reaching the length ends the block after one more byte, which does not count; a length of 0
        // is reached when the counter wraps. A byte that stops a search and transfer on its match does not count, so
        // after M bytes the counter reads M - 1, where a search only's reads M (Table 12); on the block's last byte the
        // end of the block's count holds (Table 11).
        bool endOfBlock = _lastByte;
        if (!endOfBlock && (!stopOnMatch || (_operation & Transfer) == 0))
        {
            _counter++;
            _lastByte = _counter == _length;
        }

        if (endOfBlock || stopOnMatch) { Stop(endOfBlock); }
    }

    // The source's counter steps after each read; the destination's before each write but the first, so it ends at the
    // last address written.
    private void WriteDestination(byte value)
    {
        if (_destinationStarted)
        {
            if (_aToB)
            {
                _addressB = (ushort)(_addressB + _portBStep);
            }
            else
            {
                _addressA = (ushort)(_addressA + _portAStep);
            }
        }

        _destinationStarted = true;
        if (_aToB)
        {
            if (_portBIo)
            {
                _writePort(_addressB, value);
            }
            else
            {
                _writeMemory(_addressB, value);
            }
        }
        else if (_portAIo)
        {
            _writePort(_addressA, value);
        }
        else
        {
            _writeMemory(_addressA, value);
        }
    }

    // Ends the operation at the end of the block, at a match that stops it, or both. The status keeps whether a byte
    // matched (bit 4 clear) and an earlier end of block (bit 5 clear), shows this end of the block (bit 5 clear, unless
    // it restarts) and RDY (bit 1 clear while active, as this DMA has always given it; the manual's text says set).
    private void Stop(bool endOfBlock)
    {
        Enabled = false;
        bool ready = _forceReady || Ready == _readyHigh;

        // With auto restart the end of a block does not clear bit 5 (UM008101-0601, the Interrupts section on Auto
        // Restart).
        bool restart = endOfBlock && _autoRestart;
        int endBit = endOfBlock && !restart ? 0 : _status & 0x20;
        _status = (byte)(0x01 | (_pending ? 0 : 0x08) | (_status & 0x10) | endBit | (ready ? 0 : 0x02));

        // The cause, as a status-affected vector's bits 1-2 give it: 01 a match, 10 the end of a block, 11 both. A
        // match that does not stop the search interrupts when the block ends (Write Register 4: interrupt on match).
        int cause = (_matched && (_interruptControl & 0x01) != 0 ? 1 : 0)
            | (endOfBlock && (_interruptControl & 0x02) != 0 ? 2 : 0);

        if (cause != 0) { Interrupt(cause); }
        if (restart)
        {
            Load();
            Enabled = true;
        }
    }

    private void Interrupt(int cause)
    {
        if (_inService || !_interruptsEnabled) { return; }
        _pending = true;
        _cause = cause;
        _status &= unchecked((byte)~0x08);
    }

    private void WriteZero(byte value)
    {
        _operation = value & 0x03;
        _aToB = (value & 0x04) != 0;
        if ((value & 0x08) != 0) { _follow.Enqueue(b => _portAStart = Low(_portAStart, b)); }
        if ((value & 0x10) != 0) { _follow.Enqueue(b => _portAStart = High(_portAStart, b)); }
        if ((value & 0x20) != 0) { _follow.Enqueue(b => _length = Low(_length, b)); }
        if ((value & 0x40) != 0) { _follow.Enqueue(b => _length = High(_length, b)); }
    }

    private static ushort Low(ushort word, byte value) => (ushort)((word & 0xFF00) | value);

    private static ushort High(ushort word, byte value) => (ushort)((word & 0x00FF) | (value << 8));

    private void WritePortKind(byte value, bool portA)
    {
        int step = ((value >> 4) & 0x03) switch
        {
            0 => -1,
            1 => 1,
            _ => 0
        };

        if (portA)
        {
            _portAIo = (value & 0x08) != 0;
            _portAStep = step;
        }
        else
        {
            _portBIo = (value & 0x08) != 0;
            _portBStep = step;
        }

        // A timing byte follows, and on port B the timing byte's bit 5 adds a prescaler.
        if ((value & 0x40) != 0)
        {
            _follow.Enqueue(timing =>
            {
                if (!portA && (timing & 0x20) != 0) { _follow.Enqueue(_ => { }); }
            });
        }
    }

    private void InterruptControl(byte value)
    {
        _interruptControl = value;
        if ((value & 0x08) != 0) { _follow.Enqueue(_ => { }); }
        if ((value & 0x10) != 0) { _follow.Enqueue(b => _vector = b); }
    }

    private void Command(byte value)
    {
        switch (value)
        {
            case 0xC3:
                Enabled = false;
                _forceReady = false;
                _autoRestart = false;
                _pending = false;
                _inService = false;
                _interruptsEnabled = false;
                _follow.Clear();
                _readMask = 0x7F;
                _status = 0x38;
                _counter = 0;
                _lastByte = false;
                _matched = false;
                _destinationStarted = false;
                break;
            case 0xCF:
                // Load clears bit 0 and sets bit 5, keeping whether a byte matched (Read Register 0).
                Load();
                _status = (byte)((_status & ~0x01) | 0x20);
                break;
            case 0xD3:
                _counter = 0;
                _lastByte = false;
                _matched = false;
                _status |= 0x20;
                break;
            case 0xAF:
                _interruptsEnabled = false;
                break;
            case 0xAB:
                _interruptsEnabled = true;
                break;
            case 0xA3:
                _interruptsEnabled = false;
                _pending = false;
                _inService = false;
                break;
            case 0xB7:
                _interruptsEnabled = true;
                break;
            case 0xBF:
                _readBack.Clear();
                _readBack.Enqueue(_status);
                break;
            case 0x8B:
                // Reinitialize Status Byte sets bits 4 and 5 alone (Table 14), forgetting the match.
                _status |= 0x30;
                _matched = false;
                break;
            case 0xA7:
                StartReadSequence();
                break;
            case 0xB3:
                _forceReady = true;
                break;
            case 0x87:
                Enabled = true;
                break;
            case 0x83:
                Enabled = false;
                break;
            case 0xBB:
                _follow.Enqueue(b => _readMask = b);
                break;
        }
    }

    private void Load()
    {
        _addressA = _portAStart;
        _addressB = _portBStart;
        _counter = 0;
        _lastByte = false;
        _matched = false;
        _destinationStarted = false;
    }

    private void StartReadSequence()
    {
        _readBack.Clear();
        ReadOnlySpan<byte> values =
        [
            _status, (byte)_counter, (byte)(_counter >> 8), (byte)_addressA, (byte)(_addressA >> 8),
            (byte)_addressB, (byte)(_addressB >> 8)
        ];

        for (int index = 0; index < values.Length; index++)
        {
            if ((_readMask & (1 << index)) != 0) { _readBack.Enqueue(values[index]); }
        }
    }

    /// <inheritdoc/>
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public int PollInterrupt()
    {
        if (_inService) { return -2; }
        if (!_pending) { return -1; }
        return (_interruptControl & 0x20) != 0 ? (_vector & 0xF9) | (_cause << 1) : _vector;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With status affecting the vector (the interrupt control byte's bit 5), bits 1-2 give the cause: 00 RDY, 01
    ///   a match, 10 the end of a block, 11 both. This DMA does not interrupt on RDY, so they never read 00.
    ///  </para>
    /// </remarks>
    public byte? PendingVector => PollInterrupt() is >= 0 and int vector ? (byte)vector : null;

    /// <inheritdoc/>
    public bool InService => _inService;

    /// <inheritdoc/>
    void IZ80DaisyDevice.Acknowledge()
    {
        _pending = false;
        _inService = true;
    }

    /// <inheritdoc/>
    void IZ80DaisyDevice.ReturnFromInterrupt() => _inService = false;
}
