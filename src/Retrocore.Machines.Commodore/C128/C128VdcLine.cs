// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  What a scan line of the <see cref="C128Vdc"/>'s display starts with.
/// </summary>
/// <param name="Pointers">The address of its row's first character pointer.</param>
/// <param name="Bitmap">The address of its first byte in bitmap mode.</param>
/// <param name="Attributes">The address of its row's first attribute.</param>
/// <param name="Scan">Its place in the row, before smooth scrolling.</param>
internal readonly record struct C128VdcLine(int Pointers, int Bitmap, int Attributes, int Scan);
