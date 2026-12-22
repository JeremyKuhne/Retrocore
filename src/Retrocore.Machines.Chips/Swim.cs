// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's SWIM, the Sander-Wozniak Integrated Machine: an <see cref="Iwm"/> and an ISM, a second disk controller that
///  also reads and writes MFM, in one chip that shows one of them at a time. So far the ISM's registers, without its
///  data to and from a drive.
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
///   The ISM's registers are at A0-A2, written with A3 clear and read with it set [2, pp. 20-26]. With no serial
///   data modeled, its FIFO is always empty, its error and correction registers read 0, the setup register's timer
///   never keeps the motor on, and the phase lines a program makes inputs read 0, as nothing drives them. The bits
///   that change how the IWM's timer and latch work, written at the CRC register, are kept but do nothing. The chip
///   has no read/write line, so a processor's read of a write address, or write of a read one, would write what is
///   on the bus or read into it; here they do nothing.
///  </para>
///  <para>
///   References: [1] <em>SWIM Chip Specification</em> (Apple, September 1987); [2] <em>SWIM Chip User's Reference</em>,
///   revision 1.5 (Apple, January 1988).
///  </para>
/// </remarks>
public sealed class Swim
{
    private const int L6 = 0x40;
    private const int L7 = 0x80;
    private const byte SwitchBit = 0x40;

    // The handshake register.
    private const byte RoomForOne = 0x80;
    private const byte RoomForTwo = 0x40;
    private const byte MotorOn = 0x10;

    // The inputs. Nothing pulls RDDATA low without a drive.
    private const byte SenseHigh = 0x08;
    private const byte ReadDataHigh = 0x04;

    // The writes of the mode register's bit 6 that switch to the ISM, the first in bit 3.
    private const int SwitchSequence = 0b1011;
    private const int SwitchWrites = 4;

    // The ISM's registers, A0-A2.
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

    /// <summary>
    ///  Creates the chip, as the reset input leaves it.
    /// </summary>
    public Swim() => Reset();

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
    }

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    /// <returns>The value.</returns>
    public byte Read(int address, ulong now)
    {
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

    // The FIFO is empty: nothing to read, and room for two bytes to write.
    private byte Handshake
    {
        get
        {
            int value = ReadDataHigh;
            if (Iwm.Sense) { value |= SenseHigh; }
            if ((Mode & IsmModes.MotorOn) != 0) { value |= MotorOn; }
            if ((Mode & IsmModes.Write) != 0) { value |= RoomForOne | RoomForTwo; }
            return (byte)value;
        }
    }

    private void WriteIsm(int address, byte value, ulong now)
    {
        switch (address)
        {
            case CrcRegister:
                if ((Mode & IsmModes.Action) == 0) { IwmSetup = (byte)(value & 0xE0); }
                break;
            case ParameterRegister:
                _parameters[NextParameter()] = value;
                break;
            case PhaseRegister:
                _phaseDirections = value >> 4;
                SetPhases(value & 0x0F, now);
                break;
            case SetupRegister:
                Setup = (IsmSetups)value;
                break;
            case ZeroesRegister:
                Mode &= ~(IsmModes)value;
                _parameter = 0;
                break;
            case OnesRegister:
                Mode |= (IsmModes)value;
                break;
        }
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
