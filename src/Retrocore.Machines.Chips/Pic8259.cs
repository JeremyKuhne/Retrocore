// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intel 8259A programmable interrupt controller: eight request lines, a mask, a priority among them, and the vector
///  that it gives the processor for the one it takes.
/// </summary>
/// <remarks>
///  <para>
///   Registers, by A0. A write to register 0 with bit 4 set is the first initialization word, and those that follow it
///   go to register 1. After those, register 1 is the mask, and register 0 takes the commands: with bit 3 clear the end
///   of an interrupt and the rotation of the priorities, and with bit 3 set the special mask mode, the poll and which
///   register a read of register 0 gives, the requests or the interrupts in service.
///  </para>
///  <para>
///   A request lasts only as long as its line is high, also when the lines are edge triggered: one that has dropped by
///   the time the processor acknowledges it gives the vector of line 7, with no bit in service. That is how the data
///   sheet's drawing of a priority cell has it.
///  </para>
///  <para>
///   From Intel's <i>8259A Programmable Interrupt Controller</i> data sheet (December 1988, order 231468-003). What it
///   leaves open is read this way: the chip asks for nothing until it has all its initialization words; the first of
///   those clears the interrupts in service, and leaves the rotation at each automatic end of interrupt as it was; in
///   the special mask mode only the interrupts in service whose lines are masked stop holding lower ones back; a poll
///   that finds no request reads <c>$07</c>, and a command to register 0 with bit 3 set and no poll in it calls off
///   one that has not been read; and the slave programmed as number 0 does not answer when the master takes a line
///   that has no slave, although the cascade lines then hold 0.
///  </para>
/// </remarks>
public sealed class Pic8259
{
    /// <summary>
    ///  The request lines.
    /// </summary>
    public const int LineCount = 8;

    private readonly bool _masterPin;
    private readonly List<Pic8259> _slaves = [];

    private Pic8259? _master;
    private int _masterLine;

    private int _lines;
    private int _armed = 0xFF;
    private int _inService;
    private int _mask;
    private int _lowest = 7;

    private int _wordsExpected;
    private int _nextWord;
    private bool _ready;

    private bool _isLevelTriggered;
    private bool _isIntervalFour;
    private bool _isSingle = true;
    private int _vectorLow;
    private int _vector;
    private int _cascade;
    private int _modes;

    private bool _isSpecialMask;
    private bool _rotatesAutomatically;
    private bool _readsInService;
    private bool _isPolling;
    private int _polled;

    private int _pulse;
    private int _taken;
    private bool _isCascaded;
    private Pic8259? _selected;

    /// <summary>
    ///  Creates the controller, not yet initialized.
    /// </summary>
    /// <param name="isMaster">
    ///  The level of the SP pin, which makes the controller a master or a slave unless its program puts it in the
    ///  buffered mode and says which it is.
    /// </param>
    public Pic8259(bool isMaster = true) => _masterPin = isMaster;

    /// <summary>
    ///  Gets the level of the INT output.
    /// </summary>
    public bool Interrupt { get; private set; }

    /// <summary>
    ///  Gets the interrupt request register, a bit for each line.
    /// </summary>
    public byte Requests => (byte)(_isLevelTriggered ? _lines : _lines & _armed);

    /// <summary>
    ///  Gets the in-service register, a bit for each line.
    /// </summary>
    public byte InService => (byte)_inService;

    /// <summary>
    ///  Gets the interrupt mask register, a bit for each line.
    /// </summary>
    public byte Mask => (byte)_mask;

    private bool IsBuffered => (_modes & 0x08) != 0;

    private bool IsMaster => IsBuffered ? (_modes & 0x04) != 0 : _masterPin;

    private bool IsAutomaticEnd => (_modes & 0x02) != 0;

    private bool Is8086 => (_modes & 0x01) != 0;

    private bool IsSpecialNested => (_modes & 0x10) != 0;

    /// <summary>
    ///  Connects a slave: its INT output to a request line here, and its cascade lines and acknowledge input to this
    ///  controller's.
    /// </summary>
    /// <param name="line">The request line, 0-7.</param>
    /// <param name="slave">The slave.</param>
    public void Attach(int line, Pic8259 slave)
    {
        _slaves.Add(slave);
        slave._master = this;
        slave._masterLine = line;
        slave.Changed();
    }

