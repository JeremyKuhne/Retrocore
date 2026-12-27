// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A library's <c>library.retrocore</c>, the metadata its images give of themselves, and its index in local data,
///  which browsing reads instead of the images.
/// </summary>
[TestClass]
public sealed class LibraryTests
{
    private string _root = "";

    /// <summary>
    ///  Makes a folder for the test's library and local data.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _root = Path.Join(Path.GetTempPath(), $"retrocore-library-{Guid.NewGuid():N}");
        Directory.CreateDirectory(Library);
        Directory.CreateDirectory(LocalData);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_root, recursive: true);

    private string Library => Path.Join(_root, "Software");

    private string LocalData => Path.Join(_root, "Local");

    /// <summary>
    ///  library.retrocore reads its name, id, loadLocked and items, and writes them back keeping the keys it does not
    ///  know, at the top and in an item; a newer format is read but not written.
    /// </summary>
    [TestMethod]
    public void LibraryFileKeepsWhatItDoesNotKnow()
    {
        string path = Path.Join(Library, MediaLibrary.FileName);
        File.WriteAllText(path, """
            {
              "format": 1, "name": "Masters", "id": "5d2c", "loadLocked": true, "later": { "a": 1 },
              "items": { "Apple II/dos33.dsk": { "sha256": "ab", "title": "DOS 3.3", "rating": 5 } }
            }
            """);

        LibraryFile file = LibraryFile.Load(path) ?? throw new AssertFailedException("The file is gone.");
        file.Name.Should().Be("Masters");
        file.Id.Should().Be("5d2c");
        file.LoadLocked.Should().BeTrue();
        (file.Items["Apple II/dos33.dsk"]["title"]?.GetValue<string>()).Should().Be("DOS 3.3");

        file.Items["Apple II/prodos.po"] = new JsonObject { ["tags"] = new JsonArray("system") };
        file.LoadLocked = false;
        file.Save(path);

        JsonNode? written = JsonNode.Parse(File.ReadAllText(path));
        (written?["later"]?["a"]?.GetValue<int>()).Should().Be(1);
        written?["loadLocked"].Should().BeNull();
        (written?["items"]?["Apple II/dos33.dsk"]?["rating"]?.GetValue<int>()).Should().Be(5);
        (written?["items"]?["Apple II/prodos.po"]?["tags"]?[0]?.GetValue<string>()).Should().Be("system");
        Directory.GetFiles(Library).Should().Equal(path);

        File.WriteAllText(path, """{ "format": 3, "name": "Later" }""");
        LibraryFile newer = LibraryFile.Load(path) ?? throw new AssertFailedException("The file is gone.");
        newer.IsNewer.Should().BeTrue();
        newer.Invoking(file => file.Save(path)).Should().Throw<InvalidOperationException>();
        File.ReadAllText(path).Should().Contain("Later");
    }

    /// <summary>
    ///  A library.retrocore that names a key twice is reported, and the library named by its folder; one whose items are
    ///  wrong is reported and keeps its name and id; loadLocked comes through to the library.
    /// </summary>
    [TestMethod]
    public void LibraryReadsItsLock()
    {
        string path = Path.Join(Library, MediaLibrary.FileName);
        File.WriteAllText(path, """{ "format": 1, "name": "Masters", "loadLocked": true }""");
        List<string> problems = [];
        MediaLibrary library = MediaLibrary.Read(Library, "Software", readOnly: false, problems);
        library.Should().Be(new MediaLibrary("Masters", Id: null, Library, ReadOnly: false, LoadLocked: true));
        problems.Should().BeEmpty();

        File.WriteAllText(path, """{ "format": 1, "items": [] }""");
        MediaLibrary.Read(Library, "Software", readOnly: true, problems).Should().Be(new MediaLibrary("Software", Id: null, Library, ReadOnly: true));
        problems.Should().ContainSingle().Which.Should().Contain("items");

        // A file that names a key twice is reported, and the library named by its folder.
        File.WriteAllText(path, """{ "format": 1, "name": "Masters", "name": "Other" }""");
        MediaLibrary.Read(Library, "Software", readOnly: false, problems).Should().Be(new MediaLibrary("Software", Id: null, Library));
        problems.Should().HaveCount(2);

        // A file whose items are wrong still names the library.
        File.WriteAllText(path, """{ "format": 1, "name": "Masters", "id": "5d2c", "items": [] }""");
        MediaLibrary.Read(Library, "Software", readOnly: false, problems).Should().Be(new MediaLibrary("Masters", "5d2c", Library));
        problems.Should().HaveCount(3);
    }

    /// <summary>
    ///  A WOZ's META chunk gives the title, publisher, year, machines (as machine ids), memory and tags; without
    ///  META, its INFO chunk's compatible hardware and memory are used.
    /// </summary>
    [TestMethod]
    public void WozMetaGivesTitleAndHardware()
    {
        byte[] woz = Woz(
            compatible: 0x0001 | 0x0010,
            memory: 48,
            meta: "title\tLode Runner\npublisher\tBrøderbund\ncopyright\t1983 Brøderbund Software\n"
                + "requires_machine\t2+|2e|2e+|2gs\nrequires_ram\t64K\ngenre\tgame\ndeveloper\tDoug Smith|Someone\n");

        JsonObject metadata = ImageMetadata.Read(".woz", woz);
        (metadata["title"]?.GetValue<string>()).Should().Be("Lode Runner");
        (metadata["publisher"]?.GetValue<string>()).Should().Be("Brøderbund");
        (metadata["year"]?.GetValue<int>()).Should().Be(1983);
        (metadata["developer"]?.GetValue<string>()).Should().Be("Doug Smith, Someone");
        Strings(metadata["tags"]).Should().Equal("game");
        Strings(metadata["hardware"]?["machines"]).Should().Equal("apple2-iiplus", "apple2-iie", "apple2-iie-enhanced", "apple2-iigs");
        (metadata["hardware"]?["memory"]?.GetValue<int>()).Should().Be(64);

        JsonObject info = ImageMetadata.Read(".woz", Woz(compatible: 0x0001 | 0x0010, memory: 48, meta: null));
        info["title"].Should().BeNull();
        Strings(info["hardware"]?["machines"]).Should().Equal("apple2-ii", "apple2-iie-enhanced");
        (info["hardware"]?["memory"]?.GetValue<int>()).Should().Be(48);

        ImageMetadata.Read(".woz", Woz(compatible: 0, memory: 0, meta: null)).Should().BeEmpty();
    }

    /// <summary>
    ///  A WOZ-A-Day image's META, read independently of the writer here: Apple Pascal 1.3's first disk and Wizardry's
    ///  boot disk, with Apple Pascal's catalog read from its decoded tracks.
    /// </summary>
    [TestMethod]
    public void WozADayImagesGiveTheirMetadata()
    {
        string pascal = Path.Join(PascalMediaTests.Apple2Disks, "UCSD Pascal 1.3_APPLE0.woz");
        if (!File.Exists(pascal))
        {
            Assert.Inconclusive($"Set RETROCORE_APPLE2_PASCAL_DISKS to a folder with {Path.GetFileName(pascal)}.");
        }

        JsonObject metadata = ImageMetadata.Read(".woz", File.ReadAllBytes(pascal));
        (metadata["title"]?.GetValue<string>()).Should().Be("Apple Pascal");
        (metadata["publisher"]?.GetValue<string>()).Should().Be("Apple Computer");
        (metadata["year"]?.GetValue<int>()).Should().Be(1985);
        (metadata["side"]?.GetValue<string>()).Should().Be("Disk 1, Side A");
        (metadata["hardware"]?["memory"]?.GetValue<int>()).Should().Be(64);
        Strings(metadata["hardware"]?["machines"]).Should().Equal("apple2-iiplus", "apple2-iie", "apple2-iie-enhanced", "apple2-iic", "apple2-iigs");
        (metadata["fileSystem"]?.GetValue<string>()).Should().Be("Pascal");
        (metadata["volume"]?.GetValue<string>()).Should().Be("APPLE0");

        string folder = Environment.GetEnvironmentVariable("RETROCORE_WIZARDRY_DISKS") ?? Path.Join(ExternalTestData.Root, "wizardry-disks");
        string wizardry = Path.Join(folder, "Wizardry1 v2.1 - boot.woz");
        if (!File.Exists(wizardry))
        {
            Assert.Inconclusive($"Set RETROCORE_WIZARDRY_DISKS to a folder with {Path.GetFileName(wizardry)}.");
        }

        JsonObject boot = ImageMetadata.Read(".woz", File.ReadAllBytes(wizardry));
        (boot["title"]?.GetValue<string>()).Should().Be("Wizardry");
        (boot["subtitle"]?.GetValue<string>()).Should().Be("Proving Grounds of the Mad Overlord");
        (boot["developer"]?.GetValue<string>()).Should().Be("Andrew Greenberg, Robert Woodhead");
        (boot["year"]?.GetValue<int>()).Should().Be(1981);
        Strings(boot["tags"]).Should().Equal("RPG");
        Strings(boot["hardware"]?["machines"]).Should().HaveCount(6);
    }

    /// <summary>
    ///  A 2MG's comment and creator, and its ProDOS volume, from the blocks after its header; a DOS-ordered 2MG's DOS
    ///  3.3 volume number.
    /// </summary>
    [TestMethod]
    public void TwoImgGivesItsCommentAndVolume()
    {
        SosVolumeBuilder builder = new("WORK");
        builder.Add("PRODOS", 0xFF, 0, new byte[600]);
        byte[] blocks = builder.Build(proDosOrder: true);
        byte[] image = TwoImg(blocks, order: 1, flags: 0, "Work disk, side 1\r\n"u8);
        JsonObject metadata = ImageMetadata.Read(".2mg", image);
        (metadata["comment"]?.GetValue<string>()).Should().Be("Work disk, side 1");
        (metadata["creator"]?.GetValue<string>()).Should().Be("RTST");
        (metadata["fileSystem"]?.GetValue<string>()).Should().Be("ProDOS");
        (metadata["volume"]?.GetValue<string>()).Should().Be("WORK");

        byte[] dos = DosDisk.Create(new byte[3 * 16 * 256], [], volume: 77);
        JsonObject dosMetadata = ImageMetadata.Read(".2mg", TwoImg(dos, order: 0, flags: 0, []));
        (dosMetadata["fileSystem"]?.GetValue<string>()).Should().Be("DOS 3.3");
        (dosMetadata["volume"]?.GetValue<string>()).Should().Be("77");
        dosMetadata["comment"].Should().BeNull();

        // A creator left as zeros is none.
        byte[] nameless = TwoImg(dos, order: 0, flags: 0, []);
        nameless.AsSpan(4, 4).Clear();
        ImageMetadata.Read(".2mg", nameless)["creator"].Should().BeNull();
    }

    /// <summary>
    ///  A sector image's catalog: DOS 3.3 and 3.2 by their VTOC, ProDOS and SOS by the volume directory in either order,
    ///  Pascal, and nothing for an image of zeros.
    /// </summary>
    [TestMethod]
    public void SectorImagesGiveTheirCatalog()
    {
        Catalog(".dsk", DosDisk.Create(new byte[3 * 16 * 256], [], volume: 254)).Should().Be("DOS 3.3 254");
        Catalog(".d13", DosDisk.Create(new byte[3 * 13 * 256], [], sectorsPerTrack: 13, volume: 9)).Should().Be("DOS 3.2 9");

        SosVolumeBuilder prodos = new("GAMES");
        prodos.Add("PRODOS", 0xFF, 0, new byte[10]);
        Catalog(".po", prodos.Build(proDosOrder: true)).Should().Be("ProDOS GAMES");

        // A .dsk that holds a ProDOS-ordered volume is found in the other order.
        Catalog(".dsk", prodos.Build(proDosOrder: true)).Should().Be("ProDOS GAMES");
        Catalog(".dsk", prodos.Build(proDosOrder: false)).Should().Be("ProDOS GAMES");

        SosVolumeBuilder sos = new("BOOT");
        sos.Add("SOS.KERNEL", 0x0C, 0, new byte[10]);
        Catalog(".dsk", sos.Build(proDosOrder: false)).Should().Be("SOS BOOT");

        Catalog(".dsk", PascalVolume.Format("APPLE9", proDosOrder: false)).Should().Be("Pascal APPLE9");

        // A block 2 that looks like a volume header in the wrong order, with lengths that run past its block, does not
        // stop the other order being read.
        byte[] misleading = prodos.Build(proDosOrder: true);
        int dosOrderBlock2 = (0 * 4096) + (11 * 256);
        misleading[dosOrderBlock2 + 4] = 0xF5;
        misleading[dosOrderBlock2 + 0x23] = 0xFF;
        misleading[dosOrderBlock2 + 0x24] = 0xFF;
        Catalog(".dsk", misleading).Should().Be("ProDOS GAMES");
        Catalog(".dsk", new byte[143360]).Should().Be(" ");
        Catalog(".dsk", new byte[1000]).Should().Be(" ");
        ImageMetadata.Read(".tap", new byte[10]).Should().BeEmpty();
    }

    /// <summary>
    ///  A library of a few hundred images is read once to index it, and browsing it again reads none of them; an image
    ///  changed or added since is read, and one removed is gone.
    /// </summary>
    [TestMethod]
    public void BrowsingReadsOnlyNewOrChangedImages()
    {
        for (int index = 0; index < 300; index++)
        {
            string folder = Path.Join(Library, $"Folder {index % 10}");
            Directory.CreateDirectory(folder);
            File.WriteAllBytes(Path.Join(folder, $"disk{index}.dsk"), DosDisk.Create(new byte[3 * 16 * 256], [], volume: (byte)(1 + (index % 250))));
        }

        MediaLibrary library = new("Software", Id: null, Library);
        int reads = 0;
        Stream Counting(string path)
        {
            reads++;
            return File.OpenRead(path);
        }

        List<string> problems = [];
        List<JsonObject> images = library.Browse(LocalData, problems, Counting);
        images.Should().HaveCount(300);
        reads.Should().Be(300);
        problems.Should().BeEmpty();
        JsonObject first = images.Single(image => image["path"]?.GetValue<string>() == "Folder 0/disk0.dsk");
        (first["title"]?.GetValue<string>()).Should().Be("disk0");
        (first["fileSystem"]?.GetValue<string>()).Should().Be("DOS 3.3");
        (first["file"]?.GetValue<string>()).Should().Be(Path.Join(Library, "Folder 0", "disk0.dsk"));
        (first["sha256"]?.GetValue<string>()).Should().Be(Convert.ToHexStringLower(SHA256.HashData(File.ReadAllBytes(Path.Join(Library, "Folder 0", "disk0.dsk")))));

        reads = 0;
        library.Browse(LocalData, problems, Counting).Should().HaveCount(300);
        reads.Should().Be(0);
        Directory.GetFiles(Library, "*", SearchOption.AllDirectories).Should().HaveCount(300, "nothing is written into the library");

        File.WriteAllBytes(Path.Join(Library, "Folder 1", "disk1.dsk"), new byte[143360]);
        File.SetLastWriteTimeUtc(Path.Join(Library, "Folder 1", "disk1.dsk"), DateTime.UtcNow.AddMinutes(1));
        File.WriteAllBytes(Path.Join(Library, "new.dsk"), new byte[143360]);
        File.Delete(Path.Join(Library, "Folder 2", "disk2.dsk"));
        reads = 0;
        images = library.Browse(LocalData, problems, Counting);
        reads.Should().Be(2);
        images.Should().HaveCount(300);
        images.Select(image => image["path"]?.GetValue<string>()).Should().NotContain("Folder 2/disk2.dsk");
        images.Single(image => image["path"]?.GetValue<string>() == "Folder 1/disk1.dsk")["fileSystem"].Should().BeNull();
    }

    /// <summary>
    ///  What the user gives in library.retrocore goes over what the image says, key by key, and follows an image moved
    ///  within the library by its hash; the index of a library is kept apart from another's.
    /// </summary>
    [TestMethod]
    public void ItemsGoOverTheImagesOwnMetadata()
    {
        byte[] woz = Woz(compatible: 0x0010, memory: 128, meta: "title\tLode Runer\npublisher\tBrøderbund\n");
        File.WriteAllBytes(Path.Join(Library, "lode.woz"), woz);
        byte[] moved = DosDisk.Create(new byte[3 * 16 * 256], [], volume: 3);
        Directory.CreateDirectory(Path.Join(Library, "Masters"));
        File.WriteAllBytes(Path.Join(Library, "Masters", "dos.dsk"), moved);
        string sha256 = Convert.ToHexStringLower(SHA256.HashData(moved));
        File.WriteAllText(Path.Join(Library, MediaLibrary.FileName), $$"""
            {
              "format": 1,
              "items": {
                "lode.woz": { "title": "Lode Runner", "year": 1983, "tags": ["game"], "hardware": { "memory": 48 } },
                "dos.dsk": { "sha256": "{{sha256}}", "title": "DOS 3.3 System Master", "tags": ["master"] }
              }
            }
            """);

        List<string> problems = [];
        List<JsonObject> images = new MediaLibrary("Software", Id: null, Library).Browse(LocalData, problems);
        problems.Should().BeEmpty();
        images.Select(image => image["path"]?.GetValue<string>()).Should().Equal("lode.woz", "Masters/dos.dsk");
        JsonObject lode = images[0];
        (lode["title"]?.GetValue<string>()).Should().Be("Lode Runner");
        (lode["publisher"]?.GetValue<string>()).Should().Be("Brøderbund");
        (lode["year"]?.GetValue<int>()).Should().Be(1983);
        (lode["hardware"]?["memory"]?.GetValue<int>()).Should().Be(48);
        (lode["hardware"]?["machines"]?[0]?.GetValue<string>()).Should().Be("apple2-iie-enhanced");
        (lode["library"]?.GetValue<string>()).Should().Be("Software");
        (images[1]["title"]?.GetValue<string>()).Should().Be("DOS 3.3 System Master");
        (images[1]["sha256"]?.GetValue<string>()).Should().Be(sha256);

        // Another library's index is its own.
        string other = Path.Join(_root, "Other");
        Directory.CreateDirectory(other);
        File.WriteAllBytes(Path.Join(other, "lode.woz"), woz);
        LibraryIndex.FileFor(LocalData, other).Should().NotBe(LibraryIndex.FileFor(LocalData, Library));
        (new MediaLibrary("Other", Id: null, other).Browse(LocalData, problems).Single()["title"]?.GetValue<string>()).Should().Be("Lode Runer");
    }

    /// <summary>
    ///  A file whose bytes are in the cloud only, as OneDrive marks it Offline, is listed and not read, and read once it
    ///  is on the PC again; one read before and then moved to the cloud is marked so without being read.
    /// </summary>
    [TestMethod]
    public void CloudFilesAreNotRead()
    {
        if (!OperatingSystem.IsWindows()) { Assert.Inconclusive("Only Windows marks a file in the cloud."); }
        string local = Path.Join(Library, "local.dsk");
        string cloud = Path.Join(Library, "cloud.dsk");
        File.WriteAllBytes(local, new byte[143360]);
        File.WriteAllBytes(cloud, new byte[143360]);
        File.SetAttributes(cloud, FileAttributes.Offline);
        MediaLibrary library = new("Software", Id: null, Library);
        List<string> read = [];
        Stream Open(string path)
        {
            read.Add(Path.GetFileName(path));
            return File.OpenRead(path);
        }

        List<JsonObject> images = library.Browse(LocalData, [], Open);
        read.Should().Equal("local.dsk");
        JsonObject inCloud = images.Single(image => image["path"]?.GetValue<string>() == "cloud.dsk");
        (inCloud["inCloud"]?.GetValue<bool>()).Should().BeTrue();
        inCloud["sha256"].Should().BeNull();

        try
        {
            File.SetAttributes(cloud, FileAttributes.Normal);
            File.SetAttributes(local, FileAttributes.Offline);
            read.Clear();
            images = library.Browse(LocalData, [], Open);
            read.Should().Equal("cloud.dsk");
            (images.Single(image => image["path"]?.GetValue<string>() == "local.dsk")["inCloud"]?.GetValue<bool>()).Should().BeTrue();

            // Back on the PC, an image read before is not read again.
            File.SetAttributes(local, FileAttributes.Normal);
            read.Clear();
            JsonObject back = library.Browse(LocalData, [], Open).Single(image => image["path"]?.GetValue<string>() == "local.dsk");
            read.Should().BeEmpty();
            back["inCloud"].Should().BeNull();
            back["sha256"].Should().NotBeNull();
        }
        finally
        {
            File.SetAttributes(local, FileAttributes.Normal);
            File.SetAttributes(cloud, FileAttributes.Normal);
        }
    }

    /// <summary>
    ///  An index that cannot be read is made again, and one written for another folder is not used for this one.
    /// </summary>
    [TestMethod]
    public void BrokenIndexIsMadeAgain()
    {
        File.WriteAllBytes(Path.Join(Library, "a.dsk"), new byte[143360]);
        MediaLibrary library = new("Software", Id: null, Library);
        string index = LibraryIndex.FileFor(LocalData, Library);
        Directory.CreateDirectory(Path.GetDirectoryName(index) ?? LocalData);
        File.WriteAllText(index, """{ "format": 1, "format": 1, "root": "x", "images": {} }""");
        int reads = 0;
        library.Browse(LocalData, [], path => { reads++; return File.OpenRead(path); }).Should().ContainSingle();
        reads.Should().Be(1);

        string text = File.ReadAllText(index).Replace(JsonValue.Create(Library).ToJsonString()[1..^1], "elsewhere", StringComparison.Ordinal);
        File.WriteAllText(index, text);
        library.Browse(LocalData, [], path => { reads++; return File.OpenRead(path); }).Should().ContainSingle();
        reads.Should().Be(2);
    }

    // An array's strings, or none.
    private static string?[] Strings(JsonNode? node) => node is JsonArray array ? [.. array.Select(item => item?.GetValue<string>())] : [];

    // A sector image's file system and volume, as "DOS 3.3 254", or " " for none.
    private static string Catalog(string extension, byte[] image)
    {
        JsonObject metadata = ImageMetadata.Read(extension, image);
        return $"{metadata["fileSystem"]?.GetValue<string>()} {metadata["volume"]?.GetValue<string>()}";
    }

    /// <summary>
    ///  Makes a WOZ2 file of an INFO chunk, and a META chunk when given, with no tracks.
    /// </summary>
    /// <param name="compatible">The compatible hardware.</param>
    /// <param name="memory">The memory it needs.</param>
    /// <param name="meta">The META chunk's text, or null for none.</param>
    /// <returns>The file.</returns>
    internal static byte[] Woz(int compatible, int memory, string? meta)
    {
        using MemoryStream stream = new();
        stream.Write("WOZ2"u8);
        stream.Write([0xFF, 0x0A, 0x0D, 0x0A, 0, 0, 0, 0]);
        byte[] info = new byte[60];
        info[0] = 2;
        info[1] = 1;
        Encoding.UTF8.GetBytes("Retrocore tests".PadRight(32)).CopyTo(info, 5);
        info[37] = 1;
        BinaryPrimitives.WriteUInt16LittleEndian(info.AsSpan(40), (ushort)compatible);
        BinaryPrimitives.WriteUInt16LittleEndian(info.AsSpan(42), (ushort)memory);
        Chunk(stream, "INFO", info);
        if (meta is not null) { Chunk(stream, "META", Encoding.UTF8.GetBytes(meta)); }
        return stream.ToArray();
    }

    private static void Chunk(Stream stream, string id, byte[] data)
    {
        stream.Write(Encoding.ASCII.GetBytes(id));
        Span<byte> length = stackalloc byte[4];
        BinaryPrimitives.WriteUInt32LittleEndian(length, (uint)data.Length);
        stream.Write(length);
        stream.Write(data);
    }

    // A 2MG file of data in an order, with flags and a comment after the data.
    private static byte[] TwoImg(byte[] data, uint order, uint flags, ReadOnlySpan<byte> comment)
    {
        byte[] file = new byte[64 + data.Length + comment.Length];
        "2IMG"u8.CopyTo(file);
        "RTST"u8.CopyTo(file.AsSpan(4));
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(8), 64);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(10), 1);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(12), order);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(16), flags);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(20), order == 1 ? (uint)(data.Length / 512) : 0);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(24), 64);
        BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(28), (uint)data.Length);
        if (comment.Length != 0)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(32), (uint)(64 + data.Length));
            BinaryPrimitives.WriteUInt32LittleEndian(file.AsSpan(36), (uint)comment.Length);
        }

        data.CopyTo(file, 64);
        comment.CopyTo(file.AsSpan(64 + data.Length));
        return file;
    }
}
