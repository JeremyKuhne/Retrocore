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
public readonly record struct Upd765DriveKind(int LastCylinder, int Sides = 2, int RotationsPerMinute = 300);
