// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coco;

/// <summary>
///  Which GIME a CoCo 3 has. The two differ in what the timer counts: from <c>$FF94-$FF95</c>'s value, the 1986
///  GIME underflows after the value plus two counts, the 1987 GIME after the value plus one.
/// </summary>
public enum CocoGimeRevision : byte
{
    /// <summary>
    ///  The 1986 GIME, in the first CoCo 3s; MAME's, which it names the TCC1014 (VC2645QC).
    /// </summary>
    Gime1986,

    /// <summary>
    ///  The 1987 GIME, in later CoCo 3s.
    /// </summary>
    Gime1987
}
