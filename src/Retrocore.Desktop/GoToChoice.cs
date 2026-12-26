// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a row of <see cref="GoTo"/> goes to.
/// </summary>
/// <param name="Kind">What it is.</param>
/// <param name="Target">The machine's or image's file, or the drive's id; empty for the others.</param>
/// <param name="Entry">The title, or null for the others.</param>
internal sealed record GoToChoice(GoToKind Kind, string Target = "", TitleEntry? Entry = null);
