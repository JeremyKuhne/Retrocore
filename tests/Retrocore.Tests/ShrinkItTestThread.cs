// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A thread of a ShrinkIt archive that a test makes.
/// </summary>
/// <param name="Class">What it is for: 2 is data and 3 a name.</param>
/// <param name="Kind">Which of its class it is: a disk is 1 of 2.</param>
/// <param name="Format">Its compression.</param>
/// <param name="Packed">Its bytes in the archive.</param>
/// <param name="Length">Its length unpacked.</param>
/// <param name="Crc">Its checksum.</param>
internal sealed record ShrinkItTestThread(int Class, int Kind, int Format, byte[] Packed, int Length, int Crc = 0);
