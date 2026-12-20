// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Generators;

/// <summary>
///  Value-equatable name/value pair from a byte enum.
/// </summary>
/// <param name="Name">The enum member name.</param>
/// <param name="Value">The byte constant value.</param>
internal readonly record struct EnumMemberValue(string Name, byte Value);