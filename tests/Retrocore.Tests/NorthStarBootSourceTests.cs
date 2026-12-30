// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using Retrocore.Machines.S100;
using Retrocore.Media.NorthStar;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of the boot PROM on North Star's single density disk controller: its bytes against the PROM's, and
///  its routines at work on an Altair. <see cref="NorthStarTests"/> boots North Star DOS and CP/M through it.
/// </summary>
/// <remarks>
///  <para>
///   The dump, <c>mds-a-boot.bin</c>, is in <c>RETROCORE_ALTAIR_ROMS</c>, <c>RETROCORE_ALTAIR_DISK</c> or the external test
///   data's <c>altair-disk</c> folder. The test that needs it is inconclusive without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class NorthStarBootSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "S100");

    /// <summary>
    ///  A launch's <c>sdkRoms</c> gives the source from the card's folder, from the Altair's beside it, or from the
    ///  folder that has both, and the Altair's own sources from the last two.
    /// </summary>
    [TestMethod]
    public void TheSourceIsFoundInAnyFolderOfTheLayout()
    {
        string all = Path.Join(AppContext.BaseDirectory, "Inputs");
        string source = Path.Join(Inputs, AltairSdkModules.NorthStarSource);
        foreach (string directory in (string[])[Inputs, Path.Join(all, "Altair"), all])
        {
            AltairSdkModules.SourceIn(directory, AltairSdkModules.NorthStarSource).Should().Be(source);
        }

        string dbl = Path.Join(all, "Altair", AltairSdkModules.DblSource);
        AltairSdkModules.SourceIn(Path.Join(all, "Altair"), AltairSdkModules.DblSource).Should().Be(dbl);
        AltairSdkModules.SourceIn(all, AltairSdkModules.DblSource).Should().Be(dbl);
    }

    /// <summary>
    ///  The source assembles to the PROM's bytes, by their SHA-256.
    /// </summary>
    [TestMethod]
    public void TheSourceMatchesThePromDigest() =>
        Convert.ToHexString(SHA256.HashData(Prom())).Should().Be("A856745148EFFB0D1E539DCE267940333254DF301897434D4C94A7F473BA0A3D");

    /// <summary>
    ///  With the dump present, the source is byte for byte the PROM.
    /// </summary>
    [TestMethod]
    public void TheSourceMatchesTheDump()
    {
        Prom().Should().Equal(AltairDiskTests.Dump(AltairDebugTarget.NorthStarDump));
    }

    /// <summary>
    ///  A launch without the dump builds the PROM, which boots a disk's sector 4 and maps to its source.
    /// </summary>
    [TestMethod]
    public void ALaunchBootsFromTheSource()
    {
        using AltairDebugTarget target = AltairDebugTarget.Launch(new JsonObject
        {
            ["diskController"] = "northStar",
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        });

        target.SdkCardProm.Should().BeTrue();
        target.ProgramCounter.Should().Be(NorthStarController.BootAddress);
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        long? transfer = debug.Resolve("Transfer", target);
        transfer.Should().Be(0xE91E, "the DOS calls it there");
        debug.Position(target, 0xE91E).Should().NotBeNull();

        byte[] image = Image();
        AltairMachine machine = target.Machine;
        Drive(machine).Insert(NorthStarDisk.Load(image), "disk.nsi", NorthStarDiskCodec.Name);
        RunTo(machine, Address("DosStart"), seconds: 10);
        Memory(machine, 0x2000, 256).Should().Equal(image[(4 * 256)..(5 * 256)]);
        machine.Processor.Registers.SP.Should().Be((ushort)Address("StackTop"));
    }

    /// <summary>
    ///  A head that may be anywhere goes out to track 0, and <c>Transfer</c> then reads sectors one after another from the
    ///  track asked for, leaving HL after the last byte and that track in <c>DriveTracks</c>.
    /// </summary>
    [TestMethod]
    public void TransferReadsSectorsFromATrack()
    {
        byte[] image = Image();
        AltairMachine machine = Machine(NorthStarDisk.Load(image));

        // With the head on track 3 and its track unknown, the PROM steps it out until the drive says track 0.
        IsZero(Transfer(machine, sectors: 1, track: 3, sector: 0, address: 0x3000)).Should().BeTrue();
        Drive(machine).Track.Should().Be(3);
        machine.Bus.Write(0x2000, 0x59);
        I8080Registers registers = Transfer(machine, sectors: 3, track: 7, sector: 5, address: 0x3000);
        IsZero(registers).Should().BeTrue();
        registers.HL.Should().Be(0x3300);
        Memory(machine, 0x3000, 3 * 256).Should().Equal(image[(75 * 256)..(78 * 256)]);
        machine.Bus.Peek(0x2000).Should().Be(7);
        machine.Bus.Peek(0x2003).Should().Be(1);
        Drive(machine).Track.Should().Be(7);

        // Out again, from a track that is known.
        IsZero(Transfer(machine, sectors: 1, track: 2, sector: 0, address: 0x3000)).Should().BeTrue();
        Drive(machine).Track.Should().Be(2);
        Memory(machine, 0x3000, 256).Should().Equal(image[(20 * 256)..(21 * 256)]);
    }

    /// <summary>
    ///  A sector whose check character is wrong ends <c>Transfer</c> with its error, and a boot after its tries.
    /// </summary>
    [TestMethod]
    public void AWrongCheckCharacterIsAnError()
    {
        NorthStarDisk disk = NorthStarDisk.Load(Image());
        byte[] recording = new byte[NorthStarDisk.RecordedBytes];
        disk.ReadRecording(0, 4, recording);
        recording[16 + 256] ^= 1;
        disk.WriteRecording(0, 4, recording);
        AltairMachine machine = Machine(disk);
        I8080Registers registers = Transfer(machine, sectors: 1, track: 0, sector: 4, address: 0x3000);
        IsZero(registers).Should().BeFalse();
        registers.A.Should().Be(2);

        machine.Processor.Registers = machine.Processor.Registers with { PC = NorthStarController.BootAddress };
        RunTo(machine, Address("Finish::GiveUp"), seconds: 20);
    }

    /// <summary>
    ///  A command to write goes to the DOS's code, and one to compare to its other, with what they need in the registers.
    /// </summary>
    /// <param name="command">The command.</param>
    /// <param name="entry">Where it goes.</param>
    [TestMethod]
    [DataRow(0, "DosWrite")]
    [DataRow(2, "DosVerify")]
    public void OtherCommandsGoToTheDos(int command, string entry)
    {
        AltairMachine machine = Machine(NorthStarDisk.Load(Image()));
        Call(machine, sectors: 2, track: 0, sector: 6, address: 0x3000, command);
        RunTo(machine, Address(entry), seconds: 10);
        I8080Registers registers = machine.Processor.Registers;
        registers.HL.Should().Be(0x3000);
        (registers.BC >> 8).Should().Be(6);
        machine.Bus.Peek((ushort)(registers.SP + 1)).Should().Be(2, "the count of sectors is on the stack");
    }

    private static AssemblyResult Assembly { get; } = AltairSdkModules.AssembleNorthStar(Inputs);

    private static byte[] Prom() => [.. Assembly.Sections[0].Bytes.Span];

    private static int Address(string name) => checked((int)Assembly.SymbolsWithHistoricalNames[name]);

    private static byte[] Image()
    {
        byte[] image = new byte[NorthStarDisk.ImageBytes];
        new Random(1977).NextBytes(image);
        return image;
    }

    private static AltairMachine Machine(NorthStarDisk disk)
    {
        NorthStarController card = new(Prom(), AltairTiming.ClockHertz);
        card.Drives[0].Insert(disk, "disk.nsi", NorthStarDiskCodec.Name);
        return new(new() { RamKilobytes = 56 }, roms: null, card);
    }

    private static NorthStarDrive Drive(AltairMachine machine) => machine.Bus.Card is NorthStarController card
        ? card.Drives[0]
        : throw new InvalidOperationException("The machine has no North Star controller.");

    private static byte[] Memory(AltairMachine machine, int address, int count) =>
        [.. Enumerable.Range(address, count).Select(at => machine.Bus.Peek((ushort)at))];

    private static bool IsZero(I8080Registers registers) => (registers.F & 0x40) != 0;

    // Reads sectors through Transfer, until it returns to an address nothing else runs at.
    private static I8080Registers Transfer(AltairMachine machine, int sectors, int track, int sector, int address)
    {
        Call(machine, sectors, track, sector, address, command: 1);
        RunTo(machine, 0x0100, seconds: 10);
        return machine.Processor.Registers;
    }

    private static void Call(AltairMachine machine, int sectors, int track, int sector, int address, int command)
    {
        machine.Bus.Write(0x1FFE, 0x00);
        machine.Bus.Write(0x1FFF, 0x01);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            A = (byte)sectors,
            BC = (ushort)((track << 8) | 1),
            DE = (ushort)((sector << 8) | command),
            HL = (ushort)address,
            SP = 0x1FFE,
            PC = (ushort)Address("Transfer")
        };
    }

    private static void RunTo(AltairMachine machine, int address, int seconds)
    {
        ulong cycles = 0;
        while (machine.Processor.Registers.PC != address && cycles < (ulong)seconds * AltairTiming.ClockHertz)
        {
            cycles += machine.StepInstruction().Cycles;
        }

        machine.Processor.Registers.PC.Should().Be((ushort)address);
    }
}
