// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  Tests how the app knows that it runs from a macOS bundle, and its wait for a display as it starts.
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

    /// <summary>
    ///  With a display awake, the app starts at once and says nothing.
    /// </summary>
    [TestMethod]
    public void AnAwakeDisplayIsNotWaitedFor()
    {
        int said = 0;
        int pauses = 0;
        MacApp.WaitForDisplay(() => true, () => said++, () => pauses++);
        (said, pauses).Should().Be((0, 0));
    }

    /// <summary>
    ///  With every display asleep, the app says so once and waits until one wakes.
    /// </summary>
    [TestMethod]
    public void ASleepingDisplayIsWaitedFor()
    {
        int said = 0;
        int pauses = 0;
        MacApp.WaitForDisplay(() => pauses == 3, () => said++, () => pauses++);
        (said, pauses).Should().Be((1, 3));
    }

    /// <summary>
    ///  A machine file that macOS keeps from the app says where that is changed, and no other failure does.
    /// </summary>
    [TestMethod]
    public void ARefusedFileSaysWhereToAllowIt()
    {
        UnauthorizedAccessException refused = new("Access is denied.");
        MacApp.WithPrivacyHint(refused).Should().StartWith("Access is denied. ").And.Contain("Files & Folders");
        MacApp.WithPrivacyHint(new ArgumentException("It cannot be launched.", refused)).Should().Contain("Files & Folders");
        MacApp.WithPrivacyHint(new IOException("It is not there.")).Should().Be("It is not there.");
    }
}
