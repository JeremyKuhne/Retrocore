// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests for <see cref="BuildVersion"/>.
/// </summary>
[TestClass]
public sealed class BuildVersionTests
{
    /// <summary>
    ///  A version is written with the start of its commit, when it has one.
    /// </summary>
    /// <param name="text">What the build put in the assembly.</param>
    /// <param name="number">The version alone.</param>
    /// <param name="shown">The version as a person sees it.</param>
    [TestMethod]
    [DataRow("0.1.0+90dfa60c2f6c1e1d3a4b5c6d7e8f901234567890", "0.1.0", "0.1.0 (90dfa60)")]
    [DataRow("0.1.0-preview.12+90dfa60c2f6c", "0.1.0-preview.12", "0.1.0-preview.12 (90dfa60)")]
    [DataRow("0.1.0-dev", "0.1.0-dev", "0.1.0-dev")]
    [DataRow("0.1.0+", "0.1.0", "0.1.0")]
    [DataRow("0.1.0+90d", "0.1.0", "0.1.0 (90d)")]
    public void TheCommitIsShown(string text, string number, string shown)
    {
        BuildVersion version = BuildVersion.Parse(text);
        version.Number.Should().Be(number);
        version.ToString().Should().Be(shown);
    }
}
