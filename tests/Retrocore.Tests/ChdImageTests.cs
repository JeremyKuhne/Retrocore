// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Media;
using Retrocore.Media.Chd;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  MAME's compressed hard disks: every version and compression of them, and the machines, volumes and formats that
///  their disks go to.
/// </summary>
[TestClass]
public sealed class ChdImageTests
{
    private const int HunkSize = 1024;

    // Made by MAME 0.264's chdman, whose list of the hunks says: one stored, two the same as another, two each of LZMA
    // and deflate, one of Huffman codes and three of FLAC, of samples in both orders of bytes.
    private const string Mixed = """
        TUNvbXBySEQAAAB8AAAABWx6bWF6bGliaHVmZmZsYWMAAAAAAAAsAAAAAAAAAAzNAAAAAAAAAHwAAAQAAAACAN5DS9T9WljbKgfQgkQcUi8iYpdxqT9q
        dEM3DiGvoj6T+jOsCQkVKQEAAAAAAAAAAAAAAAAAAAAAAAAAAEdEREQBAAAfAAAAAAAAAABDWUxTOjEsSEVBRFM6MixTRUNTOjExLEJQUzo1MTIAABzg
        fMRvOiayBchkwCoTnRZueVwweCaCOzkpl7lW/D4sfuwcP7rEAQVYtyYfOmpO7iwk/jdIy5nWSfGHhSgK8YA9AO3+TixUUiAFZqogpqRx9m5Pt9ZFExz1
        0Kz64f/p1ym+UlkOABsNwCYFYVZOD9AdlY+lRlyXoCNYVJeeb48AzvZeKsvvuYaeA2Ai+5eE/hz1nzi2fvwJeU+saAJinxh8WoZOLMyRjq862TQz8m73
        0O3YYnREefULMmN88OwGf+Osl00BLrSgX+8SFUGBbY63ODAci2QiZPY24PMxYjOxZsSqzV++bGstYr2uvcwKVwmhfsy8UzTbjuxY46OWSUcCZ06KdRSW
        OUsEAsHqDAhfc9jaq3cmvJKwvdiRu38F9dpGHkx6HUSO701uzW6tSS7s2IBERa3XqMnTZCQp+2VKm44GIHWny1v5xriwOMb/YwciDD04hSYymHB3cFRt
        g4+WBDNOoOaRTkr3/L3whoKHcREzX1H0IlplVn9USkQ5Yg8TAtBIvyLI2e+nUGyDYkG4x4AAvPLZkWXrGigCoHvqvnEL+EFRad6LMPQtCw0ifp91zMnx
        mvqZ0Cqt4W8HArLQZ2uqfqQSf/xn4DB54MzV4jRfXtbllJkEuwGyDUgMZI+mCB1lDHP7mpEmMeKOmJNU+9GSEQ8HUU13S0285z+YjBsEirCwZ/gXF0jM
        uAyOGi2H+ZiKkjCUB+zgKVn9q+K/jMNJHMIFyiodJvROhukJ5vL7YPHDgl9q1/KGS7yzXg2gwX/u4wgm1AaC1xKwoP7pOLQZUTVcSZtzHtkr8t8DTEx+
        NQ1g784n1nPh0xgdl/p4yN3OC58Ea1w5KAEFNhSadmbXsMwDzLW9hhGYNXHVbRPSHbjS9DepEGF3wNGP3gTh0rUVmZVyfbLAQkD+2EP3MdJB8R5ZO/xJ
        WcAo45gA2FkCL9ggopgr9QLSm7bcptWPmw82vJrjv2GNLOFBLZGod1uTGsmEUzRvImwODbCwiKJcOZeV3IXu8vugNZTSMWTM5XM700dSo0XPXimqVRYY
        ZgoBoXgLA0RlCqycG69AkEz/+IkYAERGAAcBvQOABTxzr7GN0QBlIRkhdDBQucMV3sRxgxJ8qcCJTww9XBBBZIOGDyIUoYWeFBFCbpwxanlV5pgooe++
        CFEhKt/K+dylv+CF/6bUfEwPUk5QkJ8ZcLThpk4FqpGFaSFjjEpiShh6nU87GLscyeOstRxTZKGE6OQg4wGpCgOJ1oqwh8rMQEJQLOcp57COJNI0p3AT
        zM/j2zqjEjZc15NmKkWNaCCjQf5jkD1jKJerNSNFMFoMwH4jf/uAvYF6gjm5Ufj5REBJLkGTIWRCI0mMkktiq1E3AvB7rN0jMUHf6ThIqhMmcXPiwnIs
        VSfsUPyz61SR+40n/iEPrcTWkYNmPHwlQi4S8XPYq1Zaybj3jISovYWRc+h0U2ieulW8EhIIixF5soqsjVoiad28XUafFRawjXksBEwmy4/e/XC8f9gm
        aC6y/om0IVbYEyHCtfN+WZ/slNUtURJIO+Wl428hVyBEUhLLiFobIOSQOglk+CSKkDh1wQOuEsfwlZA8GQoTOQIjjri5Z0Bi6Ez/+ImoAAtG/lP/2AFn
        AvRypex3hwCTZeZzhh8itiKeesOkSWdq0VjVY/GsF0M93ru7pN/SQL60ug+cbjrs/ekjKr0NOkkk4HMppLKESCkrnp/a446e3hKRC+RhuRKiRUxKjSqm
        zT6SXY+tW/JpfrivzhXKlVbfKDKCBmiDvaOCPeVg7TBNh+pA/RQVJI0ZpGn8L+hHbYhlWjxMgZLaRUn0pGnec9ji8hKE8ij6Bomw8i93zX2ordLb2ekT
        EkhE5y91sdKOtNpSWK4KCgTjgn0gKx1c0UEbtES1es62ORHBrb+rlmS5odbEPze7NOwrhUqH5VArUSpvUTR6cIcEzSewi5eRJn2LSYRIWzaUm1RFyzks
        xdZPOLcjDy+BYyrnXaTWxkSl8UtmqChPDMzSJ85WeSHfszYEd/dJyoM3Nz13M3lEPw38TqWKHP9TmT9O9+e/ifviUnSM8JP6tufRA3sXEI0X0HzUTEJd
        wooNOVxh2ZeJGCYo5NKBVEufYKiJdIiYHXbZJecSrkk2SBcRusJblSuDK+y9DFBjS9QzSvaTdEZ46s/1a0CCA0L/+ImoAAtGAAcBnwM/BNxypex3B4CJ
        LRHMFqwFvIQ8xohPpLLF+baVql1A6w3VIr2GS9+CeCsXyunXXVhtna7/X7pmaE1RMsXdTvUnZ2z8v3vPNux9Wvz3irUUOEq3PFGag8+S0UegUyHKYKJC
        EXjHMBb7jyhAh8Y90evIIbmUljilaPMoIvdw68V5BFGBFZVXqPUZl4piM9r/Jt/TmK5VTZVyqR/tuCpfBPEys/P0ZxTsk1qVjZaN/FkfcNOkHsUCBE00
        kt4gU+EolpCil0T//gAQAA/uZp7eoBGkiajvo9NFWyHVcFTg2ucg2LvbZ698OliNvoGaJo1kfKS6JnIjJSVDNxjKcUMKhIKjkcR4h4hwyJYGCrA5VD3n
        QoGGSoFjcg5qZ5PY04qFjqTlMKMtYgsRhaZ4mXcNuL+Xz3eVB1esTND/Cqecm10blW0X00fOkW83RRoNudE1CtHjpJVCdippZ9QpWBrOQhsQPMuDCi4w
        14FlsnKBzaQeNIErEAoqKOChEENFQeePhDSxB1z1mQ4R3zKYwPvF0TAqrEzlVPp/kqitVDX49IWXlEtLQ/JoqZ1FrImBQTHGPHQQr1EC40xfIeRtCW/f
        7TJz3p0uFINJZ4hTRik2XvaiJSi479H+N0dlgf+tk0vsUxbLOeUGpHhgqa0yKxymyMoTMu3IrderQyPMdR0GEK3E2Vjdh8wvbwzXx+Wia9O42wF8Gly6
        7VX37sl530hW+nPcSCCObel9hS2+fZROhlCwPs/t4TPhZuVspMcadySFQP5FMv72tyOJhQM5ofwYStvl/O1klofovBYkNMwEaRhfHu3GQ3V7MGAOS5H9
        KyVzXgnmzZOCEG0lXm85XAEzsVTpZL/DpK7VFHFeOXFVYeQ6l+I/LZggiZ0xOVy+OCw+9TvUXAxRyN9LTgHg0cqSH4TCXu9ARuhgT1kXpaMx+Uj3mArr
        +wvBy975mPuV84Cv7YEl6KnlGU7lqcAJUPdtqLtkX3UAAz5Dvw+rpghpPL043MQ8JrwdfUpYlrWdVoAooF7Qpm5yiO1qS90+g3eXNV09RULlZhI7DFFH
        zCELbAd9CrAtOtUSzpwxHTKnn1+rCyXEtAW1s+wNuGirAEHaLpHK095aJ9PBTTyVOhscJemFsEhuWxeju4gZCWk58P7JaeY2ZpU+fhhNJbXOlufpOyJb
        bUU0zovBXfbYuZ+puBbUUCqTeamLmygJ5H4iYticAwhsxO80SS/N5sxbPu/sHLXRYTkm4htrc7qnhhiKlkwQorxho6KCCiW5kgzfF2hcqmliO8gqAA9F
        bWLmZgEWw8/EOKVDgy+W955n8QKMkl4OP0UbpYc8JdKT7/SPfXOG5Glnr1lz2T+YbU9GpRDGFpSz4JlxWucUmnKH6e9CSYCEVB/Iu9GGK34kgJ0/R/BD
        KvQATOfTLxoA3bZDCzFVwA8ULhKIXyl1Bpng7mduRocv79zXPLJrwigS8PEO2+tn6d4rZMcz5dsaKmApA7vy1Zx5SQmN8QkkqEIs4PD4gn8ygJRrJBsN
        xmkBoRMz5o+shEBTq5vFkoekq1vHgcXlyKXn7T2k5nZNamO5OdCZmvmcMiy1LLUJMoLusDNP4gtTEFo+3kwrKj+gJORpDOLNev6ymazjcx9sufL+cMhn
        T1l6HF0kt5j/1IlCHaABMmcKYAG6LNjSIMhvtJrEvlHaiem6pBt3Fz6aFOSm472X5dCnJjTWc/545ixAwdc5Wt0h/6W98xr53OxCtMt3O4163qS08u8J
        IWWOH1th5FUvhyrkE1Tpv0h62OyLrfKxnahe8WbEZ9hWiGdDBfAwtpfLcg0wxRdEMhzIosYIxY1VVuKtqCahb3Q+jK8q3NfJFozS6i5c84Wb5c34cXTq
        Qw6OrUsJUlqkhc627dx3E/fS2Ojk6gSNN2go3hVjYBgFo2AUjFQAAGNgZGJmYWVjZxilR+lResTRAAAAACYAAAAAAKubRQsDAAATAjIQcBVM5wzP/GGc
        3wkql5gZXgKjVcfKaRQpkJhAXbt+AlIcKA==
        """;

