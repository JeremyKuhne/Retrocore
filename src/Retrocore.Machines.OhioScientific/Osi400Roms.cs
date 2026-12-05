// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.OhioScientific;

/// <summary>
///  Caller-supplied 1702A PROMs for the Model 400.
/// </summary>
public sealed class Osi400Roms
{
    /// <summary>
    ///  The size of one PROM.
    /// </summary>
    public const int PromSize = 256;

    /// <summary>
    ///  Creates the PROM set. Without a second PROM, the first is mirrored into the upper page.
    /// </summary>
    /// <param name="monitor">The PROM at <c>$FE00</c>, copied.</param>
    /// <param name="upper">The optional PROM at <c>$FF00</c>, copied.</param>
    /// <exception cref="ArgumentException">A PROM has the wrong size.</exception>
    public Osi400Roms(ReadOnlySpan<byte> monitor, ReadOnlySpan<byte> upper = default)
    {
        if (monitor.Length != PromSize)
        {
            throw new ArgumentException("The monitor PROM must be 256 bytes.", nameof(monitor));
        }

        if (upper.Length is not (0 or PromSize))
        {
            throw new ArgumentException("The upper PROM must be 256 bytes.", nameof(upper));
        }

        Monitor = monitor.ToArray();
        Upper = upper.ToArray();
    }

    /// <summary>
    ///  Gets the first PROM.
    /// </summary>
    public ReadOnlyMemory<byte> Monitor { get; }

    /// <summary>
    ///  Gets the second PROM, or empty when the first is mirrored.
    /// </summary>
    public ReadOnlyMemory<byte> Upper { get; }
}
