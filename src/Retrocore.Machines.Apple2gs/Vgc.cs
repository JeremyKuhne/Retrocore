// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Video Graphics Controller's registers: its interrupts, the text and border colors, and the real-time clock,
///  whose serial line it drives.
/// </summary>
/// <remarks>
///  <para>
///   Designed from [1 ch. 4, "VGC interrupts"], [1 ch. 7, "Built-in real-time clock"] and [2 App. E], by the numbers of
///   <c>docs/AppleIIgsHardware.md</c>. A one-second or scan-line interrupt sets its status bit whether or not it is
///   enabled, and the interrupt is requested while both its bits are set.
///  </para>
///  <para>
///   A byte passes to or from the clock at once, so bit 7 of <c>$C034</c>, which is set until it has, always
///   reads 0: the documents do not give the time. <see cref="Apple2gsVideo"/> draws the picture.
///  </para>
/// </remarks>
public sealed class Vgc
{
    private const byte OneSecond = 0x40;
    private const byte ScanLine = 0x20;
    private const byte Enables = 0x06;
    private const byte StartTransfer = 0x80;
    private const byte ReadTransfer = 0x40;
    private const byte ClockEnable = 0x20;
    private byte _status;
    private byte _enables;
    private byte _clockData;
    private byte _clockControl;

    /// <summary>
    ///  Gets the real-time clock and its battery-powered RAM.
    /// </summary>
    public MacRealTimeClock RealTimeClock { get; } = new();

    /// <summary>
    ///  Gets the text color register, <c>$C022</c>: the text's color in the high four bits, the background's in the
    ///  low four.
    /// </summary>
    public byte TextColor { get; private set; }

    /// <summary>
    ///  Gets the Language register, <c>$C02B</c> [2 App. E]: the character generator's language in the high three bits,
    ///  a 50 Hz picture in bit 4, and in bit 3 the secondary language.
    /// </summary>
    public byte Language { get; private set; }

    /// <summary>
    ///  Gets the character generator's language, 0 to 7: the one chosen, or English while the secondary one is.
    /// </summary>
    public int CharacterLanguage => (Language & 0x08) != 0 ? 0 : Language >> 5;

    /// <summary>
    ///  Gets the border's color, the low four bits of <c>$C034</c>.
    /// </summary>
    public byte BorderColor { get; private set; }

    /// <summary>
    ///  Gets whether the composite output is gray rather than color, bit 7 of <c>$C021</c>.
    /// </summary>
    public bool Monochrome { get; private set; }

    /// <summary>
    ///  Gets the VGC Interrupt register, <c>$C023</c>.
    /// </summary>
    public byte Interrupts => (byte)(_status | _enables | (InterruptRequest ? 0x80 : 0));

    /// <summary>
    ///  Gets whether the VGC requests an interrupt.
    /// </summary>
    public bool InterruptRequest => (_status & (_enables << 4)) != 0;

    /// <summary>
    ///  Puts the interrupts off, as a reset does.
    /// </summary>
    internal void Reset()
    {
        _status = 0;
        _enables = 0;
        _clockControl = 0;
        RealTimeClock.Enabled = false;
    }

    /// <summary>
    ///  Takes the clock chip's one-second signal.
    /// </summary>
    internal void Second()
    {
        RealTimeClock.Tick();
        _status |= OneSecond;
    }

    /// <summary>
    ///  Starts a Super Hi-Res line whose control byte asks for an interrupt.
    /// </summary>
    internal void StartInterruptingLine() => _status |= ScanLine;

    /// <summary>
    ///  Reads one of the registers.
    /// </summary>
    /// <param name="address">
    ///  The address: <c>$C022</c>, <c>$C023</c>, <c>$C02B</c>, <c>$C033</c> or <c>$C034</c>.
    /// </param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address) => address switch
    {
        0xC022 => TextColor,
        0xC023 => Interrupts,
        0xC02B => Language,
        0xC033 => _clockData,
        _ => (byte)(_clockControl | BorderColor)
    };

    /// <summary>
    ///  Writes one of the registers.
    /// </summary>
    /// <param name="address">
    ///  The address: <c>$C021</c>, <c>$C022</c>, <c>$C023</c>, <c>$C02B</c>, <c>$C032</c>, <c>$C033</c> or
    ///  <c>$C034</c>.
    /// </param>
    /// <param name="value">The value.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address)
        {
            case 0xC021: Monochrome = (value & 0x80) != 0; break;
            case 0xC022: TextColor = value; break;
            case 0xC023: _enables = (byte)(value & Enables); break;

            case 0xC02B: Language = value; break;

            // A 0 clears its bit [1 ch. 4, Table 4-2].
            case 0xC032: _status &= (byte)(value | ~(OneSecond | ScanLine)); break;
            case 0xC033: _clockData = value; break;
            default: WriteClockControl(value); break;
        }
    }

    // Bit 5 holds the chip enabled after a byte, for the transfer's next one, and clearing it ends the transfer [2
    // App. E], as ROM 01 uses it ($FF7BDA). [1 ch. 7, Table 7-16] has it the other way about.
    private void WriteClockControl(byte value)
    {
        BorderColor = (byte)(value & 0x0F);
        _clockControl = (byte)(value & 0x70);
        if ((value & StartTransfer) != 0)
        {
            RealTimeClock.Enabled = true;
            Transfer((value & ReadTransfer) != 0);
        }

        RealTimeClock.Enabled = (value & ClockEnable) != 0;
    }

    private void Transfer(bool read)
    {
        if (!read)
        {
            for (int bit = 7; bit >= 0; bit--) { RealTimeClock.ClockIn(((_clockData >> bit) & 1) != 0); }
            return;
        }

        int data = 0;
        for (int bit = 0; bit < 8; bit++) { data = (data << 1) | (RealTimeClock.ClockOut() ? 1 : 0); }
        _clockData = (byte)data;
    }
}
