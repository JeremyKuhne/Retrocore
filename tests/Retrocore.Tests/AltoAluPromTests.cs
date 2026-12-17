// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoAlu.BuildProm"/>: the ALU PROM built from section 2.1's table, checked against the Salto image's
///  committed SHA-256 always and against the file when <c>RETROCORE_ALTO_ROMS</c> names the plans repository's
///  <c>alto-roms</c>; and run through a 74181 against <see cref="AltoAlu.Compute"/>.
/// </summary>
[TestClass]
public class AltoAluPromTests
{
    // The SHA-256 of Salto's alu.a10.
    private const string PromSha256 = "098dbcfe316eb570c1bdf7314371e2bf34ecea14155033b553940d7f73c31fe9";

    /// <summary>
    ///  The built PROM is the image, bit for bit.
    /// </summary>
    [TestMethod]
    public void BuildMatchesTheImageHash() =>
        Convert.ToHexStringLower(SHA256.HashData(AltoAlu.BuildProm())).Should().Be(PromSha256);

    /// <summary>
    ///  The built PROM is the image file.
    /// </summary>
    [TestMethod]
    public void BuildMatchesTheImage()
    {
        string? configured = Environment.GetEnvironmentVariable("RETROCORE_ALTO_ROMS");
        string? file = configured is { Length: > 0 }
            ? ((string[])[configured, Path.Join(configured, "..")])
                .Select(folder => Path.Join(folder, "Salto_roms", AltoAlu.PromFile))
                .FirstOrDefault(File.Exists)
            : null;

        if (file is null)
        {
            Assert.Inconclusive("Set RETROCORE_ALTO_ROMS to the plans repository's alto-roms.");
        }

        AltoAlu.BuildProm().Should().Equal(File.ReadAllBytes(file));
    }

    /// <summary>
    ///  A 74181 driven by the PROM's mode, function select and carry in computes section 2.1's functions, and TSELECT
    ///  takes T from the ALU where section 2.1 says, but for ALUF 0, 16B and 17B, whose output is BUS either way.
    /// </summary>
    [TestMethod]
    public void PromDrivesTheFunctions()
    {
        byte[] prom = AltoAlu.BuildProm();
        ushort[] values = [0, 1, 2, 0x7FFF, 0x8000, 0x8001, 0xFFFE, 0xFFFF, 0x1234, 0xA5A5, 0x5A5A, 0x0F0F];
        for (int address = 0; address < prom.Length; address++)
        {
            int function = address & 0xF;
            bool skip = address >= 16;
            int outputs = prom[address];
            bool arithmetic = (outputs & 8) != 0;
            bool carryIn = (outputs & 4) == 0;
            int select = (~outputs >> 4) & 0xF;

            foreach (ushort bus in values)
            {
                foreach (ushort t in values)
                {
                    ushort expected = AltoAlu.Compute(function, bus, t, skip, out _);
                    Alu181(select, arithmetic, carryIn, bus, t)
                        .Should().Be(expected, $"ALUF {Convert.ToString(function, 8)}, SKIP {skip}, {bus:X4}, {t:X4}");
                }
            }

            bool tFromAlu = (outputs & 2) == 0;
            if (function is not (0 or 14 or 15))
            {
                tFromAlu.Should().Be(AltoAlu.LoadsTFromAlu(function), $"ALUF {Convert.ToString(function, 8)}");
            }
        }
    }

    // A 16-bit 74181 with active-high data (Texas Instruments' function table).
    private static ushort Alu181(int select, bool arithmetic, bool carryIn, ushort a, ushort b)
    {
        int notB = ~b & 0xFFFF;
        if (!arithmetic)
        {
            return (ushort)(select switch
            {
                0b0000 => ~a,
                0b0001 => ~(a | b),
                0b0010 => ~a & b,
                0b0011 => 0,
                0b0100 => ~(a & b),
                0b0101 => ~b,
                0b0110 => a ^ b,
                0b0111 => a & notB,
                0b1000 => ~a | b,
                0b1001 => ~(a ^ b),
                0b1010 => b,
                0b1011 => a & b,
                0b1100 => 0xFFFF,
                0b1101 => a | notB,
                0b1110 => a | b,
                _ => a,
            });
        }

        int sum = select switch
        {
            0b0000 => a,
            0b0001 => a | b,
            0b0010 => a | notB,
            0b0011 => -1,
            0b0100 => a + (a & notB),
            0b0101 => (a | b) + (a & notB),
            0b0110 => a - b - 1,
            0b0111 => (a & notB) - 1,
            0b1000 => a + (a & b),
            0b1001 => a + b,
            0b1010 => (a | notB) + (a & b),
            0b1011 => (a & b) - 1,
            0b1100 => a + a,
            0b1101 => (a | b) + a,
            0b1110 => (a | notB) + a,
            _ => a - 1,
        };

        return (ushort)(sum + (carryIn ? 1 : 0));
    }
}
