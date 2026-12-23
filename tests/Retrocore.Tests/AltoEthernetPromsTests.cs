// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoEthernetProms"/>: the Ethernet board's PROMs, built from its schematics, checked against the Salto
///  images' committed SHA-256s always and against the files when <c>RETROCORE_ALTO_ROMS</c> names the plans
///  repository's <c>alto-roms</c>.
/// </summary>
[TestClass]
public class AltoEthernetPromsTests
{
    /// <summary>
    ///  Each built PROM is its image, bit for bit.
    /// </summary>
    /// <param name="file">The image's file name.</param>
    /// <param name="sha256">The image's SHA-256.</param>
    [TestMethod]
    [DataRow(AltoEthernetProms.BitCountFile, "72b4a9802137456dee65a686ee80e9973044fbbae6b09133216737cfda600447")]
    [DataRow(AltoEthernetProms.EncoderFile, "e2d884f18890f08c1b376e2f3e0ca448e474d3b223a72c9c86cf9ef21c4e2dcc")]
    [DataRow(AltoEthernetProms.WordCountFile, "62cd795b5b14ef7aa8f1deff39e2af695edfc167559681e791930f6f5ae5b46e")]
    public void BuildMatchesTheImageHash(string file, string sha256) =>
        Convert.ToHexStringLower(SHA256.HashData(Build(file))).Should().Be(sha256);

    /// <summary>
    ///  Each built PROM is the image file.
    /// </summary>
    /// <param name="file">The image's file name.</param>
    [TestMethod]
    [DataRow(AltoEthernetProms.BitCountFile)]
    [DataRow(AltoEthernetProms.EncoderFile)]
    [DataRow(AltoEthernetProms.WordCountFile)]
    public void BuildMatchesTheImage(string file)
    {
        string? configured = Environment.GetEnvironmentVariable("RETROCORE_ALTO_ROMS");
        string? path = configured is { Length: > 0 }
            ? ((string[])[configured, Path.Join(configured, "..")])
                .Select(folder => Path.Join(folder, "Salto_roms", file))
                .FirstOrDefault(File.Exists)
            : null;

        if (path is null)
        {
            Assert.Inconclusive("Set RETROCORE_ALTO_ROMS to the plans repository's alto-roms.");
        }

        Build(file).Should().Equal(File.ReadAllBytes(path));
    }

    private static byte[] Build(string file) => file switch
    {
        AltoEthernetProms.BitCountFile => AltoEthernetProms.BuildBitCount(),
        AltoEthernetProms.EncoderFile => AltoEthernetProms.BuildEncoder(),
        _ => AltoEthernetProms.BuildWordCount(),
    };
}
