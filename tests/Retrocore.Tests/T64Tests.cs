// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;
using Retrocore.Hosting;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  T64 directory and payload validation, and playback through the PET, VIC-20 and C64 kernals.
/// </summary>
[TestClass]
public sealed class T64Tests
{
    /// <summary>
    ///  A hand-authored three-entry archive has fixed input and pulse hashes: directory order differs from physical
    ///  order, a hole is skipped, padding is ignored and a CONV64 end is repaired only when impossible.
    /// </summary>
    /// <param name="validPlaceholder">Whether the first program validly ends at the CONV64 placeholder.</param>
    /// <param name="imageHash">The independently computed SHA-256 of the archive.</param>
    /// <param name="pulseHash">The independently computed SHA-256 of the pulse snapshot.</param>
    /// <param name="firstHash">The independently computed SHA-256 of the first program's pulses.</param>
    [TestMethod]
    [DataRow(false, "93281B0FAED3418500CA66CAC1887BC560FDEDF983BEF328D09192D1617C2B9C", "16868A82A914537F8A6EE9DB948101EECD8D8B666F236FEE352F9B46CA4C571E", "6F5791E9F02267B80EE0233AD5F5B12F853E4B9A2DBBB078F880C01EFDF488DD")]
    [DataRow(true, "28017CC62EB9804C5554FB7BCC6A2220B6DE816008D7502681FB328426FD86E3", "631756374EEA5CD3B64D7C14E6DC295783C9CFD211C62C07722B8E8DDE9FC7C8", "D3912731486DC46BDD7AA08B8CC5FF816427B494C3D7C0C99FBB8E092EFA55A0")]
    public void HandAuthoredMultiEntryAndConv64Vectors(bool validPlaceholder, string imageHash, string pulseHash, string firstHash)
    {
        byte[] image = OracleImage(validPlaceholder);
        Hash(image).Should().Be(imageHash);
        CommodoreTape tape = T64Format.Read(image);
        tape.Pulses.Count.Should().Be(125382);
        byte[] pulses = tape.Snapshot().Image.ToArray();
        Hash(pulses).Should().Be(pulseHash);
        const int programBytes = 41794 * 4;
        Hash(pulses.AsSpan(0, programBytes)).Should().Be(firstHash);
        Hash(pulses.AsSpan(programBytes, programBytes)).Should().Be("DDCDBC52994B3AE0C0515B0F1CEE1E00789D2302B16CD0FFA1B486F4ED2FCC9C");
        Hash(pulses.AsSpan(programBytes * 2, programBytes)).Should().Be("CA3836D7FDFE32840D705B06F0B9A04AE40ED788370FBA39A6B31CD6AEF78DC4");
    }

