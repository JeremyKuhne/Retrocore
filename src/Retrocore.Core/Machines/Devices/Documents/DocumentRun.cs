// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

/// <summary>
///  Text of a paragraph that looks the same.
/// </summary>
/// <param name="Text">The text.</param>
/// <param name="Styles">How it looks.</param>
/// <param name="Width">How wide the space of each character is, in the paper's columns.</param>
internal readonly record struct DocumentRun(string Text, PrintedStyles Styles, int Width);
