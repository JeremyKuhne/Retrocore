// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  A file on a Model 100's tape: its name, its kind, and its bytes as RAM holds them.
/// </summary>
/// <param name="Name">The name, up to six characters, without the spaces the tape pads it with.</param>
/// <param name="Extension">The kind: <c>BA</c>, <c>DO</c> or <c>CO</c>.</param>
/// <param name="Bytes">
///  The bytes as the Model 100's RAM holds them: a <c>.BA</c> file's linked lines and the zero link, a <c>.DO</c>
///  file's text and the <c>$1A</c> after it, a <c>.CO</c> file's six-byte header (load address, length and entry) and
///  its bytes.
/// </param>
public sealed record Trs80Model100TapeFile(string Name, string Extension, byte[] Bytes);
