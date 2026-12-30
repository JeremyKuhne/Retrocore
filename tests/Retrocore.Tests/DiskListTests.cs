// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Tests the lists of a game's disks that launchers start a game by.
/// </summary>
[TestClass]
public sealed class DiskListTests
{
    private readonly string _folder = Path.Join(Path.GetTempPath(), $"retrocore-disk-list-{Guid.NewGuid():N}");

    /// <summary>
    ///  Makes the test's folder, with two disks and a third in a folder in it.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        Directory.CreateDirectory(Path.Join(_folder, "more"));
        File.WriteAllText(Path.Join(_folder, "a.d64"), "a");
        File.WriteAllText(Path.Join(_folder, "b #2.d64"), "b");
        File.WriteAllText(Path.Join(_folder, "more", "c.d64"), "c");
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Paths are from the list's folder, with either separator, or full; remarks, empty lines, labels and a disk listed
    ///  twice are passed over.
    /// </summary>
    [TestMethod]
    public void ReadsTheDisksInOrder()
    {
        string full = Path.Join(_folder, "a.d64");
        string list = Write($"\uFEFF#EXTM3U\r\n\r\nmore\\c.d64|Side C\r\n  b #2.d64  \r\n{full}\r\nmore/c.d64\r\n");
        DiskList.Read(list).Should().Equal(Path.Join(_folder, "more", "c.d64"), Path.Join(_folder, "b #2.d64"), full);
    }

    /// <summary>
    ///  A list that cannot start a game says why.
    /// </summary>
    /// <param name="text">What it has.</param>
    /// <param name="why">What is said.</param>
    [TestMethod]
    [DataRow("# nothing\n", "*lists no disks*")]
    [DataRow("a.d64\ngone.d64\n", "*lists gone.d64, which isn't there*")]
    [DataRow("Game.m3u\n", "*lists another list*")]
    [DataRow("a\0b", "*isn't a list of disks*")]
    public void SaysWhatIsWrong(string text, string why)
    {
        string list = Write(text);
        FluentActions.Invoking(() => DiskList.Read(list)).Should().Throw<InvalidDataException>().WithMessage(why);
        DiskList.HashOf(list).Should().BeNull();
    }

    /// <summary>
    ///  The hash is of the disks and their order.
    /// </summary>
    [TestMethod]
    public void TheHashIsOfTheDisks()
    {
        string? hash = DiskList.HashOf(Write("a.d64\nmore/c.d64\n"));
        hash.Should().NotBeNull();
        DiskList.HashOf(Write("# The same\na.d64\nmore/c.d64|C\n")).Should().Be(hash);
        DiskList.HashOf(Write("more/c.d64\na.d64\n")).Should().NotBe(hash);
    }

    private string Write(string text)
    {
        string list = Path.Join(_folder, "Game.m3u");
        File.WriteAllText(list, text);
        return list;
    }
}
