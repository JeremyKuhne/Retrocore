// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The media history's settings in the roaming <c>settings.json</c>, which owns them: read,
///  written only when they differ, and written keeping everything else the file holds.
/// </summary>
[TestClass]
public sealed class SharedSettingsTests
{
    private string _root = "";

    /// <summary>
    ///  Makes a folder of the test's own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-shared-settings-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Path.Join(_root, "Roaming"));
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    private string Settings => Path.Join(_root, "Roaming", "settings.json");

    // A request's arguments that set the media history's settings given.
    private static JsonObject Setting(JsonObject history) => new()
    {
        ["media"] = new JsonObject { ["history"] = history },
    };

    // The media history's settings an answer gives.
    private static JsonObject History(JsonObject answer) => answer["media"]?["history"] as JsonObject ?? [];

    /// <summary>
    ///  With no file, no setting is given.
    /// </summary>
    [TestMethod]
    public void NoFileGivesNoSettings()
    {
        JsonObject answer = SharedSettings.Describe(Settings);
        Assert.AreEqual(Settings, (string?)answer["settings"]);
        Assert.IsNull(answer["error"]);
        Assert.IsEmpty(History(answer));
    }

    /// <summary>
    ///  The Desktop's volume, whether it reads game controllers, whether paper has its tractor edges and whether titles show as covers
    ///  are kept between runs.
    /// </summary>
    [TestMethod]
    public void TheDesktopKeepsTheVolumeAndControllers()
    {
        DesktopSettings settings = DesktopSettings.Load(Settings);
        settings.Volume.Should().Be(50);
        settings.Controllers.Should().BeTrue();
        settings.TractorEdges.Should().BeFalse();
        settings.Covers.Should().BeFalse();
        settings.Volume = 40;
        settings.Controllers = false;
        settings.TractorEdges = true;
        settings.Covers = true;
        settings.Save();
        settings = DesktopSettings.Load(Settings);
        settings.Volume.Should().Be(40);
        settings.Controllers.Should().BeFalse();
        settings.TractorEdges.Should().BeTrue();
        settings.Covers.Should().BeTrue();
    }

    /// <summary>
    ///  Setting the history's settings keeps the stars and Retrocore Desktop's own, and gives them back; a setting left
    ///  out is kept.
    /// </summary>
    [TestMethod]
    public void SettingKeepsWhatElseTheFileHolds()
    {
        File.WriteAllText(Settings, """{ "desktop": { "theme": "dark" }, "machines": { "starred": [ "a" ] } }""");

        JsonObject off = Setting(new JsonObject { ["enabled"] = false, ["size"] = 512 });
        JsonObject answer = SharedSettings.Set(Settings, off);

        Assert.IsFalse((bool?)History(answer)["enabled"]);
        Assert.AreEqual(512, (int?)History(answer)["size"]);

        SharedSettings.Set(Settings, Setting(new JsonObject { ["size"] = 2048 }));

        JsonNode? file = JsonNode.Parse(File.ReadAllText(Settings));
        Assert.AreEqual("dark", (string?)file?["desktop"]?["theme"]);
        Assert.AreEqual("a", (string?)file?["machines"]?["starred"]?[0]);
        Assert.IsFalse((bool?)file?["media"]?["history"]?["enabled"]);
        Assert.AreEqual(2048, (int?)file?["media"]?["history"]?["size"]);
    }

    /// <summary>
    ///  A setting the file already holds is not written again, so the file is left as it was.
    /// </summary>
    [TestMethod]
    public void TheSameValueIsNotWritten()
    {
        File.WriteAllText(Settings, """{ "media": { "history": { "enabled": true, "size": 1024 } } }""");
        DateTime written = new(2026, 1, 2, 3, 4, 5, DateTimeKind.Utc);
        File.SetLastWriteTimeUtc(Settings, written);

        JsonObject same = Setting(new JsonObject { ["enabled"] = true, ["size"] = 1024 });
        JsonObject answer = SharedSettings.Set(Settings, same);

        Assert.AreEqual(written, File.GetLastWriteTimeUtc(Settings));
        Assert.IsTrue((bool?)History(answer)["enabled"]);
    }

