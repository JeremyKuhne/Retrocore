// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Comparison;

/// <summary>
///  A part of a text that another part replaces. Either can be empty.
/// </summary>
/// <param name="First">The part in the first text.</param>
/// <param name="Second">The part in the second.</param>
internal readonly record struct TextChange(TextRange First, TextRange Second);
