// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  Apple's Integrated Woz Machine: the Disk II's controller in one chip, with a mode, a status and a handshake
///  register. So far its registers, drive enables and phases, without the serial data to and from a drive.
/// </summary>
/// <remarks>
///  <para>
///   Every access sets one of eight state bits, chosen by A1-A3, to A0: the four phases, L Motor-On, Drive-Sel, L6 and
///   L7. The state after that chooses the register the same access reads, if A0 is 0, or writes, if A0 is 1 [1, "State
///   register"]. Motor-On is whether a drive is enabled, which outlasts L Motor-On by about a second,
///   2<sup>23</sup> clocks give or take 100, unless the mode register has the timer off, and a mode is written only
///   while no drive is enabled [1, "Mode register"].
///  </para>
///  <para>
///   With no serial data modeled, the data register reads 0 while a drive is enabled, as with no pulses from it, and
///   the handshake register reads ready for data and, as no byte is ever sent, underrun. A read with A0 set, which the
///   chip does not answer, gives 0.
///  </para>
///  <para>
///   Reference: [1] <i>Integrated Woz Machine (IWM) Device Specification</i>, revision 19 (Apple, 1982).
///  </para>
/// </remarks>
public sealed class Iwm
{
    /// <summary>
    ///  The clocks a drive stays enabled for after L Motor-On is cleared, while the timer is on.
    /// </summary>
    public const int TimerClocks = 1 << 23;

    private const int MotorOn = 0x10;
    private const int DriveSelect = 0x20;
    private const int L6 = 0x40;
    private const int L7 = 0x80;
    private const byte TimerDisabled = 0x04;
    private int _state;
    private ulong _now;
    private ulong? _motorOff;

    /// <summary>
    ///  Gets or sets the SENSE input, which nothing pulls low without a drive.
    /// </summary>
    public bool Sense { get; set; } = true;

    /// <summary>
    ///  Gets the mode register's low five bits: latch, asynchronous, timer off, fast and 8 MHz.
    /// </summary>
    public byte Mode { get; private set; }

    /// <summary>
    ///  Gets the phase outputs, phase 0 in bit 0.
    /// </summary>
    public int Phases => _state & 0x0F;

    /// <summary>
    ///  Gets the drive that was enabled at the last access, 1 or 2, or 0 when none was.
    /// </summary>
    public int EnabledDrive => !IsMotorOn ? 0 : (_state & DriveSelect) != 0 ? 2 : 1;

    /// <summary>
    ///  Clears the state and the mode, as the reset input does.
    /// </summary>
    public void Reset()
    {
        _state = 0;
        Mode = 0;
        _motorOff = null;
    }

    /// <summary>
    ///  Reads an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    /// <returns>The value.</returns>
    public byte Read(int address, ulong now)
    {
        Access(address, now);
        return (address & 1) == 0 ? Register : (byte)0;
    }

    /// <summary>
    ///  Writes an address.
    /// </summary>
    /// <param name="address">A0-A3.</param>
    /// <param name="value">The value.</param>
    /// <param name="now">The time, in clocks of the FCLK input.</param>
    public void Write(int address, byte value, ulong now)
    {
        Access(address, now);
        if ((address & 1) != 0 && (_state & (L6 | L7)) == (L6 | L7) && !IsMotorOn) { Mode = (byte)(value & 0x1F); }
    }

    private bool IsMotorOn => (_state & MotorOn) != 0 || IsTimerRunning;

    private bool IsTimerRunning => _motorOff is { } off && _now - off < TimerClocks;

    private byte Register => (_state & (L6 | L7)) switch
    {
        0 => IsMotorOn ? (byte)0 : (byte)0xFF,
        L6 => (byte)(Mode | (IsMotorOn ? 0x20 : 0) | (Sense ? 0x80 : 0)),

        // Ready in bit 7, and in bit 6 a 0 for an underrun.
        L7 => 0xBF,
        _ => 0
    };

    private void Access(int address, ulong now)
    {
        _now = now;
        bool wasOn = (_state & MotorOn) != 0;
        int bit = 1 << ((address >> 1) & 7);
        _state = (address & 1) != 0 ? _state | bit : _state & ~bit;
        bool isOn = (_state & MotorOn) != 0;
        if (wasOn && !isOn) { _motorOff = (Mode & TimerDisabled) == 0 ? now : null; }
    }
}
