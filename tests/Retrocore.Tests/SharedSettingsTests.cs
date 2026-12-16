// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The media history's settings in the roaming <c>settings.json</c>, which VS Code keeps in step with its own: read,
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
    ///  With no file, no setting is given and nothing says when it was written.
    /// </summary>
    [TestMethod]
    public void NoFileGivesNoSettings()
    {
        JsonObject answer = SharedSettings.Describe(Settings);
        Assert.AreEqual(Settings, (string?)answer["settings"]);
        Assert.IsNull(answer["modified"]);
        Assert.IsNull(answer["error"]);
        Assert.IsEmpty(History(answer));
    }

    /// <summary>
    ///  Setting the history's settings keeps the stars and Retrocore Desktop's own, and gives them back with the time
    ///  the file was written; a setting left out is kept.
    /// </summary>
    [TestMethod]
    public void SettingKeepsWhatElseTheFileHolds()
    {
        File.WriteAllText(Settings, """{ "desktop": { "theme": "dark" }, "machines": { "starred": [ "a" ] } }""");

        JsonObject off = Setting(new JsonObject { ["enabled"] = false, ["size"] = 512 });
        JsonObject answer = SharedSettings.Set(Settings, off);

        Assert.IsFalse((bool?)History(answer)["enabled"]);
        Assert.AreEqual(512, (int?)History(answer)["size"]);
        Assert.IsNotNull((long?)answer["modified"]);

        SharedSettings.Set(Settings, Setting(new JsonObject { ["size"] = 2048 }));

        JsonNode? file = JsonNode.Parse(File.ReadAllText(Settings));
        Assert.AreEqual("dark", (string?)file?["desktop"]?["theme"]);
        Assert.AreEqual("a", (string?)file?["machines"]?["starred"]?[0]);
        Assert.IsFalse((bool?)file?["media"]?["history"]?["enabled"]);
        Assert.AreEqual(2048, (int?)file?["media"]?["history"]?["size"]);
    }

    /// <summary>
    ///  A setting the file already holds is not written again, so the file's time stays the time it last changed.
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
        Assert.AreEqual(new DateTimeOffset(written).ToUnixTimeMilliseconds(), (long?)answer["modified"]);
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
}