    // Likewise, of Zstandard.
    private const string Zstandard = """
        TUNvbXBySEQAAAB8AAAABXpzdGQAAAAAAAAAAAAAAAAAAAAAAAAMAAAAAAAAAAPRAAAAAAAAAHwAAAQAAAACAN00cKEOIOtiGJmkKY7n2//+bvz8DHcd
        qyLaejx83qs78aoUkvOwm2wAAAAAAAAAAAAAAAAAAAAAAAAAAEdEREQBAAAeAAAAAAAAAABDWUxTOjEsSEVBRFM6MixTRUNTOjMsQlBTOjUxMgAotS/9
        YAADlQIAMgQOEaDtsPJoB5n/DZRSauHpoupryxnEIMWkLmsQgxSTurxBDFJM6vLBWie+FTxrd93oqf31grChMwcfqBDo7v8Z4DcDEP7/JR/gtjFaqRoh
        pSi1L/1gAAOVAgAyBA4RoO2w8mjrU9X4TUopleGpYjXcpGQQI3W5SdEgRupyk7JBjNRlPljLxCMFz9odQuep/aEFYTtvDh+oEOju/xngNwMQ/v8lH+NM
        11shDZ5SKLUv/WAAAy0TAMb/lhZwmBE3oOFdvLzv1b3L1VHV4r+XliTJjwCNAJEA10xsHOOgNXw//72aeyQiqNPQwfLCsJ0A3BEsphiV0khdEDIMZP8W
        WYBcQPpby6u1MAnLTUnF9qQwyKYzUq9bi/jA2Ow+Ta1uzW5R75ZGYTShTJG06w/+dkBjd8Vq8trcrdTGpvt6QEkTAjB4TrLmKKlodT540uR5shyPXXKb
        ho6X2VfU4A4Aute1V6xlkS1PKb1NU3fRURIeFign71VRolqKCaFkau5TWpy1MJheFFowRYkT7JoEqTy39vqiEa9mA08CgZ/xf2qY+qquHUqWISS8hbf6
        QKfqa8YrM9d9+o40VFTRBUF6qU1Ow1+N85W+BIpCEVkvm5gtz4sBL/KBxijxQkl9z2YgeUiTQDAxIZ5rqETlzyqZlgl6qQPXhblh2FvLLOCIvTazVPWw
        PSSShnGtC3wGSHdj5OpfRmBUi9NZ70i/hLUk4McGBeB7fifbhG5DjitNVFACSemeQLEc14OLpG2YyN1/BUIPvGZ5pxbnr9W+CMaRYfvy6Abqhnb0SF3S
        JCENtDQBZvwfX+3PzsTZGYnDjCpj5h+2uHiywOVI+hjAv4GFfRh4YcQMDvT6wsr6UNwIQASvBELhiGFRUUXF67loVJQj6h26c4bymKnKLpL78u7F3BUv
        xDhHsQBiDyxYR95oqA2UNTa3jlEntgjFWVrEfslFeW0uNier0bltR6cAyk9hj1Ngvw1mYRvQcnQ4O41/K8szToxK6H4Jtl9oDizbK1cxs6MstdiB94tA
        UEP1lvwE3BjqjrbKEgEAE98gpAEAAAAPAAAAAACqosoKAAAAERAxEQWFx/4xcN8Kby8w
        """;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-chd-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Every compression reads as chdman itself extracts it.
    /// </summary>
    /// <param name="image">The image, in Base64.</param>
    /// <param name="hash">The SHA-256 of the disk that chdman extracts from it.</param>
    [TestMethod]
    [DataRow(Mixed, "9898E182EB8B9385EE44F6B39ED6BA19C591A837EBBE022AB679AFA97C6187AB")]
    [DataRow(Zstandard, "B149411E890D48BB718F754E0131B269D15913B86D1E40AF12951015BED5C25A")]
    public void ReadsWhatChdmanMade(string image, string hash) =>
        Convert.ToHexString(SHA256.HashData(ChdImage.Read(Convert.FromBase64String(image)))).Should().Be(hash);

