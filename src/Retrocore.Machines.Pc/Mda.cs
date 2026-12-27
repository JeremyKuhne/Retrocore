// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Monochrome Display and Printer Adapter: a 6845, 4K of memory at <c>B0000h</c> for 25 lines of 80 characters,
///  the 5151 display, and a printer port.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Monochrome Display and Printer Adapter" and its ten sheets of diagrams in <i>Options and Adapters</i>,
///   volume 2 (April 1984); the names of gates and signals here are the diagrams'.
///  </para>
///  <para>
///   A 16.257 MHz crystal is the dot clock, and a ring of nine dots makes a character (U1, sheet 3). The adapter
///   fetches for the picture in the first four and a half, and the rest is the processor's, so there is no snow. Its
///   cycle waits for the ring's Q4 to rise, and I/O CH RDY ends it five and a half dots later, with the character. The
///   6845's ports wait in the same way.
///  </para>
///  <para>
///   The mode register's bit 0 gates the crystal. While it is 0 nothing of this runs, and a cycle at the memory or at
///   the 6845 never ends, which the manual warns of: "the processor will stop running".
///  </para>
/// </remarks>
public sealed partial class Mda : IPcCard, IVideoSource
{
    /// <summary>
    ///  The memory's address.
    /// </summary>
    public const uint MemoryAddress = 0xB0000;

    /// <summary>
    ///  The memory's size; it is there eight times in the 32K from <see cref="MemoryAddress"/>.
    /// </summary>
    public const int MemorySize = 0x1000;

    // The dots of the 16.257 MHz crystal in one of the 8088's clocks, 52.5/11 MHz.
    private const int DotRate = 59609;
    private const int ClockRate = 17500;

    // The CRT control port 1, 3B8h.
    private const int HighResolution = 0x01;
    private const int VideoEnable = 0x08;
    private const int BlinkEnable = 0x20;

    // The dots of a character; the one whose start gives the processor the memory; those from there to the end of its
    // cycle, to the next whole one; and those from T2's start, with the 8288's delay and the decoders', to the first
    // edge that can see the cycle.
    private const int CharacterDots = 9;
    private const int GrantDot = 3;
    private const int GrantDots = 6;
    private const int SelectDots = 2;

    private readonly byte[] _font;
    private int _dot;
    private int _fraction;
    private int _readyDots;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="characters">
    ///  The 8K character generator, IBM's part 5788005, which the color/graphics adapter has too. This one uses the
    ///  first half: 8 bytes a character for the upper lines, and then as many for the lower.
    /// </param>
    /// <exception cref="ArgumentException"><paramref name="characters"/> has another size.</exception>
    public Mda(ReadOnlySpan<byte> characters)
    {
        if (characters.Length != PcRoms.CharacterSize)
        {
            throw new ArgumentException($"The character generator is {PcRoms.CharacterSize} bytes.", nameof(characters));
        }

        _font = characters[..FontSize].ToArray();
    }

    /// <summary>
    ///  Gets the memory: a character's code, and its attribute after it.
    /// </summary>
    public byte[] Memory { get; } = new byte[MemorySize];

    /// <summary>
    ///  Gets the 6845, at ports <c>3B4h</c> and <c>3B5h</c>.
    /// </summary>
    public Crtc6845 Crtc { get; } = new();

    /// <summary>
    ///  Gets the printer port, at <c>3BCh</c> to <c>3BEh</c>.
    /// </summary>
    public PcPrinterPort Printer { get; } = new("ports 3BCh to 3BEh");

    /// <summary>
    ///  Gets the CRT control port 1, <c>3B8h</c>.
    /// </summary>
    public byte Mode { get; private set; }

    /// <inheritdoc/>
    public bool IsReady => _readyDots <= 0;

    /// <inheritdoc/>
    public int InterruptRequests => Printer.Interrupt ? 1 << 7 : 0;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) =>
        (address & 0xF8000) == MemoryAddress ? PcMemoryArea.Video : PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value) => Hold();

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => PeekMemory(address);

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => Memory[address & (MemorySize - 1)];

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value) => Memory[address & (MemorySize - 1)] = value;

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3F0) == 0x3B0;

    /// <inheritdoc/>
    public bool SelectPort(int port)
    {
        if ((port & 0x08) != 0) { return false; }
        Hold();
        return true;
    }

    /// <inheritdoc/>
    public byte ReadPort(int port) => (port & 0x0F) switch
    {
        < 0x8 => Crtc.Read(port & 1),
        0xA => Status,
        >= 0xC => Printer.Read(port & 3),
        _ => 0xFF
    };

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        switch (port & 0x0F)
        {
            case < 0x8:
                Crtc.Write(port & 1, value);
                break;
            case 0x8:
                Mode = (byte)(value & (HighResolution | VideoEnable | BlinkEnable));
                break;
            case >= 0xC:
                Printer.Write(port & 3, value);
                break;
        }
    }

    /// <inheritdoc/>
    public void Clock()
    {
        Printer.Clock();
        ClockPicture();
    }

    /// <summary>
    ///  Advances the display without advancing the printer port.
    /// </summary>
    internal void ClockPicture()
    {
        if ((Mode & HighResolution) == 0) { return; }
        _fraction += DotRate;
        int dots = _fraction / ClockRate;
        _fraction %= ClockRate;
        if (_readyDots > 0) { _readyDots -= dots; }
        _dot += dots;
        if (_dot < CharacterDots) { return; }
        _dot -= CharacterDots;
        Crtc.Tick();
        _output = Draw(ref _beam, _scanned, Crtc);
    }

    /// <inheritdoc/>
    public void Reset()
    {
        Mode = 0;
        _readyDots = 0;
        Crtc.Reset();
        Printer.Reset();
    }

    // Bit 0 the horizontal drive, and bit 3 the dot on the screen; 1 and 2 are grounded, and nothing drives the rest.
    private byte Status => (byte)(
        0xF0 | (Crtc.HorizontalSync ? 1 : 0) | (((_output >> (CharacterDots - 1 - _dot)) & 1) << 3));

    private void Hold()
    {
        int grant = (GrantDot - _dot - SelectDots + (2 * CharacterDots)) % CharacterDots;
        _readyDots = SelectDots + grant + GrantDots;
    }
}
