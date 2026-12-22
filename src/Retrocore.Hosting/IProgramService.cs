// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;

namespace Retrocore.Hosting;

/// <summary>
///  How a launched program goes into a machine and how the debugger maps it: its load address and area, the SDK's
///  ROM sources and the code the machine loads itself, the model its documentation names, how its macros debug,
///  and the characters its memory shows.
/// </summary>
internal interface IProgramService : IProgramLoader
{
    /// <summary>
    ///  Gets the name a routine's documentation uses for this machine's model in conditional sections.
    /// </summary>
    string ContractModel { get; }

    /// <summary>
    ///  Gets the characters the machine's text screen shows for its bytes, for memory views; null when the
    ///  debugger cannot draw them.
    /// </summary>
    ICharacterSet? CharacterSet { get; }

    /// <summary>
    ///  Adds the modules for the SDK's sources of the machine's ROMs.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <param name="directory">The SDK ROM source directory, or null for the copy beside the host.</param>
    void AddSdkModules(DebugInfo debug, string? directory);

    /// <summary>
    ///  Adds modules for code the machine has loaded since the last call, such as the drivers an operating system
    ///  relocates as it boots, removes those of code that was replaced, and puts first the module of a program's version
    ///  that memory now holds. The session calls it while running, at each stop and at <see cref="LoadPoints"/>, so it
    ///  must be cheap when nothing has changed.
    /// </summary>
    /// <param name="debug">The session's modules.</param>
    /// <returns>Whether it changed any, so that source and function breakpoints bind again.</returns>
    bool AddLoadedModules(DebugInfo debug);

    /// <summary>
    ///  Gets the addresses of the instructions that go on to code just loaded, once <see cref="AddSdkModules"/> has
    ///  run: the session looks for loaded modules before each, so a breakpoint in new code stops the first time it runs.
    /// </summary>
    IReadOnlyList<uint> LoadPoints { get; }
}
