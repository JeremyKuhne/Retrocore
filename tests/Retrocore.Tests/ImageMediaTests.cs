// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  What images are told to be of.
/// </summary>
[TestClass]
public sealed class ImageMediaTests
{
    /// <summary>
    ///  A name and a length say what most images are of, and which have to be read.
    /// </summary>
    /// <param name="extension">The extension.</param>
    /// <param name="length">The length.</param>
    /// <param name="medium">What it is of, or null when it has to be read.</param>
    [TestMethod]
    [DataRow("d64", 174_848, nameof(ImageMedium.Disk525))]
    [DataRow("d81", 819_200, nameof(ImageMedium.Disk35))]
    [DataRow("tap", 1000, nameof(ImageMedium.Tape))]
    [DataRow("crt", 8272, nameof(ImageMedium.Cartridge))]
    [DataRow("dsk", 143_360, nameof(ImageMedium.Disk525))]
    [DataRow("dsk", 116_480, nameof(ImageMedium.Disk525))]
    [DataRow("dsk", 256_256, nameof(ImageMedium.Disk8))]
    [DataRow("dsk", 337_568, nameof(ImageMedium.Disk8))]
    [DataRow("dsk", 76_800, nameof(ImageMedium.Disk525))]
    [DataRow("po", 819_200, nameof(ImageMedium.Disk35))]
    [DataRow("po", 32 * 1024 * 1024, nameof(ImageMedium.HardDisk))]
    [DataRow("2mg", 143_424, nameof(ImageMedium.Disk525))]
    [DataRow("2mg", 819_264, nameof(ImageMedium.Disk35))]
    [DataRow("img", 368_640, nameof(ImageMedium.Disk525))]
    [DataRow("img", 1_474_560, nameof(ImageMedium.Disk35))]
    [DataRow("dsk", 184_320, null)]
    [DataRow("woz", 200_000, null)]
    [DataRow("txt", 200, nameof(ImageMedium.Unknown))]
    public void NamesAndLengthsSay(string extension, long length, string? medium) =>
        (ImageMedia.Known(extension, length)?.ToString()).Should().Be(medium);

    /// <summary>
    ///  A WOZ or A2R capture's header says the size of its disk, once it is read.
    /// </summary>
    /// <param name="extension">The extension.</param>
    /// <param name="at">Where the disk's type is.</param>
    /// <param name="type">The type.</param>
    /// <param name="medium">What it is of.</param>
    [TestMethod]
    [DataRow("woz", 21, 1, nameof(ImageMedium.Disk525))]
    [DataRow("woz", 21, 2, nameof(ImageMedium.Disk35))]
    [DataRow("a2r", 49, 1, nameof(ImageMedium.Disk525))]
    [DataRow("a2r", 49, 2, nameof(ImageMedium.Disk35))]
    [DataRow("a2r", 49, 6, nameof(ImageMedium.Disk8))]
    [DataRow("a2r", 49, 99, nameof(ImageMedium.Unknown))]
    public void ACapturesHeaderSays(string extension, int at, int type, string medium)
    {
        byte[] file = new byte[64];
        file[at] = (byte)type;
        OnFile(extension, file, path =>
        {
            ImageMedia.TryKnow(path, out _).Should().BeFalse("only its header says");
            ImageMedia.Read(path).ToString().Should().Be(medium);
            ImageMedia.TryKnow(path, out ImageMedium known).Should().BeTrue("it was read already");
            known.ToString().Should().Be(medium);
        });
    }

    /// <summary>
    ///  A compressed image is of what the image in it is of, which its name alone says for some.
    /// </summary>
    /// <param name="extension">The image's extension.</param>
    /// <param name="length">The image's length.</param>
    /// <param name="isKnown">Whether its name alone says.</param>
    /// <param name="medium">What it is of.</param>
    [TestMethod]
    [DataRow("d64", 174_848, true, nameof(ImageMedium.Disk525))]
    [DataRow("dsk", 143_360, false, nameof(ImageMedium.Disk525))]
    [DataRow("2mg", 819_264, false, nameof(ImageMedium.Disk35))]
    [DataRow("woz", 64, false, nameof(ImageMedium.Disk35))]
    public void ACompressedImageIsOfItsImage(string extension, int length, bool isKnown, string medium)
    {
        byte[] image = new byte[length];
        if (extension == "woz") { image[21] = 2; }
        using MemoryStream packed = new();
        PackedImage.Compress(new MemoryStream(image), packed);
        OnFile($"{extension}.gz", packed.ToArray(), path =>
        {
            ImageMedia.TryKnow(path, out _).Should().Be(isKnown);
            ImageMedia.Read(path).ToString().Should().Be(medium);
        });
    }

    /// <summary>
    ///  A capture cut short, or a file that is gone, is of nothing known.
    /// </summary>
    [TestMethod]
    public void WhatCannotBeReadIsNotKnown()
    {
        OnFile("woz", new byte[10], path => ImageMedia.Read(path).Should().Be(ImageMedium.Unknown));
        ImageMedia.Read(Path.Join(Path.GetTempPath(), $"gone-{Guid.NewGuid():N}.woz")).Should().Be(ImageMedium.Unknown);
    }

    /// <summary>
    ///  Reading an image that its name says enough of leaves it alone.
    /// </summary>
    [TestMethod]
    public void AD64IsNotRead() => OnFile("d64", CbmDosDisk.Format("DISK", "01").ToD64(), path =>
    {
        using FileStream held = new(path, FileMode.Open, FileAccess.Read, FileShare.None);
        ImageMedia.Read(path).Should().Be(ImageMedium.Disk525);
    });

    private static void OnFile(string extension, byte[] bytes, Action<string> check)
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-medium-{Guid.NewGuid():N}.{extension}");
        File.WriteAllBytes(path, bytes);
        try
        {
            check(path);
        }
        finally
        {
            File.Delete(path);
        }
    }
}
