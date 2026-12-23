// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Trs80Model100;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Hosting;

internal static partial class MediaActions
{
    /// <summary>
    ///  Takes what a drive's disk holds now, the machine's own writes included, to look at as an image.
    /// </summary>
    /// <param name="device">The drive. The machine must not run while this is called.</param>
    /// <returns>
    ///  What makes the image, which can take time and may run beside the machine: the image, or null when no format the
    ///  drive saves holds the disk. Null when the drive is empty or its medium is none.
    /// </returns>
    internal static Func<DriveImage?>? ImageOf(IDevice device)
    {
        if (device is not IMediumSlot { Medium: { } medium }) { return null; }

        // Its own image's format first, which the image's name need not say, then the drive's others.
        string? own = Source(medium)?.Codec?.Format;
        string named = Path.GetExtension(device.Media?.Label ?? "").TrimStart('.');
        List<(string Extension, IImageCodec Codec)> codecs = [];

        // A Model 100's own file, such as a .BA, is one of the tape's, and only its recording has them all.
        if (medium is Trs80Model100Tape) { own = named = Trs80Model100TapeCodec.Name; }

        foreach (string format in device.Info.SaveFormats.OrderByDescending(format => Is(format, own)).ThenByDescending(format => Is(format, named)))
        {
            if (CodecFor(device, medium, format) is { } codec) { codecs.Add((format, codec)); }
        }

        DiskStamp stamp = DiskStamp.Of(medium);
        MediumSnapshot snapshot = medium.Snapshot();
        return () =>
        {
            DriveImage? lossy = null;
            foreach ((string extension, IImageCodec codec) in codecs)
            {
                EncodedImage encoded;
                try
                {
                    encoded = codec.Encode(snapshot);
                }
                catch (Exception exception) when (exception is InvalidDataException or ArgumentException or NotSupportedException)
                {
                    // A format the disk does not fit at all.
                    continue;
                }

                if (encoded.IsLossless)
                {
                    return new(encoded.Bytes, extension, IsWhole: true, stamp);
                }

                lossy ??= new(encoded.Bytes, extension, IsWhole: false, stamp);
            }

            return lossy;
        };

        static bool Is(string format, string? other) => string.Equals(format, other, StringComparison.OrdinalIgnoreCase);
    }
}
