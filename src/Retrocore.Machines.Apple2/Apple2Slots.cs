// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The seven slots of an Apple II or an Apple IIgs, and the cards in them.
/// </summary>
[Stateful]
internal sealed partial class Apple2Slots
{
    /// <summary>
    ///  The number of the last slot.
    /// </summary>
    internal const int Last = 7;

    // By slot number; slot 0 never has one of these cards.
    [NotState("The bus saves its cards")]
    private readonly IApple2SlotCard?[] _cards = new IApple2SlotCard?[Last + 1];

    // Those that use the expansion space, usually none, so an access to a card's page need not ask.
    [NotState("Worked out from the cards")]
    private IApple2SlotCard[] _expansionCards = [];

    /// <summary>
    ///  Gets the card that answers in a slot. A Disk II card does not until it has its firmware.
    /// </summary>
    /// <param name="slot">The slot, 0 to 7. No card is ever in slot 0.</param>
    /// <returns>The card, or <see langword="null"/> when nothing answers.</returns>
    internal IApple2SlotCard? this[int slot]
    {
        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        get
        {
            IApple2SlotCard? card = _cards[slot];
            return card is DiskIIController { IsInstalled: false } ? null : card;
        }
    }

    /// <summary>
    ///  Gets the card that holds the expansion space.
    /// </summary>
    internal IApple2SlotCard? ExpansionCard
    {
        get
        {
            foreach (IApple2SlotCard card in _expansionCards)
            {
                if (card.HasExpansionSpace) { return card; }
            }

            return null;
        }
    }

    /// <summary>
    ///  Gets the card whose ports an address reaches.
    /// </summary>
    /// <param name="address">The address, <c>$C080</c>-<c>$C0FF</c>.</param>
    /// <returns>The card, or <see langword="null"/> when nothing answers.</returns>
    internal IApple2SlotCard? AtPort(ushort address) => this[(address >> 4) & 7];

    /// <summary>
    ///  Gets the card whose page an address is in.
    /// </summary>
    /// <param name="address">The address, <c>$C100</c>-<c>$C7FF</c>.</param>
    /// <returns>The card, or <see langword="null"/> when nothing answers.</returns>
    internal IApple2SlotCard? AtPage(ushort address) => this[(address >> 8) & 7];

    /// <summary>
    ///  Puts a card in a slot, or empties it.
    /// </summary>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="card">The card, or <see langword="null"/> for none.</param>
    internal void Set(int slot, IApple2SlotCard? card)
    {
        _cards[slot] = card;
        _expansionCards = [.. _cards.OfType<IApple2SlotCard>().Where(each => each.UsesExpansionSpace)];
    }

    /// <summary>
    ///  Follows an access that the cards see to <c>$C100</c>-<c>$CFFF</c>: one to a card's page gives it the expansion
    ///  space, and one to <c>$CFFF</c>, or wherever a card gives it up, takes it back.
    /// </summary>
    /// <param name="address">The address.</param>
    internal void Access(ushort address)
    {
        if (_expansionCards.Length != 0) { Select(address); }
    }

    private void Select(ushort address)
    {
        if (address < 0xC800)
        {
            if (AtPage(address) is { } selected) { selected.HasExpansionSpace = true; }
            return;
        }

        // No card gives the space up below its last page, where the others have their code.
        if (address < 0xCF00) { return; }
        foreach (IApple2SlotCard card in _expansionCards)
        {
            if (card.ReleasesExpansionSpaceAt(address)) { card.HasExpansionSpace = false; }
        }
    }
}