    /// <summary>
    ///  An image that is cut short or has a wrong byte is refused, or reads as it did when nothing reads that byte.
    /// </summary>
    /// <param name="image">The image, in Base64.</param>
    [TestMethod]
    [DataRow(Mixed)]
    [DataRow(Zstandard)]
    public void DamageIsFound(string image)
    {
        byte[] good = Convert.FromBase64String(image);
        byte[] disk = ChdImage.Read(good);
        for (int length = 8; length < good.Length; length += 7) { OrRefuses(good[..length]); }
        for (int at = 8; at < good.Length; at++)
        {
            byte[] bad = [.. good];
            bad[at] ^= (byte)(1 << (at % 8));

            // The disk's own length has no checksum, so a wrong one that has the same hunks reads.
            if (at is >= 32 and < 40) { continue; }
            OrRefuses(bad);
        }

        void OrRefuses(byte[] bad)
        {
            try
            {
                ChdImage.Read(bad).AsSpan().SequenceEqual(disk).Should().BeTrue();
            }
            catch (InvalidDataException exception)
            {
                exception.Message.Should().StartWith("The CHD");
            }
        }
    }

    /// <summary>
    ///  The older versions read, whose maps are not compressed.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    [DataRow(4)]
    public void OlderVersionsRead(int version)
    {
        byte[] disk = Disk(hunks: 6);
        byte[] image = Old(version, disk);
        ChdImage.Read(image).Should().Equal(disk);

        // Of these only the later two have checksums.
        image[^1] ^= 1;
        if (version < 3) { ChdImage.Read(image).Should().NotEqual(disk); }
        else { Refusal(image).Should().Contain("checksum of its hunk 5"); }

        image = Old(version, disk);
        image[19] = 1;
        Refusal(image).Should().Contain("its parent");
    }

