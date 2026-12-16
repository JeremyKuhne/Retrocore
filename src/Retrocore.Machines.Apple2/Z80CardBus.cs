// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A Z80 card's view of its host's bus, through the card's address translation.
/// </summary>
/// <remarks>
///  <para>
///   A card translates a Z80 address page by page, so the bus keeps the host page of each of the Z80's 256 pages,
///   which the card fills from its <see cref="Z80Card.Translate"/>, rather than asking the card on each access; until
///   it does, each page is its own. The Apple II's card reaches the Apple's bus directly; another card's reads and
///   writes go through the card.
///  </para>
/// </remarks>
public sealed class Z80CardBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private readonly Z80Card _card;
    private readonly Apple2Bus? _apple2;
    private readonly byte[] _pages = new byte[256];

    /// <summary>
    ///  Constructs the card's bus.
    /// </summary>
    /// <param name="card">The card.</param>
    /// <param name="apple2">The Apple II's bus, for the Apple II's card, which reads and writes it directly.</param>
    internal Z80CardBus(Z80Card card, Apple2Bus? apple2)
    {
        _card = card;
        _apple2 = apple2;
        for (int page = 0; page < _pages.Length; page++) { _pages[page] = (byte)page; }
    }

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        ushort host = (ushort)((_pages[address >> 8] << 8) | (address & 0xFF));
        return _apple2 is { } apple2 ? apple2.Read(host) : _card.HostRead(host);
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        ushort host = (ushort)((_pages[address >> 8] << 8) | (address & 0xFF));
        if (_apple2 is { } apple2) { apple2.Write(host, value); }
        else { _card.HostWrite(host, value); }
    }

    /// <inheritdoc/>
    public byte In(ushort port) => _card.In(port);

    /// <inheritdoc/>
    public void Out(ushort port, byte value) => _card.Out(port, value);

    /// <summary>
    ///  Takes the host page of each Z80 page from the card's translation, after the card's translation changes.
    /// </summary>
    internal void MapPages()
    {
        for (int page = 0; page < _pages.Length; page++)
        {
            _pages[page] = (byte)(_card.Translate((ushort)(page << 8)) >> 8);
        }
    }
}
