// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Isa;

/// <summary>
///  Evaluates an expression of numbers and constants for an <see cref="ExtensionWordCodec"/>.
/// </summary>
/// <param name="expression">The expression.</param>
/// <param name="value">Receives the value.</param>
/// <returns>
///  Whether every name in it is a constant defined earlier in the source, rather than a label or a name yet unknown.
/// </returns>
public delegate bool ExtensionConstants(ReadOnlyMemory<char> expression, out long value);
