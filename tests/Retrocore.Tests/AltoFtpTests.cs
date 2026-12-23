// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;
using Retrocore.Media.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Xerox's FTP between two Altos on an Ethernet, as the <i>Alto Subsystems</i> manual describes it: each runs a user
///  and a server.
/// </summary>
[TestClass]
public class AltoFtpTests
{
    private const int Million = 1_000_000;

    /// <summary>
    ///  A file that one stores on the other's pack arrives whole, over Pup's byte streams.
    /// </summary>
    /// <param name="model">The model of the one that stores it, on an Alto II.</param>
    [TestMethod]
    [DataRow(AltoModel.AltoII)]
    [DataRow(AltoModel.AltoI)]
    public void StoresAFileOnTheOtherAlto(AltoModel model)
    {
        AltoTestPair pair = new(File.ReadAllBytes(AltoDiskTests.MediaFile("allgames.dsk")), model);
        AltoMachine user = pair.First;
        AltoMachine server = pair.Second;
        pair.RunFor(60 * Million);
        pair.Type(server, "ftp\r");
        pair.Type(user, "ftp\r");
        pair.RunFor(40 * Million);

        // Net 0, this one, and host 2.
        pair.Type(user, "open 0#2#\r");
        pair.RunFor(20 * Million);
        pair.Type(user, "store life.run\r");
        pair.RunFor(10 * Million);
        FileOf(server, "copied.run").Should().BeNull();
        pair.Type(user, "copied.run\r");

        // The directory has the file before its last page is written.
        pair.WaitFor(() => FileOf(server, "copied.run") is { Length: > 0 }).Should().BeTrue();
        pair.RunFor(20 * Million);
        FileOf(server, "copied.run").Should().Equal(FileOf(user, "life.run"));
    }

    private static byte[]? FileOf(AltoMachine alto, string name)
    {
        byte[] image = alto.Disk.Drives[0].Pack?.ToImage() ?? throw new AssertFailedException("No pack.");
        AltoFileSystem files = AltoFileSystem.Open(image) ?? throw new AssertFailedException("No file system.");
        AltoFile? file = files.Files.FirstOrDefault(
            file => file.Name.TrimEnd('.').Equals(name, StringComparison.OrdinalIgnoreCase));

        return file is null ? null : files.Read(file);
    }
}
