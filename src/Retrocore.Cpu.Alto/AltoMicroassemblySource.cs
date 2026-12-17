// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  Where a microinstruction came from.
/// </summary>
/// <param name="File">The source file's name, as given or included.</param>
/// <param name="Line">The line the statement starts on, from 1.</param>
/// <param name="Text">The statement as written, without its comment.</param>
public sealed record AltoMicroassemblySource(string File, int Line, string Text);
