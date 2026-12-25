// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   The ROM is at <c>$0000</c>, the 16K of RAM that the ULA shares at <c>$4000</c>, and the 48K machine's other 32K at
///   <c>$8000</c> (<i>Servicing Manual for ZX Spectrum</i>, 4). The RAM is numbered here as the Spectrum 128 numbers
///   its pages, so the 48K machine has pages 5, 2 and 0.
///  </para>
///  <para>
///   The ULA answers every port whose address has A0 clear (5.4.2). Written: bits 0 to 2 are the border's colour, bit 3
///   the tape output and bit 4 the loudspeaker. Read: bits 0 to 4 are the keys of the half-rows that A8 to A15 select
///   and bit 6 the tape input (<i>ZX Spectrum BASIC Programming</i>, chapter 23); bits 5 and 7 are 1. Any other port
///   has what the ULA's reads leave on the bus (<see cref="SpectrumUla.ReadFloatingBus"/>).
///  </para>
/// </remarks>
public sealed class SpectrumBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  The size of a page of memory.
    /// </summary>
    public const int PageSize = 0x4000;

    private const byte OpenBus = 0xFF;

    // The ROM, and the RAM that the Z80 sees in each 16K of its space; null where there is none.
    private readonly byte[] _rom;
    private readonly byte[]?[] _pages = new byte[]?[8];
    private readonly byte[]?[] _map = new byte[]?[4];

    // Whether the ULA shares each of the four.
    private readonly bool[] _shared = [false, true, false, false];

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">The ROM.</param>
    /// <param name="timing">The timing.</param>
    internal SpectrumBus(SpectrumModel model, SpectrumRoms roms, SpectrumTiming timing)
    {
        _rom = roms.Rom.ToArray();
        byte[] shared = new byte[PageSize];
        _pages[5] = shared;
        if (model != SpectrumModel.Spectrum16K)
        {
            _pages[2] = new byte[PageSize];
            _pages[0] = new byte[PageSize];
        }

        _map[0] = _rom;
        _map[1] = shared;
        _map[2] = _pages[2];
        _map[3] = _pages[0];
        Ula = new(timing, shared);
        Audio = new(timing);
        Typing = new(Keyboard, timing.CyclesPerFrame);
    }

    /// <summary>
    ///  Gets the ULA's picture.
    /// </summary>
    public SpectrumUla Ula { get; }

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public SpectrumAudio Audio { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public SpectrumKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the characters being typed on the keyboard.
    /// </summary>
    public SpectrumTyping Typing { get; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets what was last written to the ULA's port.
    /// </summary>
    public byte UlaOutput { get; private set; }

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public SpectrumMemoryArea AreaAt(ushort address) => _map[address >> 14] is not { } page
        ? SpectrumMemoryArea.Empty
        : page == _rom ? SpectrumMemoryArea.Rom : SpectrumMemoryArea.Ram;

    /// <summary>
    ///  Gets whether an address is in the RAM that the ULA shares.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    public bool IsShared(ushort address) => _shared[address >> 14];

    /// <inheritdoc/>
    public byte Read(ushort address) => _map[address >> 14]?[address & (PageSize - 1)] ?? OpenBus;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address >= PageSize && _map[address >> 14] is { } page) { page[address & (PageSize - 1)] = value; }
    }

    /// <inheritdoc/>
    public byte In(ushort port) => (port & 1) == 0
        ? (byte)(0xA0 | Keyboard.Read((byte)(port >> 8)) | (TapeInput ? 0x40 : 0))
        : Ula.ReadFloatingBus(IsShared(port));

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if ((port & 1) != 0) { return; }
        UlaOutput = value;
        Ula.Border = (byte)(value & 7);
    }

    // The ULA's one pin for the tape and the loudspeaker, which with no tape reads as it is driven.
    private bool TapeInput => (UlaOutput & 0x10) != 0;

    /// <summary>
    ///  Runs one T-state of everything but the Z80.
    /// </summary>
    internal void Tick()
    {
        Ula.Tick();
        Audio.Tick(UlaOutput);
        if (Typing.IsActive) { Typing.Tick(); }
    }
}