    /// <summary>
    ///  The C64's SDK kernal loads three programs in directory order from the checked-in vector and runs their bytes.
    /// </summary>
    [TestMethod]
    public void C64PlaysThreeHandAuthoredPrograms()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-t64-{Guid.NewGuid():N}.t64");
        try
        {
            File.WriteAllBytes(path, OracleImage());
            using C64DebugTarget target = C64DebugTarget.Launch(new()
            {
                ["cassette"] = path, ["roms"] = "sdk", ["sdkRoms"] = Path.Join(BasicNames.Inputs, "Pet", "C64"),
                ["controllers"] = false, ["sound"] = "off"
            });

            C64Machine machine = target.Machine;
            machine.Cassette.Info.Formats.Should().Contain("t64");
            machine.Cassette.Mode.Should().Be(TapeMode.Playing);
            C64MachineTests.RunToReady(machine).Should().Contain(line => line.StartsWith("READY.", StringComparison.Ordinal));
            (string Name, byte Letter)[] programs = [("FIRST", (byte)'A'), ("SECOND", (byte)'B'), ("THIRD", (byte)'C')];
            foreach ((string name, byte letter) in programs)
            {
                C64MachineTests.Type(machine, $"LOAD \"{name}\"\r");
                C64TapeTests.WaitForReady(machine);
                machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == $"FOUND {name}");
                Enumerable.Range(0x0801, 12).Select(at => machine.Bus.Peek((ushort)at)).Should().Equal(OracleProgram(letter));
                C64MachineTests.Type(machine, "RUN\r");
                machine.ReadTextScreen().Should().Contain(line => line.Trim() == new string((char)letter, 2));
            }
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  PRG types and legacy program markers play in directory order, not the physical order of the payloads.
    /// </summary>
    /// <param name="fileType">The second program's CBM file-type byte.</param>
    [TestMethod]
    [DataRow(0x01)]
    [DataRow(0x44)]
    [DataRow(0x82)]
    [DataRow(0xC2)]
    public void ReadsProgramsInDirectoryOrder(int fileType)
    {
        byte[] image = TapeImage(0x04);
        image[0x81] = (byte)fileType;
        CommodoreTape first = CommodoreTapeBuilder.FromProgram("FIRST", 0x0401, [0, 0]);
        CommodoreTape second = CommodoreTapeBuilder.FromProgram("SECOND", 0x0401, Program(0x04));
        T64Format.Read(image).Pulses.Should().Equal(first.Pulses.Concat(second.Pulses));
    }

    /// <summary>
    ///  A non-program entry in an otherwise valid archive cannot become a loadable program.
    /// </summary>
    /// <param name="fileType">The unsupported second file's CBM file-type byte.</param>
    [TestMethod]
    [DataRow(0x00)]
    [DataRow(0x81)]
    [DataRow(0x83)]
    [DataRow(0x84)]
    public void RefusesNonProgramEntries(int fileType)
    {
        byte[] image = TapeImage(0x04);
        image[0x81] = (byte)fileType;
        FluentActions.Invoking(() => T64Format.Read(image)).Should().Throw<InvalidDataException>()
            .WithMessage($"T64 entry 3 has unsupported CBM file type ${fileType:X2}; only programs can be played.");
    }

