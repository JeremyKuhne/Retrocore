// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source for the Alto I's ROM0 (<see cref="AltoSdkMicrocode"/>) builds the dumped PROMs bit for bit:
///  against a committed SHA-256 always, and against the dump when <c>RETROCORE_ALTO_ROMS</c> names it.
/// </summary>
[TestClass]
public class AltoIRom0SourceTests
{
    // The SHA-256 of the dump's 1K microinstructions in logical form, each most significant byte first.
    private const string Rom0Sha256 = "521a82c25140cae1d36e91f2c0b0eb965958166245e8267ac7b1f323f28d7b9d";

    private static readonly Lazy<AltoMicroassembly> s_assembly = new(AltoSdkMicrocode.AssembleAltoIRom0);

    /// <summary>
    ///  The source assembles without errors to the dump's microinstructions.
    /// </summary>
    [TestMethod]
    public void SourceBuildsTheMicrocode()
    {
        s_assembly.Value.Diagnostics.Select(diagnostic => diagnostic.ToString()).Should().BeEmpty();
        uint[] rom0 = AltoSdkMicrocode.RomImage(s_assembly.Value, AltoModel.AltoI);
        byte[] bytes = new byte[rom0.Length * sizeof(uint)];
        for (int i = 0; i < rom0.Length; i++)
        {
            BinaryPrimitives.WriteUInt32BigEndian(bytes.AsSpan(i * sizeof(uint)), rom0[i]);
        }

        Convert.ToHexStringLower(SHA256.HashData(bytes)).Should().Be(Rom0Sha256);
    }

    /// <summary>
    ///  The source's ROM0 is the dumped files', and their constants are the Alto II's.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        string directory = Path.Join(AltoPromsTests.RomDirectory(), "..", "Alto_I_Firmware");
        AltoSdkMicrocode.RomImage(s_assembly.Value, AltoModel.AltoI)
            .Should().Equal(AltoProms.ReadAltoIRom0(directory));

        AltoSdkMicrocode.ConstantImage(s_assembly.Value).Should().Equal(AltoProms.ReadAltoIConstants(directory));
    }
}