    /// <summary>
    ///  A value the setting cannot be is not given from the file, and is refused when it is set.
    /// </summary>
    [TestMethod]
    public void AValueTheSettingCannotBeIsLeftOut()
    {
        File.WriteAllText(Settings, """{ "media": { "history": { "enabled": "yes", "size": 8 } } }""");

        Assert.IsEmpty(History(SharedSettings.Describe(Settings)));

        // Nor is a media or history that is not an object, which a write replaces.
        File.WriteAllText(Settings, """{ "media": 5 }""");
        Assert.IsEmpty(History(SharedSettings.Describe(Settings)));
        File.WriteAllText(Settings, """{ "media": { "history": [] } }""");
        Assert.IsEmpty(History(SharedSettings.Describe(Settings)));
        JsonObject none = new() { ["media"] = 5 };
        Assert.IsEmpty(History(SharedSettings.Set(Settings, none)));
        JsonObject on = Setting(new JsonObject { ["enabled"] = true });
        Assert.IsTrue((bool?)History(SharedSettings.Set(Settings, on))["enabled"]);
        JsonObject small = Setting(new JsonObject { ["size"] = 8 });
        JsonObject word = Setting(new JsonObject { ["enabled"] = "yes" });
        Assert.ThrowsExactly<ArgumentException>(() => SharedSettings.Set(Settings, small));
        Assert.ThrowsExactly<ArgumentException>(() => SharedSettings.Set(Settings, word));
    }

    /// <summary>
    ///  A file that is not a JSON object, or that names a key twice, says so when read, stars nothing, and is left
    ///  alone rather than written.
    /// </summary>
    [TestMethod]
    public void AFileThatIsNotJsonIsLeftAlone()
    {
        JsonObject off = Setting(new JsonObject { ["enabled"] = false });
        foreach (string text in (string[])["not json", """{ "media": {}, "media": {} }"""])
        {
            File.WriteAllText(Settings, text);

            Assert.IsNotNull((string?)SharedSettings.Describe(Settings)["error"], text);
            Assert.IsEmpty(SharedSettings.Starred(Settings), text);
            Assert.ThrowsExactly<InvalidDataException>(() => SharedSettings.Set(Settings, off), text);
            Assert.AreEqual(text, File.ReadAllText(Settings));
        }
    }

    /// <summary>
    ///  The hosts take the history's settings from the file: what it gives, the defaults where it gives nothing, and
    ///  the settings as they were while it cannot be read or a trial run reads no settings.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void TheHostsTakeTheHistorySettingsFromTheFile()
    {
        bool enabled = MediaHistory.Enabled;
        int size = MediaHistory.TargetMegabytes;
        try
        {
            File.WriteAllText(Settings, """{ "media": { "history": { "enabled": false, "size": 4096 } } }""");
            MediaHistory.Configure(Settings);
            Assert.IsFalse(MediaHistory.Enabled);
            Assert.AreEqual(4096, MediaHistory.TargetMegabytes);

            File.WriteAllText(Settings, "not json");
            MediaHistory.Configure(Settings);
            Assert.IsFalse(MediaHistory.Enabled, "A file that cannot be read leaves the history off.");
            Assert.AreEqual(4096, MediaHistory.TargetMegabytes, "A file that cannot be read leaves the size.");

            File.WriteAllText(Settings, """{ "media": { "history": { "size": 8 } } }""");
            MediaHistory.Configure(Settings);
            Assert.IsTrue(MediaHistory.Enabled, "A setting the file does not give is its default.");
            Assert.AreEqual(1024, MediaHistory.TargetMegabytes, "A size the setting cannot be is its default.");

            File.WriteAllText(Settings, """{ "media": { "history": { "enabled": false } } }""");
            MediaHistory.ReadsSettings = false;
            MediaHistory.Configure(Settings);
            Assert.IsTrue(MediaHistory.Enabled, "A trial run reads no settings.");
        }
        finally
        {
            MediaHistory.ReadsSettings = true;
            MediaHistory.Enabled = enabled;
            MediaHistory.TargetMegabytes = size;
        }
    }
}
