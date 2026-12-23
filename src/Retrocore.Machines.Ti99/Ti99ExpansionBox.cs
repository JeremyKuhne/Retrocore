// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Ti99;

/// <summary>
///  The Peripheral Expansion System on the console's I/O port: the box's bus, carrying each cycle to its cards.
/// </summary>
/// <remarks>
///  <para>
///   The I/O port's cable takes the console's address, data and control lines to the box's slots, and each card decodes
///   its own memory and CRU addresses; a card's DSR ROM answers <c>&gt;4000</c>-<c>&gt;5FFF</c> only while its CRU bit
///   selects it (TI-99/4A Console and Peripheral Expansion System Technical Data, B.1.6, D.3). Every card sees every
///   write and every memory read. A read takes the first card in slot order that drives the byte or bit: two cards
///   driving the same cycle is a fault the console's software avoids, and this model doesn't merge them.
///  </para>
///  <para>
///   The box answers no speech cycles and gives no audio; the Speech Synthesizer plugs in ahead of it
///   (<see cref="Ti99SpeechSynthesizer"/>).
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
    ///  Gets the memory expansion card, TI's or another, or null when the box has none.
    /// </summary>
    public Ti99MemoryCard? MemoryExpansion => _cards.OfType<Ti99MemoryCard>().FirstOrDefault();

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

    /// <inheritdoc/>
    public void Advance(long clocks)
    {
        foreach (Ti99PeripheralCard card in _cards)
        {
            card.Advance(clocks);
        }
    }

    /// <inheritdoc/>
    public float Audio => 0;

    /// <inheritdoc/>
    public bool Interrupt
    {
        get
        {
            foreach (Ti99PeripheralCard card in _cards)
            {
                if (card.Interrupt)
                {
                    return true;
                }
            }

            return false;
        }
    }

    /// <inheritdoc/>
    public long TakeReadyClocks()
    {
        // A card holds READY only in its own cycles, so the cards' waits add up.
        long clocks = 0;
        foreach (Ti99PeripheralCard card in _cards)
        {
            clocks += card.TakeReadyClocks();
        }

        return clocks;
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
