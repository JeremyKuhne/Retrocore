// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The launch's <c>screen</c> option on machines with a composite monitor or a color television, and without.
/// </summary>
[TestClass]
public class TelevisionLaunchTests
{
    /// <summary>
    ///  A machine takes the screens its composite video can be decoded for, and lists them.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">Its model, or null for the default.</param>
    /// <param name="composite">Whether it has a composite monitor beside the television.</param>
    [TestMethod]
    [DataRow("apple2", "iiplus", true)]
    [DataRow("apple2", null, true)]
    [DataRow("atari800", null, true)]
    [DataRow("coco", "coco2", true)]
    [DataRow("coco", "coco3", true)]
    [DataRow("vic20", null, false)]
    [DataRow("c64", null, false)]
    [DataRow("c128", null, false)]
    [DataRow("ti99-4a", null, false)]
    [DataRow("colecovision", null, false)]
    [DataRow("adam", null, false)]
    [DataRow("apple2gs", null, true)]
    [DataRow("msx", null, false)]
    [DataRow("msx", "fsa1wx", false)]
    [DataRow("msx", "fsa1st", false)]
    public void NtscMachinesTakeThem(string machine, string? model, bool composite)
    {
        JsonObject configuration = Configuration(machine, model, "tv");
        IDebugTarget television = OffMachine.Build(configuration);
        using (television as IDisposable)
        {
            television.MainDisplay.Monitor.Should().Be("tv");
            television.MainDisplay.Monitors.Contains("composite").Should().Be(composite);
            television.MainDisplay.Render().Length.Should().BePositive();
        }

        Action launch = () => (OffMachine.Build(Configuration(machine, model, "composite")) as IDisposable)?.Dispose();
        if (composite)
        {
            launch.Should().NotThrow();
        }
        else
        {
            launch.Should().Throw<ArgumentException>().WithMessage("screen must be color, tv, white, green or amber*");
        }
    }

    /// <summary>
    ///  PAL machines but the 64, and an RGB monitor, refuse a television, and say what they have.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="option">The option that leaves it without one.</param>
    /// <param name="value">The option's value.</param>
    [TestMethod]
    [DataRow("atari800", "video", "pal")]
    [DataRow("vic20", "video", "pal")]
    [DataRow("ti99-4a", "video", "pal")]
    [DataRow("colecovision", "video", "pal")]
    [DataRow("msx", "video", "pal")]
    [DataRow("msx", "model", "nms8250")]
    [DataRow("coco", "artifacts", "none")]
    public void OthersRefuseThem(string machine, string option, string value)
    {
        JsonObject configuration = Configuration(machine, model: null, "tv");
        configuration[option] = value;
        Action launch = () => (OffMachine.Build(configuration) as IDisposable)?.Dispose();
        launch.Should().Throw<ArgumentException>().WithMessage("screen must be color, white, green or amber*");
    }

    /// <summary>
    ///  A PAL 64 starts on its composite monitor, and shows a television's picture and the plain one too.
    /// </summary>
    [TestMethod]
    public void Pal64StartsOnComposite()
    {
        JsonObject configuration = new() { ["machine"] = "c64", ["video"] = "pal", ["sound"] = "off" };
        IDebugTarget target = OffMachine.Build(configuration);
        using (target as IDisposable)
        {
            IDisplay display = target.MainDisplay;
            display.Monitor.Should().Be("composite");
            display.Monitors.Should().Equal("composite", "color", "tv", "white", "green", "amber");
            target.RunCycles(3_000_000);
            byte[] composite = display.Render().ToArray();
            display.Monitor = "tv";
            byte[] television = display.Render().ToArray();
            display.Monitor = "color";
            byte[] plain = display.Render().ToArray();
            composite.Should().NotEqual(plain);
            television.Should().NotEqual(plain).And.NotEqual(composite);
            display.Monitor = "composite";
            display.Render().ToArray().Should().Equal(composite);
        }
    }

    /// <summary>
    ///  A PAL-M clone refuses it even with artifact colors asked for, and so does a CoCo 3's RGB monitor.
    /// </summary>
    [TestMethod]
    public void OtherColorComputersRefuseThem()
    {
        JsonObject clone = Configuration("coco", "cp400", "tv");
        clone["artifacts"] = "blue-red";
        JsonObject rgb = Configuration("coco", "coco3", "tv");
        rgb["monitor"] = "rgb";
        foreach (JsonObject configuration in (JsonObject[])[clone, rgb])
        {
            Action launch = () => (OffMachine.Build(configuration) as IDisposable)?.Dispose();
            launch.Should().Throw<ArgumentException>().WithMessage("screen must be color, white, green or amber*");
        }
    }

    private static JsonObject Configuration(string machine, string? model, string screen)
    {
        JsonObject configuration = new() { ["machine"] = machine, ["screen"] = screen, ["sound"] = "off" };
        if (model is not null) { configuration["model"] = model; }
        return configuration;
    }
}
