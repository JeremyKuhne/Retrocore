// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using Retrocore.LaunchBox;

namespace Retrocore.Tests;

/// <summary>
///  Tests what the LaunchBox plugin makes of LaunchBox's emulators.
/// </summary>
[TestClass]
public sealed class LaunchBoxTests
{
    private const string Program = @"D:\Retrocore\retrocore-desktop.exe";

    /// <summary>
    ///  Retrocore is added for every platform, and starts the games of those that had no emulator.
    /// </summary>
    [TestMethod]
    public void AddsRetrocoreBesideTheOthers()
    {
        LaunchBoxData data = new();
        LaunchBoxTestEmulator other = new() { Title = "Other", ApplicationPath = @"Emulators\other.exe" };
        other.Add("commodore 64").IsDefault = true;
        data.Emulators.Add(other);

        LaunchBoxEmulator.Set(data, Program).Should().Be(LaunchBoxEmulator.Platforms.Count);
        data.Saves.Should().Be(1);
        LaunchBoxTestEmulator added = data.Emulators.Should().HaveCount(2).And.Subject.Last();
        added.Title.Should().Be("Retrocore");
        added.ApplicationPath.Should().Be(Program);
        added.CommandLine.Should().Be("--launcher --fullscreen");
        added.ExitAutoHotkeyScript.Should().Contain("WinClose");
        added.Platform("Commodore 64").IsDefault.Should().BeFalse();
        added.Platform("Apple II").IsDefault.Should().BeTrue();
        added.Platform("Apple II").M3uDiscLoadEnabled.Should().BeTrue();
        added.Platform("Apple II").CommandLine.Should().Be("--launcher --fullscreen --model apple2-iie-enhanced");
        other.Platforms.Should().ContainSingle().Which.IsDefault.Should().BeTrue();
    }

    /// <summary>
    ///  A second time, only what is Retrocore's own is brought up to date.
    /// </summary>
    [TestMethod]
    public void KeepsWhatThePersonChanged()
    {
        LaunchBoxData data = new();
        LaunchBoxEmulator.Set(data, Program);
        LaunchBoxTestEmulator retrocore = data.Emulators.Single();
        retrocore.Title = "My Retrocore";
        retrocore.ApplicationPath = @"..\Retrocore\Retrocore-Desktop.exe";
        retrocore.ExitAutoHotkeyScript = "Mine";
        retrocore.Platform("Apple II").CommandLine = "--fullscreen --launcher --model apple2-iic";
        retrocore.Platform("Commodore 64").CommandLine = "--launcher --model old";
        retrocore.Platform("Atari ST").IsDefault = false;
        retrocore.Platforms.Remove(retrocore.Platform("Jupiter Ace"));

        LaunchBoxEmulator.Set(data, program: null).Should().Be(1);
        data.Emulators.Should().ContainSingle();
        retrocore.Title.Should().Be("My Retrocore");
        retrocore.ApplicationPath.Should().Be(@"..\Retrocore\Retrocore-Desktop.exe");
        retrocore.ExitAutoHotkeyScript.Should().Be("Mine");
        retrocore.Platform("Apple II").CommandLine.Should().Be("--fullscreen --launcher --model apple2-iic");
        retrocore.Platform("Commodore 64").CommandLine.Should().Be("--launcher --fullscreen --model c64");
        retrocore.Platform("Atari ST").IsDefault.Should().BeFalse();
        retrocore.Platforms.Should().HaveCount(LaunchBoxEmulator.Platforms.Count);
    }

    /// <summary>
    ///  Every machine that a platform's games start in is one there is.
    /// </summary>
    [TestMethod]
    public void NamesMachinesThereAre()
    {
        LaunchBoxEmulator.Platforms.Select(each => each.Platform).Should().OnlyHaveUniqueItems();
        LaunchBoxEmulator.Platforms.SelectMany(each => each.Models.Split(','))
            .Where(model => MachineCatalog.ById(model) is null)
            .Should()
            .BeEmpty();
    }
}
