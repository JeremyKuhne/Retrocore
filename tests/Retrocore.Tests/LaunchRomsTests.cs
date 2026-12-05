// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The rule the PET, the VIC-20 and the 64 choose their ROMs by: <c>roms</c>, then <c>romDirectory</c>, the machine's
///  variable and the cache's folder for the dumps, else the SDK's build.
/// </summary>
[TestClass]
public sealed class LaunchRomsTests
{
    /// <summary>
    ///  <c>auto</c> takes a named folder's dumps, else the cache's when they load, else the SDK's build; <c>sdk</c>
    ///  always builds; <c>dumps</c> refuses without them; and a named folder must hold them.
    /// </summary>
    [TestMethod]
    public void ChoosesDumpsOrTheSdk()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string variable = $"RETROCORE_TEST_ROMS_{Guid.NewGuid():N}";
        string named = Path.Join(root, "named");
        string cached = Path.Join(root, "cache", "test-roms", "extract");
        Directory.CreateDirectory(named);
        try
        {
            File.WriteAllText(Path.Join(named, "chip"), "");
            Choose([], root).Should().Be(("sdk", null), "no folder in the cache");
            Choose(new() { ["romDirectory"] = named }, root).Should().Be(("dumps", named));
            Choose(new() { ["romDirectory"] = "  " }, root).Should().Be(("sdk", null), "a blank romDirectory");
            Choose(new() { ["romDirectory"] = named, ["roms"] = "sdk" }, root).Should().Be(("sdk", null));

            Environment.SetEnvironmentVariable(variable, named);
            Choose([], root).Should().Be(("dumps", named), "the variable names them");
            Choose(new() { ["romDirectory"] = "" }, root).Should().Be(("dumps", named), "a blank romDirectory");
            Environment.SetEnvironmentVariable(variable, value: null);

            // The variable over the cache's folder, and roms over both.
            Directory.CreateDirectory(cached);
            File.WriteAllText(Path.Join(cached, "chip"), "");
            Environment.SetEnvironmentVariable(variable, named);
            Choose([], root).Should().Be(("dumps", named), "the variable before the cache");
            Choose(new() { ["roms"] = "dumps" }, root).Should().Be(("dumps", named));
            Choose(new() { ["roms"] = "sdk" }, root).Should().Be(("sdk", null));
            Environment.SetEnvironmentVariable(variable, value: null);
            File.Delete(Path.Join(cached, "chip"));

            // The cache's folder: its dumps when they load, else the SDK's build, which dumps refuses.
            Directory.CreateDirectory(cached);
            Choose([], root).Should().Be(("sdk", null), "the cache's folder holds no set");
            Action refused = () => Choose(new() { ["roms"] = "dumps" }, root);
            refused.Should().Throw<ArgumentException>().WithMessage("chip is missing");
            File.WriteAllText(Path.Join(cached, "chip"), "");
            Choose([], root).Should().Be(("dumps", cached));
            Choose(new() { ["roms"] = "dumps" }, root).Should().Be(("dumps", cached));
            Directory.Delete(Path.Join(root, "cache"), recursive: true);

            Action none = () => Choose(new() { ["roms"] = "dumps" }, root);
            string noDumps = $"roms is dumps, but there are none: set romDirectory or {variable}, *";
            none.Should().Throw<ArgumentException>().WithMessage(noDumps);
            Action missing = () => Choose(new() { ["romDirectory"] = root }, root);
            missing.Should().Throw<ArgumentException>().WithMessage("chip is missing");
            Action unknown = () => Choose(new() { ["roms"] = "rom" }, root);
            unknown.Should().Throw<ArgumentException>().WithMessage("roms must be auto, sdk or dumps.");
        }
        finally
        {
            Environment.SetEnvironmentVariable(variable, value: null);
            Directory.Delete(root, recursive: true);
        }

        // A folder with a file named chip holds the set; the SDK's build is the word sdk.
        (string Roms, string? Directory) Choose(JsonObject args, string root) => LaunchRoms.Choose(
            args,
            variable,
            "test-roms",
            directory => File.Exists(Path.Join(directory, "chip"))
                ? "dumps"
                : throw new ArgumentException("chip is missing"),
            () => "sdk",
            Path.Join(root, "cache"));
    }

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds each Commodore's ROMs from the SDK's sources, even with a <c>romDirectory</c> that,
    ///  holding no chips, refuses the launch without it, and the Machine view's ROM row says so.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnEachCommodore()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action pet = () => PetDebugTarget.Launch(Args(sdk: false)).Dispose();
            pet.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (PetDebugTarget target = PetDebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            Action vic20 = () => Vic20DebugTarget.Launch(Args(sdk: false)).Dispose();
            vic20.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (Vic20DebugTarget target = Vic20DebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            Action c64 = () => C64DebugTarget.Launch(Args(sdk: false)).Dispose();
            c64.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (C64DebugTarget target = C64DebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            JsonObject unknown = new() { ["roms"] = "mame", ["controllers"] = false };
            Action mame = () => C64DebugTarget.Launch(unknown).Dispose();
            mame.Should().Throw<ArgumentException>().WithMessage("roms must be auto, sdk or dumps.");
        }
        finally
        {
            Directory.Delete(empty);
        }

        JsonObject Args(bool sdk)
        {
            JsonObject args = new()
            {
                ["romDirectory"] = empty,
                ["controllers"] = false,
                ["diskUnits"] = new JsonArray()
            };

            if (sdk) { args["roms"] = "sdk"; }
            return args;
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }
}
