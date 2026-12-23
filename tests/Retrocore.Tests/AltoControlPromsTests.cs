// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoControlProms"/>: the control board's logic PROMs built from the manual's tables, checked bit for
///  bit against committed SHA-256s of the dumps always, and against the dumped files when <c>RETROCORE_ALTO_ROMS</c>
///  names them; and read back through the engine's lookups, against sections 3.4's and 8.4's tables.
/// </summary>
[TestClass]
public class AltoControlPromsTests
{
    // The SHA-256s of the Alto II XM dump's files.
    private const string DispatchSha256 = "fd3fcebde7b9c71a636270e77a52b7b6f491ff0faef471d04d37b35e9c6d6264";
    private const string TaskCounterSha256 = "fa300f453dfd06c31e8076ed0f5a96679c184317cadb6692d10cc3742565c5e9";
    private const string Sw1kSha256 = "a96a70cc44e2e588ae06dcb6a3f77d3db4e16aea0bc4b8609d0a4a0448a1958e";
    private const string Sw2kSha256 = "b517c62dc041c402097a2c59612b56db772f76c37cdff07f8be7fedb3bec6f8e";
    private const string Sw3kSha256 = "ea3974271ca4ba35618f19db12121f9f17620487299315b009fc2714bcbfd804";
    private const string RamControlSha256 = "7c7e38ae1934df67d3380d3ccb73d0035754f86535c7085d0c978ca6e8a8b4bb";

    // The SHA-256s of the Alto I dump's files.
    private const string AltoIDispatchSha256 = "647c3aa42fff411ac6defdfed78f8038920d8345b17615fe7ced6e0ab82208a8";
    private const string AltoIRamControlSha256 = "7d5c976dc2e5b31712893a970a2d901fa5c61f2468d3a9722fd97b4d845f52b2";

    /// <summary>
    ///  The built PROMs are the dumps, bit for bit.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumpsHashes()
    {
        Sha256(AltoControlProms.Dispatch.ToArray()).Should().Be(DispatchSha256);
        Sha256(AltoControlProms.BuildTaskCounter()).Should().Be(TaskCounterSha256);
        Sha256(AltoControlProms.BuildBankSwitch(AltoControlStoreConfiguration.OneKRam)).Should().Be(Sw1kSha256);
        Sha256(AltoControlProms.BuildBankSwitch(AltoControlStoreConfiguration.TwoKRom)).Should().Be(Sw2kSha256);
        Sha256(AltoControlProms.BuildBankSwitch(AltoControlStoreConfiguration.ThreeKRam)).Should().Be(Sw3kSha256);
        Sha256(AltoControlProms.BuildRamControl()).Should().Be(RamControlSha256);
    }

    /// <summary>
    ///  The built PROMs are the dumped files.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumps()
    {
        string directory = AltoPromsTests.RomDirectory();
        AltoControlProms.Dispatch.ToArray().Should().Equal(Read(AltoControlProms.DispatchFile));
        AltoControlProms.BuildTaskCounter().Should().Equal(Read(AltoControlProms.TaskCounterFile));
        AltoControlProms.BuildRamControl().Should().Equal(Read(AltoControlProms.RamControlFile));
        foreach (AltoControlStoreConfiguration configuration in Enum.GetValues<AltoControlStoreConfiguration>())
        {
            AltoControlProms.BuildBankSwitch(configuration)
                .Should().Equal(Read(AltoControlProms.BankSwitchFile(configuration)), configuration.ToString());
        }

        // Socket 76 keeps the SW1K chip on this 2K ROM board (section 8.4).
        string sw1k = AltoControlProms.BankSwitchFile(AltoControlStoreConfiguration.OneKRam);
        Read("2KCTL.U76.BIN").Should().Equal(Read(sw1k));

        byte[] Read(string file) => File.ReadAllBytes(Path.Join(directory, file));
    }

    /// <summary>
    ///  The Alto I's PROMs are its dump: the dispatch with section 3.4's three words that the Alto II lost, the same
    ///  task counter, and the control RAM's control.
    /// </summary>
    [TestMethod]
    public void AltoIBuildsMatchTheDump()
    {
        Sha256(AltoControlProms.BuildAltoIDispatch()).Should().Be(AltoIDispatchSha256);
        Sha256(AltoControlProms.BuildAltoIRamControl()).Should().Be(AltoIRamControlSha256);

        string directory = Path.Join(AltoPromsTests.RomDirectory(), "..", "Alto_I_Firmware");
        AltoControlProms.BuildAltoIDispatch().Should().Equal(Read(AltoControlProms.AltoIDispatchFile));
        AltoControlProms.BuildTaskCounter().Should().Equal(Read(AltoControlProms.AltoITaskCounterFile));
        AltoControlProms.BuildAltoIRamControl().Should().Equal(Read(AltoControlProms.AltoIRamControlFile));

        byte[] Read(string file) => File.ReadAllBytes(Path.Join(directory, file));
    }

