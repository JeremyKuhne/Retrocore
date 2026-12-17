// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoMicroassembler"/> against Xerox's own microcode: the Alto II's ROM0 source, assembled, compared with
///  the ROM0 dump.
/// </summary>
/// <remarks>
///  <para>
///   Xerox's sources are test input only, never part of Retrocore: <c>RETROCORE_ALTO_MICROCODE</c> names the folder
///   holding <c>altoconsts23.mu</c> and <c>altoIIcode3.mu</c> (Bitsavers' <c>pdf/xerox/alto/microcode</c>, the plans
///   repository's <c>RetroCore/assets/docs/alto/microcode</c>, where they end in <c>.txt</c>), and
///   <c>RETROCORE_ALTO_ROMS</c> the dumps. Without both the test is inconclusive.
///  </para>
///  <para>
///   <c>altoIIcode3.mu.txt</c> is an Alto dump file that also holds both versions of the memory refresh task that
///   <c>altoIIcode3.mu</c> includes as <c>AltoIIMRT.mu</c>: the test gives it <c>AltoIIMRT16K.mu</c>, the version for
///   the XM's extended memory, which the dumps are from.
///  </para>
/// </remarks>
[TestClass]
public class AltoMicroassemblerXeroxTests
{
    /// <summary>
    ///  Xerox's ROM0 source assembles to the dump's microinstructions and constants.
    /// </summary>
    [TestMethod]
    public void XeroxRom0SourceAssemblesToTheDump()
    {
        string? sources = Environment.GetEnvironmentVariable("RETROCORE_ALTO_MICROCODE");
        string? roms = Environment.GetEnvironmentVariable("RETROCORE_ALTO_ROMS");
        if (sources is not { Length: > 0 } || roms is not { Length: > 0 })
        {
            Assert.Inconclusive(
                "Set RETROCORE_ALTO_MICROCODE to Xerox's Mu sources and RETROCORE_ALTO_ROMS to the dumps.");
        }

        string romDirectory = File.Exists(Path.Join(roms, AltoProms.Rom0Files[0]))
            ? roms
            : Path.Join(roms, "Alto_II_XM_Firmware");

        uint[] rom0 = AltoProms.ReadRom0(romDirectory);
        ushort[] constants = AltoProms.ReadConstants(romDirectory);

        Dictionary<string, string> files = Members(sources);
        AltoMicroassembly assembly = AltoMicroassembler.Assemble(
            "altoIIcode3.mu",
            name => files.GetValueOrDefault(name.Equals("AltoIIMRT.mu", StringComparison.OrdinalIgnoreCase)
                ? "AltoIIMRT16K.mu"
                : name));

        List<string> problems = [.. assembly.Diagnostics.Select(diagnostic => diagnostic.ToString())];
        int compared = 0;
        for (int address = 0; address < AltoProms.MicrocodeWords; address++)
        {
            AltoMicroassemblySource? source = assembly.Sources[address];
            if (source is null)
            {
                continue;
            }

            compared++;
            if (assembly.Microcode[address] != rom0[address])
            {
                problems.Add(
                    $"{Convert.ToString(address, 8)}: {assembly.Microcode[address]:X8} dump {rom0[address]:X8}"
                        + $" {source.File}({source.Line}) {source.Text}");
            }
        }

        for (int address = 0; address < AltoProms.ConstantWords; address++)
        {
            if (assembly.ConstantsUsed[address] && assembly.Constants[address] != constants[address])
            {
                problems.Add(
                    $"constant {Convert.ToString(address, 8)}: {Convert.ToString(assembly.Constants[address], 8)}"
                        + $" dump {Convert.ToString(constants[address], 8)}");
            }
        }

        compared.Should().BeGreaterThan(1000);
        problems.Should().BeEmpty($"{compared} microinstructions compared");
    }

    // The sources by name. Bitsavers' altoIIcode3.mu.txt is an Alto dump file: altoIIcode3.mu, then each further
    // file after a 377B 0 0 mark, its name and a 0.
    private static Dictionary<string, string> Members(string directory)
    {
        Dictionary<string, string> members = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string path in Directory.EnumerateFiles(directory, "*.mu.txt"))
        {
            string text = File.ReadAllText(path, System.Text.Encoding.Latin1);
            string[] parts = text.Split("\u00FF\0\0");
            members[Path.GetFileNameWithoutExtension(path)] = parts[0];
            foreach (string part in parts.Skip(1))
            {
                int end = part.IndexOf('\0');
                members[part[..end]] = part[(end + 1)..];
            }
        }

        return members;
    }
}
