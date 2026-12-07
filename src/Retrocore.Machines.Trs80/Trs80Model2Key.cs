// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

/// <summary>
///  A key of the Model II's keyboard and the codes it sends.
/// </summary>
/// <param name="Position">Its position in the keyboard ROM's tables: eight times its row plus its column.</param>
/// <param name="Name">Its name.</param>
/// <param name="Normal">Its code alone.</param>
/// <param name="Caps">Its code with CAPS on.</param>
/// <param name="Shift">Its code with SHIFT down or LOCK on.</param>
/// <param name="Control">Its code with CTRL down.</param>
internal readonly record struct Trs80Model2Key(int Position, string Name, byte Normal, byte Caps, byte Shift, byte Control);
