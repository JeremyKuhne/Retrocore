// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using System.Globalization;
using Velopack;
using Velopack.Locators;
using Velopack.Sources;

namespace Retrocore.Tests;

/// <summary>
///  The app finds newer versions of itself when asked to, and keeps what it found.
/// </summary>
[TestClass]
public sealed class DesktopUpdateTests
{
    private string _folder = "";

    /// <summary>
    ///  Gets the file that keeps what was found.
    /// </summary>
    private string Record => Path.Join(_folder, "updates.json");

    /// <summary>
    ///  Makes a folder for the versions.
    /// </summary>
    [TestInitialize]
    public void Start()
    {
        _folder = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_folder, "packages"));
        Directory.CreateDirectory(Path.Join(_folder, "feed"));
    }

    /// <summary>
    ///  Deletes it.
    /// </summary>
    [TestCleanup]
    public void End() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A copy that was not installed looks for nothing.
    /// </summary>
    /// <returns>A task that completes when it has not.</returns>
    [TestMethod]
    public async Task ACopyThatWasNotInstalledDoesNotLook()
    {
        AppUpdates updates = new(manager: null, Record);
        updates.State.Should().Be(UpdateState.NotInstalled);
        await updates.Check(asked: true);
        updates.State.Should().Be(UpdateState.NotInstalled);
        File.Exists(Record).Should().BeFalse();
    }

    /// <summary>
    ///  With no newer version, the copy is up to date, and still is the next time it starts.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task TheNewestVersionIsUpToDate()
    {
        Publish("1.0.0");
        AppUpdates updates = Installed("1.0.0");
        updates.State.Should().Be(UpdateState.Unchecked);
        updates.Checked.Should().BeNull();
        await updates.Check(asked: true);
        updates.State.Should().Be(UpdateState.Latest);
        updates.IsNoted.Should().BeFalse();

        updates = Installed("1.0.0");
        updates.State.Should().Be(UpdateState.Latest);
        updates.Checked.Should().BeCloseTo(DateTime.Now, TimeSpan.FromMinutes(1));
    }

    /// <summary>
    ///  A newer version is noted until it is put off, or skipped for good.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task ANewerVersionIsNoted()
    {
        Publish("1.1.0");
        AppUpdates updates = Installed("1.0.0");
        await updates.Check(asked: false);
        updates.State.Should().Be(UpdateState.Available);
        updates.NewVersion.Should().Be("1.1.0");
        updates.Size.Should().Be(5_000_000);
        updates.IsNoted.Should().BeTrue();
        updates.PutOff();
        updates.IsNoted.Should().BeFalse();

        // The next start looks again, and then it is skipped.
        updates = Installed("1.0.0");
        updates.State.Should().Be(UpdateState.Unchecked);
        updates.IsFoundNewer.Should().BeTrue();
        await updates.Check(asked: false);
        updates.IsNoted.Should().BeTrue();
        updates.Skip();
        updates.IsNoted.Should().BeFalse();

        updates = Installed("1.0.0");
        await updates.Check(asked: false);
        updates.State.Should().Be(UpdateState.Available);
        updates.IsSkipped.Should().BeTrue();
        updates.IsNoted.Should().BeFalse();

        Publish("1.2.0");
        await updates.Check(asked: false);
        updates.IsNoted.Should().BeTrue();

        // Once put off, only another version is news.
        updates.PutOff();
        await updates.Check(asked: false);
        updates.IsNoted.Should().BeFalse();
        Publish("1.3.0");
        await updates.Check(asked: false);
        updates.IsNoted.Should().BeTrue();
    }

    /// <summary>
    ///  A version found before that this copy has, or is newer than, is not said to be newer.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task AVersionInstalledSinceIsNotNewer()
    {
        Publish("1.1.0");
        await Installed("1.0.0").Check(asked: true);
        Installed("1.0.0").IsFoundNewer.Should().BeTrue();
        Installed("1.1.0").State.Should().Be(UpdateState.Latest);
        Installed("1.2.0").State.Should().Be(UpdateState.Latest);
    }

    /// <summary>
    ///  A version skipped in one window stays skipped when another looks.
    /// </summary>
    /// <returns>A task that completes when both have looked.</returns>
    [TestMethod]
    public async Task AnotherWindowKeepsTheSkippedVersion()
    {
        Publish("1.1.0");
        AppUpdates first = Installed("1.0.0");
        AppUpdates second = Installed("1.0.0");
        await second.Check(asked: true);
        second.Skip();
        await first.Check(asked: true);
        first.IsSkipped.Should().BeTrue();
        AppUpdates next = Installed("1.0.0");
        await next.Check(asked: true);
        next.IsSkipped.Should().BeTrue();
    }

    /// <summary>
    ///  A version found before is due at the start only, not each time it is asked while the app goes on.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task AVersionFoundIsDueOnceMore()
    {
        Publish("1.1.0");
        await Installed("1.0.0").Check(asked: true);
        AppUpdates updates = Installed("1.0.0");
        updates.IsDue(UpdateChecks.Weekly).Should().BeTrue();
        await updates.Check(asked: false);
        updates.IsDue(UpdateChecks.Weekly).Should().BeFalse();
    }

    /// <summary>
    ///  Only a look that the person asked for says that it failed.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task AFailedLookIsSaidWhenAsked()
    {
        File.WriteAllText(Path.Join(_folder, "feed", "releases.test.json"), "not a list of versions");
        AppUpdates updates = Installed("1.0.0");
        await updates.Check(asked: false);
        updates.State.Should().Be(UpdateState.Unchecked);
        await updates.Check(asked: true);
        updates.State.Should().Be(UpdateState.CheckFailed);
        updates.Checked.Should().BeNull();
    }

    /// <summary>
    ///  Asking while it looks by itself shows that it looks, and says so if it fails.
    /// </summary>
    /// <returns>A task that completes when it has looked.</returns>
    [TestMethod]
    public async Task AskingWhileItLooksIsAnswered()
    {
        HeldUpdateSource source = new();
        AppUpdates updates = Installed("1.0.0", source);
        Task look = updates.Check(asked: false);
        updates.State.Should().Be(UpdateState.Unchecked);
        Task asked = updates.Check(asked: true);
        updates.State.Should().Be(UpdateState.Checking);
        source.Answer.SetException(new IOException("The network is gone."));
        await look;
        await asked;
        updates.State.Should().Be(UpdateState.CheckFailed);
    }

    /// <summary>
    ///  A version that can't be downloaded is not installed.
    /// </summary>
    /// <returns>A task that completes when it has tried.</returns>
    [TestMethod]
    public async Task AFailedDownloadIsNotInstalled()
    {
        Publish("1.1.0");
        AppUpdates updates = Installed("1.0.0");
        await updates.Check(asked: true);
        await updates.Download();
        updates.State.Should().Be(UpdateState.DownloadFailed);
        updates.IsNoted.Should().BeTrue();

        // Trying again takes the version there is now.
        Publish("1.2.0");
        await updates.TryAgain();
        updates.State.Should().Be(UpdateState.DownloadFailed);
        updates.NewVersion.Should().Be("1.2.0");

        // With nothing to look at either, the status bar says so all the while, as it was asked there.
        bool wasNoted = true;
        updates.Changed += (_, _) => wasNoted &= updates.IsNoted;
        File.WriteAllText(Path.Join(_folder, "feed", "releases.test.json"), "not a list of versions");
        await updates.TryAgain();
        updates.State.Should().Be(UpdateState.DownloadFailed);
        wasNoted.Should().BeTrue();
    }

    /// <summary>
    ///  It looks as often as the settings say.
    /// </summary>
    /// <param name="checks">How often they say.</param>
    /// <param name="days">How many days ago it looked.</param>
    /// <param name="isDue">Whether it looks now.</param>
    [TestMethod]
    [DataRow("Never", 400, false)]
    [DataRow("Daily", 0, false)]
    [DataRow("Daily", 1, true)]
    [DataRow("Daily", -1, true)]
    [DataRow("Weekly", 6, false)]
    [DataRow("Weekly", 7, true)]
    public void ItLooksAsOftenAsTheSettingsSay(string checks, int days, bool isDue)
    {
        string then = DateTime.UtcNow.AddDays(-days).ToString("O", CultureInfo.InvariantCulture);
        File.WriteAllText(Record, $$"""{ "checked": "{{then}}" }""");
        Installed("1.0.0").IsDue(Enum.Parse<UpdateChecks>(checks)).Should().Be(isDue);
    }

    /// <summary>
    ///  One that never looked does at once, unless it never should.
    /// </summary>
    [TestMethod]
    public void TheFirstLookIsDue()
    {
        AppUpdates updates = Installed("1.0.0");
        updates.IsDue(UpdateChecks.Weekly).Should().BeTrue();
        updates.IsDue(UpdateChecks.Never).Should().BeFalse();
    }

    /// <summary>
    ///  It never looks by itself until the person chooses so, and the choice is kept.
    /// </summary>
    [TestMethod]
    public void TheChoiceIsKept()
    {
        string path = Path.Join(_folder, "settings.json");
        DesktopSettings settings = DesktopSettings.Load(path);
        settings.UpdateChecks.Should().Be(UpdateChecks.Never);
        settings.UpdateChecks = UpdateChecks.Weekly;
        settings.Save().Should().BeTrue();
        DesktopSettings.Load(path).UpdateChecks.Should().Be(UpdateChecks.Weekly);

        File.WriteAllText(path, """{ "desktop": { "updateChecks": "7" } }""");
        DesktopSettings.Load(path).UpdateChecks.Should().Be(UpdateChecks.Never);
    }

    // The feed's newest version, whose package is not there.
    private void Publish(string version) => File.WriteAllText(Path.Join(_folder, "feed", "releases.test.json"), $$"""
        {
          "Assets": [
            {
              "PackageId": "Test",
              "Version": "{{version}}",
              "Type": "Full",
              "FileName": "Test-{{version}}-full.nupkg",
              "SHA1": "0B3B84FDE331BB713F838B1E4E27A2D076E8037C",
              "SHA256": "12D31253DF6618A8BB884CDC9FAACEAC6E69605DBC0309DB8819ED11325AAA79",
              "Size": 5000000
            }
          ]
        }
        """);

    private AppUpdates Installed(string version, IUpdateSource? from = null)
    {
        TestVelopackLocator locator = new("Test", version, Path.Join(_folder, "packages"), logger: null);
        UpdateOptions options = new() { ExplicitChannel = "test" };
        IUpdateSource source = from ?? new SimpleFileSource(new DirectoryInfo(Path.Join(_folder, "feed")));
        return new(new UpdateManager(source, options, locator), Record);
    }
}
