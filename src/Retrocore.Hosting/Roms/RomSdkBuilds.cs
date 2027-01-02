// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  Builds any of the library's ROMs from Retrocore's own SDK.
/// </summary>
internal static class RomSdkBuilds
{
    /// <summary>
    ///  Gets what builds them.
    /// </summary>
    /// <returns>
    ///  Builds a ROM from what its entry's <see cref="RomEntry.Sdk"/> names, such as <c>c64/kernal-3</c>.
    /// </returns>
    internal static Func<string, byte[]> All()
    {
        Func<string, byte[]> apple = Apple2DebugTarget.SdkRomBuilder();
        Func<string, byte[]> commodore = CommodoreSdkRoms.Builder();
        Func<string, byte[]> others = SdkRoms.Builder();
        Func<string, byte[]> pc = PcSdkRoms.Builder();
        return name => (SdkRoms.Has(name) ? others : CommodoreSdkRoms.Has(name) ? commodore : PcSdkRoms.Has(name) ? pc : apple)(name);
    }

    /// <summary>
    ///  Gets whether Retrocore's own SDK has the sources of one of them.
    /// </summary>
    /// <param name="name">What the ROM's entry names.</param>
    /// <returns>Whether it can be built.</returns>
    internal static bool HasSources(string name)
    {
        if (SdkRoms.Has(name)) { return SdkRoms.HasSources(name); }
        if (CommodoreSdkRoms.Has(name)) { return CommodoreSdkRoms.HasSources(name); }
        return PcSdkRoms.Has(name) ? PcSdkRoms.HasSources(name) : Apple2DebugTarget.HasSources(name);
    }
}
