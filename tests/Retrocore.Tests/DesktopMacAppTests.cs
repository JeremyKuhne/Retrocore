// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  Tests how the app knows that it runs from a macOS bundle.
/// </summary>
[TestClass]
public sealed class DesktopMacAppTests
{
    /// <summary>
    ///  Only a program where a bundle has its own is in one, not a published folder or what is beside a bundle.
    /// </summary>
    /// <param name="program">The program's folder.</param>
    /// <param name="bundled">Whether it is in a bundle.</param>
    [TestMethod]
    [DataRow("/Applications/Retrocore.app/Contents/MacOS/", true)]
    [DataRow("/Applications/Retrocore.app/Contents/MacOS", true)]
    [DataRow("/Applications/Retrocore.app/Contents/Resources/", false)]
    [DataRow("/Applications/Retrocore/", false)]
    public void AProgramIsInABundle(string program, bool bundled) => MacApp.Has(program).Should().Be(bundled);
}
