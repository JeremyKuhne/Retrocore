// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Osi;

/// <summary>
///  Caller-supplied 1702A PROMs for the Model 400: one in the socket that answers <c>$FE00-$FFFF</c>, or, with the
///  manual's split decoding, that one at <c>$FE00-$FEFF</c> and a second at <c>$FF00-$FFFF</c>. No PROM image is
///  bundled; the SDK's sources in <c>Roms</c> build OSI's monitors: the 65A for the 6502, and for the 6800 the 68A 8K
///  at <c>$FE00</c> or the 68A2 at <c>$FF00</c>.
/// </summary>
/// <remarks>
///  <para>
///   The first socket is always filled: a board with only the second PROM, whose empty socket would read
///   <c>$FF</c>, is modeled by passing 256 bytes of <c>$FF</c>.
///  </para>
/// </remarks>
public sealed class Osi400Roms
{
    /// <summary>
    ///  The size of a 1702A.
    /// </summary>
    public const int PromSize = 256;

    /// <summary>
    ///  Creates the PROM set.
    /// </summary>
    /// <param name="prom">The PROM at <c>$FE00</c>, copied, which answers <c>$FF00</c> too without a second.</param>
    /// <param name="secondProm">The second PROM, at <c>$FF00</c>, copied, or empty for none.</param>
    /// <exception cref="ArgumentException">A PROM is not 256 bytes.</exception>
    public Osi400Roms(ReadOnlySpan<byte> prom, ReadOnlySpan<byte> secondProm = default)
    {
        if (prom.Length != PromSize)
        {
            throw new ArgumentException($"A PROM is {PromSize} bytes, not {prom.Length}.", nameof(prom));
        }

        if (secondProm.Length is not (0 or PromSize))
        {
            throw new ArgumentException($"A PROM is {PromSize} bytes, not {secondProm.Length}.", nameof(secondProm));
        }

        Prom = prom.ToArray();
        SecondProm = secondProm.ToArray();
    }

    /// <summary>
    ///  Gets the PROM at <c>$FE00</c>.
    /// </summary>
    public ReadOnlyMemory<byte> Prom { get; }

    /// <summary>
    ///  Gets the second PROM, at <c>$FF00</c>, or empty when the first answers there.
    /// </summary>
    public ReadOnlyMemory<byte> SecondProm { get; }
}