    /// <summary>
    ///  An impossible CONV64 end address can be repaired from the next physical payload, without changing file order.
    /// </summary>
    /// <param name="start">A start address that makes the placeholder length too large or empty.</param>
    [TestMethod]
    [DataRow(0x0401)]
    [DataRow(0xC3C6)]
    public void ReadsLegacyEndAddress(int start)
    {
        byte[] image = TapeImage(0x04);
        "C64S tape file"u8.CopyTo(image);
        image.AsSpan(14, 18).Clear();
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x82), (ushort)start);
        image[0x84] = 0xC6;
        image[0x85] = 0xC3;
        CommodoreTape first = CommodoreTapeBuilder.FromProgram("FIRST", 0x0401, [0, 0]);
        CommodoreTape second = CommodoreTapeBuilder.FromProgram("SECOND", (ushort)start, Program(0x04));
        T64Format.Read(image).Pulses.Should().Equal(first.Pulses.Concat(second.Pulses));
    }

    /// <summary>
    ///  Padding before the next payload or at EOF is not imported when a valid end address equals the CONV64 placeholder.
    /// </summary>
    /// <param name="final">Whether the program with padding is the final physical payload.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PreservesValidEndAddressWithPadding(bool final)
    {
        byte[] image = TapeImage(0x04);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(final ? 0x42 : 0x82), final ? (ushort)0xC3C4 : (ushort)0xC3BF);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(final ? 0x44 : 0x84), 0xC3C6);
        CommodoreTape first = CommodoreTapeBuilder.FromProgram("FIRST", final ? (ushort)0xC3C4 : (ushort)0x0401, [0, 0]);
        byte[] program = Program(0x04);
        CommodoreTape second = final
            ? CommodoreTapeBuilder.FromProgram("SECOND", 0x0401, program)
            : CommodoreTapeBuilder.FromProgram("SECOND", 0xC3BF, program.AsSpan(0, 7));

        T64Format.Read(image).Pulses.Should().Equal(first.Pulses.Concat(second.Pulses));
    }

    /// <summary>
    ///  Legacy single-file images can omit directory counts. The actual entry must still be valid.
    /// </summary>
    /// <param name="slots">The directory capacity in the header.</param>
    /// <param name="used">The used entry count in the header.</param>
    [TestMethod]
    [DataRow(1, 0)]
    [DataRow(0, 1)]
    [DataRow(0, 0)]
    public void ReadsSingleProgramWithMissingCounts(int slots, int used)
    {
        byte[] image = TapeImage(0x04)[..0x62];
        image[0x22] = (byte)slots;
        image[0x24] = (byte)used;
        image[0x48] = 0x60;
        CommodoreTape expected = CommodoreTapeBuilder.FromProgram("FIRST", 0x0401, [0, 0]);
        T64Format.Read(image).Pulses.Should().Equal(expected.Pulses);
    }

    /// <summary>
    ///  A program ending at $FFFF encodes an exclusive end of zero.
    /// </summary>
    [TestMethod]
    public void ReadsProgramAtTheTopOfMemory()
    {
        byte[] image = TapeImage(0x04);
        ReadOnlySpan<byte> addresses = [0xFE, 0xFF, 0, 0];
        addresses.CopyTo(image.AsSpan(0x42));
        CommodoreTape first = CommodoreTapeBuilder.FromProgram("FIRST", 0xFFFE, [0, 0]);
        CommodoreTape second = CommodoreTapeBuilder.FromProgram("SECOND", 0x0401, Program(0x04));
        T64Format.Read(image).Pulses.Should().Equal(first.Pulses.Concat(second.Pulses));
    }

    /// <summary>
    ///  Rejects malformed directory or program metadata instead of mounting a partial tape.
    /// </summary>
    /// <param name="offset">The position of the changed byte.</param>
    /// <param name="value">The value that breaks the image.</param>
    /// <param name="message">The expected diagnostic.</param>
    [TestMethod]
    [DataRow(0x22, 6, "*truncated directory*")]
    [DataRow(0x24, 3, "*used entry count*")]
    [DataRow(0x48, 0x40, "*outside the program data*")]
    [DataRow(0x4B, 0x80, "*outside the program data*")]
    [DataRow(0x84, 0x0E, "*invalid or truncated program*")]
    [DataRow(0x44, 0x08, "*invalid or truncated program*")]
    [DataRow(0x80, 3, "*not a normal tape file*")]
    public void RefusesInvalidImages(int offset, int value, string message)
    {
        byte[] image = TapeImage(0x04);
        image[offset] = (byte)value;
        FluentActions.Invoking(() => T64Format.Read(image)).Should().Throw<InvalidDataException>().WithMessage(message);
    }

    /// <summary>
    ///  An archive that expands to exactly the pulse limit is accepted; one more program byte is refused.
    /// </summary>
    /// <param name="extraBytes">The bytes beyond the archive that fills the limit.</param>
    [TestMethod]
    [DataRow(0)]
    [DataRow(1)]
    public void ChecksTapeExpansionAtThePulseLimit(int extraBytes)
    {
        const ushort files = 24;
        const int standardLength = 16_443;
        // Each file contributes 41,314 framing pulses plus 40 per program byte.
        int lastLength = standardLength + 10 + extraBytes;
        const int directoryEnd = 64 + (32 * files);
        byte[] image = new byte[directoryEnd + ((files - 1) * standardLength) + lastLength];
        "C64 tape image file"u8.CopyTo(image);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x22), files);
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(0x24), files);
        for (int i = 0; i < files; i++)
        {
            Span<byte> entry = image.AsSpan(64 + (32 * i), 32);
            entry[0] = 1;
            entry[1] = 0x82;
            int length = i == files - 1 ? lastLength : standardLength;
            BinaryPrimitives.WriteUInt16LittleEndian(entry[4..], (ushort)length);
            BinaryPrimitives.WriteInt32LittleEndian(entry[8..], directoryEnd + (i * standardLength));
        }

        if (extraBytes == 0)
        {
            T64Format.Read(image).Pulses.Count.Should().Be(16 * 1024 * 1024);
        }
        else
        {
            FluentActions.Invoking(() => T64Format.Read(image)).Should().Throw<InvalidDataException>()
                .WithMessage("*too much program data*");
        }
    }

    /// <summary>
    ///  Launch and live insert mount T64s with PLAY down. The real kernal reads both entries from the same tape,
    ///  and a bad replacement does not dislodge it or make the source archive writable.
    /// </summary>
    /// <param name="device">The device in which the tape is mounted.</param>
    /// <param name="page">The high byte of BASIC's load address.</param>
    [TestMethod]
    [DataRow("cassette2", 0x04)]
    [DataRow("cassette", 0x10)]
    public void CassettePlaysBothPrograms(string device, int page)
    {
        string work = Directory.CreateTempSubdirectory("retrocore-t64").FullName;
        string path = Path.Join(work, "programs.T64");
        string malformed = Path.Join(work, "bad.t64");
        string saved = Path.Join(work, "programs.tap");
        byte[] image = TapeImage((byte)page);
        try
        {
            File.WriteAllBytes(path, image);
            File.WriteAllBytes(malformed, image[..0x20]);
            bool pet = device == "cassette2";
            IDebugTarget target = pet ? PetDebugTarget.Launch(new() { [device] = path }) : Vic20DebugTarget.Launch([]);
            CommodoreDatasette deck = target.Devices.Installed.OfType<CommodoreDatasette>().Single(candidate => candidate.Id == device);
            if (!pet) { target.Devices.DeviceAction(deck, "insert", new() { ["path"] = path }); }

            deck.Info.Formats.Should().Contain("t64");
            deck.Info.SaveFormats.Should().Equal("tap", "wav");
            deck.Mode.Should().Be(TapeMode.Playing);
            deck.Media.Should().Be(new MediaState(path, "T64", WriteProtected: false, Changed: false));
            JsonObject configuration = MachineConfiguration.Capture(target);
            target.Devices.DeviceAction(deck, "eject", []);
            MachineConfiguration.Restore(target, configuration).Should().BeEmpty();
            deck.Media.Should().Be(new MediaState(path, "T64", WriteProtected: false, Changed: false));
            deck.Mode.Should().Be(TapeMode.Playing);

            CommodoreTape tape = deck.Tape ?? throw new InvalidOperationException("The T64 did not mount.");
            Action replace = () => target.Devices.DeviceAction(deck, "insert", new() { ["path"] = malformed });
            replace.Should().Throw<InvalidDataException>().WithMessage("*complete T64 header*");

            JsonObject mount = configuration.Object("media")?.Object(device)
                ?? throw new InvalidOperationException("The cassette mount was not captured.");

            mount["path"] = malformed;
            MachineConfiguration.Restore(target, configuration).Should().ContainSingle(problem =>
                problem.Contains("complete T64 header", StringComparison.Ordinal));

            deck.Tape.Should().BeSameAs(tape);

            if (target is PetDebugTarget petTarget)
            {
                PetMachine machine = petTarget.Machine;
                PetMachineTests.RunToReady(machine);
                PetMachineTests.Type(machine, "LOAD \"FIRST\",2\r");
                PetTapeTests.WaitForReady(machine, MediaSpeed.Normal);
                machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND FIRST");

                PetMachineTests.Type(machine, "LOAD \"SECOND\",2\r");
                PetTapeTests.WaitForReady(machine, MediaSpeed.Normal);
                machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND SECOND");
            }
            else if (target is Vic20DebugTarget vicTarget)
            {
                Vic20Machine machine = vicTarget.Machine;
                Vic20MachineTests.RunToReady(machine);
                Vic20MachineTests.Type(machine, "LOAD \"FIRST\"\r");
                Vic20TapeTests.WaitForReady(machine, MediaSpeed.Normal);
                machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND FIRST");

                Vic20MachineTests.Type(machine, "LOAD \"SECOND\"\r");
                Vic20TapeTests.WaitForReady(machine, MediaSpeed.Normal);
                machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND SECOND");
            }

            int address = (page << 8) | 1;
            byte[] program = Program((byte)page);
            Enumerable.Range(address, program.Length).Select(at => target.Processor.Peek((ushort)at))
                .Should().Equal(program);

            tape.Record(tape.Pulses.Count, 352);
            JsonObject? Act(string action, JsonObject args) =>
                MediaActions.Device(deck, action, args, (what, with) => target.Devices.DeviceAction(deck, what, with));

            Act("eject", new() { ["supportsRetrocoreMedia"] = true }).String("outcome").Should().Be("changed");
            deck.Tape.Should().BeSameAs(tape);
            JsonObject? discarded = Act("eject", new() { ["discard"] = true });
            discarded.String("outcome").Should().Be("discarded");
            deck.Tape.Should().BeNull();
            Act("undo", new() { ["medium"] = discarded.String("undo") }).String("outcome").Should().Be("undone");
            deck.Tape.Should().BeSameAs(tape);

            MediaActions.Save(deck, []).String("outcome").Should().Be("readOnly");
            MediaActions.Save(deck, new() { ["path"] = saved }).String("outcome").Should().Be("saved");
            TapFormat.Read(File.ReadAllBytes(saved)).Pulses.Should().Equal(tape.Pulses);
            File.ReadAllBytes(path).Should().Equal(image);

            configuration = MachineConfiguration.Capture(target);
            target.Devices.DeviceAction(deck, "eject", []);
            MachineConfiguration.Restore(target, configuration).Should().BeEmpty();
            deck.Media.Should().Be(new MediaState(saved, "TAP", WriteProtected: false, Changed: false));
            deck.Tape?.Pulses.Should().Equal(tape.Pulses);
        }
        finally
        {
            File.Delete(saved);
            File.Delete(malformed);
            File.Delete(path);
            Directory.Delete(work);
        }
    }

    /// <summary>
    ///  The independently produced VICE autostart tapes load through the original kernals to the bytes in the
    ///  corresponding PRGs. The external files are not redistributed; playback uses a private copy of the verified
    ///  tape so the cache cannot change between verification and launch.
    /// </summary>
    /// <param name="machineId">The machine and fixture name.</param>
    [TestMethod]
    [DataRow("pet")]
    [DataRow("vic20")]
    [DataRow("c64")]
    public void ViceAutostartTapeLoads(string machineId)
    {
        string folder = Environment.GetEnvironmentVariable("RETROCORE_VICE_T64") ?? Path.Join(ExternalTestData.Root, "vice-t64");
        string fixture = Path.Join(folder, $"autostart-{machineId}-none");
        if (!File.Exists(fixture + ".t64") || !File.Exists(fixture + ".prg"))
        {
            Assert.Inconclusive("Set RETROCORE_VICE_T64 to a folder containing VICE's pinned PET, VIC-20 or C64 autostart T64 and PRG files.");
        }

        string cachePath = fixture + ".t64";
        (string tapePin, string prgPin) = machineId switch
        {
            "pet" => ("e8107d62520b6fdb062fef47c07da5c20283a547", "708882b50509c7e472210ec18afb670dd0fccdcb"),
            "vic20" => ("7879f5d4a0a3d378262881e19ca7b93ef778d5c0", "039b5162bc072f7efaec9b0efdd3df2ebc32c26c"),
            "c64" => ("eb01f3e82583e787d8afbf77819ec5d3862d831b", "e99bcf154cddb6849e368eee9a2fd8cd09324230"),
            _ => throw new ArgumentOutOfRangeException(nameof(machineId)),
        };

        byte[] prg = ExternalTestData.ReadGitBlob(fixture + ".prg", prgPin);
        DirectoryInfo work = Directory.CreateTempSubdirectory("retrocore-vice-t64");
        try
        {
            string path = PrivateVerifiedTape(cachePath, tapePin, work.FullName);
            IDebugTarget target;
            if (machineId == "pet")
            {
                PetDebugTarget pet = PetDebugTarget.Launch(new() { ["cassette1"] = path });
                target = pet;
                PetMachineTests.RunToReady(pet.Machine);
                PetMachineTests.Type(pet.Machine, "LOAD\r");
                PetTapeTests.WaitForReady(pet.Machine, MediaSpeed.Normal);
                pet.Machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND AUTOSTART-PET-NO");
            }
            else if (machineId == "vic20")
            {
                Vic20DebugTarget vic = Vic20DebugTarget.Launch(new() { ["cassette"] = path, ["ramExpansion"] = "8k" });
                target = vic;
                Vic20MachineTests.RunToReady(vic.Machine);
                Vic20MachineTests.Type(vic.Machine, "LOAD\r");
                Vic20TapeTests.WaitForReady(vic.Machine, MediaSpeed.Normal);
                vic.Machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND AUTOSTART-VIC20-");
            }
            else
            {
                C64DebugTarget c64 = C64DebugTarget.Launch(new()
                {
                    ["cassette"] = path, ["roms"] = "sdk", ["sdkRoms"] = Path.Join(BasicNames.Inputs, "Pet", "C64"),
                    ["controllers"] = false, ["sound"] = "off"
                });

                target = c64;
                C64MachineTests.RunToReady(c64.Machine);
                C64MachineTests.Type(c64.Machine, "LOAD\r");
                C64TapeTests.WaitForReady(c64.Machine);
                c64.Machine.ReadTextScreen().Should().Contain(line => line.TrimEnd() == "FOUND AUTOSTART-C64-NO");
            }

            int address = BinaryPrimitives.ReadUInt16LittleEndian(prg);
            Enumerable.Range(address, prg.Length - 2).Select(at => target.Processor.Peek((ushort)at))
                .Should().Equal(prg[2..]);
        }
        finally
        {
            work.Delete(recursive: true);
        }
    }

    /// <summary>
    ///  A verified tape copy stays unchanged if the cache file is replaced after verification.
    /// </summary>
    [TestMethod]
    public void VerifiedTapeCopyIsIndependentOfMutableCache()
    {
        DirectoryInfo work = Directory.CreateTempSubdirectory("retrocore-t64-copy");
        try
        {
            string source = Path.Join(work.FullName, "source.t64");
            string folder = Directory.CreateDirectory(Path.Join(work.FullName, "private")).FullName;
            byte[] expected = "hello\n"u8.ToArray();
            File.WriteAllBytes(source, expected);
            string copy = PrivateVerifiedTape(source, "ce013625030ba8dba906f756967f9e9ca394464a", folder);
            copy.Should().NotBe(source);
            File.WriteAllBytes(source, "changed"u8.ToArray());
            File.ReadAllBytes(copy).Should().Equal(expected);
        }
        finally
        {
            work.Delete(recursive: true);
        }
    }

    private static byte[] Program(byte page) => [0x0B, page, 0x0A, 0, 0x99, 0x22, 0x48, 0x49, 0x22, 0, 0, 0];

    private static byte[] OracleProgram(byte letter) => [0x0B, 0x08, 0x0A, 0, 0x99, 0x22, letter, letter, 0x22, 0, 0, 0];

    private static string PrivateVerifiedTape(string source, string pin, string folder)
    {
        byte[] verified = ExternalTestData.ReadGitBlob(source, pin);
        string copy = Path.Join(folder, Path.GetFileName(source));
        File.WriteAllBytes(copy, verified);
        return copy;
    }

    // Directory order: FIRST, hole, SECOND, THIRD. Physical order: THIRD, FIRST, SECOND. SECOND's fixed CONV64 end
    // is impossible and is repaired from EOF; FIRST can instead end validly at that same value without taking padding.
    private static byte[] OracleImage(bool validPlaceholder = false)
    {
        byte[] image = new byte[0xEC];
        "C64S tape image file"u8.CopyTo(image);
        ReadOnlySpan<byte> directory = [1, 1, 4, 0, 3, 0];
        directory.CopyTo(image.AsSpan(0x20));
        image.AsSpan(0x28, 24).Fill(0x20);
        "ORACLE TAPE"u8.CopyTo(image.AsSpan(0x28));
        Entry(image.AsSpan(0x40, 32), 0x82, "FIRST"u8, validPlaceholder ? (ushort)0xC3BA : (ushort)0x0801,
            validPlaceholder ? (ushort)0xC3C6 : (ushort)0x080D, 0xD0);

        Entry(image.AsSpan(0x80, 32), 0x01, "SECOND"u8, 0x0801, 0xC3C6, 0xE0);
        Entry(image.AsSpan(0xA0, 32), 0xC2, "THIRD"u8, 0x0801, 0x080D, 0xC0);
        OracleProgram((byte)'C').CopyTo(image, 0xC0);
        ReadOnlySpan<byte> thirdPadding = [0xDE, 0xAD, 0xBE, 0xEF];
        thirdPadding.CopyTo(image.AsSpan(0xCC));
        OracleProgram((byte)'A').CopyTo(image, 0xD0);
        ReadOnlySpan<byte> firstPadding = [0x10, 0x20, 0x30, 0x40];
        firstPadding.CopyTo(image.AsSpan(0xDC));
        OracleProgram((byte)'B').CopyTo(image, 0xE0);
        return image;

        static void Entry(Span<byte> record, byte type, ReadOnlySpan<byte> name, ushort start, ushort end, uint offset)
        {
            record[0] = 1;
            record[1] = type;
            BinaryPrimitives.WriteUInt16LittleEndian(record[2..], start);
            BinaryPrimitives.WriteUInt16LittleEndian(record[4..], end);
            BinaryPrimitives.WriteUInt32LittleEndian(record[8..], offset);
            record[16..].Fill(0x20);
            name.CopyTo(record[16..]);
        }
    }

    private static string Hash(ReadOnlySpan<byte> bytes) => Convert.ToHexString(SHA256.HashData(bytes));

    /// <summary>
    ///  Creates a two-program T64 fixture with directory order different from payload order.
    /// </summary>
    /// <param name="page">The high byte of BASIC's load address.</param>
    /// <returns>The T64 image bytes.</returns>
    internal static byte[] TapeImage(byte page)
    {
        byte[] image = new byte[0xB0];
        "C64S tape image file"u8.CopyTo(image);
        // Three directory slots, with a hole between the two files. SECOND's payload is stored first.
        ReadOnlySpan<byte> directory = [0x01, 0x01, 3, 0, 2, 0];
        directory.CopyTo(image.AsSpan(0x20));
        ReadOnlySpan<byte> first = [1, 0x82, 1, page, 3, page, 0, 0, 0xAC, 0, 0, 0];
        first.CopyTo(image.AsSpan(0x40));
        "FIRST           "u8.CopyTo(image.AsSpan(0x50));
        ReadOnlySpan<byte> second = [1, 1, 1, page, 0x0D, page, 0, 0, 0xA0, 0, 0, 0];
        second.CopyTo(image.AsSpan(0x80));
        "SECOND          "u8.CopyTo(image.AsSpan(0x90));
        Program(page).CopyTo(image.AsSpan(0xA0));
        image[0xAE] = 0xFF;
        image[0xAF] = 0xFF;
        return image;
    }
}
