// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The BASIC program in a machine's memory.
/// </summary>
/// <param name="Dialect">The BASIC's name, such as <c>applesoft</c>.</param>
/// <param name="DisplayName">Its name to show.</param>
/// <param name="Text">The program as LIST shows it, or empty when it can't be read.</param>
/// <param name="Version">What identifies the program in memory.</param>
/// <param name="Runs">Whether BASIC is running it.</param>
/// <param name="Problem">Why it can't be read now, or null.</param>
internal sealed record BasicNow(string Dialect, string DisplayName, string Text, string Version, bool Runs, string? Problem);
