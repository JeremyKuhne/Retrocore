// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

public partial class Ti99RomTests
{
    private const string HfdcRom = "ti99_hfdc/hfdc_dsr.u34";

    /// <summary>
    ///  CorComp's and Myarc's disk controllers, each on its own DSR ROM, format disks in both densities, and TI BASIC
    ///  saves a program through them on a double-density disk and on TI's, loads it back and reads the catalog.
    ///  CorComp's double density has 18 sectors a track and Myarc's 16.
    /// </summary>
    /// <param name="dumps">The DSR ROM's chips, in address order.</param>
    /// <param name="sectorsPerTrack">The sectors a double-density track of the card has.</param>
    [TestMethod]
    [DataRow("ti99_ccdcc/ccdcc_v89.u3 ti99_ccdcc/ccdcc_v89.u4", 18)]
    [DataRow("ti99_ccfdc/ccfdc_v89mg.u1 ti99_ccfdc/ccfdc_v89mg.u2", 18)]
    [DataRow("ti99_ddcc1/ddcc1.u3", 16)]
    [DataRow(HfdcRom, 18)]
    public void DoubleDensityCardsFormatAndSave(string dumps, int sectorsPerTrack)
    {
        string[] chips = dumps.Split(' ');
        byte[] rom = ControllerRom(chips);
        Ti99DiskCard card = chips switch
        {
            [HfdcRom] => new Ti99HfdcController(rom),
            [_] => new Ti99MyarcController(rom),
            _ => new Ti99CorCompController(rom)
        };

        Ti99Machine machine = Launch([]).Machine;
        machine.Attach(new Ti99ExpansionBox(new Ti99MemoryExpansion(), card));
        machine.PowerOn();
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "1");
        machine.Run(4 * Second);
        Screen(machine).Should().Contain("TI BASIC READY");

        foreach (bool doubleDensity in new[] { true, false })
        {
            card.Insert(0, new());
            int perTrack = doubleDensity ? sectorsPerTrack : Ti99DiskFormat.SectorsPerTrack;
            Format(machine, doubleDensity).Should().Be((0, 80 * perTrack, perTrack));
            FloppyDisk formatted = card.Drives[0].Disk ?? throw new AssertFailedException("The drive is empty.");
            formatted.Cylinders.Should().Be(Ti99DiskFormat.Tracks);
            formatted.Sides.Should().Be(2);
            var last = formatted.Track(39, 1);
            last.Select(sector => (int)sector.Sector).Should().BeEquivalentTo(Enumerable.Range(0, perTrack));
            last.Should().OnlyContain(sector => sector.DoubleDensity == doubleDensity && !sector.CrcError);
        }

