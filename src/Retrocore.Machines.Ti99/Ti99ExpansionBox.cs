// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Peripheral Expansion System on the console's I/O port: the box's bus, carrying each cycle to its cards.
/// </summary>
/// <remarks>
///  <para>
///   The I/O port's cable takes the console's address, data and control lines to the box's slots, and each card
///   decodes its own memory and CRU addresses; a card's DSR ROM answers <c>&gt;4000</c>-<c>&gt;5FFF</c> only while
///   its CRU bit selects it (TI-99/4A Console and Peripheral Expansion System Technical Data, B.1.4, B.1.6, D.3;
///   Peripheral Expansion System Theory of Operation, §10.8). Every card sees every write. A read takes the first card
///   in slot order that drives the byte or bit: two cards driving the same cycle is a fault the console's software
///   avoids, and this model doesn't merge them.
///  </para>
///  <para>
///   The Speech Synthesizer plugs in between the console and the box's cable and is its own device; the box answers
///   no speech cycles.
///  </para>
/// </remarks>
public sealed class Ti99ExpansionBox : ITi99IoPort
{
    private readonly Ti99PeripheralCard[] _cards;

    /// <summary>
    ///  Creates the box with its cards.
    /// </summary>
    /// <param name="cards">The cards, in slot order.</param>
    /// <exception cref="ArgumentNullException"><paramref name="cards"/> or one of them is null.</exception>
    /// <exception cref="ArgumentException">Two cards have the same CRU base, or the same card is in twice.</exception>
    public Ti99ExpansionBox(params IEnumerable<Ti99PeripheralCard> cards)
    {
        ArgumentNullException.ThrowIfNull(cards);
        _cards = [.. cards];
        HashSet<ushort> bases = [];
        for (int i = 0; i < _cards.Length; i++)
        {
            Ti99PeripheralCard card = _cards[i]
                ?? throw new ArgumentNullException(nameof(cards), "A slot's card is null.");

            if (Array.IndexOf(_cards, card) != i)
            {
                throw new ArgumentException("A card is in two slots.", nameof(cards));
            }

            if (card.CruBase != 0 && !bases.Add(card.CruBase))
            {
                throw new ArgumentException($"Two cards have the CRU base >{card.CruBase:X4}.", nameof(cards));
            }
        }
    }

    /// <summary>
    ///  Gets the cards, in slot order.
    /// </summary>
    public IReadOnlyList<Ti99PeripheralCard> Cards => _cards;

    /// <summary>
    ///  Gets the memory expansion card, or null when the box has none.
    /// </summary>
    public Ti99MemoryExpansion? MemoryExpansion => _cards.OfType<Ti99MemoryExpansion>().FirstOrDefault();

    /// <inheritdoc/>
    public byte? ReadMemory(ushort address)
    {
        byte? value = null;
        foreach (Ti99PeripheralCard card in _cards)
        {
            // Every card sees the cycle, as the bus gives it to all of them.
            byte? driven = card.ReadMemory(address);
            value ??= driven;
        }

        return value;
    }

    /// <inheritdoc/>
    public byte? PeekMemory(ushort address)
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            if (card.PeekMemory(address) is { } value)
            {
                return value;
            }
        }

        return null;
    }

    /// <inheritdoc/>
    public void WriteMemory(ushort address, byte value)
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            card.WriteMemory(address, value);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The box answers no speech cycles.
    ///  </para>
    /// </remarks>
    public byte? ReadSpeech() => null;

    /// <inheritdoc/>
    public void WriteSpeech(byte value)
    {
    }

    /// <inheritdoc/>
    public bool? ReadCru(ushort bitAddress)
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            if (card.ReadCru(bitAddress) is { } bit)
            {
                return bit;
            }
        }

        return null;
    }

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value)
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            card.WriteCru(bitAddress, value);
        }
    }

    /// <summary>
    ///  Takes the console's power-on: each card takes it as its own reset lines do.
    /// </summary>
    public void PowerOn()
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            card.PowerOn();
        }
    }
}
