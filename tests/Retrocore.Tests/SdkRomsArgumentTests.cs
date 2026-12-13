// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  A launch's <c>sdkRoms</c> left empty means the SDK's sources beside the debug host, as leaving it out does.
/// </summary>
[TestClass]
public sealed class SdkRomsArgumentTests
{
    /// <summary>
    ///  A path argument that is missing, null, empty or blank reads as no path; any other is made full.
    /// </summary>
    [TestMethod]
    public void BlankPathsReadAsNone()
    {
        JsonObject args = new()
        {
            ["empty"] = "",
            ["blank"] = "  ",
            ["none"] = null,
            ["relative"] = "roms"
        };

        args.FullPath("missing").Should().BeNull();
        args.FullPath("none").Should().BeNull();
        args.FullPath("empty").Should().BeNull();
        args.FullPath("blank").Should().BeNull();
        args.FullPath("relative").Should().Be(Path.GetFullPath("roms"));
    }

    /// <summary>
    ///  A machine launched with an empty <c>sdkRoms</c> launches, where it used to fail, and stops on entry.
    /// </summary>
    /// <param name="machine">The machine's id.</param>
    /// <param name="model">The model, or null for the machine's default.</param>
    [TestMethod]
    [DataRow("apple1", null)]
    [DataRow("trs80-model1", null)]
    [DataRow("pet", "pet2001-basic2")]
    public void EmptySdkRomsLaunches(string machine, string? model)
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = machine,
            ["model"] = model,
            ["sdkRoms"] = "",
            ["roms"] = "sdk",
            ["textOnly"] = true,
            ["stopOnEntry"] = true
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
    }
}
