// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The rule machines choose their ROMs by: <c>roms</c>, then <c>romDirectory</c>, the machine's
///  variable and the cache's folder for the dumps, else the SDK's build.
/// </summary>
[TestClass]
public sealed class LaunchRomsTests
{
    // The variables a test of the cache's folder sets and restores.
    private static readonly string[] s_variables = ["RETROCORE_CACHE", "RETROCORE_ATARI_ROMS", "RETROCORE_BBC_ROMS"];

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
            "test-roms/extract",
            directory => File.Exists(Path.Join(directory, "chip"))
                ? "dumps"
                : throw new ArgumentException("chip is missing"),
            () => "sdk",
            Path.Join(root, "cache"));
    }

    /// <summary>
    ///  The cache's folder is any path under the cache, such as a machine's set's folder, and a chip there that is
    ///  missing or cannot be read falls back to the SDK's build under <c>auto</c>, through <see cref="LaunchRoms.Load"/>.
    /// </summary>
    [TestMethod]
    public void FallsBackFromAChipTheCacheCannotLoad()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string variable = $"RETROCORE_TEST_ROMS_{Guid.NewGuid():N}";
        string cached = Path.Join(root, "test-roms", "mame", "set");
        Directory.CreateDirectory(cached);
        try
        {
            string chip = Path.Join(cached, "chip.bin");
            Choose("auto").Should().Be(("sdk", null), "the chip is missing");
            Action missing = () => Choose("dumps");
            missing.Should().Throw<ArgumentException>().WithMessage("chip.bin is missing; romDirectory needs the test set.");

            File.WriteAllBytes(chip, new byte[3]);
            Choose("auto").Should().Be(("sdk", null), "the chip is the wrong size");
            Action wrong = () => Choose("dumps");
            wrong.Should().Throw<ArgumentException>().WithMessage("romDirectory's chips cannot be read: chip.bin is 3 bytes.");

            // A size the ROMs' constructor refuses, and a folder that is not there, say what is wrong.
            Action refused = () => LaunchRoms.Load(WrongSize, "the test set");
            string size = "romDirectory's chips cannot be read: BASIC is 8,192 bytes.*";
            refused.Should().Throw<ArgumentException>().WithMessage(size);
            string gone = Path.Join(root, "gone");
            Action folder = () => LaunchRoms.Load(() => File.ReadAllBytes(Path.Join(gone, "chip.bin")), "the test set");
            folder.Should().Throw<ArgumentException>().WithMessage($"romDirectory's chips cannot be read: *{gone}*");

            File.WriteAllBytes(chip, new byte[2]);
            Choose("auto").Should().Be(("dumps", cached));
            LaunchRoms.Folder([], variable, "test-roms/mame/set", root).Should().Be(cached);
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }

        static string WrongSize() => throw new ArgumentException("BASIC is 8,192 bytes.", "basic");

        (string Roms, string? Directory) Choose(string roms) => LaunchRoms.Choose(
            new() { ["roms"] = roms },
            variable,
            "test-roms/mame/set",
            directory => LaunchRoms.Load(
                () => File.ReadAllBytes(Path.Join(directory, "chip.bin")) is { Length: 2 }
                    ? "dumps"
                    : throw new InvalidDataException("chip.bin is 3 bytes."),
                "the test set"),
            () => "sdk",
            root);
    }

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds the BBC Micro's and the Atari's ROMs from the SDK's sources, even with a
    ///  <c>romDirectory</c> that, holding no chips, refuses the launch without it, and the Machine view's ROM row says
    ///  so.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnTheBbcAndTheAtari()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action bbc = () => BbcDebugTarget.Launch(Args(empty)).Dispose();
            bbc.Should().Throw<ArgumentException>()
                .WithMessage("os12.rom is missing; romDirectory needs MAME's bbcb, saa5050 and bbc_acorn8271 sets.");

            Action noDisk = () => BbcDebugTarget.Launch(Args(empty, ("diskInterface", false))).Dispose();
            noDisk.Should().Throw<ArgumentException>().WithMessage("*romDirectory needs MAME's bbcb and saa5050 sets.");
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Args(empty, ("roms", "sdk"))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "rom").Should().Be("MOS 1.20, BASIC II, DNFS 1.20, from the SDK's sources");
            }

            Action atari = () => AtariDebugTarget.Launch(Args(empty)).Dispose();
            atari.Should().Throw<ArgumentException>().WithMessage("co12399b.rom is missing; romDirectory needs MAME's a800 set.");
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(empty, ("roms", "sdk"))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "rom").Should().Be(
                    "OS rev. B, floating point, Atari BASIC rev. C, from the SDK's sources");
            }
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  The BBC Micro's and the Atari's dumps are a whole set, which a named folder must hold: a chip it lacks, or one
    ///  of the wrong size, refuses the launch rather than mixing in the SDK's build. The 810's firmware, the drive's,
    ///  is found beside the dumps whatever <c>roms</c> says.
    /// </summary>
    [TestMethod]
    public void TakesWholeSetsOnTheBbcAndTheAtari()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string bbc = Path.Join(root, "bbc");
        string atari = Path.Join(root, "atari");
        string a800 = Path.Join(atari, "a800");
        Directory.CreateDirectory(Path.Join(bbc, "bbcb"));
        Directory.CreateDirectory(Path.Join(bbc, "saa5050"));
        Directory.CreateDirectory(a800);
        Directory.CreateDirectory(Path.Join(atari, "atari810"));
        try
        {
            // MAME's layout: the bbcb set's MOS and BASIC, and the SAA5050's own set; no DFS.
            File.WriteAllBytes(Path.Join(bbc, "bbcb", "os12.rom"), new byte[16384]);
            File.WriteAllBytes(Path.Join(bbc, "bbcb", "basic2.rom"), new byte[16384]);
            File.WriteAllBytes(Path.Join(bbc, "saa5050", "saa5050"), new byte[960]);
            Action dfs = () => BbcDebugTarget.Launch(Args(bbc)).Dispose();
            dfs.Should().Throw<ArgumentException>().WithMessage("dnfs120.rom is missing; romDirectory needs MAME's bbcb, saa5050 and bbc_acorn8271 sets.");
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Args(bbc, ("diskInterface", false))))
            {
                target.SdkRoms.Should().BeFalse("the folder holds the set without the DFS");
            }

            File.WriteAllBytes(Path.Join(bbc, "bbcb", "os12.rom"), new byte[100]);
            Action wrong = () => BbcDebugTarget.Launch(Args(bbc, ("diskInterface", false))).Dispose();
            wrong.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: A ROM in * is the wrong size: *");

            File.WriteAllBytes(Path.Join(a800, "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(a800, "co12499b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(a800, "co14599b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(atari, "atari810", "810rom_b.bin"), new byte[2048]);
            using (AtariDebugTarget target = AtariDebugTarget.Launch(
                Args(atari, ("basicCartridge", "none"), ("diskDrives", 1))))
            {
                target.SdkRoms.Should().BeFalse();
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. ?", "the 810's firmware is beside a800");
            }

            // roms sdk builds the machine's chips; the drive still finds its own.
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(atari, ("roms", "sdk"), ("diskDrives", 1))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. ?");
            }

            Action pal = () => AtariDebugTarget.Launch(Args(atari, ("video", "pal"))).Dispose();
            pal.Should().Throw<ArgumentException>().WithMessage("co15199.rom is missing; romDirectory needs MAME's a800pal set.");

            // A folder naming one set's own folder, as the tests' variable does, finds the other set beside it.
            string a800pal = Path.Join(atari, "a800pal");
            Directory.CreateDirectory(a800pal);
            File.WriteAllBytes(Path.Join(a800pal, "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(a800pal, "co15199.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(a800pal, "co15299.rom"), new byte[4096]);
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(a800, ("video", "pal"))))
            {
                target.SdkRoms.Should().BeFalse("a800pal is beside a800");
            }

            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(a800pal)))
            {
                target.SdkRoms.Should().BeFalse("a800 is beside a800pal, and an NTSC launch passes over the PAL chips");
            }

            // A folder that is not there is named.
            string none = Path.Join(root, "none");
            Action bbcNone = () => BbcDebugTarget.Launch(Args(none)).Dispose();
            Action atariNone = () => AtariDebugTarget.Launch(Args(none)).Dispose();
            string notThere = $"romDirectory's chips cannot be read: Could not find a part of the path '{none}'.";
            bbcNone.Should().Throw<ArgumentException>().WithMessage(notThere);
            atariNone.Should().Throw<ArgumentException>().WithMessage(notThere);

            File.WriteAllBytes(Path.Join(a800, "co14599b.rom"), new byte[100]);
            Action truncated = () => AtariDebugTarget.Launch(Args(atari)).Dispose();
            truncated.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: co14599b.rom is 100 bytes, not 4096.");
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  The cache's folder serves the sets it holds whole: the BBC Micro's without its DFS builds them all; the Atari's
    ///  OS without Atari BASIC runs with BASIC built, which the ROM row says of BASIC alone; and an 810 firmware there
    ///  of the wrong size is passed over for the build, though a folder the launch names refuses it.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void TheCachesFolderServesTheSetsItHolds()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string extract = Path.Join(root, "atari8-roms", "extract");
        Directory.CreateDirectory(Path.Join(extract, "a800"));
        Directory.CreateDirectory(Path.Join(extract, "atari810"));
        Directory.CreateDirectory(Path.Join(root, "bbc-roms", "extract", "bbcb"));
        string?[] saved = [.. s_variables.Select(Environment.GetEnvironmentVariable)];
        try
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", root);
            Environment.SetEnvironmentVariable("RETROCORE_ATARI_ROMS", value: null);
            Environment.SetEnvironmentVariable("RETROCORE_BBC_ROMS", value: null);

            File.WriteAllBytes(Path.Join(root, "bbc-roms", "extract", "bbcb", "os12.rom"), new byte[16384]);
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Quiet()))
            {
                target.SdkRoms.Should().BeTrue("the cache's folder holds only the MOS");
            }

            File.WriteAllBytes(Path.Join(extract, "a800", "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(extract, "a800", "co12499b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(extract, "a800", "co14599b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(extract, "atari810", "810rom_b.bin"), new byte[100]);
            File.WriteAllBytes(Path.Join(extract, "basic-revc.rom"), new byte[100]);
            JsonObject drive = new()
            {
                ["diskDrives"] = 1,
                ["sound"] = "off"
            };

            using (AtariDebugTarget target = AtariDebugTarget.Launch(drive))
            {
                target.SdkRoms.Should().BeFalse("the cache's folder holds the OS");
                Value(target.Hardware(), "rom").Should().Be("OS, floating point, Atari BASIC rev. C from the SDK's source");
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. C", "the cache's 810 chip is short");
                target.SdkBasic.Should().BeTrue("the cache's BASIC is short");
            }

            JsonObject sdk = new()
            {
                ["roms"] = "sdk",
                ["sound"] = "off"
            };

            using (AtariDebugTarget target = AtariDebugTarget.Launch(sdk))
            {
                Value(target.Hardware(), "rom").Should().Be(
                    "OS rev. B, floating point, Atari BASIC rev. C, from the SDK's sources");
            }

            Action named = () => AtariDebugTarget.Launch(Args(extract, ("diskDrives", 1))).Dispose();
            named.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: 810rom_b.bin is 100 bytes, not 2048.");

            Action namedBasic = () => AtariDebugTarget.Launch(Args(extract)).Dispose();
            namedBasic.Should().Throw<ArgumentException>().WithMessage("*: basic-revc.rom is 100 bytes, not 8192.");
        }
        finally
        {
            for (int index = 0; index < s_variables.Length; index++)
            {
                Environment.SetEnvironmentVariable(s_variables[index], saved[index]);
            }

            Directory.Delete(root, recursive: true);
        }
    }

    // A launch's arguments with the sound off.
    private static JsonObject Quiet() => new()
    {
        ["sound"] = "off"
    };

    // A launch's arguments with the sound off, on the dumps in a folder.
    private static JsonObject Args(string romDirectory, params (string Name, JsonNode Value)[] more)
    {
        JsonObject args = new()
        {
            ["romDirectory"] = romDirectory,
            ["sound"] = "off"
        };

        foreach ((string name, JsonNode value) in more) { args[name] = value; }
        return args;
    }

    private static string Value(IReadOnlyList<HardwareRow> rows, string id) => rows.Single(row => row.Id == id).Value;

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
