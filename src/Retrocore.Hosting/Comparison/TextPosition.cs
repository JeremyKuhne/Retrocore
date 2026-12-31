// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A place in a text, before a character or at a line's end.
/// </summary>
/// <param name="Line">The line, counted from 0.</param>
/// <param name="Column">How many of the line's characters are before it.</param>
internal readonly record struct TextPosition(int Line, int Column);
