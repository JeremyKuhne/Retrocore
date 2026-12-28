// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  An INMOS IMS G171, the color look-up table and digital-to-analog converters of IBM's VGA: 256 colors of six bits
///  each of red, green and blue.
/// </summary>
/// <remarks>
///  <para>
///   The two register select lines choose among the address for writing (0), the color value (1), the pixel mask (2)
///   and the address for reading (3). Both addresses are the same register, and either of them reads it back. A color
///   goes through the color value register in three bytes, red first and blue last, of which the low six bits count.
///   The third byte written puts the color in the table and adds one to the address.
///  </para>
///  <para>
///   A write to the address for reading takes the color there into the color value register and adds one to the address
///   at once, and so does the third byte read. Writing either address forgets a color that is not finished.
///  </para>
///  <para>
///   From "IMS G171 High performance CMOS colour look-up table" in INMOS's <i>Graphics Databook</i>, second edition,
///   1990. It says that writing the address for writing initialises the color value register, but not to what, which is
///   0 here. It leaves the state at power-on open: here the table and the address are 0 and the pixel mask is
///   <c>FFh</c>. Not modeled are the blanking input, which is the adapter's to follow, and the pixel that each transfer
///   to or from the table disturbs.
///  </para>
/// </remarks>
public sealed class ImsG171
{
    /// <summary>
    ///  The colors in the table.
    /// </summary>
    public const int ColorCount = 256;

    private readonly int[] _colors = new int[ColorCount];
    private byte _address;

    // The color value register, red in bits 16 to 21, green in 8 to 13 and blue in 0 to 5, and which of them is next.
    private int _color;
    private int _next;

    /// <summary>
    ///  Gets the callback to finish deferred scanout with the old palette before a DAC write.
    /// </summary>
    internal Action? BeforeWrite { get; init; }

    /// <summary>
    ///  Gets the pixel mask, which is ANDed with a pixel before the table sees it.
    /// </summary>
    public byte PixelMask { get; private set; } = 0xFF;

    /// <summary>
    ///  Gets whether the address was last written for reading, which IBM's adapter reports in place of the address.
    /// </summary>
    public bool IsReading { get; private set; }

    /// <summary>
    ///  Gets the table: red in bits 16 to 21, green in 8 to 13 and blue in 0 to 5.
    /// </summary>
    public ReadOnlySpan<int> Colors => _colors;

    /// <summary>
    ///  Gets the color that a pixel shows.
    /// </summary>
    /// <param name="pixel">The pixel.</param>
    /// <returns>Red in bits 16 to 21, green in 8 to 13 and blue in 0 to 5.</returns>
    public int Look(byte pixel) => _colors[pixel & PixelMask];

    /// <summary>
    ///  Reads a register.
    /// </summary>
    /// <param name="register">The register select lines, 0 to 3.</param>
    /// <returns>The byte.</returns>
    public byte Read(int register)
    {
        byte value = Peek(register);
        if ((register & 3) == 1 && ++_next == 3) { TakeColor(); }
        return value;
    }

    /// <summary>
    ///  Reads a register with no side effect.
    /// </summary>
    /// <param name="register">The register select lines, 0 to 3.</param>
    /// <returns>The byte.</returns>
    public byte Peek(int register) => (register & 3) switch
    {
        1 => (byte)((_color >> Shift) & 0x3F),
        2 => PixelMask,
        _ => _address
    };

    /// <summary>
    ///  Writes a register.
    /// </summary>
    /// <param name="register">The register select lines, 0 to 3.</param>
    /// <param name="value">The byte.</param>
    public void Write(int register, byte value)
    {
        BeforeWrite?.Invoke();
        switch (register & 3)
        {
            case 0:
                _address = value;
                _color = 0;
                _next = 0;
                IsReading = false;
                break;

            case 1:
                _color = (_color & ~(0x3F << Shift)) | ((value & 0x3F) << Shift);
                if (++_next == 3)
                {
                    _colors[_address++] = _color;
                    _next = 0;
                }

                break;

            case 2:
                PixelMask = value;
                break;

            default:
                _address = value;
                TakeColor();
                IsReading = true;
                break;
        }
    }

    private int Shift => 16 - (_next * 8);

    private void TakeColor()
    {
        _color = _colors[_address++];
        _next = 0;
    }
}