        // Formatting ends in a loop of its own, so BASIC starts again.
        machine.PowerOn();
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "1");
        machine.Run(4 * Second);
        foreach (int perTrack in new[] { sectorsPerTrack, Ti99DiskFormat.SectorsPerTrack })
        {
            byte[] image = FormattedDisk(perTrack, sides: 2);
            FloppyDisk disk = Ti99DiskFormat.Read(image);
            card.Insert(0, disk);
            Type(machine, $"NEW\r10 PRINT \"WITH {perTrack}\"\rSAVE DSK1.HELLO\rNEW\rOLD DSK1.HELLO\rRUN\r");
            machine.Run(Second);
            Screen(machine).Should().Contain($"WITH {perTrack}");

            Type(machine, "NEW\r10 OPEN #1:\"DSK1.\",INPUT ,INTERNAL,RELATIVE\r20 INPUT #1:A$,B,C,D\r");
            Type(machine, "30 PRINT A$;B;C;D\r40 IF A$<>\"\" THEN 20\rRUN\r");
            machine.Run(6 * Second);
            int sectors = 80 * perTrack;
            int total = card is Ti99HfdcController ? sectors : sectors - 2;

            // Myarc's later card counts the two sectors of the volume's own in the total. The last number, a program's
            // record length, is left out: Myarc's ROMs don't give the 0 CorComp's do.
            Screen(machine).Should().Contain($"TESTDISK 0  {total}  {sectors - 4}").And.Contain("HELLO 5  2  ");

            var saved = Ti99DiskFormat.Encode(disk);
            saved.Losses.Should().BeEmpty();
            saved.Bytes.Length.Should().Be(image.Length);
            Encoding.ASCII.GetString(saved.Bytes).Should().Contain($"WITH {perTrack}");
        }
    }

    /// <summary>
    ///  TI BASIC saves a program on a hard disk through Myarc's Hard and Floppy Disk Controller and its DSR ROM, loads
    ///  it back and reads the catalog, from a blank with allocation units of one sector and of two.
    /// </summary>
    /// <param name="cylinders">The disk's cylinders.</param>
    [TestMethod]
    [DataRow(153)]
    [DataRow(615)]
    public void HfdcSavesOnAHardDisk(int cylinders)
    {
        Ti99HfdcController card = new(ControllerRom([HfdcRom]));
        MemoryBlockDevice disk = new(Ti99HardDisk.CreateBlank(cylinders, "TESTDISK"), isReadOnly: false);
        card.HardDrives[0].Insert(disk);
        Ti99Machine machine = Launch([]).Machine;
        machine.Attach(new Ti99ExpansionBox(new Ti99MemoryExpansion(), card));
        machine.PowerOn();
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "1");
        machine.Run(4 * Second);
        Screen(machine).Should().Contain("TI BASIC READY");
        Type(machine, "10 PRINT \"FROM THE DISK\"\rSAVE WDS1.HELLO\r");
        machine.Run(4 * Second);
        Type(machine, "NEW\rOLD WDS1.HELLO\rRUN\r");
        machine.Run(4 * Second);
        Screen(machine).Should().Contain("FROM THE DISK");
        disk.IsDirty.Should().BeTrue();

        Type(machine, "NEW\r10 OPEN #1:\"WDS1.\",INPUT ,INTERNAL,RELATIVE\r20 INPUT #1:A$,B,C,D\r");
        Type(machine, "30 PRINT A$;B;C;D\r40 IF A$<>\"\" THEN 20\rRUN\r");
        machine.Run(6 * Second);
        Screen(machine).Should().Contain("TESTDISK 0  ").And.Contain("HELLO 5  ");
    }

    /// <summary>
    ///  Myarc's controller finds what Retrocore put on a hard disk, a file in more pieces than one descriptor record has
    ///  room for among it, and Retrocore reads what the controller then changes.
    /// </summary>
    /// <param name="kilobytes">What the disk holds, in allocation units of one sector or of two.</param>
    [TestMethod]
    [DataRow(1024)]
    [DataRow(19680)]
    public void HfdcReadsAHardDiskWrittenHere(int kilobytes)
    {
        const string Files = "GAMES/OLD";
        Ti99HardVolume volume = Ti99HardVolumeTests.InPieces(kilobytes);
        int unit = volume.Space?.UnitBytes ?? 0;
        volume = Read(volume.MakeDirectory("GAMES"));
        volume = Read(volume.MakeDirectory(Files));
        ConvertedFile program = TextConversion.FromLocal(volume.FileSystem, "HELLO.bas", "10 PRINT \"FROM OUTSIDE\"\n"u8.ToArray())
            ?? throw new AssertFailedException("The program does not convert.");

        volume = Read(volume.Write($"{Files}/HELLO", program.Contents, new(program.Type)));
        int records = 108 * unit / 128;
        byte[] log = Encoding.ASCII.GetBytes(string.Concat(Enumerable.Range(0, records).Select(record => $"RECORD {record}".PadRight(128))));
        volume = Read(volume.Write("GAMES/LOG", log, new("DIS/FIX 128")));
        VolumeCheck.Check(volume).Should().BeEmpty();

        Ti99HfdcController card = new(ControllerRom([HfdcRom]));
        MemoryBlockDevice disk = new(volume.WriteSector(0, volume.ReadSector(0)), isReadOnly: false);
        card.HardDrives[0].Insert(disk);
        Ti99Machine machine = Launch([]).Machine;
        machine.Attach(new Ti99ExpansionBox(new Ti99MemoryExpansion(), card));
        machine.PowerOn();
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "1");
        machine.Run(4 * Second);
        Type(machine, "OLD WDS1.GAMES.OLD.HELLO\rRUN\r");
        machine.Run(4 * Second);
        Screen(machine).Should().Contain("FROM OUTSIDE");

        // The last record is found by the second descriptor record, and then the first by the way back from it.
        Type(machine, "NEW\r10 OPEN #1:\"WDS1.GAMES.LOG\",RELATIVE,UPDATE,FIXED 128\r");
        Type(machine, $"20 INPUT #1,REC {records - 1}:A$\r30 INPUT #1,REC 0:B$\r40 PRINT A$:B$\r");
        Type(machine, $"50 PRINT #1,REC {records}:\"ONE MORE\"\r60 CLOSE #1\rRUN\r");
        machine.Run(6 * Second);
        Screen(machine).Should().Contain($"RECORD {records - 1} ").And.Contain("RECORD 0 ").And.Contain("DONE");
        Type(machine, "SAVE WDS1.GAMES.BYE\r");
        machine.Run(4 * Second);
        Type(machine, "DELETE \"WDS1.F001\"\r");
        machine.Run(4 * Second);

        byte[] image = new byte[kilobytes * 1024];
        for (uint block = 0; block < image.Length / 512; block++)
        {
            disk.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        Ti99HardVolume changed = Read(image);
        VolumeCheck.Check(changed).Should().BeEmpty();
        changed.List("GAMES").Select(file => (file.Name, file.Type)).Should().Equal(("OLD", "DIR"), ("BYE", "PROGRAM"), ("LOG", "DIS/FIX 128"));
        byte[] longer = changed.Read("GAMES/LOG");
        longer.AsSpan(0, log.Length).SequenceEqual(log).Should().BeTrue();
        Encoding.ASCII.GetString(longer, log.Length, 9).Should().Be("ONE MORE ");
        changed.List().Should().NotContain(file => file.Name == "F001");
        changed.Read("F003").Should().Equal(1);

        static Ti99HardVolume Read(byte[] image) =>
            MediaRecognizer.Read(image, ".img")[0].Volumes.Should().ContainSingle().Which.Should().BeOfType<Ti99HardVolume>().Subject;
    }

    /// <summary>
    ///  TI BASIC sets and reads the clock of Myarc's Hard and Floppy Disk Controller through its device, <c>TIME</c>.
    /// </summary>
    [TestMethod]
    public void HfdcKeepsTheTime()
    {
        Ti99HfdcController card = new(ControllerRom([HfdcRom]));
        DateTime now = new(1987, 12, 23, 17, 45, 6);
        card.Clock.Now = () => now;
        Ti99Machine machine = Launch([]).Machine;
        machine.Attach(new Ti99ExpansionBox(card));
        machine.PowerOn();
        machine.Run(4 * Second);
        Type(machine, " ");
        machine.Run(Second);
        Type(machine, "1");
        machine.Run(4 * Second);
        Type(machine, "10 OPEN #1:\"TIME\",INTERNAL,FIXED\r20 INPUT #1:A$,B$,C$,D$,E$,F$\r");
        Type(machine, "30 PRINT A$;B$;C$;D$;E$;F$\r40 CLOSE #1\rRUN\r");
        machine.Run(2 * Second);
        Screen(machine).Should().Contain("064517231287");

        Type(machine, "20 PRINT #1:\"01\",\"02\",\"03\",\"29\",\"02\",\"88\"\r30\rRUN\r");
        machine.Run(2 * Second);
        card.Clock.Time.Should().Be(new DateTime(1988, 2, 29, 3, 2, 1));
    }

    // A card's DSR ROM: its dump's, or without that the SDK's build of the same version.
    private static byte[] ControllerRom(string[] chips)
    {
        string[] paths = [.. chips.Select(chip => Path.Join(RomRoot, chip))];
        if (paths.All(File.Exists)) { return [.. paths.SelectMany(File.ReadAllBytes)]; }
        string source = Path.Join(Ti99SdkModules.SourceDirectory(directory: null), Ti99SdkModules.CorCompSource);
        return chips[0] switch
        {
            HfdcRom => Ti99SdkModules.BuildHfdc(),
            "ti99_ddcc1/ddcc1.u3" => Ti99SdkModules.BuildMyarc(),
            "ti99_ccfdc/ccfdc_v89mg.u1" =>
                Ti99SdkModules.AssembleCorComp(source, version: 1986).Sections[0].Bytes.ToArray(),
            _ => Ti99SdkModules.BuildCorComp()
        };
    }

    // Formats the disk in drive 1, 40 tracks on two sides, by the selected card's subprogram >11 (Disk Peripheral
    // Software Specification 2.0): the scratchpad gives it the drive, the tracks, a buffer in the video RAM, the density
    // and the sides, and takes its error, the disk's sectors and the sectors a track. The program goes in the 32K.
    private static (int Error, int Sectors, int SectorsPerTrack) Format(Ti99Machine machine, bool doubleDensity)
    {
        const ushort Program = 0xA000;
        Ti99ExpansionBox box = machine.ExpansionBox ?? throw new AssertFailedException("There's no expansion box.");
        ushort[] words =
        [
            0x0300, 0x0000,                         // LIMI 0
            0x02E0, 0x83E0,                         // LWPI >83E0
            0x020C, Ti99FloppyCard.CruAddress,      // LI   R12,>1100
            0x1D00,                                 // SBO  0
            0x06A0, Subprogram(box, 0x11),          // BL   @format
            0x1000,                                 // NOP, which the subprogram's return skips
            0x1E00,                                 // SBZ  0
            0x10FF                                  // JMP  $
        ];

        for (int word = 0; word < words.Length; word++)
        {
            box.WriteMemory((ushort)(Program + (2 * word)), (byte)(words[word] >> 8));
            box.WriteMemory((ushort)(Program + (2 * word) + 1), (byte)words[word]);
        }

        Span<byte> scratchpad = machine.Console.Bus.Ram;
        byte[] parameters = [1, Ti99DiskFormat.Tracks, 0x10, 0x00, (byte)(doubleDensity ? 2 : 1), 2];
        parameters.CopyTo(scratchpad[0x4C..]);
        machine.Console.Processor.Registers =
            machine.Console.Processor.Registers with { ProgramCounter = Program };

        int end = Program + (2 * (words.Length - 1));
        for (int second = 0; machine.Console.Processor.Registers.ProgramCounter != end; second++)
        {
            second.Should().BeLessThan(60, "formatting ends");
            machine.Run(Second);
        }

        return (scratchpad[0x50], (scratchpad[0x4A] << 8) | scratchpad[0x4B], scratchpad[0x4D]);
    }

    // The entry of a disk controller's subprogram with a one-byte name, from the list the word at >400A starts
    // (Technical Data D.4.2).
    private static ushort Subprogram(Ti99ExpansionBox box, byte name)
    {
        box.WriteCru(Ti99FloppyCard.CruAddress >> 1, value: true);
        try
        {
            for (int item = Word(0x400A); item != 0; item = Word(item))
            {
                if (Byte(item + 4) == 1 && Byte(item + 5) == name) { return Word(item + 2); }
            }
        }
        finally
        {
            box.WriteCru(Ti99FloppyCard.CruAddress >> 1, value: false);
        }

        throw new AssertFailedException($"The card has no subprogram >{name:X2}.");

        byte Byte(int address) => box.PeekMemory((ushort)address)
            ?? throw new AssertFailedException($"Nothing answers >{address:X4}.");

        ushort Word(int address) => (ushort)((Byte(address) << 8) | Byte(address + 1));
    }
}