    /// <summary>
    ///  The task counter gives count + 1 on RDCT and the count, task c's starting address, on NEXT[6-9].
    /// </summary>
    [TestMethod]
    public void TaskCounterCounts()
    {
        byte[] prom = AltoControlProms.BuildTaskCounter();
        for (int count = 0; count < 16; count++)
        {
            int outputs = ~prom[count] & 0xFF;
            int rdct = ((outputs & 1) << 3) | ((outputs & 2) << 1) | ((outputs & 4) >> 1) | ((outputs & 8) >> 3);
            rdct.Should().Be((count + 1) & 0xF);
            (outputs >> 4).Should().Be(count);
        }

        prom.Skip(16).Should().AllBeEquivalentTo((byte)0);
    }

    /// <summary>
    ///  The dispatch PROM gives section 3.4's tables for every IR[1-7], but for ACSOURCE's IR[3-7] = 1, 3 and 4.
    /// </summary>
    /// <param name="instruction">The emulated instruction, octal.</param>
    /// <param name="idisp">IDISP's dispatch.</param>
    /// <param name="acSource">ACSOURCE's dispatch.</param>
    [TestMethod]
    [DataRow("004000", 1, 0)] // JSR
    [DataRow("016000", 3, 1)] // DSZ @
    [DataRow("020000", 4, 0)] // LDA
    [DataRow("042000", 5, 1)] // STA @
    [DataRow("060000", 1, 2)] // CYCLE
    [DataRow("060400", 0, 0xE)] // RAMTRAP: the table's 5.
    [DataRow("061000", 2, 3)] // The parameterless group.
    [DataRow("061400", 3, 0xE)] // RAMTRAP: the table's 6.
    [DataRow("062000", 4, 0xE)] // RAMTRAP: the table's 7.
    [DataRow("064400", 9, 4)] // JSRII
    [DataRow("065000", 0xA, 4)] // JSRIS
    [DataRow("063000", 0xE, 0xE)]
    [DataRow("067000", 6, 1)] // CONVERT
    [DataRow("070400", 0, 0xE)] // IR[4-7] = 1.
    [DataRow("077000", 6, 0xE)]
    [DataRow("077400", 0xF, 0xF)] // ROMTRAP, for Swat.
    public void DispatchFollowsTheTables(string instruction, int idisp, int acSource)
    {
        ushort ir = Convert.ToUInt16(instruction, 8);
        AltoControlProms.DispatchFor(AltoControlProms.Dispatch, acSource: false, ir).Should().Be(idisp);
        AltoControlProms.DispatchFor(AltoControlProms.Dispatch, acSource: true, ir).Should().Be(acSource);
    }

    /// <summary>
    ///  The bank switch PROMs give section 8.4's tables in the emulator, and keep other tasks in their bank.
    /// </summary>
    /// <param name="configuration">The control store's configuration.</param>
    /// <param name="current">The running bank.</param>
    /// <param name="n00">The bank for NEXT[1] = 0, NEXT[2] = 0.</param>
    /// <param name="n01">The bank for NEXT[1] = 0, NEXT[2] = 1.</param>
    /// <param name="n10">The bank for NEXT[1] = 1, NEXT[2] = 0.</param>
    /// <param name="n11">The bank for NEXT[1] = 1, NEXT[2] = 1.</param>
    [TestMethod]
    [DataRow(AltoControlStoreConfiguration.OneKRam, AltoMicrocodeBank.Rom0, "Ram0", "Ram0", "Ram0", "Ram0")]
    [DataRow(AltoControlStoreConfiguration.OneKRam, AltoMicrocodeBank.Ram0, "Rom0", "Rom0", "Rom0", "Rom0")]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, AltoMicrocodeBank.Rom0, "Ram0", "Ram0", "Rom1", "Rom1")]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, AltoMicrocodeBank.Rom1, "Rom0", "Rom0", "Ram0", "Ram0")]
    [DataRow(AltoControlStoreConfiguration.TwoKRom, AltoMicrocodeBank.Ram0, "Rom0", "Rom0", "Rom1", "Rom1")]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Rom0, "Ram0", "Ram2", "Ram1", "Ram0")]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Ram0, "Rom0", "Ram2", "Ram1", "Ram1")]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Ram1, "Rom0", "Ram2", "Ram0", "Ram0")]
    [DataRow(AltoControlStoreConfiguration.ThreeKRam, AltoMicrocodeBank.Ram2, "Rom0", "Ram1", "Ram0", "Ram0")]
    public void BankSwitchFollowsTheTables(
        AltoControlStoreConfiguration configuration,
        AltoMicrocodeBank current,
        string n00,
        string n01,
        string n10,
        string n11)
    {
        byte[] prom = AltoControlProms.BuildBankSwitch(configuration);
        string[] expected = [n00, n01, n10, n11];
        for (int bits = 0; bits < 4; bits++)
        {
            int next = ((bits & 2) << 7) | ((bits & 1) << 7) | 0x23;
            AltoControlProms.SwitchBank(prom, configuration, emulator: true, current, next)
                .Should().Be(Enum.Parse<AltoMicrocodeBank>(expected[bits]), $"NEXT {Convert.ToString(next, 8)}");

            AltoControlProms.SwitchBank(prom, configuration, emulator: false, current, next).Should().Be(current);
        }
    }

    private static string Sha256(byte[] prom) => Convert.ToHexStringLower(SHA256.HashData(prom));
}
