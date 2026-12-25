// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  A card in one of the slots of an Apple II or an Apple IIgs, as the machine's bus sees it.
/// </summary>
/// <remarks>
///  <para>
///   A card answers at its ports, the 16 addresses from <c>$C080</c> plus 16 times the slot; at its page,
///   <c>$Cn00</c>; and, while it holds it, in the expansion space of <c>$C800</c>-<c>$CFFF</c>. An access to its page
///   gives a card that space, and one to <c>$CFFF</c> takes it from every card. Some give it up sooner: see
///   <see cref="ReleasesExpansionSpaceAt"/>.
///  </para>
/// </remarks>
internal interface IApple2SlotCard
{
    /// <summary>
    ///  Gets what the card has in its page.
    /// </summary>
    Apple2SlotPage Page => Apple2SlotPage.Memory;

    /// <summary>
    ///  Gets whether the card pulls the interrupt request line.
    /// </summary>
    bool InterruptRequested => false;

    /// <summary>
    ///  Gets whether the card has something for the expansion space.
    /// </summary>
    bool UsesExpansionSpace => false;

    /// <summary>
    ///  Gets or sets whether the card holds the expansion space. One with nothing for it never does.
    /// </summary>
    bool HasExpansionSpace
    {
        get => false;
        set { }
    }

    /// <summary>
    ///  Gets whether an access that the card sees to the expansion space has it give the space up.
    /// </summary>
    /// <param name="address">The address, <c>$C800</c>-<c>$CFFF</c>.</param>
    /// <returns>Whether it does: at <c>$CFFF</c>, but for a card that decodes less of the address.</returns>
    bool ReleasesExpansionSpaceAt(ushort address) => address == 0xCFFF;

    /// <summary>
    ///  Reads a port, with what the read does.
    /// </summary>
    /// <param name="port">The port, 0 to 15.</param>
    /// <param name="floatingBus">What a port with nothing to say reads.</param>
    /// <returns>The byte.</returns>
    byte ReadPort(int port, byte floatingBus) => PeekPort(port, floatingBus);

    /// <summary>
    ///  Reads a port, changing nothing.
    /// </summary>
    /// <param name="port">The port, 0 to 15.</param>
    /// <param name="floatingBus">What a port with nothing to say reads.</param>
    /// <returns>The byte.</returns>
    byte PeekPort(int port, byte floatingBus) => floatingBus;

    /// <summary>
    ///  Writes a port.
    /// </summary>
    /// <param name="port">The port, 0 to 15.</param>
    /// <param name="value">The byte.</param>
    void WritePort(int port, byte value) { }

    /// <summary>
    ///  Reads the card's page, with what the read does.
    /// </summary>
    /// <param name="offset">The offset in the page.</param>
    /// <returns>The byte.</returns>
    byte ReadPage(byte offset) => PeekPage(offset);

    /// <summary>
    ///  Reads the card's page, changing nothing.
    /// </summary>
    /// <param name="offset">The offset in the page.</param>
    /// <returns>The byte.</returns>
    byte PeekPage(byte offset);

    /// <summary>
    ///  Writes the card's page.
    /// </summary>
    /// <param name="offset">The offset in the page.</param>
    /// <param name="value">The byte.</param>
    void WritePage(byte offset, byte value) { }

    /// <summary>
    ///  Reads the expansion space while the card holds it, changing nothing.
    /// </summary>
    /// <param name="address">The address, <c>$C800</c>-<c>$CFFF</c>.</param>
    /// <returns>The byte.</returns>
    byte PeekExpansion(ushort address) => 0xFF;

    /// <summary>
    ///  Writes the expansion space while the card holds it.
    /// </summary>
    /// <param name="address">The address, <c>$C800</c>-<c>$CFFF</c>.</param>
    /// <param name="value">The byte.</param>
    void WriteExpansion(ushort address, byte value) { }

    /// <summary>
    ///  Gets the memory that answers in the expansion space at an address, for a debugger.
    /// </summary>
    /// <param name="address">The address, <c>$C800</c>-<c>$CFFF</c>.</param>
    /// <returns>The array and the index in it, or null where the card has ROM or nothing.</returns>
    (byte[] Memory, int Offset)? ExpansionStorage(ushort address) => null;

    /// <summary>
    ///  Runs the card for a cycle of the slots' 1.02 MHz clock.
    /// </summary>
    void Tick() { }

    /// <summary>
    ///  Answers the machine's reset line.
    /// </summary>
    void Reset();
}
