// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's sources for the 128's ROMs: so far the character ROM, 390059-01, BASIC 7.0, the Z80 BIOS, the
///  screen editor, the kernal and the monitor, and the DOS
///  of the 1571 and the 1581.
/// </summary>
/// <remarks>
///  <para>
///   Digests pin each build, so no ROM is needed. With the dumps (see <see cref="C128MachineTests"/>), a build that
///   differs names its first different byte.
///  </para>
/// </remarks>
[TestClass]
public sealed class C128RomSourceTests
{
    private const string CharactersDigest = "F08D8F525B44F5CBB3F5776739FCDFF737886E1813F1EB7A20AEDB128DB1D4A8";

    private const string Z80BiosDigest = "39C7656B326E4AD724FF4B50C995CB3B2B8FF9ED3BB2B4D277EB0ECD3CAC062F";

    private const string Monitor02Digest = "F3CDD1B3C5C7D81C4978AAD988D2DAD7CAFE87032F7DB7DF3BD81A2128415895";

    private const string Monitor04Digest = "8C377DA290F9BC30ECA9F2451A6EBA582E8E6271AF52DFB0EF85B38B5EB8DC75";

    private const string ScreenEditor03Digest = "994E5341250C550F23A59911B2C6B563DFDFCE870AC705218835AD8A2A746515";

    private const string ScreenEditor05Digest = "4279A680451FF7DC250F9AF4776786F5477B4044304859125F1FA7A812C49339";

    private const string Kernal03Digest = "4FC38830A6AC38EAB17702007EEE1CE03CE6A240FC73A0B68EE6D8BF4D724B55";

    private const string Kernal05Digest = "7BD5202D1B8FC7D9CDF778666E642C888459CD53B061DAFF80173FCFBB21188E";

    private const string Basic02Digest = "4FAB01CF33EB773528FCD04806EC5BBEA9CD0D58B5E62A7B16C6E706F3D7D9C9";

    private const string Basic04Digest = "0AFFB21968498E81413DB363BFF2A40C458F1DB828F2D8318107F482CE9EB25E";

    private const string Dos03Digest = "EFDFF580D42D707ABFF236A5D6D1187D0FA6860970E9CD674B82806991ED03B1";

    private const string Dos05Digest = "1FD73459B54A72A737609A879C283645ACC37835DE2C121633153DB9FAC81D45";

    private const string Dos1581Early = "C4F79A344E3289522B6EA6D87BABA2B8998CF2CAF4B62EDB0734DE82092BE650";

    private const string Dos1581Late = "8F689277F36BE357F5F105E6E606C35C42E73C581CDEEC14B58F31850DFBCFCB";

    private static string Sources => Path.Join(BasicNames.Inputs, "Commodore", "C128");

    private static string DriveSources => Path.Join(BasicNames.Inputs, "Commodore", "Serial");

    private static string SixtyFourSources => Path.Join(BasicNames.Inputs, "Commodore", "C64");

    /// <summary>
    ///  The SDK ROM and its cached image both let the off machine recognize BASIC 7.0.
    /// </summary>
    [TestMethod]
    public void OffMachineRebuildKeepsBasic7Symbols()
    {
        JsonObject configuration = new()
        {
            ["machine"] = "c128",
            ["roms"] = "sdk"
        };

        for (int build = 0; build < 2; build++)
        {
            using C128DebugTarget target = (C128DebugTarget)OffMachine.Build(configuration);
            Assert.IsTrue(target.HasBasicSource, $"BASIC 7.0 symbols for build {build + 1}");
        }
    }

    /// <summary>
    ///  The character ROM builds byte-identically to 390059-01.
    /// </summary>
    [TestMethod]
    public void CharactersMatchTheChip()
    {
        byte[] image = C128SdkModules.AssembleCharacters(Sources);
        image.Length.Should().Be(0x2000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == CharactersDigest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomDirectory, "390059-01.u18");
        if (File.Exists(chip))
        {
            because = $"the first difference is at ${image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip)):X4}";
        }

        hash.Should().Be(CharactersDigest, because);
    }

