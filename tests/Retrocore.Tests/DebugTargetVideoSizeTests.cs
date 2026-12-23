// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The frame size the Desktop reads from a debug target without JSON is the one its display state gives.
/// </summary>
[TestClass]
public class DebugTargetVideoSizeTests
{
    /// <summary>
    ///  Each target's main <see cref="IDisplay.Size"/>, the CoCo 3's and an Apple II's with a SoftCard among them, is
    ///  its display state's video width and height, and its rendered frame is that size.
    /// </summary>
    /// <param name="machine">The target to launch.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("apple1")]
    [DataRow("apple2")]
    [DataRow("apple3")]
    [DataRow("apple3plus")]
    [DataRow("atari")]
    [DataRow("bbc")]
    [DataRow("c64")]
    [DataRow("coco")]
    [DataRow("coco3")]
    [DataRow("imsai")]
    [DataRow("kaypro")]
    [DataRow("osi400")]
    [DataRow("pet")]
    [DataRow("softcard")]
    [DataRow("trs80")]
    [DataRow("trs80model2")]
    [DataRow("trs80model3")]
    [DataRow("trs80model100")]
    [DataRow("vic20")]
    public void VideoSizeIsTheDisplayStates(string machine)
    {
        IDebugTarget launched = Launch(machine);
        try
        {
            // With a SoftCard, the Z80 is the Apple II's second processor and the display stays the Apple's.
            if (machine == "softcard") { launched.Processors.Should().HaveCount(2); }

            JsonObject? video = launched.DisplayState(running: true)["video"] as JsonObject;
            (int width, int height) = launched.MainDisplay.Size;
            width.Should().Be(video?["width"]?.GetValue<int>());
            height.Should().Be(video?["height"]?.GetValue<int>());
            width.Should().BePositive();
            height.Should().BePositive();
            launched.MainDisplay.Render().Length.Should().Be(width * height * 4);
        }
        finally
        {
            (launched as IDisposable)?.Dispose();
        }
    }

    private static IDebugTarget Launch(string machine) => machine switch
    {
        "altair" => AltairDebugTarget.Launch([]),
        "imsai" => ImsaiDebugTarget.Launch([]),
        "apple1" => Apple1DebugTarget.Launch([]),
        "apple2" => Apple2DebugTarget.Launch(new() { ["sound"] = "off" }),
        "apple3" => Apple3DebugTarget.Launch(new() { ["sound"] = "off" }),
        "apple3plus" => Apple3DebugTarget.Launch(new()
        {
            ["sound"] = "off",
            ["model"] = "iiiplus",
            ["interlace"] = true
        }),
        "atari" => AtariDebugTarget.Launch([]),
        "bbc" => BbcDebugTarget.Launch([]),
        "c64" => C64(),
        "coco" => CocoDebugTarget.Launch([]),
        "coco3" => CocoDebugTarget.Launch(new() { ["model"] = "coco3" }),
        "kaypro" => KayproDebugTarget.Launch([]),
        "osi400" => Osi400Launch.Launch([]),
        "pet" => PetDebugTarget.Launch([]),
        "softcard" => Apple2DebugTarget.Launch(new() { ["sound"] = "off", ["softCard"] = 4 }),
        "trs80" => Trs80DebugTarget.Launch([]),
        "trs80model2" => Trs80Model2DebugTarget.Launch([]),
        "trs80model3" => Trs80Model3DebugTarget.Launch([]),
        "trs80model100" => Model100(),
        "vic20" => Vic20DebugTarget.Launch([]),
        _ => throw new ArgumentException(machine, nameof(machine))
    };

    // The 64 on the ROMs the host chooses, with no controller thread or sound.
    private static C64DebugTarget C64() =>
        C64DebugTarget.Launch(new() { ["controllers"] = false, ["sound"] = "off" });

    // The Model 100 on the ROM built from the SDK's source, so the test needs no dump.
    private static Trs80Model100DebugTarget Model100() =>
        Trs80Model100DebugTarget.Launch(new() { ["roms"] = "sdk", ["sound"] = "off" });
}
