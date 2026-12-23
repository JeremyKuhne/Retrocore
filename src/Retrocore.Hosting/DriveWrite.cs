// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What came of putting a changed disk in a drive (<see cref="DriveDisk.Write"/>).
/// </summary>
/// <param name="Written">
///  Whether it is there. If not, nothing was done, as the machine wrote to the disk meanwhile, or it was read anew.
/// </param>
/// <param name="Stamp">The disk that is in the drive now.</param>
/// <param name="Undo">The id of the changed disk it replaced, for Undo, or null when that had no changes.</param>
internal readonly record struct DriveWrite(bool Written, DiskStamp Stamp, string? Undo);