    /// <summary>
    ///  An image with no compression has a hunk that was never written nowhere, and its last hunk can be longer than the
    ///  disk.
    /// </summary>
    [TestMethod]
    public void StoredHunksRead()
    {
        byte[] disk = [.. Disk(hunks: 3), .. new byte[HunkSize], .. Disk(hunks: 1)[..512]];
        byte[] image = Stored(disk);
        BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(124 + 12)).Should().Be(0);
        ChdImage.Read(image).Should().Equal(disk);
    }

    /// <summary>
    ///  What is not a whole hard disk is refused, with the reason.
    /// </summary>
    [TestMethod]
    public void OnlyAWholeHardDiskReads()
    {
        byte[] disk = Disk(hunks: 2);
        Refusal(Stored(disk, "CHT2")).Should().Contain("a CD-ROM");
        Refusal(Stored(disk, "DVD ")).Should().Contain("a DVD");
        ChdImage.Read(Stored(disk, "GDDD")).Should().Equal(disk);

        byte[] child = Stored(disk);
        child[110] = 1;
        Refusal(child).Should().Contain("its parent").And.Contain("chdman");
        MediaReading reading = MediaRecognizer.Read(child, ".chd").Single();
        reading.Format.Should().Be("CHD");
        reading.Notes.Should().ContainSingle().Which.Should().Contain("its parent");

        byte[] later = Stored(disk);
        later[15] = 6;
        Refusal(later).Should().Contain("version 6");

        // Hunks smaller than any disk's sectors, of which there could be too many to count.
        byte[] small = Convert.FromBase64String(Mixed);
        BinaryPrimitives.WriteUInt64BigEndian(small.AsSpan(32), int.MaxValue - 100);
        BinaryPrimitives.WriteUInt32BigEndian(small.AsSpan(56), 1);
        Refusal(small).Should().Contain("no size");

        // More than an array holds, and a list that goes round.
        byte[] large = Stored(disk);
        large[35] = 1;
        Refusal(large).Should().Contain("2 GB");
        byte[] round = Stored(disk, "GDDD");
        BinaryPrimitives.WriteUInt64BigEndian(round.AsSpan(^8), BinaryPrimitives.ReadUInt64BigEndian(round.AsSpan(48)));
        Refusal(round).Should().Contain("no end");
    }

    /// <summary>
    ///  Each file system that a hard disk here has lists from a CHD. A change is refused, and the disk converts to its
    ///  sectors.
    /// </summary>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="extension">An extension that it is made with.</param>
    /// <param name="kilobytes">Its size, or null for its kind's.</param>
    /// <param name="system">The file system.</param>
    /// <param name="machine">The machine that the Desktop opens it in, or null for one to be picked.</param>
    [TestMethod]
    [DataRow("prodos", ".hdv", 2048, "ProDOS", "apple2-iie-enhanced")]
    [DataRow("mac800", ".img", null, "HFS", "macplus")]
    [DataRow("adfs-320", ".adf", null, "Acorn ADFS", null)]
    [DataRow("ti99-hd", ".hda", null, "TI-99/4A hard disk", null)]
    [DataRow("atarist-hd", ".img", 4096, "FAT16", "atarist")]
    public void VolumesAreOnlyRead(string kind, string extension, int? kilobytes, string system, string? machine)
    {
        NewImageKind made = NewImage.Kinds.First(item => item.Id == kind);
        byte[] disk = NewImage.Create(made, extension, name: null, kilobytes);
        byte[] image = Stored(disk);
        MediaReading reading = MediaRecognizer.Read(image, ".chd").Single();
        reading.Format.Should().Be("CHD");
        IMediaVolume volume = reading.Volumes.Single();
        volume.FileSystem.Should().Be(system);
        volume.List().Should().NotBeNull();
        Action change = () => ((IEditableVolume)volume).Write("NEW", [1, 2, 3]);
        change.Should().Throw<InvalidDataException>().WithMessage("*only read*HDA*");

        RawDisk sectors = RawDisk.Open(image, ".chd", reading);
        sectors.Format.Should().Be("CHD");
        sectors.ReadSector(2).Should().Equal(disk[1024..1536]);
        foreach (string format in (string[])["hda", "img", "hdv"])
        {
            ImageConverter.Convert(image, ".chd", reading, format).Image.Bytes.Should().Equal(disk);
        }

        string path = Path.Join(_folder, "disk.chd");
        File.WriteAllBytes(path, image);
        StartFile.Best(path)?.Machine.Id.Should().Be(machine);
    }

    /// <summary>
    ///  A ProFile takes a CHD, whose changes save only to another image.
    /// </summary>
    [TestMethod]
    public void AProFileTakesOne()
    {
        byte[] disk = Disk(hunks: 8);
        byte[] image = Stored(disk);
        string path = Path.Join(_folder, "disk.chd");
        File.WriteAllBytes(path, image);

        ProFileDrive drive = new("slot4profile", ".PROFILE", "ProFile card", () => 0, activityTime: 1);
        drive.Info.Formats.Should().Contain("chd");
        drive.Info.SaveFormats.Should().NotContain("chd");
        ProFileMedia.Insert(drive, path);
        drive.Media?.Format.Should().Be("CHD");
        byte[] block = new byte[512];
        drive.Image?.ReadBlock(5, block);
        block.Should().Equal(disk[2560..3072]);

        block.AsSpan().Fill(0x5A);
        drive.Image?.WriteBlock(5, block);
        MediaActions.Device(drive, "save", [])?.String("outcome").Should().Be("readOnly");
        string copy = Path.Join(_folder, "copy.hdv");
        MediaActions.Save(drive, new() { ["path"] = copy }).String("outcome").Should().Be("saved");
        File.ReadAllBytes(copy).AsSpan(2560, 512).ToArray().Should().Equal(block);
        File.ReadAllBytes(path).Should().Equal(image);
        drive.Media?.Label.Should().Be(copy);
        ((Action)(() => DiskIIImage.Load(image, ".chd"))).Should().Throw<InvalidDataException>().WithMessage("*hard disk*");

        // The file of the largest disk is longer than the disk, and one more block is too many.
        byte[] largest = [.. Enumerable.Repeat((byte)0xA5, 65535 * 512)];
        File.WriteAllBytes(path, Stored(largest));
        ProFileMedia.Insert(drive, path);
        drive.Image?.BlockCount.Should().Be(65535);
        File.WriteAllBytes(path, Stored([.. largest, .. new byte[512]]));
        ((Action)(() => ProFileMedia.Insert(drive, path))).Should().Throw<InvalidDataException>().WithMessage("*65535*");
    }

    /// <summary>
    ///  An Apple IIgs doesn't take a CHD for a floppy when its file has a floppy's length.
    /// </summary>
    [TestMethod]
    public void AFloppysLengthMakesNoFloppy()
    {
        string path = Path.Join(_folder, "disk.chd");
        byte[] image = Stored(Disk(hunks: 8));
        foreach (int length in (int[])[35 * 4096, 819_200])
        {
            File.WriteAllBytes(path, [.. image, .. new byte[length - image.Length]]);
            Apple2gsDebugTarget.IsFloppy(path).Should().BeFalse();
        }
    }

    /// <summary>
    ///  A hard disk port, such as the Macintosh Plus's, takes one likewise.
    /// </summary>
    [TestMethod]
    public void AHardDiskPortTakesOne()
    {
        byte[] disk = Disk(hunks: 8);
        string path = Path.Join(_folder, "disk.chd");
        File.WriteAllBytes(path, Stored(disk));

        string roms = MacDebugTargetTests.RomFolder();
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new JsonObject
            {
                ["machine"] = "macplus",
                ["romDirectory"] = roms,
                ["hardDisks"] = new JsonArray(path)
            });

            ScsiHardDiskSlot place = target.Machine.Bus.HardDisks[0];
            place.BlockCount.Should().Be(16);
            place.Media?.Format.Should().Be("CHD");
            place.Info.Formats.Should().Contain("chd");
            place.Info.SaveFormats.Should().NotContain("chd");
            place.Info.Blanks.Should().OnlyContain(blank => !blank.Formats.Contains("chd"));
            string copy = Path.Join(_folder, "copy.hda");
            JsonObject save = new()
            {
                ["device"] = "hardDisk",
                ["drive"] = 0,
                ["action"] = "save",
                ["path"] = copy
            };

            target.Requests["retro/media"](save);
            File.ReadAllBytes(copy).Should().Equal(disk);
        }
        finally
        {
            Directory.Delete(roms, recursive: true);
        }
    }

    private static string Refusal(byte[] image) =>
        ((Action)(() => ChdImage.Read(image))).Should().Throw<InvalidDataException>().Which.Message;

    // Hunks that each kind of entry in a map suits: text, noise, eight bytes that repeat, the text again, and noise.
    private static byte[] Disk(int hunks)
    {
        Random random = new(1);
        byte[] text = [.. Enumerable.Range(0, HunkSize).Select(index => (byte)"A hard disk's text. "[index % 20])];
        byte[] noise = new byte[HunkSize];
        List<byte> disk = [];
        for (int hunk = 0; hunk < hunks; hunk++)
        {
            random.NextBytes(noise);
            disk.AddRange((hunk % 4) switch
            {
                0 or 3 => text,
                2 => [.. Enumerable.Range(0, HunkSize).Select(index => (byte)(index % 8))],
                _ => noise
            });
        }

        return [.. disk];
    }

    // A version 5 with no compression, and an entry of metadata at its end when one is named.
    private static byte[] Stored(byte[] disk, string? metadata = null)
    {
        int hunks = (disk.Length + HunkSize - 1) / HunkSize;
        byte[] header = Header(version: 5, 124);
        BinaryPrimitives.WriteUInt64BigEndian(header.AsSpan(32), (ulong)disk.Length);
        BinaryPrimitives.WriteUInt64BigEndian(header.AsSpan(40), 124);
        BinaryPrimitives.WriteUInt32BigEndian(header.AsSpan(56), HunkSize);
        BinaryPrimitives.WriteUInt32BigEndian(header.AsSpan(60), 512);
        byte[] map = new byte[hunks * 4];
        int first = (header.Length + map.Length + HunkSize - 1) / HunkSize;
        List<byte> image = [.. header, .. map];
        image.AddRange(new byte[(first * HunkSize) - image.Count]);
        for (int hunk = 0; hunk < hunks; hunk++)
        {
            byte[] bytes = new byte[HunkSize];
            disk.AsSpan(hunk * HunkSize, Math.Min(HunkSize, disk.Length - (hunk * HunkSize))).CopyTo(bytes);
            if (!bytes.AsSpan().ContainsAnyExcept((byte)0)) { continue; }
            BinaryPrimitives.WriteUInt32BigEndian(map.AsSpan(hunk * 4), (uint)(image.Count / HunkSize));
            image.AddRange(bytes);
        }

        byte[] made = [.. image];
        map.CopyTo(made, header.Length);
        if (metadata is null) { return made; }

        // Its tag, a length of 0, and no next one.
        BinaryPrimitives.WriteUInt64BigEndian(made.AsSpan(48), (ulong)made.Length);
        return [.. made, .. Encoding.ASCII.GetBytes(metadata), .. new byte[12]];
    }

    // Versions 1 to 4 with deflate, as MAME's chd.h and chd.cpp describe them.
    private static byte[] Old(int version, byte[] disk)
    {
        int hunks = disk.Length / HunkSize;
        int length = version switch { 1 => 76, 2 => 80, 3 => 120, _ => 108 };
        byte[] header = Header(version, length);
        Number(20, 1);
        int entry = version < 3 ? 8 : 16;
        if (version < 3)
        {
            Number(24, HunkSize / 512);
            Number(28, hunks);
            Number(32, disk.Length / 512 / 2);
            Number(36, 2);
            Number(40, 1);
            if (version == 2) { Number(76, 512); }
        }
        else
        {
            Number(24, hunks);
            BinaryPrimitives.WriteUInt64BigEndian(header.AsSpan(28), (ulong)disk.Length);
            Number(version == 3 ? 76 : 44, HunkSize);
        }

        byte[] map = new byte[hunks * entry];
        List<byte> data = [];
        for (int hunk = 0; hunk < hunks; hunk++)
        {
            byte[] bytes = disk[(hunk * HunkSize)..((hunk + 1) * HunkSize)];
            byte[] packed = Deflate(bytes);
            bool stored = packed.Length >= HunkSize;
            ulong place = (ulong)(length + map.Length + data.Count);
            Span<byte> at = map.AsSpan(hunk * entry, entry);
            if (version < 3)
            {
                BinaryPrimitives.WriteUInt64BigEndian(at, ((ulong)(stored ? HunkSize : packed.Length) << 44) | place);
                data.AddRange(stored ? bytes : packed);
                continue;
            }

            // The third repeats eight bytes, and the fourth is the same as the first.
            int kind = hunk switch { 2 => 3, 3 => 4, _ => stored ? 2 : 1 };
            BinaryPrimitives.WriteUInt64BigEndian(at, kind switch { 3 => 0x0001020304050607, 4 => 0, _ => place });
            BinaryPrimitives.WriteUInt32BigEndian(at[8..], Crc32(bytes));
            BinaryPrimitives.WriteUInt16BigEndian(at[12..], (ushort)(stored ? HunkSize : packed.Length));
            at[15] = (byte)kind;
            if (kind < 3) { data.AddRange(stored ? bytes : packed); }
        }

        return [.. header, .. map, .. data];

        void Number(int at, int value) => BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(at), value);
    }

    private static byte[] Header(int version, int length)
    {
        byte[] header = new byte[length];
        "MComprHD"u8.CopyTo(header);
        BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(8), length);
        BinaryPrimitives.WriteInt32BigEndian(header.AsSpan(12), version);
        return header;
    }

    private static byte[] Deflate(byte[] bytes)
    {
        using MemoryStream packed = new();
        using (DeflateStream stream = new(packed, CompressionLevel.Optimal, leaveOpen: true)) { stream.Write(bytes); }
        return packed.ToArray();
    }

    // A gzip file ends with this checksum of what is in it, and its length.
    private static uint Crc32(byte[] bytes)
    {
        using MemoryStream packed = new();
        using (GZipStream stream = new(packed, CompressionLevel.Fastest, leaveOpen: true)) { stream.Write(bytes); }
        return BinaryPrimitives.ReadUInt32LittleEndian(packed.ToArray().AsSpan(^8));
    }
}
