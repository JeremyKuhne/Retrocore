// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Trs80Model100;
using Retrocore.Media.Tpdd;

namespace Retrocore.Hosting;

internal sealed partial class Trs80Model100DebugTarget
{
    /// <summary>
    ///  Puts a disk image or a folder in the Portable Disk Drive, which plugs it into the RS-232 port.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A <c>.pdd1</c> image makes it a TPDD, a <c>.pdd2</c> a TPDD-2; the image is read before the disk in the drive
    ///   comes out, so one that cannot be read leaves it in, and a changed disk in it is asked about first, as any is
    ///   (<see cref="MediaActions"/>). A folder is served as a TPDD's disk, its files written as the machine writes them.
    ///  </para>
    /// </remarks>
    /// <param name="path">The image or the folder.</param>
    /// <exception cref="ArgumentException">Neither a file nor a folder is there.</exception>
    /// <exception cref="InvalidDataException">
    ///  The file is not a .pdd1 or .pdd2 image, or its name says one model and it holds the other.
    /// </exception>
    internal void InsertDisk(string path)
    {
        string full = Path.GetFullPath(path);
        Trs80Model100DiskDrive drive = _machine.Bus.Serial.DiskDrive;
        if (Directory.Exists(full))
        {
            MediaLibraries.RefuseServed(full);
            drive.Eject();
            drive.Insert(new TpddFolder(full));
            return;
        }

        if (!File.Exists(full)) { throw new ArgumentException($"The disk {full} does not exist."); }
        byte[] bytes = File.ReadAllBytes(full);
        TpddDisk disk = TpddDisk.Load(bytes);
        string format = Trs80Model100DiskDrive.Format(disk);
        string extension = Path.GetExtension(full);
        if ((extension.Equals(".pdd1", StringComparison.OrdinalIgnoreCase) && format != "PDD1")
            || (extension.Equals(".pdd2", StringComparison.OrdinalIgnoreCase) && format != "PDD2"))
        {
            throw new InvalidDataException($"{full} holds a {format} disk, not a {extension[1..].ToUpperInvariant()} disk.");
        }

        drive.Eject();
        MediaActions.Register(disk, full, TpddDiskCodec.For(format), bytes);
        drive.Insert(disk, full);
    }
}
