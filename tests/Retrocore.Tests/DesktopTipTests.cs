// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  Tests of the Desktop's tooltips.
/// </summary>
[TestClass]
public class DesktopTipTests
{
    /// <summary>
    ///  A tooltip has capitals as a sentence does, but in names and keys.
    /// </summary>
    /// <param name="title">The button's title.</param>
    /// <param name="tip">Its tooltip.</param>
    [TestMethod]
    [DataRow("Hide Lines That Are the Same", "Hide lines that are the same")]
    [DataRow("Previous Difference (Shift+F8)", "Previous difference (Shift+F8)")]
    [DataRow("Go To\u2026 (Ctrl+Shift+P)", "Go to\u2026 (Ctrl+Shift+P)")]
    [DataRow("Show ASCII Instead of the Machine's Characters", "Show ASCII instead of the machine's characters")]
    [DataRow("Open in File Explorer", "Open in File Explorer")]
    [DataRow("Text. Click for hex bytes.", "Text. Click for hex bytes.")]
    public void TooltipsReadAsSentences(string title, string tip) => Tip.OfTitle(title).Should().Be(tip);
}
