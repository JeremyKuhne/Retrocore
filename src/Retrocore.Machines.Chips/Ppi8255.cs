// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An Intel 8255A programmable peripheral interface: three 8-bit ports, the third also two halves whose bits can be
///  set one at a time.
/// </summary>
/// <remarks>
///  <para>
///   Registers, by A1 and A0: 0 port A, 1 port B, 2 port C and 3 the control register, which is only written. A control
///   word with bit 7 set chooses each port's direction, 1 for input: bit 4 port A's, bit 3 port C's high half's, bit 1
///   port B's and bit 0 port C's low half's; it also clears every output latch. With bit 7 clear it sets (bit 0) or
///   clears the bit of port C that bits 1 to 3 name. RESET makes every port an input. All this is from the data sheet in
///   Spectravideo's <i>SVI-728 Service &amp; Technical Manual</i> and Intel's own.
///  </para>
///  <para>
///   Only mode 0, plain input and output, is modeled. The control word's mode bits, 2, 5 and 6, are kept in
///   <see cref="Control"/> and otherwise ignored, so the handshakes and interrupts of modes 1 and 2 don't happen. A read
///   of the control register, which the data sheet gives no meaning, is <c>$FF</c>.
///  </para>
/// </remarks>
public sealed class Ppi8255
{
    private const byte AllInputs = 0x9B;

    private byte _latchA;
    private byte _latchB;
    private byte _latchC;

    /// <summary>
    ///  Gets the last control word that chose the directions.
    /// </summary>
    public byte Control { get; private set; } = AllInputs;

    /// <summary>
    ///  Gets or sets the levels on port A's pins from outside, read while it is an input.
    /// </summary>
    public byte PortAInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets the levels on port B's pins from outside, read while it is an input.
    /// </summary>
    public byte PortBInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets or sets the levels on port C's pins from outside, read where it is an input.
    /// </summary>
    public byte PortCInput { get; set; } = 0xFF;

    /// <summary>
    ///  Gets the levels on port A's pins: its latch as an output, <see cref="PortAInput"/> as an input.
    /// </summary>
    public byte PortA => (Control & 0x10) == 0 ? _latchA : PortAInput;

    /// <summary>
    ///  Gets the levels on port B's pins: its latch as an output, <see cref="PortBInput"/> as an input.
    /// </summary>
    public byte PortB => (Control & 0x02) == 0 ? _latchB : PortBInput;

    /// <summary>
    ///  Gets the levels on port C's pins, each half its latch as an output or <see cref="PortCInput"/> as an input.
    /// </summary>
    public byte PortC
    {
        get
        {
            int inputs = ((Control & 0x08) != 0 ? 0xF0 : 0) | ((Control & 0x01) != 0 ? 0x0F : 0);
            return (byte)((_latchC & ~inputs) | (PortCInput & inputs));
        }
    }

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register; only bits 0 and 1 count.</param>
    /// <returns>The port's pins, or <c>$FF</c> for the control register.</returns>
    public byte Read(int register) => (register & 3) switch
    {
        0 => PortA,
        1 => PortB,
        2 => PortC,
        _ => 0xFF
    };

    /// <summary>
    ///  Writes a register. A port that is an input keeps the byte in its latch.
    /// </summary>
    /// <param name="register">The register; only bits 0 and 1 count.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        switch (register & 3)
        {
            case 0:
                _latchA = value;
                break;
            case 1:
                _latchB = value;
                break;
            case 2:
                _latchC = value;
                break;
            default:
                WriteControl(value);
                break;
        }
    }

    /// <summary>
    ///  Resets the chip: every port is an input, and the latches are clear.
    /// </summary>
    public void Reset() => WriteControl(AllInputs);

    private void WriteControl(byte value)
    {
        if ((value & 0x80) != 0)
        {
            Control = value;
            _latchA = 0;
            _latchB = 0;
            _latchC = 0;
            return;
        }

        int bit = 1 << ((value >> 1) & 7);
        _latchC = (byte)((value & 1) != 0 ? _latchC | bit : _latchC & ~bit);
    }
}
