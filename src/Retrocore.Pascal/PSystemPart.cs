// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A part of a line of source, for a reader of the p-System's version IV.0 listings.
/// </summary>
/// <param name="Kind">What it is.</param>
/// <param name="Text">Its declarations, without comments and with their strings emptied, or nothing.</param>
internal readonly record struct PSystemPart(PSystemPartKind Kind, string Text = "");
