// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using System.Runtime.Versioning;

namespace Retrocore.Desktop;

/// <summary>
///  The app's bundle on macOS, a folder whose signature no longer holds once anything in it changes.
/// </summary>
internal static partial class MacApp
{
    private const string ObjectiveC = "/usr/lib/libobjc.A.dylib";

    /// <summary>
    ///  Gets whether a program is in an app's bundle.
    /// </summary>
    /// <param name="program">The program's folder.</param>
    /// <returns>Whether it is where a bundle has its program.</returns>
    internal static bool Has(string program) =>
        Path.TrimEndingDirectorySeparator(program).EndsWith(".app/Contents/MacOS", StringComparison.Ordinal);

    /// <summary>
    ///  Keeps macOS from handing over the files named on the command line as if they were opened from the Finder too, as
    ///  the app opens those itself. It holds for this run only, and is for before the app's windows start.
    /// </summary>
    [SupportedOSPlatform("macos")]
    internal static void KeepArguments()
    {
        nint name = Send(Class("NSString"), Selector("stringWithUTF8String:"), "NSTreatUnknownArgumentsAsOpen");
        nint no = Send(Class("NSNumber"), Selector("numberWithInt:"), 0);
        nint defaults = Send(Class("NSDictionary"), Selector("dictionaryWithObject:forKey:"), no, name);
        Send(Send(Class("NSUserDefaults"), Selector("standardUserDefaults")), Selector("registerDefaults:"), defaults);
    }

    [LibraryImport(ObjectiveC, EntryPoint = "objc_getClass", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Class(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "sel_registerName", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Selector(string name);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend", StringMarshalling = StringMarshalling.Utf8)]
    private static partial nint Send(nint receiver, nint selector, string argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector, nint argument);

    [LibraryImport(ObjectiveC, EntryPoint = "objc_msgSend")]
    private static partial nint Send(nint receiver, nint selector, nint first, nint second);
}
