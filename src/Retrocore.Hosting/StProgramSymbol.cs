// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A name in a GEMDOS program's symbol table.
/// </summary>
/// <param name="Name">The name.</param>
/// <param name="Offset">
///  Where it is from the start of the text segment, with the data segment after the text and the BSS after both, or a
///  constant's value.
/// </param>
/// <param name="IsConstant">Whether it is an equate's name, which has a value and no place in the program.</param>
internal readonly record struct StProgramSymbol(string Name, uint Offset, bool IsConstant);
