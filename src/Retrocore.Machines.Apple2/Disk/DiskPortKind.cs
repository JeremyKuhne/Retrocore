// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The machines that have a <see cref="DiskPort"/>, by the drives on it.
/// </summary>
internal enum DiskPortKind
{
    /// <summary>
    ///  The Apple IIgs: two 3.5-inch drives and two 5.25-inch ones, all outside.
    /// </summary>
    AppleIIgs,

    /// <summary>
    ///  The Apple IIc: a 5.25-inch drive inside and one outside.
    /// </summary>
    AppleIIc,

    /// <summary>
    ///  The Apple IIc Plus: a 3.5-inch drive inside, up to two more outside, and two 5.25-inch ones after them.
    /// </summary>
    AppleIIcPlus
}
