// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  The system's trash, the Recycle Bin on Windows, which is the only one so far that things are put in.
/// </summary>
internal static partial class Trash
{
    // SHFileOperationW's FO_DELETE, and its flags: no progress, no question of its own, the Recycle Bin, no error
    // window, and a warning where there is no bin to put it in, as on a network drive.
    private const uint Delete = 3;
    private const ushort Silent = 0x0004;
    private const ushort NoConfirmation = 0x0010;
    private const ushort AllowUndo = 0x0040;
    private const ushort NoErrorWindow = 0x0400;
    private const ushort WarnIfDestroyed = 0x4000;

    /// <summary>
    ///  Gets whether there is one.
    /// </summary>
    internal static bool IsSupported => OperatingSystem.IsWindows();

    /// <summary>
    ///  Puts a file, or a folder with all it holds, in the trash.
    /// </summary>
    /// <param name="path">Its full path.</param>
    /// <exception cref="IOException">It is not put there.</exception>
    /// <exception cref="PlatformNotSupportedException">There is none here.</exception>
    internal static unsafe void Put(string path)
    {
        if (!IsSupported) { throw new PlatformNotSupportedException(); }

        // A list of paths, which a second null ends.
        fixed (char* from = $"{path}\0\0")
        {
            ShellFileOperation operation = new()
            {
                Function = Delete, From = from, Flags = Silent | NoConfirmation | AllowUndo | NoErrorWindow | WarnIfDestroyed
            };

            int result = SHFileOperationW(&operation);
            if (result != 0 || operation.Aborted != 0)
            {
                throw new IOException(result != 0 ? $"{path} could not be deleted (error {result})." : $"{path} was not deleted.");
            }
        }
    }

    [LibraryImport("shell32.dll")]
    private static unsafe partial int SHFileOperationW(ShellFileOperation* operation);
}
