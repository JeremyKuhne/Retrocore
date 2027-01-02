// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  What a launch says when the SDK beside the host has no source of a ROM, as <c>sdk/RomSources.props</c> can leave it out.
/// </summary>
[TestClass]
public sealed class MissingSourceTests
{
    private static string Absent(string name) => Path.Join(SdkModules.SdkDirectory, "Roms", "Absent", name);

    /// <summary>
    ///  Reading one of the SDK's files that isn't there says that there is no source; one elsewhere is a file not found.
    /// </summary>
    [TestMethod]
    public void OnlyTheSdksOwnFilesAreMissingSources()
    {
        Action text = () => SdkFiles.ReadAllText(Absent("Rom.asm"));
        text.Should().Throw<MissingSourceException>().Which.SdkName.Should().Be("Roms/Absent/Rom.asm");
        Action bytes = () => SdkFiles.ReadAllBytes(Absent("Rom.bin"));
        bytes.Should().Throw<MissingSourceException>().WithMessage("*no source of it (Roms/Absent/Rom.bin). Put the ROM's own file *");
        Action other = () => SdkFiles.ReadAllText(Path.Join(Path.GetTempPath(), $"{Guid.NewGuid():N}.asm"));
        other.Should().Throw<FileNotFoundException>().Which.Should().NotBeOfType<MissingSourceException>();

        SdkFiles.NoSource(Absent("Rom.asm"), "elsewhere").Should().BeOfType<MissingSourceException>();
        SdkFiles.NoSource(Path.Join(Path.GetTempPath(), "Rom.asm"), "elsewhere").Should().BeOfType<ArgumentException>()
            .Which.Message.Should().Be("elsewhere");
    }

    /// <summary>
    ///  A launch whose ROMs can't be built says where to put the dumps, and which the loader wants first; with
    ///  <c>roms</c> as <c>sdk</c>, it says to leave that out too.
    /// </summary>
    [TestMethod]
    public void ALaunchSaysWhichDumpsItNeedsAndWhereToPutThem()
    {
        string cache = Path.Join(Path.GetTempPath(), $"retrocore-none-{Guid.NewGuid():N}");
        string folder = Path.Join(cache, "test-roms", "extract");
        Message([]).Should().Be(
            "This copy of Retrocore has no source to build the machine's ROMs from (Roms/Absent/Rom.asm). Put their dumps in "
                + $"{folder}, or in a folder that romDirectory or RETROCORE_TEST_ROMS names. chip.bin is missing; romDirectory needs the test's set.");

        Message(new() { ["roms"] = "sdk" }).Should().StartWith("roms is sdk, but this copy of Retrocore has no source")
            .And.Contain("Leave roms out, and put their dumps in ");

        string Message(JsonObject args)
        {
            Action choose = () => LaunchRoms.Choose<string>(
                args,
                "RETROCORE_TEST_ROMS",
                "test-roms/extract",
                directory => LaunchRoms.Load<string>(() => throw new FileNotFoundException(message: null, Path.Join(directory, "chip.bin")), "the test's set"),
                () => SdkFiles.ReadAllText(Absent("Rom.asm")),
                cache);

            return choose.Should().Throw<MissingRomsException>().Which.Message;
        }
    }

    /// <summary>
    ///  The ROM library passes over the SDK for a ROM it has no source of, so the ROM is missing, with its name and hash.
    /// </summary>
    [TestMethod]
    public void TheLibraryPassesOverAnSdkWithoutTheSource()
    {
        RomSelector selector = new(RomCatalog.BuiltIn, roms: null, [new RomSdkSource(_ => throw new AssertFailedException("It was built."), has: _ => false)]);
        selector.Select("apple2-iie-enhanced").Missing().Should().StartWith("The Apple IIe is missing 3 ROMs.").And.Contain("SHA-256")
            .And.EndWith($"Looked in {RomSdkSource.DisplayName}.");

        Apple2DebugTarget.HasSources("apple2-iie/ef").Should().BeTrue();
        Apple2DebugTarget.HasSources("apple2-iie/ef", Path.Join(Path.GetTempPath(), "no-sdk")).Should().BeFalse();
        Apple2DebugTarget.HasSources("disk2-16/p5", Path.Join(Path.GetTempPath(), "no-sdk")).Should().BeFalse();
        foreach (RomEntry rom in RomCatalog.BuiltIn.Roms.Where(rom => rom.Sdk is not null))
        {
            RomSdkBuilds.HasSources(rom.Sdk ?? "").Should().BeTrue(rom.Id);
        }

        CommodoreSdkRoms.HasSources("c64/kernal-3", new() { C64 = "no-sdk" }).Should().BeFalse();
        CommodoreSdkRoms.HasSources("c1581/dos-2", new() { Drives = "no-sdk" }).Should().BeFalse();
    }

    /// <summary>
    ///  A test that fails for want of a ROM's source is told from one that fails for another reason.
    /// </summary>
    [TestMethod]
    public void TestsWithoutTheirSourceAreTold()
    {
        TestMethodAttribute.MissingSource(new AssertFailedException("launch failed: This copy of Retrocore has no source to build the machine's ROMs from (Roms/A.asm)."))
            .Should().StartWith("has no source to build");

        TestMethodAttribute.MissingSource(new AggregateException(new FileNotFoundException($"Could not find file '{Absent("Rom.asm")}'."))).Should().NotBeNull();
        TestMethodAttribute.MissingSource(new FileNotFoundException("Could not find file '/tmp/disk.dsk'.")).Should().BeNull();
        TestMethodAttribute.MissingSource(new AssertFailedException("Expected 1, but found 2.")).Should().BeNull();
    }
}