    /// <summary>
    ///  Sets the level of a request line.
    /// </summary>
    /// <param name="line">The line, 0-7.</param>
    /// <param name="level">Whether the line is high.</param>
    public void SetRequest(int line, bool level)
    {
        int bit = 1 << line;
        if (level == ((_lines & bit) != 0)) { return; }

        // The edge latch sets while the line is low, and lets the next high level through until it is taken.
        if (level)
        {
            _lines |= bit;
        }
        else
        {
            _lines &= ~bit;
            _armed |= bit;
        }

        Changed();
    }

    /// <summary>
    ///  Runs one pulse of the INTA input. An 8086 gives two for an interrupt and reads the vector on the second; an 8080
    ///  gives three and reads a <c>CALL</c>.
    /// </summary>
    /// <returns>The byte on the data bus; <c>$FF</c> when nothing drives it.</returns>
    public byte Acknowledge() => _isSingle || IsMaster ? Pulse() : (byte)0xFF;

    /// <summary>
    ///  Reads a register. After a poll command, a read of either one takes the highest request instead and gives its
    ///  number, with bit 7 set.
    /// </summary>
    /// <param name="register">The register; only bit 0 counts.</param>
    /// <returns>The byte.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        if (!_isPolling) { return value; }

        _isPolling = false;
        if ((value & 0x80) != 0)
        {
            Take(value & 7);
            Finish();
        }

