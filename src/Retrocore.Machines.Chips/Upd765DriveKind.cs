// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

/// <summary>
///  A kind of floppy drive among <see cref="Upd765FloppyDrives"/>.
/// </summary>
/// <param name="LastCylinder">The last cylinder its heads step to.</param>
/// <param name="Sides">The heads it has, 1 or 2.</param>
/// <param name="RotationsPerMinute">The speed it turns the disk at.</param>
/// <param name="IsHalfPitch">
///  Whether it is a 5¼-inch drive of 96 tracks to an inch, whose heads step twice for each track of a disk of 48.
/// </param>
/// <param name="HasHighDensity">
///  Whether there are disks of high density for it. Without, a track is one of double density however long its sectors
///  say they are.
/// </param>
/// <param name="IsProtectedWhenEmpty">
///  Whether an empty drive says that its disk is write-protected, as a 3-inch one does.
/// </param>
public readonly record struct Upd765DriveKind(
    int LastCylinder,
    int Sides = 2,
    int RotationsPerMinute = 300,
    bool IsHalfPitch = false,
    bool HasHighDensity = true,
    bool IsProtectedWhenEmpty = false);
