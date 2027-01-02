// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The debugger's monitors: a machine's video shown on a monochrome monitor lights each pixel in the phosphor's
///  color by its brightness.
/// </summary>
[TestClass]
public sealed class DebugScreensTests
{
    /// <summary>
    ///  Green lights the terminals' white fully green, leaves alpha alone, and dims blue as luma does.
    /// </summary>
    [TestMethod]
    public void MonochromeMonitorsLightThePhosphorByBrightness()
    {
        // The terminals' white and near-black, and a pure blue as the Apple III shows it.
        byte[] pixels = [240, 240, 240, 255, 16, 16, 16, 255, 0, 0, 255, 255];
        DebugScreens.Show(pixels, DebugScreens.Green);
        Assert.AreEqual<byte>(51, pixels[0]);
        Assert.AreEqual<byte>(255, pixels[1]);
        Assert.AreEqual<byte>(102, pixels[2]);
        Assert.AreEqual<byte>(255, pixels[3], "alpha is left alone");
        Assert.AreEqual<byte>(17, pixels[5], "the dark background glows faintly");
        Assert.AreEqual<byte>(30, pixels[9], "blue is dim on a monochrome monitor");
    }

    /// <summary>
    ///  White leaves the terminals' white and black as they are; color leaves every pixel alone.
    /// </summary>
    [TestMethod]
    public void WhiteLeavesTheTerminalsAsTheyAreAndColorLeavesEverything()
    {
        byte[] white = [240, 240, 240, 255, 16, 16, 16, 255];
        byte[] shown = [.. white];
        DebugScreens.Show(shown, DebugScreens.White);
        CollectionAssert.AreEqual(white, shown);

        byte[] colors = [255, 0, 0, 255, 0, 128, 255, 255];
        byte[] unchanged = [.. colors];
        DebugScreens.Show(unchanged, DebugScreens.Color);
        CollectionAssert.AreEqual(colors, unchanged);
    }

    /// <summary>
    ///  A machine without color refuses it, naming the monitors it has.
    /// </summary>
    [TestMethod]
    public void AMachineTakesOnlyItsOwnMonitors()
    {
        Assert.AreEqual(DebugScreens.Amber, DebugScreens.Require(DebugScreens.Amber, DebugScreens.Monochrome));
        ArgumentException error = Assert.ThrowsExactly<ArgumentException>(
            () => DebugScreens.Require(DebugScreens.Color, DebugScreens.Monochrome));

        Assert.AreEqual("screen must be green, white or amber on this machine.", error.Message);

        // Only a IIe takes an RGB card.
        Assert.AreEqual(DebugScreens.Rgb, DebugScreens.Require(DebugScreens.Rgb, DebugScreens.Apple2Rgb));
        Assert.ThrowsExactly<ArgumentException>(() => DebugScreens.Require(DebugScreens.Rgb, DebugScreens.WithColor));
    }

    /// <summary>
    ///  Every monitor is described on every kind of machine, and the extension's display panel has the same words.
    /// </summary>
    [TestMethod]
    public void EveryMonitorIsDescribedAsTheExtensionDescribesIt()
    {
        string panel = File.ReadAllText(Path.Join(RepositoryRoot(), "extension", "src", "display.ts"));
        foreach (string machine in (string[])["apple2", "apple2gs", "apple3", "coco", "atari800", "ibmpc", "c128", "c64", "mac128k"])
        {
            foreach (IReadOnlyList<string> screens in (IReadOnlyList<string>[])
                [DebugScreens.Apple2Rgb, DebugScreens.CompositeFirst, DebugScreens.WithComposite, DebugScreens.WithTelevision, DebugScreens.WithColor, DebugScreens.Monochrome])
            {
                foreach (string screen in screens)
                {
                    string words = DebugScreens.Describe(machine, screen, screens);
                    Assert.AreNotEqual("", words, $"{screen} on {machine}");
                    StringAssert.Contains(panel, $"'{words}'", $"{screen} on {machine}");
                }
            }
        }
    }

    /// <summary>
    ///  An Apple IIgs's color monitor is named as the RGB one it is, and the extension's display panel has the same names.
    /// </summary>
    [TestMethod]
    public void MonitorsAreNamedAsTheExtensionNamesThem()
    {
        string panel = File.ReadAllText(Path.Join(RepositoryRoot(), "extension", "src", "display.ts"));
        foreach (string screen in DebugScreens.Apple2Rgb)
        {
            string name = DebugScreens.DisplayName("apple2", screen);
            StringAssert.Contains(panel, $"{screen}:'{name}'", screen);
            Assert.AreEqual(screen == DebugScreens.Color ? "Color RGB" : name, DebugScreens.DisplayName("apple2gs", screen));
        }

        StringAssert.Contains(panel, "machine==='apple2gs'&&name==='color'?screenNames.rgb:screenNames[name]");
        Assert.AreEqual("lcd", DebugScreens.DisplayName("trs80-model100", "lcd"));
    }

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository root was not found.");
    }
}
