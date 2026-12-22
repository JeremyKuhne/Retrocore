// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A on its own ROMs: MAME's <c>ti99_4a</c>, <c>ti99_fdc</c>, <c>ti99_rs232</c> and
///  <c>ti99_speech</c> sets, unzipped, each in its folder, and the cartridges in <c>cartridges</c>, in
///  <c>RETROCORE_TI99_ROMS</c> (the plans repository's <c>RetroCore/assets/ti99-roms/extract</c>). A test whose ROMs
///  are missing is inconclusive.
/// </summary>
[TestClass]
public class Ti99RomTests
{
    private const uint Second = 3_000_000;

    // TI BASIC keeps its characters above their codes in the screen's names; the ROM's own screens don't.
    private const int BasicOffset = 0x60;

    private static string RomRoot => Environment.GetEnvironmentVariable("RETROCORE_TI99_ROMS")
        ?? Path.Join(ExternalTestData.Root, "ti99-roms", "extract");

    /// <summary>
    ///  Every character types into TI BASIC as itself, and none is lost while BASIC takes in the line before it or runs
    ///  a program, which looks for the CLEAR key as it goes.
    /// </summary>
    [TestMethod]
    public void TypedLinesReachTiBasic()
    {
        Ti99Machine machine = Start();
        Screen(machine).Should().Contain("TI BASIC READY");
        Type(machine, "10 REM !\"#$%&'()*+,-./\r20 REM :;<=>?@[\\]^_`{|}~\r30 FOR I=1 TO 2000\r40 NEXT I\r");
        Type(machine, "50 INPUT B$\r60 INPUT A$\r70 PRINT A$&\"-OK\";2^3\rRUN\r\rTYPED EARLY\r");
        machine.Run(Second);
        string screen = Screen(machine);
        screen.Should().Contain(">10 REM !\"#$%&'()*+,-./ ");
        screen.Should().Contain(">20 REM :;<=>?@[\\]^_`{|}~ ");
        screen.Should().Contain("TYPED EARLY-OK 8");
    }

    /// <summary>
    ///  TI BASIC saves a program on a disk through the controller card's DSR, reads it back and reads the catalog, and
    ///  lists the program to the RS232 card.
    /// </summary>
    [TestMethod]
    public void TiBasicUsesTheDiskAndRs232Cards()
    {
        Ti99Machine machine = Start(
            ["ti99_fdc/fdc_dsr.u26", "ti99_fdc/fdc_dsr.u27", "ti99_rs232/rs232pio_dsr.u1"],
            new JsonObject
            {
                ["diskController"] = true,
                ["rs232Card"] = true
            });

        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, Ti99DiskFormat.Read(FormattedDisk()));
        List<byte> sent = [];
        machine.Rs232Cards[0].Ports[0].Transmitted = sent.Add;

        Type(machine, "10 PRINT \"FROM DISK\"\rSAVE DSK1.HELLO\rNEW\rOLD DSK1.HELLO\rRUN\rLIST \"RS232\"\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("FROM DISK");
        Encoding.ASCII.GetString([.. sent.Select(value => (byte)(value & 0x7F))])
            .Should().Contain("10 PRINT \"FROM DISK\"\r\n");

        // The catalog's records: the disk's name with its size and free sectors, then a file's type and sectors.
        Type(machine, "NEW\r10 OPEN #1:\"DSK1.\",INPUT ,INTERNAL,RELATIVE\r20 INPUT #1:A$,B,C,D\r");
        Type(machine, "30 PRINT A$;B;C;D\r40 IF A$<>\"\" THEN 20\rRUN\r");
        machine.Run(6 * Second);
        Screen(machine).Should().Contain("TESTDISK 0  358  356").And.Contain("HELLO 5  2  0");
    }

