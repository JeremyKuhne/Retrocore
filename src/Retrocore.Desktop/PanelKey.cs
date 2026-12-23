// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A key of the machine's that the keys panel presses with a click, such as the Commodore 64's Restore.
/// </summary>
/// <param name="Label">The button's text.</param>
/// <param name="Tip">Its tooltip.</param>
/// <param name="Press">Presses the key.</param>
internal sealed record PanelKey(string Label, string Tip, Action Press);