// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  The error codes a TPDD returns in operation mode (its software manual's Appendix B, and the Bitchin100 wiki's
///  TPDD Base Protocol for the codes within each class).
/// </summary>
public static class TpddError
{
    /// <summary>
    ///  The operation completed.
    /// </summary>
    public const byte None = 0x00;

    /// <summary>
    ///  The file does not exist.
    /// </summary>
    public const byte FileNotFound = 0x10;

    /// <summary>
    ///  The file exists.
    /// </summary>
    public const byte FileExists = 0x11;

    /// <summary>
    ///  No file name: a command that needs a directory reference came without one (a sequence error).
    /// </summary>
    public const byte NoFileName = 0x30;

    /// <summary>
    ///  A bank the drive or the disk does not have.
    /// </summary>
    public const byte Bank = 0x35;

    /// <summary>
    ///  A parameter the command does not take.
    /// </summary>
    public const byte Parameter = 0x36;

    /// <summary>
    ///  The file is not open for this, or could not be opened so.
    /// </summary>
    public const byte OpenFormatMismatch = 0x37;

    /// <summary>
    ///  A sector number out of range, such as a file control block naming a sector that is not the file's.
    /// </summary>
    public const byte SectorNumber = 0x4A;

    /// <summary>
    ///  A read of the disk failed.
    /// </summary>
    public const byte ReadTimeout = 0x4B;

    /// <summary>
    ///  The disk is write-protected.
    /// </summary>
    public const byte WriteProtected = 0x50;

    /// <summary>
    ///  The disk is not formatted, or has no sectors, as a folder served as a disk has none.
    /// </summary>
    public const byte NotFormatted = 0x5E;

    /// <summary>
    ///  The directory has no room for another file.
    /// </summary>
    public const byte DirectoryFull = 0x60;

    /// <summary>
    ///  The disk has no room for more data.
    /// </summary>
    public const byte DiskFull = 0x61;

    /// <summary>
    ///  The file would be longer than 65,534 bytes.
    /// </summary>
    public const byte FileTooLong = 0x6E;

    /// <summary>
    ///  There is no disk in the drive.
    /// </summary>
    public const byte NoDisk = 0x70;
}
