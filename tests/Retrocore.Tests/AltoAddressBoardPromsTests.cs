// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The memory address interface board's <see cref="AltoIoDecodeProms"/> and <see cref="AltoEncodedKeyboardProms"/>,
///  checked bit for bit against committed SHA-256s of the dumps always, and against the dumped files when
///  <c>RETROCORE_ALTO_ROMS</c> names them; and the machine's I/O page against the decode.
/// </summary>
[TestClass]
public class AltoAddressBoardPromsTests
{
    // The SHA-256s of the Alto II XM dump's files.
    private const string SelectSha256 = "5e8fe7efb3011f1ad9a7d09e0800446272aba692dacfb97bf282ae3d5ba9f84f";
    private const string StrobeSha256 = "184928dce833af925f986bba2d18291f58446354c24daa176b4e304f5473daa6";
    private const string LatchSha256 = "e7a81fbaae97d69874a79dae6604d5357acddbd6e45c509390cb25b257854192";
    private const string BitSha256 = "b15c8c6b3a98045405b647df4ae4188943573a6c9bd4484a6a5ebc050ee11ec5";

    /// <summary>
    ///  The built PROMs are the dumps, bit for bit.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumpsHashes()
    {
        Sha256(AltoIoDecodeProms.BuildSelect()).Should().Be(SelectSha256);
        Sha256(AltoIoDecodeProms.BuildStrobe()).Should().Be(StrobeSha256);
        Sha256(AltoEncodedKeyboardProms.BuildLatch()).Should().Be(LatchSha256);
        Sha256(AltoEncodedKeyboardProms.BuildBit()).Should().Be(BitSha256);
    }

    /// <summary>
    ///  The built PROMs are the dumped files.
    /// </summary>
    [TestMethod]
    public void BuildsMatchTheDumps()
    {
        string directory = AltoPromsTests.RomDirectory();
        AltoIoDecodeProms.BuildSelect().Should().Equal(Read(AltoIoDecodeProms.SelectFile));
        AltoIoDecodeProms.BuildStrobe().Should().Equal(Read(AltoIoDecodeProms.StrobeFile));
        AltoEncodedKeyboardProms.BuildLatch().Should().Equal(Read(AltoEncodedKeyboardProms.LatchFile));
        AltoEncodedKeyboardProms.BuildBit().Should().Equal(Read(AltoEncodedKeyboardProms.BitFile));

        byte[] Read(string file) => File.ReadAllBytes(Path.Join(directory, file));
    }

    /// <summary>
    ///  Each code is another key, and each key another bit.
    /// </summary>
    [TestMethod]
    public void EveryCodeIsAnotherKey() =>
        AltoEncodedKeyboardProms.Keys.ToArray().Should().OnlyHaveUniqueItems().And.HaveCount(64);

    /// <summary>
    ///  In 177000B-177037B the machine reads a device only where A65 selects one, and loads UTILOUT only where
    ///  A64 strobes it.
    /// </summary>
    [TestMethod]
    public void TheMachineFollowsTheDecode()
    {
        byte[] select = AltoIoDecodeProms.BuildSelect();
        byte[] strobe = AltoIoDecodeProms.BuildStrobe();
        AltoMachine alto = new();
        alto.Memory.StartReference(0);
        for (int key = 0; key < 64; key++)
        {
            alto.Keyboard.Press((AltoKey)key);
        }

        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
        for (int offset = 0; offset < 0x20; offset++)
        {
            ushort address = (ushort)(AltoMemory.IoPage + offset);
            int low = (Bit(offset, 3) << 3) | (Bit(offset, 2) << 4) | (Bit(offset, 1) << 5) | (Bit(offset, 0) << 6);
            int input = select[0x86 | low | Bit(offset, 4)];
            int stored = strobe[0x85 | low | (Bit(offset, 4) << 1)];

            // XBUS (7) has nothing on it, so it reads all ones like an address that nothing answers.
            bool reads = (input & 8) != 0 && input != 0xF;
            string because = Convert.ToString(address, 8);
            alto.Mouse.UtilityOut = 0;
            alto.Memory.Write(0, address, extended: false, 0x1234);
            (alto.Mouse.UtilityOut == 0x1234).Should().Be((stored & 1) != 0, because);

            // Read after the store, to catch a value that reads back where nothing should.
            (alto.Memory.Read(0, address, extended: false) != 0xFFFF).Should().Be(reads, because);
        }
    }

    private static int Bit(int value, int bit) => (value >> bit) & 1;

    private static string Sha256(byte[] prom) => Convert.ToHexStringLower(SHA256.HashData(prom));
}
