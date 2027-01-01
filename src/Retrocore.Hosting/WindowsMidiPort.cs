// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using Touki;

namespace Retrocore.Hosting;

/// <summary>
///  A MIDI output device of Windows, through its multimedia functions.
/// </summary>
/// <remarks>
///  <para>
///   From Microsoft's documentation of <c>midiOutOpen</c>, <c>midiOutShortMsg</c>, <c>midiOutLongMsg</c> and the
///   structures <c>MIDIOUTCAPSW</c> and <c>MIDIHDR</c>. Synthesizers in other programs, and modules on a MIDI cable, are
///   devices there alike.
///  </para>
/// </remarks>
[SupportedOSPlatform("windows")]
internal sealed unsafe partial class WindowsMidiPort : DisposableBase, IMidiPort
{
    private const uint Done = 1;

    // How long a device may take over an exclusive message, beside a millisecond for each byte, which is three times
    // what a cable needs.
    private const int LongestSendMilliseconds = 5000;
    private const int ResetMilliseconds = 1000;

    private readonly nint _handle;

    private WindowsMidiPort(nint handle) => _handle = handle;

    /// <summary>
    ///  Gets the devices' names, in Windows's order.
    /// </summary>
    /// <returns>The names.</returns>
    internal static string[] GetNames()
    {
        List<string> names = [];
        uint count = GetNumDevs();
        for (uint index = 0; index < count; index++)
        {
            Capabilities capabilities;
            names.Add(GetDevCaps(index, &capabilities, (uint)sizeof(Capabilities)) == 0
                ? new ReadOnlySpan<char>(capabilities.Name, 32).SliceAtNull().ToString()
                : "");
        }

        return [.. names];
    }

    /// <summary>
    ///  Opens a device.
    /// </summary>
    /// <param name="index">Its place in <see cref="GetNames"/>.</param>
    /// <returns>The device.</returns>
    /// <exception cref="Win32Exception">It can't be opened, as one that another program has can't.</exception>
    internal static WindowsMidiPort Open(int index)
    {
        nint handle;
        uint result = OpenDevice(&handle, (uint)index, callback: 0, instance: 0, flags: 0);
        if (result == 0) { return new(handle); }
        char* text = stackalloc char[256];
        string message = GetErrorText(result, text, 256) == 0 ? new(text) : $"error {result}";
        throw new Win32Exception((int)result, message);
    }

    /// <inheritdoc/>
    public void Send(ReadOnlySpan<byte> message)
    {
        if (message.Length <= 3 && message[0] != 0xF0)
        {
            uint packed = 0;
            for (int index = 0; index < message.Length; index++) { packed |= (uint)message[index] << (index * 8); }
            _ = ShortMessage(_handle, packed);
            return;
        }

        // The memory is the device's until it is done, so one that never is keeps it.
        Header* header = (Header*)NativeMemory.AllocZeroed((nuint)(sizeof(Header) + message.Length));
        byte* data = (byte*)(header + 1);
        message.CopyTo(new(data, message.Length));
        header->Data = data;
        header->Length = (uint)message.Length;
        header->Recorded = (uint)message.Length;
        if (PrepareHeader(_handle, header, (uint)sizeof(Header)) == 0)
        {
            if (LongMessage(_handle, header, (uint)sizeof(Header)) == 0 && !WaitUntilDone(header, message.Length))
            {
                return;
            }

            _ = UnprepareHeader(_handle, header, (uint)sizeof(Header));
        }

        NativeMemory.Free(header);
    }

    private bool WaitUntilDone(Header* header, int length)
    {
        if (Wait(LongestSendMilliseconds + length)) { return true; }

        // A reset makes a device give up a message that it is stuck on.
        _ = ResetDevice(_handle);
        return Wait(ResetMilliseconds);

        bool Wait(long milliseconds)
        {
            long end = Environment.TickCount64 + milliseconds;
            while ((Volatile.Read(ref header->Flags) & Done) == 0)
            {
                if (Environment.TickCount64 > end) { return false; }
                Thread.Sleep(1);
            }

            return true;
        }
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        _ = ResetDevice(_handle);
        _ = CloseDevice(_handle);
    }

    [LibraryImport("winmm.dll", EntryPoint = "midiOutGetNumDevs")]
    private static partial uint GetNumDevs();

    [LibraryImport("winmm.dll", EntryPoint = "midiOutGetDevCapsW")]
    private static partial uint GetDevCaps(nuint device, Capabilities* capabilities, uint size);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutGetErrorTextW")]
    private static partial uint GetErrorText(uint error, char* text, uint length);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutOpen")]
    private static partial uint OpenDevice(nint* handle, uint device, nuint callback, nuint instance, uint flags);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutShortMsg")]
    private static partial uint ShortMessage(nint handle, uint message);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutPrepareHeader")]
    private static partial uint PrepareHeader(nint handle, Header* header, uint size);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutUnprepareHeader")]
    private static partial uint UnprepareHeader(nint handle, Header* header, uint size);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutLongMsg")]
    private static partial uint LongMessage(nint handle, Header* header, uint size);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutReset")]
    private static partial uint ResetDevice(nint handle);

    [LibraryImport("winmm.dll", EntryPoint = "midiOutClose")]
    private static partial uint CloseDevice(nint handle);
}
