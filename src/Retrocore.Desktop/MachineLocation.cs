// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A folder that saved machines are in, as the Machine Library lists it.
/// </summary>
/// <param name="Path">The folder, whose <c>Machines</c> has them.</param>
/// <param name="IsDefault">Whether new ones go there.</param>
/// <param name="IsMissing">Whether it is not there now.</param>
internal sealed record MachineLocation(string Path, bool IsDefault, bool IsMissing)
{
    /// <summary>
    ///  Gets its name: the folder's, or its path for a drive's root.
    /// </summary>
    internal string Name
    {
        get
        {
            string name = System.IO.Path.GetFileName(System.IO.Path.TrimEndingDirectorySeparator(Path));
            return name.Length > 0 ? name : Path;
        }
    }
}
