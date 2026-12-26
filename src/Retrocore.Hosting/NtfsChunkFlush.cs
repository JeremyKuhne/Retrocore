// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.Win32.SafeHandles;
using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

/// <summary>
///  Prepares settings for batching durable chunk writes on one local NTFS volume.
/// </summary>
internal static unsafe partial class NtfsChunkFlush
{
    private const uint FlushFlagsNoSync = 2;

    /// <summary>
    ///  Checks that all of the chunk directories are on the same local NTFS volume.
    /// </summary>
    /// <param name="folders">The directories containing the temporary chunks.</param>
    /// <returns>Whether the chunk writes can be batched.</returns>
    internal static bool CanBatch(HashSet<string> folders)
    {
        if (!OperatingSystem.IsWindows()) { return false; }
        Span<char> buffer = stackalloc char[260];
        string? volume = null;
        try
        {
            fixed (char* path = buffer)
            {
                foreach (string folder in folders)
                {
                    if (GetVolumePathName(Path.GetFullPath(folder), path, (uint)buffer.Length) == 0) { return false; }
                    ReadOnlySpan<char> mount = buffer[..buffer.IndexOf('\0')];
                    if (volume is not null)
                    {
                        if (!mount.Equals(volume, StringComparison.OrdinalIgnoreCase)) { return false; }
                        continue;
                    }

                    volume = new(mount);
                    // DriveInfo queries a drive root, not an NTFS mount directory.
                    if (Path.GetPathRoot(volume) != volume) { return false; }
                    DriveInfo drive = new(volume);
                    if (drive.DriveType != DriveType.Fixed || drive.DriveFormat != "NTFS") { return false; }
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return false;
        }

        return volume is not null;
    }

    /// <summary>
    ///  Tries to write file data and metadata and optionally synchronize the underlying storage device.
    /// </summary>
    /// <param name="file">The file to flush.</param>
    /// <param name="syncDevice">Whether to synchronize the device cache as well.</param>
    /// <returns>Whether the requested flush succeeded.</returns>
    internal static bool TryFlush(SafeFileHandle file, bool syncDevice)
    {
        try
        {
            nint* status = stackalloc nint[2];
            return NtFlushBuffersFileEx(file, syncDevice ? 0 : FlushFlagsNoSync, 0, 0, status) == 0;
        }
        catch (Exception exception) when (exception is EntryPointNotFoundException or DllNotFoundException)
        {
            return false;
        }
    }

    [LibraryImport("kernel32.dll", EntryPoint = "GetVolumePathNameW", StringMarshalling = StringMarshalling.Utf16)]
    private static partial int GetVolumePathName(string file, char* volume, uint length);

    [LibraryImport("ntdll.dll")]
    private static partial int NtFlushBuffersFileEx(
        SafeFileHandle file, uint flags, nint parameters, uint parameterSize, nint* status);
}