        return value;
    }

    /// <summary>
    ///  Gets what <see cref="Read"/> would read, without taking a polled request.
    /// </summary>
    /// <param name="register">The register; only bit 0 counts.</param>
    /// <returns>The byte.</returns>
    public byte Peek(int register)
    {
        if (_isPolling)
        {
            int level = Highest(_polled);
            return level < 0 ? (byte)0x07 : (byte)(0x80 | level);
        }

        if ((register & 1) != 0) { return Mask; }
        return _readsInService ? InService : Requests;
    }

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register; only bit 0 counts.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        if ((register & 1) != 0)
        {
            if (_ready)
            {
                _mask = value;
            }
            else
            {
                WriteInitialization(value);
            }
        }
        else if ((value & 0x10) != 0)
        {
            Initialize(value);
        }
        else if ((value & 0x08) != 0)
        {
            WriteStatusCommand(value);
        }
        else
        {
            WriteEndCommand(value);
        }

        Changed();
    }

    private void Initialize(byte value)
    {
        _isLevelTriggered = (value & 0x08) != 0;
        _isIntervalFour = (value & 0x04) != 0;
        _isSingle = (value & 0x02) != 0;
        _vectorLow = value & 0xE0;
        _wordsExpected = (value & 0x01) != 0 ? 4 : 3;
        _nextWord = 2;
        _ready = false;

        // A line that is high now has to fall and rise again to be an edge.
        _armed = ~_lines & 0xFF;
        _mask = 0;
        _inService = 0;
        _lowest = 7;
        _cascade = 7;
        _modes = 0;
        _isSpecialMask = false;
        _readsInService = false;
        _isPolling = false;
        _pulse = 0;
    }

    private void WriteInitialization(byte value)
    {
        switch (_nextWord)
        {
            case 2:
                _vector = value;
                _nextWord = _isSingle ? 4 : 3;
                break;
            case 3:
                _cascade = value;
                _nextWord = 4;
                break;
            case 4:
                _modes = value & 0x1F;
                _nextWord = 5;
                break;
            default:
                // The chip has not had its first word yet.
                return;
        }

        _ready = _nextWord > _wordsExpected;
    }

    private void WriteStatusCommand(byte value)
    {
        if ((value & 0x40) != 0) { _isSpecialMask = (value & 0x20) != 0; }
        if ((value & 0x02) != 0) { _readsInService = (value & 0x01) != 0; }

        // The requests are frozen from a poll command to the read.
        _isPolling = (value & 0x04) != 0;
        if (_isPolling) { _polled = Requests; }
    }

    private void WriteEndCommand(byte value)
    {
        int level = value & 7;
        switch (value >> 5)
        {
            case 0:
                _rotatesAutomatically = false;
                break;
            case 1:
                EndHighest(rotates: false);
                break;
            case 3:
                _inService &= ~(1 << level);
                break;
            case 4:
                _rotatesAutomatically = true;
                break;
            case 5:
                EndHighest(rotates: true);
                break;
            case 6:
                _lowest = level;
                break;
            case 7:
                _inService &= ~(1 << level);
                _lowest = level;
                break;
        }
    }

    /// <summary>
    ///  Gets the highest request that the controller would interrupt for.
    /// </summary>
    /// <param name="requests">The requests, a bit for each line.</param>
    /// <returns>Its line, or -1 for none.</returns>
    private int Highest(int requests)
    {
        requests &= ~_mask;
        int inService = Blocking;
        for (int place = 1; place <= LineCount; place++)
        {
            int level = (_lowest + place) & 7;
            int bit = 1 << level;
            bool isRequested = (requests & bit) != 0;

            // In the special fully nested mode a slave that is being served can still ask for its higher lines.
            if ((inService & bit) != 0) { return isRequested && IsSpecialNested && IsSlaveLine(level) ? level : -1; }
            if (isRequested) { return level; }
        }

        return -1;
    }

    /// <summary>
    ///  Gets the interrupts in service that count: in the special mask mode, not those whose lines are masked.
    /// </summary>
    private int Blocking => _isSpecialMask ? _inService & ~_mask : _inService;

    private bool IsSlaveLine(int level) => !_isSingle && IsMaster && (_cascade & (1 << level)) != 0;

    private void EndHighest(bool rotates)
    {
        int inService = Blocking;
        if (inService == 0) { return; }

        // The first bit at or after the place of the highest priority, going round.
        int first = (_lowest + 1) & 7;
        int level = (first + BitOperations.TrailingZeroCount((inService | (inService << 8)) >> first)) & 7;
        _inService &= ~(1 << level);
        if (rotates) { _lowest = level; }
    }

    private void Take(int level)
    {
        _inService |= 1 << level;

        // A line that has dropped since a poll froze the requests keeps its latch set, for its next edge.
        _armed &= ~((1 << level) & _lines);
    }

    private byte Pulse()
    {
        if (_pulse == 0)
        {
            int level = _ready ? Highest(Requests) : -1;
            if (level >= 0) { Take(level); }
            _taken = level >= 0 ? level : 7;
            _isCascaded = IsSlaveLine(_taken);
            _selected = _isCascaded ? _slaves.Find(slave => (slave._cascade & 7) == _taken) : null;
            _selected?._pulse = 0;
        }

        int pulse = _pulse++;
        byte fromSlave = _selected?.Pulse() ?? 0xFF;
        byte value = fromSlave;
        if (pulse == 0)
        {
            value = Is8086 ? (byte)0xFF : (byte)0xCD;
        }
        else if (!_isCascaded)
        {
            value = Vector(pulse);
        }

        if (pulse == (Is8086 ? 1 : 2))
        {
            _pulse = 0;
            Finish();
        }
        else
        {
            UpdateInterrupt();
        }

        return value;
    }

    private byte Vector(int pulse)
    {
        if (Is8086) { return (byte)((_vector & 0xF8) | _taken); }
        if (pulse == 2) { return (byte)_vector; }
        return _isIntervalFour ? (byte)(_vectorLow | (_taken << 2)) : (byte)((_vectorLow & 0xC0) | (_taken << 3));
    }

    private void Finish()
    {
        if (IsAutomaticEnd) { EndHighest(_rotatesAutomatically); }

        // INT falls after an acknowledgment even when another request waits, so that the master sees a new edge.
        _master?.SetRequest(_masterLine, level: false);
        Changed();
    }

    private void Changed()
    {
        UpdateInterrupt();
        _master?.SetRequest(_masterLine, Interrupt);
    }

    private void UpdateInterrupt() =>
        Interrupt = _ready && (_pulse != 0 || ((Requests & ~_mask) != 0 && Highest(Requests) >= 0));
}
