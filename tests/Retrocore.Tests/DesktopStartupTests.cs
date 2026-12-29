// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Desktop;

namespace Retrocore.Tests;

/// <summary>
///  The rows that Retrocore Desktop edits a startup script as.
/// </summary>
[TestClass]
public sealed class DesktopStartupTests
{
    /// <summary>
    ///  The steps of a script are the same ones once read as rows and written again.
    /// </summary>
    /// <param name="steps">The steps, as JSON.</param>
    [TestMethod]
    [DataRow("""[{"prompt":"READY.","type":"RUN\n"}]""")]
    [DataRow("""[{"prompt":"READY.","seconds":2,"type":"A"},{"screen":"MENU","limit":60,"type":"1\n2"}]""")]
    [DataRow("""[{"seconds":1.5},{"screen":"MENU","type":"\n"}]""")]
    [DataRow("""[{"type":"A\n"},{"type":"B\n"}]""")]
    [DataRow("""[{"seconds":30},{"type":"A"}]""")]
    [DataRow("""[{"seconds":30},{"limit":10,"prompt":"]","type":"A"}]""")]
    public void StepsStayTheSame(string steps)
    {
        JsonObject startup = new() { ["steps"] = JsonNode.Parse(steps) };
        JsonObject? written = StartupRow.Write(StartupRow.Read(startup));
        JsonNode.DeepEquals(written, startup).Should().BeTrue($"it is {written?.ToJsonString()}");
    }

    /// <summary>
    ///  Lines are rows of their own, and what is typed as keys shows Enter as a sign.
    /// </summary>
    [TestMethod]
    public void RowsShowWhatIsTyped()
    {
        StartupRow.Read(startup: null).Should().BeEmpty();
        StartupRow.Write([]).Should().BeNull();
        StartupRow.Read(new() { ["type"] = new JsonArray("LOAD", "RUN") })
            .Should().Equal(new StartupRow(StartupRowKind.Line, "LOAD"), new StartupRow(StartupRowKind.Line, "RUN"));

        JsonObject keys = new() { ["steps"] = new JsonArray(new JsonObject { ["type"] = "1\n2" }) };
        StartupRow.Read(keys).Should().ContainSingle().Which.Should().Be(new StartupRow(StartupRowKind.Keys, "1↵2", Step: 0));
    }

    /// <summary>
    ///  What is no number of seconds stays as it was typed, so that it is refused and not taken for another.
    /// </summary>
    /// <param name="typed">What is typed.</param>
    [TestMethod]
    [DataRow("2,5")]
    [DataRow("NaN")]
    [DataRow("Infinity")]
    [DataRow("")]
    public void SecondsAreNumbers(string typed) =>
        StartupRow.Write([new(StartupRowKind.Seconds, typed)])?["steps"]?[0]?["seconds"]?.GetValue<string>().Should().Be(typed);

    /// <summary>
    ///  A wait added after another is a step of its own, as the two in one step would be for both at once, and what is
    ///  typed goes with the wait before it.
    /// </summary>
    [TestMethod]
    public void WaitsAddedAreStepsOfTheirOwn()
    {
        JsonObject? written = StartupRow.Write(
        [
            new(StartupRowKind.Screen, "MENU"),
            new(StartupRowKind.Seconds, "2"),
            new(StartupRowKind.Line, "1"),
            new(StartupRowKind.Keys, "A↵"),
            new(StartupRowKind.Line, "B↵C↵")
        ]);

        written?["steps"]?.ToJsonString().Should().Be("""[{"screen":"MENU"},{"seconds":2,"type":"1\n"},{"type":"A\n"},{"type":"B\nC\n"}]""");
    }
}
