// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Alto;

/// <summary>
///  An error <see cref="AltoMicroassembler"/> found in a statement.
/// </summary>
/// <param name="File">The source file's name, as given or included.</param>
/// <param name="Line">The line the statement starts on, from 1; 0 when the first file itself is missing.</param>
/// <param name="Message">What is wrong.</param>
public sealed record AltoMicroassemblyDiagnostic(string File, int Line, string Message)
{
    /// <inheritdoc/>
    public override string ToString() => $"{File}({Line}): {Message}";
}
