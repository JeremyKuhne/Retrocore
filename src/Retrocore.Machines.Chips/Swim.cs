// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's SWIM, the Sander-Wozniak Integrated Machine: an <see cref="Iwm"/> and an ISM, a second disk controller that
///  also reads and writes MFM, in one chip that shows one of them at a time.
/// </summary>
/// <remarks>
///  <para>
///   The chip starts as the IWM. Four writes in a row to the IWM's mode register with bit 6 set, clear, set and set
///   switch it to the ISM, and clearing bit 6 of the ISM's mode switches it back [1, "Switching Modes"; 2, p. 12].
///   The phase lines keep their levels through a switch [2, p. 21], and the rest of each half keeps its state. In
///   the IWM the lines are all outputs, whatever the ISM made them [2, p. 4]; the earlier [1, "Phase Pins"] has the
///   ISM's directions hold in both. The documents do not say whether other accesses may come between the four
///   writes; here they may. They want the motor off to switch, but not what happens with it on; here the IWM needs
///   it off and the ISM does not.
///  </para>
///  <para>
///   The ISM's registers are at A0-A2, written with A3 clear and read with it set [2, pp. 20-26]. A program sets the
///   mode's <see cref="IsmModes.Action"/> to start a read or a write, and takes or gives its bytes through a FIFO of
///   two, each with whether it is a mark, or, for a write, whether it stands for the two bytes of the CRC. The CRC
///   starts again at each run of marks [3, 6.2.1]. A read goes on through errors; one in a write clears the action bit.
///  </para>
///  <para>
///   The disk turns only as far as the last access, or <see cref="Run"/>, so whatever else changes the drives has to
///   call that first.
///  </para>
///  <para>
///   Not modeled: the ISM's GCR, its correction of uneven pulses, whose register reads 0, its half clock and its motor
///   timer; its choice of pulses or transitions, as the drives here give and take the time of either; and the bits that
///   change how the IWM's timer and latch work, written at the CRC register, which are only kept. Phase lines that a
///   program makes inputs read 0, as nothing drives them. The chip has no read/write line, so a processor's read of a
///   write address, or write of a read one, would write what is on the bus or read into it; here such a read gives $FF
///   and such a write does nothing.
///  </para>
///  <para>
///   References: [1] <em>SWIM Chip Specification</em> (Apple, September 1987); [2] <em>SWIM Chip User's Reference</em>,
///   revision 1.5 (Apple, January 1988); [3] <em>SWIM</em>, 343S0061-A (Apple, 1988).
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Swim
{
    private const int L6 = 0x40;
    private const int L7 = 0x80;
    private const byte SwitchBit = 0x40;

    // The handshake register.
    private const byte OneByte = 0x80;
    private const byte TwoBytes = 0x40;
    private const byte HasError = 0x20;
    private const byte MotorOn = 0x10;
    private const byte SenseHigh = 0x08;
    private const byte ReadDataHigh = 0x04;
    private const byte CrcNotZero = 0x02;
    private const byte IsMarkNext = 0x01;

    // What the FIFO holds of a byte beside its value: a mark, the CRC's two bytes to write in its place, or a CRC that
    // is not zero after it was read.
    private const int Mark = IsmReader.Mark;
    private const int WritesCrc = 0x200;
    private const int BadCrc = 0x400;
    private const int FifoLength = 2;

    private const ushort CrcStart = 0xFFFF;

    // The writes of the mode register's bit 6 that switch to the ISM, the first in bit 3.
    private const int SwitchSequence = 0b1011;
    private const int SwitchWrites = 4;

    // The ISM's registers, A0-A2.
    private const int DataRegister = 0;
    private const int MarkRegister = 1;
    private const int CrcRegister = 2;
    private const int ParameterRegister = 3;
    private const int PhaseRegister = 4;
    private const int SetupRegister = 5;
    private const int ZeroesRegister = 6;
    private const int OnesRegister = 7;

    private const int ReadBit = 0x08;

    private readonly byte[] _parameters = new byte[16];
    private int _parameter;
    private int _latches;
    private int _switchWrites;
    private int _phaseDirections;

    private readonly IsmReader _reader = new();
    private readonly IsmWriter _writer = new();
    private IsmErrors _error;
    private int _fifo0;
    private int _fifo1;
    private int _fifoCount;
    private ushort _crc;
    private bool _isInMarks;

    // The second byte of a CRC being written, or -1.
    private int _crcLow;
    private ulong _now;
    private long _sincePulse;
    private int _halfClocks;
    private bool _isPulseNext;
    private int _lines;

    /// <summary>
    ///  Creates the chip, as the reset input leaves it.
    /// </summary>
    public Swim()
    {
        Iwm.Drives = new SwimIwmDrives(this);
        Reset();
    }

    /// <summary>
    ///  Gets or sets the drives, or null for none.
    /// </summary>
    [NotState("Set as the machine is built")]
    public IIwmDrives? Drives { get; set; }

    /// <summary>
    ///  Gets the drive that is enabled, 1 or 2, or 0 for none.
    /// </summary>
    public int EnabledDrive
    {
        get
        {
            if (!IsIsm) { return Iwm.EnabledDrive; }
            if ((Mode & IsmModes.MotorOn) == 0) { return 0; }
            return (Mode & IsmModes.Drive1) != 0 ? 1 : (Mode & IsmModes.Drive2) != 0 ? 2 : 0;
        }
    }

    /// <summary>
    ///  Gets the IWM half.
    /// </summary>
    public Iwm Iwm { get; } = new();

    /// <summary>
    ///  Gets whether the ISM's registers answer rather than the IWM's.
    /// </summary>
    public bool IsIsm => (Mode & IsmModes.Ism) != 0;

    /// <summary>
    ///  Gets the ISM's mode register.
    /// </summary>
    public IsmModes Mode { get; private set; }

    /// <summary>
    ///  Gets the ISM's setup register.
    /// </summary>
    public IsmSetups Setup { get; private set; }

    /// <summary>
    ///  Gets the ISM's sixteen timing parameters.
    /// </summary>
    public ReadOnlySpan<byte> Parameters => _parameters;

    /// <summary>
    ///  Gets the bits last written at the CRC register while no read or write was under way, which set up the IWM: the
    ///  timer's override in bit 7, a timer twice as long in bit 6, and latched asynchronous reads in bit 5.
    /// </summary>
    public byte IwmSetup { get; private set; }

    /// <summary>
    ///  Gets the phase lines' levels, phase 0 in bit 0: 0 for one that the ISM makes an input, as nothing drives it.
    /// </summary>
    public int Phases => IsIsm ? Iwm.Phases & _phaseDirections : Iwm.Phases;

    /// <summary>
    ///  Clears both halves' registers and shows the IWM, as the reset input does. The timing parameters stay.
    /// </summary>
    public void Reset()
    {
        Iwm.Reset();
        Mode = IsmModes.None;
        Setup = IsmSetups.None;
        IwmSetup = 0;
        _phaseDirections = 0x0F;
        _parameter = 0;
        _latches = 0;
        _switchWrites = 0;
        _error = IsmErrors.None;
        ClearFifo();
        StopTransfer();
        SetLines();
    }

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    /// <returns>The value.</returns>
    public byte Read(int address, ulong now)
    {
        Run(now);
        if (IsIsm) { return ReadIsm(address); }
        TrackLatches(address);
        return Iwm.Read(address, now);
    }

    /// <summary>
    ///  Writes an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="value">The value.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    public void Write(int address, byte value, ulong now)
    {
        Run(now);
        if (IsIsm)
        {
            WriteIsm(address, value, now);
            return;
        }

        TrackLatches(address);
        Iwm.Write(address, value, now);
        bool writesMode = (address & 1) != 0 && _latches == (L6 | L7) && Iwm.EnabledDrive == 0;
        if (!writesMode) { return; }

        _switchWrites = ((_switchWrites << 1) | ((value & SwitchBit) != 0 ? 1 : 0)) & ((1 << SwitchWrites) - 1);
        if (_switchWrites != SwitchSequence) { return; }
        _switchWrites = 0;
        Mode |= IsmModes.Ism;
        SetLines();
    }

    /// <summary>
    ///  Turns the enabled drive's disk to a time, reading or writing it.
    /// </summary>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    public void Run(ulong now)
    {
        if (now <= _now) { return; }
        Iwm.Run(now);
        while (_now < now && IsIsm && EnabledDrive != 0 && Drives is { } drives)
        {
            int clocks = (int)Math.Min(now - _now, int.MaxValue);
            _now += (ulong)((Mode & IsmModes.Action) == 0
                ? drives.Read(clocks, out _)
                : (Mode & IsmModes.Write) != 0 ? RunWriting(drives, clocks) : RunReading(drives, clocks));
        }

        if (IsIsm && _now < now) { Drives?.Wait(now - _now); }
        _now = now;
    }

    private int RunReading(IIwmDrives drives, int clocks)
    {
        int turned = drives.Read(clocks, out bool pulse);
        _sincePulse += turned;
        if (!pulse) { return turned; }
        SetError(_reader.Cell(_sincePulse * 2, _parameters, out int read));
        _sincePulse = 0;
        if (read < 0) { return turned; }
        UpdateCrc((byte)read, (read & Mark) != 0);
        if (_fifoCount == FifoLength) { SetError(IsmErrors.Underrun); }
        else { Push(read | (_crc != 0 ? BadCrc : 0)); }
        return turned;
    }

    private int RunWriting(IIwmDrives drives, int clocks)
    {
        // A unit's time, which starts when the last one ends, or when the write does.
        if (_halfClocks < 2)
        {
            if (_writer.IsEmpty && !LoadWriter())
            {
                SetError(IsmErrors.Underrun);
                return drives.Read(clocks, out _);
            }

            _halfClocks += _writer.Send(_parameters, out _isPulseNext);
        }

        int turned = Math.Min(clocks, _halfClocks / 2);
        _halfClocks -= turned * 2;
        drives.Write(turned, transition: _halfClocks < 2 && _isPulseNext);
        return turned;
    }

    // Gives the writer the next byte, and answers whether there was one.
    private bool LoadWriter()
    {
        if (_crcLow >= 0)
        {
            _writer.Load((byte)_crcLow, isMark: false);
            _crcLow = -1;
            return true;
        }

        if (_fifoCount == 0) { return false; }
        int next = Pop();
        if ((next & WritesCrc) != 0)
        {
            _writer.Load((byte)(_crc >> 8), isMark: false);
            _crcLow = (byte)_crc;
            return true;
        }

        bool isMark = (next & Mark) != 0;
        UpdateCrc((byte)next, isMark);
        _writer.Load((byte)next, isMark);
        return true;
    }

    // The CCITT polynomial, from the first mark of a run on.
    private void UpdateCrc(byte value, bool isMark)
    {
        if (isMark && !_isInMarks) { _crc = CrcStart; }
        _isInMarks = isMark;
        _crc ^= (ushort)(value << 8);
        for (int bit = 0; bit < 8; bit++) { _crc = (ushort)((_crc << 1) ^ ((_crc & 0x8000) != 0 ? 0x1021 : 0)); }
    }

    private void Push(int value)
    {
        if (_fifoCount++ == 0) { _fifo0 = value; }
        else { _fifo1 = value; }
    }

    private int Pop()
    {
        int value = _fifo0;
        _fifo0 = _fifo1;
        _fifoCount--;
        return value;
    }

    private void ClearFifo()
    {
        _fifoCount = 0;
        _crc = CrcStart;
        _isInMarks = false;
        _crcLow = -1;
    }

    // Only the first error is kept until the register is read, and one in a write ends it.
    private void SetError(IsmErrors error)
    {
        if (error == IsmErrors.None) { return; }
        if (_error == IsmErrors.None) { _error = error; }
        if ((Mode & IsmModes.Write) == 0) { return; }
        Mode &= ~IsmModes.Action;
        StopTransfer();
    }

    private void StartTransfer()
    {
        StopTransfer();

        // The first byte leaves the FIFO at once.
        if ((Mode & IsmModes.Write) != 0 && !LoadWriter()) { SetError(IsmErrors.Underrun); }
    }

    private void StopTransfer()
    {
        _reader.Start();
        _writer.Start();
        _sincePulse = 0;
        _halfClocks = 0;
        _isPulseNext = false;
    }

    /// <summary>
    ///  Gives the drives the lines of the half that shows, if they changed.
    /// </summary>
    internal void SetLines()
    {
        int lines = ((int)(Setup & IsmSetups.Select35) << 8) | (EnabledDrive << 4) | Phases;
        if (lines == _lines) { return; }
        _lines = lines;
        Drives?.SetLines(Phases, EnabledDrive);
    }

    // Follows the IWM's L6 and L7, which say whether a write is of its mode.
    private void TrackLatches(int address)
    {
        int bit = 1 << ((address >> 1) & 7);
        if ((bit & (L6 | L7)) == 0) { return; }
        _latches = (address & 1) != 0 ? _latches | bit : _latches & ~bit;
    }

    private byte ReadIsm(int address)
    {
        if ((address & ReadBit) == 0) { return 0xFF; }
        return (address & 7) switch
        {
            DataRegister => ReadFifo(acceptsMark: false),
            MarkRegister => ReadFifo(acceptsMark: true),
            CrcRegister => ReadError(),
            ParameterRegister => _parameters[NextParameter()],
            PhaseRegister => (byte)((_phaseDirections << 4) | Phases),
            SetupRegister => (byte)Setup,
            ZeroesRegister => ReadStatus(),
            OnesRegister => Handshake,
            _ => 0
        };
    }

    // The mode. Any access to its register starts the parameters again.
    private byte ReadStatus()
    {
        _parameter = 0;
        return (byte)Mode;
    }

    private byte ReadError()
    {
        IsmErrors error = _error;
        _error = IsmErrors.None;
        return (byte)error;
    }

    // With the action bit clear the data register has the correction, which is always 0 here.
    private byte ReadFifo(bool acceptsMark)
    {
        if ((Mode & IsmModes.Action) == 0 && !acceptsMark) { return 0; }
        if ((Mode & IsmModes.Write) != 0) { return 0; }
        if (_fifoCount == 0)
        {
            SetError(IsmErrors.Overrun);
            return (byte)_fifo0;
        }

        int value = Pop();
        if (!acceptsMark && (value & Mark) != 0) { SetError(IsmErrors.MarkFromData); }
        return (byte)value;
    }

    private void WriteFifo(int value)
    {
        if ((Mode & IsmModes.Write) == 0) { return; }
        if (_fifoCount == FifoLength) { SetError(IsmErrors.Overrun); }
        else { Push(value); }
    }

    private byte Handshake
    {
        get
        {
            // In Apple's drives the two inputs are one line.
            int value = Drives?.Sense ?? true ? SenseHigh | ReadDataHigh : 0;
            if ((Mode & IsmModes.MotorOn) != 0) { value |= MotorOn; }
            if (_error != IsmErrors.None) { value |= HasError; }
            bool isWrite = (Mode & IsmModes.Write) != 0;
            int ready = isWrite ? FifoLength - _fifoCount : _fifoCount;
            if (ready > 0) { value |= OneByte; }
            if (ready == FifoLength) { value |= TwoBytes; }
            bool isCrcBad = !isWrite && _fifoCount > 0 ? (_fifo0 & BadCrc) != 0 : _crc != 0;
            if (isCrcBad) { value |= CrcNotZero; }
            if (!isWrite && _fifoCount > 0 && (_fifo0 & Mark) != 0) { value |= IsMarkNext; }
            return (byte)value;
        }
    }

    private void WriteIsm(int address, byte value, ulong now)
    {
        switch (address)
        {
            case DataRegister:
                WriteFifo(value);
                break;
            case MarkRegister:
                WriteFifo(value | Mark);
                break;
            case CrcRegister:
                if ((Mode & IsmModes.Action) != 0) { WriteFifo(WritesCrc); }
                else { IwmSetup = (byte)(value & 0xE0); }
                break;
            case ParameterRegister:
                _parameters[NextParameter()] = value;
                break;
            case PhaseRegister:
                _phaseDirections = value >> 4;
                SetPhases(value & 0x0F, now);
                SetLines();
                break;
            case SetupRegister:
                Setup = (IsmSetups)value;
                SetLines();
                break;
            case ZeroesRegister:
                _parameter = 0;
                SetMode(Mode & ~(IsmModes)value);
                break;
            case OnesRegister:
                SetMode(Mode | (IsmModes)value);
                break;
        }
    }

    private void SetMode(IsmModes mode)
    {
        IsmModes changed = Mode ^ mode;
        Mode = mode;
        if ((changed & IsmModes.ClearFifo) != 0 && (mode & IsmModes.ClearFifo) != 0) { ClearFifo(); }
        if ((changed & (IsmModes.Action | IsmModes.Write)) != 0)
        {
            if ((mode & IsmModes.Action) != 0) { StartTransfer(); }
            else { StopTransfer(); }
        }

        SetLines();
    }

    private int NextParameter()
    {
        int parameter = _parameter;
        _parameter = (parameter + 1) & 0x0F;
        return parameter;
    }

    // The two halves share the phase lines. The IWM's are latches its addresses set and clear, so set them there, by
    // accesses that reach none of its registers: a read of an odd address or a write of an even one.
    private void SetPhases(int phases, ulong now)
    {
        for (int phase = 0; phase < 4; phase++)
        {
            if ((phases & (1 << phase)) != 0) { Iwm.Read((phase << 1) | 1, now); }
            else { Iwm.Write(phase << 1, 0, now); }
        }
    }
}
