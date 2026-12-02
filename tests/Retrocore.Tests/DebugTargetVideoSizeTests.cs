// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The frame size the Desktop reads from a debug target without JSON is the one its display state gives.
/// </summary>
[TestClass]
public class DebugTargetVideoSizeTests
{
    /// <summary>
    ///  Each target's <see cref="IDebugTarget.VideoSize"/>, the CoCo 3's and the SoftCard's among them, is its display
    ///  state's video width and height, and its rendered frame is that size.
    /// </summary>
    /// <param name="machine">The target to launch.</param>
    [TestMethod]
    [DataRow("altair")]
    [DataRow("apple1")]
    [DataRow("apple2")]
    [DataRow("apple3")]
    [DataRow("atari")]
    [DataRow("bbc")]
    [DataRow("c64")]
    [DataRow("coco")]
    [DataRow("coco3")]
    [DataRow("kaypro")]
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
            // The SoftCard's target is the Apple II's coprocessor, which shows the Apple's display.
            IDebugTarget? target = machine == "softcard" ? launched.Coprocessor : launched;
            target.Should().NotBeNull();
            JsonObject? video = target.DisplayState(running: true)["video"] as JsonObject;
            (int width, int height) = target.VideoSize;
            width.Should().Be(video?["width"]?.GetValue<int>());
            height.Should().Be(video?["height"]?.GetValue<int>());
            width.Should().BePositive();
            height.Should().BePositive();
            target.RenderVideo().Length.Should().Be(width * height * 4);
        }
        finally
        {
            (launched as IDisposable)?.Dispose();
        }
    }

    private static IDebugTarget Launch(string machine) => machine switch
    {
        "altair" => AltairDebugTarget.Launch([]),
        "apple1" => Apple1DebugTarget.Launch([]),
        "apple2" => Apple2DebugTarget.Launch(new() { ["sound"] = "off" }),
        "apple3" => Apple3DebugTarget.Launch(new() { ["sound"] = "off" }),
        "atari" => AtariDebugTarget.Launch([]),
        "bbc" => BbcDebugTarget.Launch([]),
        "c64" => C64(),
        "coco" => CocoDebugTarget.Launch([]),
        "coco3" => CocoDebugTarget.Launch(new() { ["model"] = "coco3" }),
        "kaypro" => KayproDebugTarget.Launch([]),
        "pet" => PetDebugTarget.Launch([]),
        "softcard" => Apple2DebugTarget.Launch(new() { ["sound"] = "off", ["softCard"] = 4 }),
        "trs80" => Trs80DebugTarget.Launch([]),
        "trs80model2" => Trs80Model2DebugTarget.Launch([]),
        "trs80model3" => Trs80Model3DebugTarget.Launch([]),
        "trs80model100" => Model100(),
        "vic20" => Vic20DebugTarget.Launch([]),
        _ => throw new ArgumentException(machine, nameof(machine))
    };

    // The 64 needs MAME's c64 set; without it the test is inconclusive.
    private static C64DebugTarget C64()
    {
        C64MachineTests.Machine();
        return C64DebugTarget.Launch(new()
        {
            ["romDirectory"] = C64MachineTests.RomRoot,
            ["controllers"] = false,
            ["sound"] = "off"
        });
    }

    // The Model 100 needs its ROM, which isn't part of Retrocore; without it the test is inconclusive.
    private static Trs80Model100DebugTarget Model100()
    {
        string rom = Path.Join(Path.GetTempPath(), $"retrocore-m100-{Guid.NewGuid():N}.bin");
        File.WriteAllBytes(rom, Trs80Model100RomTests.Rom("m100.bin"));
        try
        {
            return Trs80Model100DebugTarget.Launch(new() { ["rom"] = rom, ["sound"] = "off" });
        }
        finally
        {
            File.Delete(rom);
        }
    }
}
