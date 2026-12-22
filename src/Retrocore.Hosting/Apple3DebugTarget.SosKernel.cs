// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

internal sealed partial class Apple3DebugTarget
{
    // Where SYSGLOB has SOS's version, such as "SOS 1.3   01-NOV-82": the first is 1.3's and 1.1's, the second 1.0's.
    private const ushort SosVersionAddress = 0x1990;
    private const ushort Sos10VersionAddress = 0x1982;

    // The modules of the SOS kernels, in the order the session has them: the one in memory is first, and 1.3's while
    // none is.
    private (int Version, SourceMapModule Module)[] _sosKernels = [];

    /// <summary>
    ///  Gets the release of SOS in memory the SDK's source builds: 130, 110, 109, 100, or 0 for none.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Two kernels call themselves SOS 1.1 and differ in much of their code: 110 is the one of early 1982, whose two
    ///   dates share their code, and 109 the one of 4 September 1981.
    ///  </para>
    /// </remarks>
    internal int SosInMemory
    {
        get
        {
            if (Reads(SosVersionAddress, "SOS 1.3"u8)) { return 130; }
            if (Reads(Sos10VersionAddress, "SOS 1.0  21-NOV-80"u8)) { return 100; }
            if (!Reads(SosVersionAddress, "SOS 1.1"u8)) { return 0; }
            return Reads(SosVersionAddress + 17, "82"u8) ? 110 : Reads(SosVersionAddress + 10, "04-SEP-81"u8) ? 109 : 0;

            bool Reads(int address, ReadOnlySpan<byte> text)
            {
                for (int index = 0; index < text.Length; index++)
                {
                    if (Peek((ushort)(address + index)) != text[index]) { return false; }
                }

                return true;
            }
        }
    }

    // The release whose names the session shows: the one in memory, and 1.3 before any is and with any other SOS.
    private int ShownSos => SosInMemory is int version and not 0 ? version : 130;

    // Adds the releases' kernels, 1.3's first. They share much of their code, from the same source files, but parts of
    // it are elsewhere. So each applies only while it is the release shown. Returns the kernels, assembled.
    private (int Version, AssemblyResult Kernel)[] AddSosKernels(DebugInfo debug, string path)
    {
        ReadOnlySpan<int> versions = [130, 110, 109, 100];
        var kernels = new (int Version, AssemblyResult Kernel)[versions.Length];
        var modules = new (int Version, SourceMapModule Module)[versions.Length];
        for (int i = 0; i < versions.Length; i++)
        {
            int version = versions[i];
            AssemblyResult kernel = Apple3SdkModules.AssembleSosKernel(path, version);
            kernels[i] = (version, kernel);
            modules[i] = (version, new(kernel, area: null, condition: (_, _) => ShownSos == version));
            debug.Add(modules[i].Module);
        }

        _sosKernels = modules;
        return kernels;
    }

    // Puts the release that applies first, so a name several define is its own; returns whether another was first.
    private bool PreferActiveSos(DebugInfo debug)
    {
        int version = ShownSos;
        int index = Array.FindIndex(_sosKernels, kernel => kernel.Version == version);
        if (index <= 0) { return false; }
        debug.Swap(_sosKernels[0].Module, _sosKernels[index].Module);
        (_sosKernels[0], _sosKernels[index]) = (_sosKernels[index], _sosKernels[0]);
        return true;
    }
}
