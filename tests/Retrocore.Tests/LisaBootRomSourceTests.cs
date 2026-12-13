// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Lisa;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the Lisa's boot ROM, <c>BootRom.asm</c>.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the build, so no ROM is needed. With MAME's <c>lisa2</c> set in <c>RETROCORE_LISA_ROMS</c>, the
///   build also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class LisaBootRomSourceTests
{
    // The SHA-256 of the Rev H boot ROM, 341-0175-H and 341-0176-H interleaved.
    private const string BootRomHash = "4EB245A5A133A202CB07757A7430437A996D91ACDDFBA2C1A3B787E8B5B9D8F5";

    private const uint BootRomOrigin = 0xFE_0000;

    /// <summary>
    ///  The source assembles without diagnostics to the boot ROM's 16K.
    /// </summary>
    [TestMethod]
    public void BootRomMatchesItsDigest()
    {
        AssemblyResult result = Assemble();
        result.Diagnostics.Should().BeEmpty();
        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        bytes.Length.Should().Be(LisaBus.BootRomSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be(BootRomHash);
    }

    /// <summary>
    ///  With the dump, the source compares byte for byte.
    /// </summary>
    [TestMethod]
    public void BootRomMatchesTheDump()
    {
        byte[] expected = LisaRoms.BootRomOrSkip();
        ReadOnlySpan<byte> actual = Assemble().Sections[0].Bytes.Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(LisaBus.BootRomSize, $"the first difference is at ${BootRomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The jump table, the checksum loop and the reset entry are where the manual and the vectors put them, and each
    ///  entry jumps to the routine named for it: the manual's table from <c>$FE0084</c>, and the entry before it,
    ///  which the manual doesn't list.
    /// </summary>
    [TestMethod]
    public void JumpTableEntriesJumpToTheirRoutines()
    {
        AssemblyResult result = Assemble();
        result.Symbols["JumpTable"].Should().Be(0xFE_0080);
        result.Symbols["ChecksumFailed"].Should().Be(0xFE_00C8);
        result.Symbols["Reset"].Should().Be(0xFE_00F6);

        // Each entry is a JMP relative to the PC, or NOP and RTS where the manual says reserved.
        string[] routines =
        [
            "Restart", "Monitor", "DisplayMessage", "WriteMmuRegisters", "ReadHardDiskBlock", "ReadFloppySector",
            "TestMemory", "", "", "ReadMmuRegisters", "SendCopsCommand", "ReadClock", "DisplayErrorCode",
            "SetContrast", "Beep", "VerifyChecksum", "WriteChecksum", "ReadSerialNumber"
        ];

        ReadOnlySpan<byte> bytes = result.Sections[0].Bytes.Span;
        for (int index = 0; index < routines.Length; index++)
        {
            int offset = 0x80 + (4 * index);
            ushort opcode = (ushort)((bytes[offset] << 8) | bytes[offset + 1]);
            if (routines[index].Length == 0)
            {
                opcode.Should().Be(0x4E71, "a reserved entry starts with NOP");
                continue;
            }

            short displacement = (short)((bytes[offset + 2] << 8) | bytes[offset + 3]);
            long target = BootRomOrigin + offset + 2 + displacement;
            opcode.Should().Be(0x4EFA, $"entry {index} is JMP [d,PC]");
            target.Should().Be(result.Symbols[routines[index]], routines[index]);
        }
    }

    private static AssemblyResult Assemble() =>
        new Assembler.Assembler().Assemble(
            new AssemblySource(File.ReadAllText(SourcePath()), SourcePath()),
            new AssemblyOptions(M68000Isa.Name, (int)BootRomOrigin, LisaBus.BootRomSize)
            {
                SourceResolver = new FileAssemblySourceResolver()
            });

    // The test inputs' copy when the project links one, otherwise the repository's.
    private static string SourcePath()
    {
        string input = Path.Join(AppContext.BaseDirectory, "Inputs", "Lisa", "BootRom.asm");
        if (File.Exists(input)) { return Path.GetFullPath(input); }

        string? root = AppContext.BaseDirectory.TrimEnd(Path.DirectorySeparatorChar);
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        if (root is null) { Assert.Inconclusive("BootRom.asm is not in the test inputs or the repository."); }

        return Path.GetFullPath(Path.Join(root, "src", "Retrocore.Machines.Lisa", "Roms", "BootRom.asm"));
    }
}
