// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using System.Formats.Tar;
using System.IO.Compression;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Checks the SDK's archive, which Desktop is published with, and that machines build their ROMs from it.
/// </summary>
[TestClass]
public sealed class SdkArchiveTests
{
    private static readonly string s_folder = Path.Join(AppContext.BaseDirectory, $"sdk-archive-{Guid.NewGuid():N}");

    // Where the archive of the whole SDK stands for a folder that isn't there.
    private static readonly string s_mounted = Path.Join(s_folder, "Sdk");

    /// <summary>
    ///  Gets the first catalog machine of each kind.
    /// </summary>
    public static IEnumerable<object[]> Machines => MachineCatalog.Machines
        .DistinctBy(machine => machine.Configuration["machine"])
        .Select(machine => new object[] { machine.Id });

    private static SdkArchive? s_archive;

    private static SdkArchive Archive => s_archive ?? throw new AssertFailedException("No archive.");

    /// <summary>
    ///  Archives the SDK as a publish does.
    /// </summary>
    /// <param name="context">The run.</param>
    [ClassInitialize]
    public static void ArchiveTheSdk(TestContext context)
    {
        Directory.CreateDirectory(s_folder);
        string path = Path.Join(s_folder, SdkArchive.FileName);
        string sdk = SdkModules.SdkDirectory;
        SdkArchive.Write(path, Directory.EnumerateFiles(sdk, "*", SearchOption.AllDirectories)
            .Select(file => (Path.GetRelativePath(sdk, file).Replace('\\', '/'), file)));

        s_archive = SdkArchive.Open(path);
        SdkFiles.Mount(s_mounted, s_archive);
    }

    /// <summary>
    ///  Closes the archive, so its folder can go.
    /// </summary>
    [ClassCleanup]
    public static void RemoveTheArchive()
    {
        Archive.Close();
        Directory.Delete(s_folder, recursive: true);
    }

    /// <summary>
    ///  Every file reads the same from the archive as from the folder, and the folders are there.
    /// </summary>
    [TestMethod]
    public void EveryFileReadsAsInTheFolder()
    {
        string[] files = Directory.GetFiles(SdkModules.SdkDirectory, "*", SearchOption.AllDirectories);
        Assert.HasCount(files.Length, Archive.Names);
        Parallel.ForEach(files, file =>
        {
            string mounted = Path.Join(s_mounted, Path.GetRelativePath(SdkModules.SdkDirectory, file));
            Assert.IsTrue(SdkFiles.Exists(mounted), mounted);
            Assert.IsTrue(SdkFiles.DirectoryExists(Path.GetDirectoryName(mounted) ?? ""), mounted);
            CollectionAssert.AreEqual(File.ReadAllBytes(file), SdkFiles.ReadAllBytes(mounted), mounted);
            Assert.AreEqual(File.ReadAllText(file), SdkFiles.ReadAllText(mounted), mounted);
        });
    }

    /// <summary>
    ///  A name with no file is as missing as one is from a folder.
    /// </summary>
    [TestMethod]
    public void MissingFilesAreMissing()
    {
        string missing = Path.Join(s_mounted, "Roms", "Missing.asm");
        Assert.IsFalse(SdkFiles.Exists(missing));
        Assert.IsFalse(SdkFiles.Exists(Path.Join(s_mounted, "Roms")));
        Assert.IsTrue(SdkFiles.DirectoryExists(s_mounted));
        Assert.IsFalse(SdkFiles.DirectoryExists(Path.Join(s_mounted, "Rom")));
        Assert.IsNull(SdkFiles.Find(s_mounted + "Other"));
        Assert.ThrowsExactly<FileNotFoundException>(() => SdkFiles.ReadAllText(missing));
    }

