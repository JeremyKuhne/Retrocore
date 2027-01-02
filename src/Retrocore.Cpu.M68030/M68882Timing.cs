// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The clocks of the floating-point coprocessor's instructions, from the tables of MC68881/MC68882UM 8.5.1.
/// </summary>
/// <remarks>
///  <para>
///   The tables are for an MC68020 whose bus cycles take three clocks. Those with a column for it have the clocks with
///   the instruction's words in the cache. The processor here counts the cycles of its own bus, so it takes the tables'
///   operand cycles out.
///  </para>
/// </remarks>
internal static class M68882Timing
{
    /// <summary>
    ///  The clocks to pass a longword between memory and the coprocessor: a cycle for each.
    /// </summary>
    internal const int TransferClocks = 6;

    // Table 8-3's tails for the operations on registers, by the command word's extension field. The table has the
    // instructions by name.
    private static ReadOnlySpan<short> Tails =>
    [
        0, 37, 669, 37, 89, 0, 553, 0, 527, 643, 385, 0, 563, 675, 373, 455,
        479, 549, 549, 0, 507, 563, 563, 0, 17, 589, 17, 0, 607, 373, 27, 13,
        87, 54, 35, 55, 53, 84, 25, 43, 35, 0, 0, 0, 0, 0, 0, 0,
        433, 433, 433, 433, 433, 433, 433, 433, 17, 0, 15, 0, 0, 0, 0, 0
    ];

    // Table 8-1, in the order of M68030AddressTiming's modes. The full formats are the table's (d16,An,Xn), (B) and
    // those after them, where B is a base without a displacement of a word from a register. A memory indirect one has
    // one bus cycle.
    private static ReadOnlySpan<byte> Addresses =>
    [
        0, 2, 6, 6, 2, 2, 4, 4, 0, 0,
        6, 6, 12, 12, 14,
        6, 10, 10, 12,
        8, 12, 12, 14,
        14, 18, 18, 20
    ];

    /// <summary>
    ///  Gets the clocks to work out an address, less one for a bus cycle.
    /// </summary>
    /// <param name="mode">The mode's line in <see cref="M68030AddressTiming"/>.</param>
    /// <returns>The clocks.</returns>
    internal static int GetAddress(int mode) => Addresses[mode];

    /// <summary>
    ///  Gets the clocks of an operation with a result in a register (table 8-3).
    /// </summary>
    /// <param name="operation">The operation, <see cref="M68882.GetOperation"/>'s.</param>
    /// <param name="format">The source's format, or null for a register.</param>
    /// <returns>
    ///  The head, in which the last instruction can still run; the middle; and the tail, in which the next one can run.
    /// </returns>
    internal static (int Head, int Middle, int Tail) GetOperation(uint operation, M68882Format? format)
    {
        if (operation == 0)
        {
            // FMOVE, when it can't run beside another operation.
            return format switch
            {
                null => (10, 11, 0),
                M68882Format.Single => (28, 0, 6),
                M68882Format.Double => (34, 0, 6),
                M68882Format.Extended => (40, 0, 6),
                M68882Format.Packed => (13, 69, 809),
                _ => (21, 19, 8)
            };
        }

        int tail = Tails[(int)operation];
        bool hasTwoOperands = M68882.HasTwoOperands(operation);
        return format switch
        {
            null => (17, 4, tail),
            M68882Format.Single => (30, 1, tail + 3),
            M68882Format.Double => (36, 1, tail + 3),
            M68882Format.Extended => (42, 1, tail + 3),
            M68882Format.Packed => (13, 69, tail + (hasTwoOperands ? 792 : 794)),
            _ => (21, 19, tail + (hasTwoOperands ? 19 : 11))
        };
    }

    /// <summary>
    ///  Gets the clocks of an FMOVE that runs beside another operation, or has none beside it.
    /// </summary>
    /// <param name="format">The source's format, or null for a register.</param>
    /// <returns>The clocks.</returns>
    internal static int GetMove(M68882Format? format) => format switch
    {
        null => 21,
        M68882Format.Single => 34,
        M68882Format.Double => 40,
        _ => 46
    };

    /// <summary>
    ///  Gets the clocks of an FMOVE from a register to memory.
    /// </summary>
    /// <param name="format">The format.</param>
    /// <returns>The clocks.</returns>
    internal static int GetStore(M68882Format format) => format switch
    {
        M68882Format.Single => 38,
        M68882Format.Double => 44,
        M68882Format.Extended => 50,
        M68882Format.Packed => 2006,
        M68882Format.Other => 2006 + 14,
        _ => 110
    };
}
