// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using System.Runtime.CompilerServices;

namespace Retrocore.Hosting;

/// <summary>
///  Which disk a drive held, and how it was: another when another disk is there, or the machine writes.
/// </summary>
/// <param name="Disk">What stands for the disk. It does not keep the disk itself.</param>
/// <param name="Version">The disk's version.</param>
internal readonly record struct DiskStamp(object Disk, long Version)
{
    private static readonly ConditionalWeakTable<IMedium, object> s_disks = [];

    /// <summary>
    ///  Gets a disk's stamp as it is now.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The stamp.</returns>
    internal static DiskStamp Of(IMedium disk) => new(s_disks.GetValue(disk, _ => new()), disk.Version);
}