    /// <summary>
    ///  The archive is a <c>.tar.zst</c> that other programs can extract.
    /// </summary>
    [TestMethod]
    public void IsAnOrdinaryTar()
    {
        (string Name, string Path)[] files = Samples("ordinary");
        string path = Path.Join(s_folder, "ordinary.tar.zst");
        SdkArchive.Write(path, files);

        using FileStream file = File.OpenRead(path);
        using ZstandardStream whole = new(file, CompressionMode.Decompress);
        using TarReader reader = new(whole);
        Dictionary<string, byte[]> found = [];
        while (reader.GetNextEntry() is { } entry)
        {
            using MemoryStream data = new();
            entry.DataStream?.CopyTo(data);
            found.Add(entry.Name, data.ToArray());
        }

        found.Keys.Should().BeEquivalentTo(files.Select(sample => $"Sdk/{sample.Name}"));
        foreach ((string name, string from) in files)
        {
            CollectionAssert.AreEqual(File.ReadAllBytes(from), found[$"Sdk/{name}"]);
        }
    }

    /// <summary>
    ///  The same files make the same archive in any order, and another file's bytes or name another digest.
    /// </summary>
    [TestMethod]
    public void TheDigestFollowsTheFiles()
    {
        (string Name, string Path)[] files = Samples("digest");
        string first = Path.Join(s_folder, "first.tar.zst");
        string second = Path.Join(s_folder, "second.tar.zst");
        SdkArchive.Write(first, files);
        SdkArchive.Write(second, files.Reverse());
        CollectionAssert.AreEqual(File.ReadAllBytes(first), File.ReadAllBytes(second));
        string digest = Digest(first);

        SdkArchive.Write(second, [.. files[1..], ("renamed", files[0].Path)]);
        Assert.AreNotEqual(digest, Digest(second));
        File.AppendAllText(files[0].Path, " ");
        SdkArchive.Write(second, files);
        Assert.AreNotEqual(digest, Digest(second));

        static string Digest(string path)
        {
            SdkArchive archive = SdkArchive.Open(path);
            archive.Close();
            return archive.Digest;
        }
    }

    /// <summary>
    ///  An archive cut short, or that is something else, is refused as it opens.
    /// </summary>
    [TestMethod]
    public void ADamagedArchiveIsRefused()
    {
        string path = Path.Join(s_folder, "damaged.tar.zst");
        SdkArchive.Write(path, Samples("damaged"));
        byte[] bytes = File.ReadAllBytes(path);
        foreach (byte[] damaged in new byte[][] { [], bytes[..^1], bytes[..(bytes.Length / 2)], new byte[1000] })
        {
            File.WriteAllBytes(path, damaged);
            Assert.ThrowsExactly<InvalidDataException>(() => SdkArchive.Open(path));
        }
    }

    /// <summary>
    ///  Each kind of machine builds its ROMs with no folder of sources, and runs.
    /// </summary>
    /// <param name="id">The machine's catalog id.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void MachinesBuildFromTheArchive(string id)
    {
        CatalogMachine machine = MachineCatalog.ById(id) ?? throw new AssertFailedException(id);
        JsonObject configuration = MachineCatalog.Configuration(machine);
        configuration["roms"] = "sdk";
        configuration["sdkRoms"] = Path.Join(s_mounted, "Roms");
        IDebugTarget target = OffMachine.Build(configuration);
        try
        {
            target.RunCycles(1000);
            Assert.IsGreaterThan(0UL, target.CycleCount);
        }
        finally
        {
            (target as IDisposable)?.Dispose();
        }
    }

    // Files of sizes on both sides of a tar's block, one of them empty.
    private static (string Name, string Path)[] Samples(string name)
    {
        string folder = Directory.CreateDirectory(Path.Join(s_folder, name)).FullName;
        return
        [
            .. new[] { 0, 1, 511, 512, 513, 70_000 }.Select(size =>
            {
                string path = Path.Join(folder, $"{size}.asm");
                File.WriteAllText(path, new string('A', size));
                return ($"Roms/{size}.asm", path);
            })
        ];
    }
}
