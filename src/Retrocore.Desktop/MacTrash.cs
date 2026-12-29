// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Runtime.Versioning;

namespace Retrocore.Desktop;

/// <summary>
///  The Trash of macOS, which <c>NSFileManager</c>'s <c>trashItemAtURL:resultingItemURL:error:</c> puts things in.
/// </summary>
[SupportedOSPlatform("macos")]
internal static partial class MacTrash
{
    private const string ObjectiveC = "/usr/lib/libobjc.A.dylib";

    /// <summary>
    ///  Puts files, or folders with all they hold, in the Trash.
    /// </summary>
    /// <param name="paths">Their full paths.</param>
    /// <exception cref="IOException">One of them is not put there. Those before it are.</exception>
    internal static unsafe void Put(IReadOnlyList<string> paths)
    {
        // The classes are Foundation's, which has to be loaded.
        NativeLibrary.Load("/System/Library/Frameworks/Foundation.framework/Foundation");
        nint pool = PushPool();
        try
        {
            nint manager = Send(ClassOf("NSFileManager"), Selector("defaultManager"));
            foreach (string path in paths)
            {
                nint text = Send(ClassOf("NSString"), Selector("stringWithUTF8String:"), path);
                nint url = Send(ClassOf("NSURL"), Selector("fileURLWithPath:"), text);
                nint error = 0;
                byte done = SendTrash(manager, Selector("trashItemAtURL:resultingItemURL:error:"), url, put: null, &error);
                if (done != 0) { continue; }
                nint said = error == 0 ? 0 : Send(Send(error, Selector("localizedDescription")), Selector("UTF8String"));
                throw new IOException(Marshal.PtrToStringUTF8(said) ?? $"{path} could not be put in the Trash.");
            }
        }
        finally
        {
            PopPool(pool);
        }
    }

    [LibraryImport(ObjectiveC, EntryPoint = "objc_autoreleasePoolPush")]
    private static partial nint PushPool();

    [LibraryImport(ObjectiveC, EntryPoint = "objc_autoreleasePoolPop")]
    private static partial void PopPool(nint pool);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_getClass", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint ClassOf(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "sel_registerName", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Selector(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector, nint argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Send(nint receiver, nint selector, string argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static unsafe partial byte SendTrash(nint receiver, nint selector, nint url, nint* put, nint* error);
}
