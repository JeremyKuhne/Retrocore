// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A frame's <c>displays</c> array names every display and carries the state and pixels of each after the main one.
/// </summary>
[TestClass]
public sealed class DisplayEntriesTests
{
    /// <summary>
    ///  The main display is named only; a second carries its own state, its keys never replacing the entry's names.
    /// </summary>
    [TestMethod]
    public void SecondDisplayCarriesItsState()
    {
        IDisplay[] displays = Two();
        JsonArray entries = DisplayEntries.Create(displays);
        entries.Should().HaveCount(2);
        Text(entries[0]).Should().Be("""{"id":"main","name":"main display","kind":"raster"}""");
        Text(entries[1]).Should().Be(
            """{"id":"panel","name":"panel display","kind":"lcd","columns":2,"video":{"width":1,"height":1}}""");
    }

    /// <summary>
    ///  Pixels go in each later display's <c>video</c> when the check says they changed, never in the main one's
    ///  entry.
    /// </summary>
    [TestMethod]
    public void PixelsGoWhereTheyChanged()
    {
        IDisplay[] displays = Two();
        JsonObject frame = new() { ["displays"] = DisplayEntries.Create(displays) };
        DisplayEntries.AddPixels(frame, displays, (index, pixels) => false);
        frame["displays"]?[1]?["video"]?.AsObject().ContainsKey("pixels").Should().BeFalse();

        List<int> asked = [];
        DisplayEntries.AddPixels(frame, displays, (index, pixels) =>
        {
            asked.Add(index);
            return true;
        });

        asked.Should().Equal(1);
        JsonNode video = frame["displays"]?[1]?["video"] ?? throw new AssertFailedException("No video.");
        video.String("pixels").Should().Be(Convert.ToBase64String([2, 2, 2, 2]));
        Text(frame["displays"]?[0]).Should().NotContain("pixels");
    }

    // A raster main display and an LCD panel.
    private static IDisplay[] Two() =>
        [new FakeDisplay("main", DisplayKind.Raster, 1), new FakeDisplay("panel", DisplayKind.Lcd, 2)];

    // An entry's JSON.
    private static string Text(JsonNode? node) =>
        (node ?? throw new AssertFailedException("No entry.")).ToJsonString();
}
