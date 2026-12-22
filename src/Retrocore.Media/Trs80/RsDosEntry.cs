// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Trs80;

/// <summary>
///  A file's entry in an RS-DOS disk's directory.
/// </summary>
/// <param name="Name">The name, without its padding.</param>
/// <param name="Extension">The extension, without its padding.</param>
/// <param name="Type">The type: 0 a BASIC program, 1 data, 2 machine language, 3 text.</param>
/// <param name="Ascii">Whether the file is text, as the ASCII flag says.</param>
/// <param name="FirstGranule">The first granule.</param>
/// <param name="LastBytes">The bytes the file uses of its last sector.</param>
/// <param name="Index">The entry's place in the directory, from 0.</param>
internal sealed record RsDosEntry(string Name, string Extension, byte Type, bool Ascii, byte FirstGranule, int LastBytes, int Index);
