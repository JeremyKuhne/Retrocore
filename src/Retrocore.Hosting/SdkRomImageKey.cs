// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

/// <summary>
///  Identifies a ROM build, apart from the contents of its source files.
/// </summary>
/// <param name="Path">The assembly root.</param>
/// <param name="Cpu">The starting CPU.</param>
/// <param name="Origin">The default load address.</param>
/// <param name="Size">The default image size.</param>
/// <param name="Width">The address-width policy.</param>
/// <param name="Trim">Whether the default section is trimmed.</param>
/// <param name="AllowsBanked">Whether banked CPUs are accepted.</param>
/// <param name="Fallback">The fallback directory, if any.</param>
/// <param name="Symbols">Predefined names and values in declaration order.</param>
/// <param name="Limits">The preprocessor's expansion limits.</param>
internal readonly record struct SdkRomImageKey(
    string Path,
    string Cpu,
    int Origin,
    int Size,
    AssemblyWidthPolicy Width,
    bool Trim,
    bool AllowsBanked,
    string? Fallback,
    string Symbols,
    (int Includes, int Macros, int Repeats, int Lines) Limits);
