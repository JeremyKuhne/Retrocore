// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  A character of a <see cref="PrinterFont"/>.
/// </summary>
/// <param name="Character">The character, in Unicode.</param>
/// <param name="Columns">Its columns of dots from the left, half a dot apart; bit 0 is the head's top pin.</param>
public readonly record struct PrinterGlyph(char Character, IReadOnlyList<ushort> Columns);
