// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The write protection of IMSAI's RAM 4A memory boards: each 4 KB board protects its four 1 KB blocks, under a
///  program's control.
/// </summary>
/// <remarks>
///  <para>
///   Designed from the board's section of the <i>IMSAI 8080 User Manual</i>, pages 6-18 to 6-22. Every board answers port
///   $FE. A write gives a block's address in bits 2 to 7, as bits 10 to 15 of a memory address, and a function in bits 0
///   and 1: 0 clears the board's interrupt request, 1 unprotects the block, 2 protects it, and 3 has the board answer the
///   next read. That read gives the board's address in bits 4 to 7 and, in bits 0 to 3, a 1 for each block that is not
///   protected.
///  </para>
///  <para>
///   A write to a protected block does nothing but request an interrupt, which also has the board answer reads until
///   the request is cleared. Boards that answer together conflict, which is taken to read as their values ANDed. The
///   bus's EXTERNAL CLEAR line, which RESET drives too, unprotects every block and clears the request, as Josh Bensadon's
///   2012 schematic of the board shows; a selected board stays so.
///  </para>
/// </remarks>
public sealed class ImsaiMemoryProtection
{
    /// <summary>
    ///  The port every board answers.
    /// </summary>
    public const byte Port = 0xFE;

    private const int BlockBits = 10;

    private readonly ushort _boards;
    private ulong _protected;
    private ushort _violated;
    private ushort _selected;

    /// <summary>
    ///  Creates the boards.
    /// </summary>
    /// <param name="ramKilobytes">The RAM they hold from address 0.</param>
    internal ImsaiMemoryProtection(int ramKilobytes) => _boards = (ushort)((1 << ((ramKilobytes + 3) / 4)) - 1);

    /// <summary>
    ///  Gets whether a board requests an interrupt, for a write to a protected block.
    /// </summary>
    public bool Interrupts => _violated != 0;

    /// <summary>
    ///  Gets whether an address is protected.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns><see langword="true"/> when writes to it do nothing.</returns>
    public bool IsProtected(ushort address) => ((_protected >> (address >> BlockBits)) & 1) != 0;

    /// <summary>
    ///  Takes a write to memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns><see langword="true"/> when the block takes it.</returns>
    internal bool Allows(ushort address)
    {
        if (!IsProtected(address)) { return true; }
        _violated |= Board(address >> 12);
        return false;
    }

    /// <summary>
    ///  Reads the port without its side effect.
    /// </summary>
    /// <returns>The status of the boards that answer, or $FF from none.</returns>
    internal byte Peek()
    {
        int answers = _selected | _violated;
        int value = 0xFF;
        for (int board = 0; board < 16; board++)
        {
            if ((answers & (1 << board)) == 0) { continue; }
            value &= (board << 4) | (~(int)(_protected >> (board * 4)) & 0x0F);
        }

        return (byte)value;
    }

    /// <summary>
    ///  Reads the port, which ends the selection.
    /// </summary>
    /// <returns>The status, as <see cref="Peek"/> gives it.</returns>
    internal byte Read()
    {
        byte value = Peek();
        _selected = 0;
        return value;
    }

    /// <summary>
    ///  Writes the port.
    /// </summary>
    /// <param name="value">The block and function.</param>
    internal void Write(byte value)
    {
        ushort board = Board(value >> 4);
        if (board == 0) { return; }
        ulong block = 1UL << (value >> 2);
        switch (value & 0x03)
        {
            case 0:
                _violated &= (ushort)~board;
                break;
            case 1:
                _protected &= ~block;
                break;
            case 2:
                _protected |= block;
                break;
            default:
                _selected |= board;
                break;
        }
    }

    /// <summary>
    ///  Clears the boards, as EXTERNAL CLEAR does.
    /// </summary>
    internal void Reset()
    {
        _protected = 0;
        _violated = 0;
    }

    // A board's bit, or 0 for one that is not there.
    private ushort Board(int number) => (ushort)(_boards & (1 << number));
}
