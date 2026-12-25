// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Altair;

/// <summary>
///  The Altair's boot PROMs: a disk boot loader on a PROM board at $FF00, which is DBL or its early version for the
///  88-DCDD or MDBL for the 88-MDS; MITS's multi-boot loader (MBL), which loads tapes, at $FE00; and the Turnkey Module's
///  hard disk loader and monitor (HDBL) at $FC00. Any may be left out, as null or empty.
/// </summary>
public sealed record AltairRoms
{
    /// <summary>
    ///  The size of each PROM. HDBL is two.
    /// </summary>
    public const int PromSize = 256;

    /// <summary>
    ///  Gets the DBL PROM's 256 bytes, a copy of those it was given, or empty without it.
    /// </summary>
    public ReadOnlyMemory<byte> Dbl
    {
        get;
        init => field = Check(value, nameof(Dbl));
    }

    /// <summary>
    ///  Gets the MBL PROM's 256 bytes, a copy of those it was given, or empty without it.
    /// </summary>
    public ReadOnlyMemory<byte> Mbl
    {
        get;
        init => field = Check(value, nameof(Mbl));
    }

    /// <summary>
    ///  Gets the MDBL PROM's 256 bytes, a copy of those it was given, or empty without it.
    /// </summary>
    public ReadOnlyMemory<byte> Mdbl
    {
        get;
        init => field = Check(value, nameof(Mdbl));
    }

    /// <summary>
    ///  Gets the early DBL PROM's 256 bytes, a copy of those it was given, or empty without it.
    /// </summary>
    public ReadOnlyMemory<byte> Dbl33
    {
        get;
        init => field = Check(value, nameof(Dbl33));
    }

    /// <summary>
    ///  Gets the two HDBL PROMs' 512 bytes, a copy of those it was given, or empty without them.
    /// </summary>
    public ReadOnlyMemory<byte> Hdbl
    {
        get;
        init => field = Check(value, nameof(Hdbl), HdblSize);
    }

    /// <summary>
    ///  The size of HDBL's two PROMs.
    /// </summary>
    public const int HdblSize = 2 * PromSize;

    /// <summary>
    ///  Checks that no two PROMs are at the same address.
    /// </summary>
    /// <exception cref="ArgumentException">More than one is at $FF00.</exception>
    internal void Validate()
    {
        if ((Dbl.IsEmpty ? 0 : 1) + (Mdbl.IsEmpty ? 0 : 1) + (Dbl33.IsEmpty ? 0 : 1) > 1)
        {
            throw new ArgumentException("DBL, MDBL and DBL 3.3 are all at $FF00, so only one can be fitted.");
        }
    }

    // An empty PROM, as null converts to, is one left out.
    private static ReadOnlyMemory<byte> Check(ReadOnlyMemory<byte> value, string name, int size = PromSize) =>
        value.IsEmpty
            ? default
            : value.Length == size
                ? value.ToArray()
                : throw new ArgumentException($"The {name} PROM is {size} bytes, not {value.Length}.", name);
}