    /// <summary>
    ///  The Z80 BIOS builds byte-identically to <c>$D000-$DFFF</c> of the kernal chip, the same in 318020-03 and -05.
    /// </summary>
    [TestMethod]
    public void Z80BiosMatchesTheChip()
    {
        byte[] image = C128SdkModules.AssembleZ80Bios(Sources);
        image.Length.Should().Be(0x1000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == Z80BiosDigest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        foreach (string revision in (string[])["318020-03.u35", "318020-05.u35"])
        {
            string chip = Path.Join(C128MachineTests.RomDirectory, revision);
            if (File.Exists(chip))
            {
                because = $"the first difference is at ${image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip).AsSpan(0x1000, 0x1000)):X4}";
                break;
            }
        }

        hash.Should().Be(Z80BiosDigest, because);
    }

    /// <summary>
    ///  Both revisions of the kernal chip carry the same Z80 BIOS.
    /// </summary>
    [TestMethod]
    public void BothRevisionsShareTheZ80Bios()
    {
        string early = Path.Join(C128MachineTests.RomDirectory, "318020-03.u35");
        string late = Path.Join(C128MachineTests.RomDirectory, "318020-05.u35");
        if (!File.Exists(early) || !File.Exists(late))
        {
            Assert.Inconclusive("Set RETROCORE_C128_ROMS to a folder with MAME's c128 set unzipped as c128.");
        }

        byte[] image = C128SdkModules.AssembleZ80Bios(Sources);
        File.ReadAllBytes(early).AsSpan(0x1000, 0x1000).SequenceEqual(image).Should().BeTrue("318020-03 carries it");
        File.ReadAllBytes(late).AsSpan(0x1000, 0x1000).SequenceEqual(image).Should().BeTrue("318020-05 carries it");
    }

    /// <summary>
    ///  Each revision of the monitor builds byte-identically to the last 4K of its chip, 318019-02 or -04.
    /// </summary>
    /// <param name="revision">The chip's revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(2, Monitor02Digest)]
    [DataRow(4, Monitor04Digest)]
    public void MonitorMatchesTheChip(int revision, string digest)
    {
        byte[] image = C128SdkModules.AssembleMonitor(Sources, revision);
        image.Length.Should().Be(0x1000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomDirectory, $"318019-0{revision}.u34");
        if (File.Exists(chip))
        {
            int first = image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip).AsSpan(0x3000, 0x1000));
            because = $"the first difference is at ${0xB000 + first:X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  The two revisions differ only in the unused space from <c>$BFC0</c> on.
    /// </summary>
    [TestMethod]
    public void MonitorRevisionsDifferOnlyAtTheEnd()
    {
        byte[] early = C128SdkModules.AssembleMonitor(Sources, 2);
        byte[] late = C128SdkModules.AssembleMonitor(Sources, 4);
        early.AsSpan(0, 0xFC0).SequenceEqual(late.AsSpan(0, 0xFC0)).Should().BeTrue("the monitor's code is the same");
        early.AsSpan(0xFC0).SequenceEqual(late.AsSpan(0xFC0)).Should().BeFalse("-04 adds a copyright notice");
    }

    /// <summary>
    ///  Each revision of the screen editor builds byte-identically to the first 4K of its chip, 318020-03 or -05.
    /// </summary>
    /// <param name="revision">The chip's revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(3, ScreenEditor03Digest)]
    [DataRow(5, ScreenEditor05Digest)]
    public void ScreenEditorMatchesTheChip(int revision, string digest)
    {
        byte[] image = C128SdkModules.AssembleScreenEditor(Sources, revision);
        image.Length.Should().Be(0x1000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomDirectory, $"318020-0{revision}.u35");
        if (File.Exists(chip))
        {
            int first = image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip).AsSpan(0, 0x1000));
            because = $"the first difference is at ${0xC000 + first:X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  The two revisions differ only in the jump at <c>$C6CA</c> to -05's patch and in the unused space from
    ///  <c>$CF00</c> on, which holds -05's patches and copyright notice.
    /// </summary>
    [TestMethod]
    public void ScreenEditorRevisionsDifferOnlyInThePatches()
    {
        byte[] early = C128SdkModules.AssembleScreenEditor(Sources, 3);
        byte[] late = C128SdkModules.AssembleScreenEditor(Sources, 5);
        early.AsSpan(0, 0x6CA).SequenceEqual(late.AsSpan(0, 0x6CA)).Should().BeTrue();
        early.AsSpan(0x6CD, 0xF00 - 0x6CD).SequenceEqual(late.AsSpan(0x6CD, 0xF00 - 0x6CD)).Should().BeTrue();
        late.AsSpan(0x6CA, 3).ToArray().Should().Equal(0x4C, 0x00, 0xCF);
    }

    /// <summary>
    ///  Each revision of the kernal builds byte-identically to the last 8K of its chip, 318020-03 or -05.
    /// </summary>
    /// <param name="revision">The chip's revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(3, Kernal03Digest)]
    [DataRow(5, Kernal05Digest)]
    public void KernalMatchesTheChip(int revision, string digest)
    {
        byte[] image = C128SdkModules.AssembleKernal(Sources, revision);
        image.Length.Should().Be(0x2000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomDirectory, $"318020-0{revision}.u35");
        if (File.Exists(chip))
        {
            int first = image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip).AsSpan(0x2000, 0x2000));
            because = $"the first difference is at ${0xE000 + first:X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  The two revisions differ in 79 bytes: the calls -05 sends to its patches, the VDC's PAL value, the rewritten
    ///  RS-232 open test, CAPS LOCK's Q, the patches at <c>$FC40</c>, DMA_CALL's jump table entry and the version.
    /// </summary>
    [TestMethod]
    public void KernalRevisionsDifferOnlyInTheFixes()
    {
        byte[] early = C128SdkModules.AssembleKernal(Sources, 3);
        byte[] late = C128SdkModules.AssembleKernal(Sources, 5);
        int[] differences = [.. Enumerable.Range(0, 0x2000).Where(index => early[index] != late[index])];
        differences.Length.Should().Be(79);
        differences.Where(index => index is >= 0x1C40 and < 0x1C74).Should().HaveCount(52, "-05's patches are new");
        early.AsSpan(0x1C40, 0x34).ToArray().Should().OnlyContain(value => value == 0xFF);
        early[0x1F80].Should().Be(0);
        late[0x1F80].Should().Be(1);
        late.AsSpan(0x1F50, 3).ToArray().Should().Equal(0x4C, 0x80, 0xCF);
    }

    /// <summary>
    ///  Each revision of BASIC builds byte-identically to its chips: all of 318018 and the first 12K of 318019, -02 or
    ///  -04.
    /// </summary>
    /// <param name="revision">The chips' revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(2, Basic02Digest)]
    [DataRow(4, Basic04Digest)]
    public void BasicMatchesTheChips(int revision, string digest)
    {
        byte[] image = C128SdkModules.AssembleBasic(Sources, revision);
        image.Length.Should().Be(0x7000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chips (without their dumps the first different byte can't be named)";
        string low = Path.Join(C128MachineTests.RomDirectory, $"318018-0{revision}.u33");
        string high = Path.Join(C128MachineTests.RomDirectory, $"318019-0{revision}.u34");
        if (File.Exists(low) && File.Exists(high))
        {
            byte[] chips = [.. File.ReadAllBytes(low), .. File.ReadAllBytes(high).AsSpan(0, 0x3000)];
            because = $"the first difference is at ${0x4000 + image.AsSpan().CommonPrefixLength(chips):X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  -04's changes stay in place: the two revisions differ in 267 bytes, -04's patch areas at <c>$7E82</c> and
    ///  <c>$AA6E</c> are blank in -02, and -04 alone has the lower chip's notice, signature and revision byte.
    /// </summary>
    [TestMethod]
    public void BasicRevisionsDifferOnlyInTheFixes()
    {
        byte[] early = C128SdkModules.AssembleBasic(Sources, 2);
        byte[] late = C128SdkModules.AssembleBasic(Sources, 4);
        Enumerable.Range(0, 0x7000).Count(index => early[index] != late[index]).Should().Be(267);
        early.AsSpan(0x3E82, 0x57).ToArray().Should().OnlyContain(value => value == 0xFF);
        early.AsSpan(0x6A6E, 0x13).ToArray().Should().OnlyContain(value => value == 0xFF);
        early.AsSpan(0x3FFC, 4).ToArray().Should().Equal(0xFF, 0xFF, 0x00, 0x4C);
        late.AsSpan(0x3FFC, 4).ToArray().Should().Equal(0xEF, 0x8D, 0x01, 0x61);
    }

    /// <summary>
    ///  The 128 starts from the SDK's builds alone, with no dumps, to BASIC 7.0's banner, the bytes free and
    ///  <c>READY.</c> on the 40-column screen, with either year's chips, and runs a line typed there.
    /// </summary>
    /// <param name="year">The chips' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void BootsFromTheSdkBuilds(int year)
    {
        C128Machine machine = new(C128SdkModules.BuildRoms(year, Sources, SixtyFourSources));
        bool ready = machine.RunUntil(static m => m.Cycles % 10_000 == 0 && C128MachineTests.Ready(m), 5_000_000);
        string screen = C128TapeTests.Screen(machine);
        Assert.IsTrue(ready, screen);
        StringAssert.Contains(screen, "COMMODORE BASIC V7.0");
        StringAssert.Contains(screen, "122365 BYTES FREE");

        C128TapeTests.Type(machine, "PRINT 6*7\r");
        machine.ReadTextScreen().Should().Contain(line => line.Trim() == "42");
    }

    /// <summary>
    ///  With the dumps, the SDK's builds of a year are each chip's bytes, C64 mode's 251913-01 included.
    /// </summary>
    /// <param name="year">The chips' year.</param>
    [TestMethod]
    [DataRow(1986)]
    [DataRow(1985)]
    public void SdkBuildsAreTheChips(int year)
    {
        if (!C128Roms.Files(year).All(file => File.Exists(Path.Join(C128MachineTests.RomDirectory, file))))
        {
            Assert.Inconclusive("Set RETROCORE_C128_ROMS to a folder with MAME's c128 set unzipped as c128.");
        }

        C128Roms chips = C128Roms.LoadFromDirectory(C128MachineTests.RomDirectory, year);
        C128Roms built = C128SdkModules.BuildRoms(year, Sources, SixtyFourSources);
        built.BasicLow.SequenceEqual(chips.BasicLow).Should().BeTrue("BASIC's low chip");
        built.BasicHigh.SequenceEqual(chips.BasicHigh).Should().BeTrue("BASIC's high chip, with the monitor");
        built.Kernal.SequenceEqual(chips.Kernal).Should().BeTrue("the kernal chip");
        built.Characters.SequenceEqual(chips.Characters).Should().BeTrue("the character ROM");
        built.C64.SequenceEqual(chips.C64).Should().BeTrue("C64 mode's chip");
    }

    /// <summary>
    ///  A 1571 on the SDK's build of either revision of its DOS, on a 128 on the SDK's builds, answers on channel 15
    ///  with the DOS's version, error 73.
    /// </summary>
    /// <param name="revision">310654's revision.</param>
    [TestMethod]
    [DataRow(5)]
    [DataRow(3)]
    public void DriveBootsFromTheSdkBuild(int revision)
    {
        C128Machine machine = new(C128SdkModules.BuildRoms(1986, Sources, SixtyFourSources));
        machine.AddDisk(C128SdkModules.BuildDriveRoms(revision, DriveSources));
        C128TapeTests.WaitForReady(machine);
        StringAssert.Contains(Cbm1571Tests.Answer(machine), "RESULT 73 CBM DOS V3.0 1571");
    }

    /// <summary>
    ///  Each revision of the 1571's DOS builds byte-identically to its chip, 310654-03 or -05.
    /// </summary>
    /// <param name="revision">The chip's revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(3, Dos03Digest)]
    [DataRow(5, Dos05Digest)]
    public void DosMatchesTheChip(int revision, string digest)
    {
        byte[] image = C128SdkModules.AssembleDos(DriveSources, revision);
        image.Length.Should().Be(0x8000);
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomRoot, "c1571", $"310654-0{revision}.u2");
        if (File.Exists(chip))
        {
            because = $"the first difference is at ${0x8000 + image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip)):X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  Each revision of the 1581's DOS builds byte-identically to its chip, 318045-01 or -02.
    /// </summary>
    /// <param name="revision">The chip's revision.</param>
    /// <param name="digest">The build's SHA-256.</param>
    [TestMethod]
    [DataRow(1, Dos1581Early)]
    [DataRow(2, Dos1581Late)]
    public void Dos1581MatchesTheChip(int revision, string digest)
    {
        byte[] image = Cbm1581Drives.BuildRoms(revision, DriveSources).Rom.ToArray();
        string hash = Convert.ToHexString(SHA256.HashData(image));
        if (hash == digest) { return; }

        string because = "the digest pins the chip (without its dump the first different byte can't be named)";
        string chip = Path.Join(C128MachineTests.RomRoot, "c1581", Cbm1581Roms.FileName(revision));
        if (File.Exists(chip))
        {
            because = $"the first difference is at ${0x8000 + image.AsSpan().CommonPrefixLength(File.ReadAllBytes(chip)):X4}";
        }

        hash.Should().Be(digest, because);
    }

    /// <summary>
    ///  -05's changes stay in place: the two revisions differ in 744 bytes, -05's patches at <c>$AA3F</c> and its
    ///  copyright and patches from <c>$C001</c> are blank in -03, and the signature at <c>$8000</c> and the checksum at
    ///  <c>$C000</c> differ.
    /// </summary>
    [TestMethod]
    public void DosRevisionsDifferOnlyInPlace()
    {
        byte[] early = C128SdkModules.AssembleDos(DriveSources, 3);
        byte[] late = C128SdkModules.AssembleDos(DriveSources, 5);
        Enumerable.Range(0, 0x8000).Count(index => early[index] != late[index]).Should().Be(744);
        early.AsSpan(0x2A3F, 0x171).ToArray().Should().OnlyContain(value => value == 0xFF);
        early.AsSpan(0x4001, 0x97).ToArray().Should().OnlyContain(value => value == 0xFF);
        early.AsSpan(0, 2).ToArray().Should().Equal(0x92, 0x25);
        late.AsSpan(0, 2).ToArray().Should().Equal(0xF2, 0x68);
        early[0x4000].Should().Be(0x42);
        late[0x4000].Should().Be(0x38);
    }

    /// <summary>
    ///  The first half is the 64's 901225-01, and the second differs from it only in the sixteen redrawn lowercase
    ///  letters of its second set and their reversed copies, and in that set's reversed @, whose sixth row,
    ///  <c>$1C05</c>, is the true reverse, <c>$9D</c>.
    /// </summary>
    [TestMethod]
    public void TheSecondHalfRedrawsOnlySixteenLetters()
    {
        byte[] image = C128SdkModules.AssembleCharacters(Sources);
        byte[] sixtyFour = C64SdkModules.AssembleCharacters(Path.Join(BasicNames.Inputs, "Commodore", "C64"));
        image.AsSpan(0, 0x1000).SequenceEqual(sixtyFour).Should().BeTrue("C64 mode's half is 901225-01");

        int[] redrawn = [.. "bcdefhijklmstuwy".Select(static letter => letter - 0x60)];
        for (int i = 0; i < 0x1000; i++)
        {
            int code = (i >> 3) & 0x7F;
            bool letter = (i & 0x800) != 0 && redrawn.Contains(code);
            if (i == 0xC05)
            {
                image[0x1000 + i].Should().Be((byte)~image[0x1805], "the second set's reversed @ is a true reverse");
            }
            else if (!letter)
            {
                image[0x1000 + i].Should().Be(sixtyFour[i], $"${0x1000 + i:X4} is the 64's");
            }
        }
    }
}