    /// <summary>
    ///  Extended BASIC speaks a word of the Speech Synthesizer's vocabulary, and uses the 32K memory expansion.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicSpeaksAndUsesTheMemoryExpansion()
    {
        string[] cartridge = ["cartridges/TIEXTC.BIN", "cartridges/TIEXTD.BIN", "cartridges/TIEXTG.BIN"];
        Ti99Machine machine = Start(
            ["ti99_speech/cd2325a.u2a", "ti99_speech/cd2326a.u2b", .. cartridge],
            new JsonObject
            {
                ["memoryExpansion"] = true,
                ["speech"] = true
            },
            chips => new Ti99Cartridge(chips[2], chips[3], chips[4]));

        Type(machine, "CALL INIT\rCALL LOAD(-24576,85)\rCALL PEEK(-24576,A)\rPRINT A\r");
        machine.Run(Second);
        Screen(machine).Should().Contain(" 85 ");

        Type(machine, "CALL SAY(\"HELLO\")");
        PeakAudioSink quiet = new();
        machine.Console.Audio.Sink = quiet;
        machine.Run(Second / 4);
        PeakAudioSink speaking = new();
        machine.Console.Audio.Sink = speaking;
        Type(machine, "\r");
        machine.Run(Second);
        speaking.Peak.Should().BeGreaterThan(quiet.Peak + 0.2f);
    }

    /// <summary>
    ///  Launches the machine and goes from its title screen into TI BASIC or, with one, the cartridge.
    /// </summary>
    private static Ti99Machine Start(
        string[]? dumps = null,
        JsonObject? args = null,
        Func<byte[][], Ti99Cartridge>? cartridge = null)
    {
        string[] console =
        [
            "ti99_4a/994a_rom_hb.u610", "ti99_4a/994a_rom_lb.u611",
            "ti99_4a/994a_grom0.u500", "ti99_4a/994a_grom1.u501", "ti99_4a/994a_grom2.u502"
        ];

        dumps ??= [];
        foreach (string dump in (string[])[.. console, .. dumps])
        {
            if (!File.Exists(Path.Join(RomRoot, dump)))
            {
                Assert.Inconclusive($"Set RETROCORE_TI99_ROMS to a folder with MAME's TI-99/4A sets ({dump}).");
            }
        }

        args ??= [];
        args["romDirectory"] = RomRoot;
        args["sound"] = "off";
        Ti99Machine machine = Ti99DebugTarget.Launch(args).Machine;
        if (cartridge is not null)
        {
            machine.Insert(cartridge([.. dumps.Select(dump => File.ReadAllBytes(Path.Join(RomRoot, dump)))]));
            machine.PowerOn();
        }

        machine.Run(4 * Second);
        Screen(machine, offset: 0).Should().Contain("READY-PRESS ANY KEY TO BEGIN");
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, cartridge is null ? "1" : "2");
        machine.Run(4 * Second);
        return machine;
    }

    private static void Type(Ti99Machine machine, string text)
    {
        foreach (char character in text)
        {
            machine.Console.Typing.Type(character).Should().BeTrue();
        }

        // A key takes about a sixth of a second, more after a line BASIC works on.
        for (int i = 0; machine.Console.Typing.Pending > 0; i++)
        {
            i.Should().BeLessThan(text.Length + 60, "the program takes the keys");
            machine.Run(Second);
        }
    }

    /// <summary>
    ///  The screen's text, its rows joined.
    /// </summary>
    private static string Screen(Ti99Machine machine, int offset = BasicOffset)
    {
        ReadOnlySpan<byte> memory = machine.Console.Bus.Video.Memory;
        int names = (machine.Console.Bus.Video.Registers[2] & 0x0F) << 10;
        char[] text = new char[24 * 32];
        for (int i = 0; i < text.Length; i++)
        {
            int code = memory[names + i] - offset;
            text[i] = code is >= ' ' and <= '~' ? (char)code : ' ';
        }

        return new string(text);
    }

    /// <summary>
    ///  An empty 90 KB disk, as the disk manager formats one: the volume information block, with sectors 0 and 1 in
    ///  use, and an empty directory.
    /// </summary>
    private static byte[] FormattedDisk()
    {
        const int Sectors = Ti99DiskFormat.Tracks * Ti99DiskFormat.SectorsPerTrack;
        byte[] image = new byte[Sectors * Ti99DiskFormat.SectorSize];
        "TESTDISK  "u8.CopyTo(image);
        image[10] = Sectors >> 8;
        image[11] = Sectors & 0xFF;
        image[12] = Ti99DiskFormat.SectorsPerTrack;
        "DSK "u8.CopyTo(image.AsSpan(13));
        image[17] = Ti99DiskFormat.Tracks;
        image[18] = 1;
        image[19] = 1;
        image[56] = 0b11;
        image.AsSpan(56 + (Sectors / 8), 200 - (Sectors / 8)).Fill(0xFF);
        return image;
    }
}
