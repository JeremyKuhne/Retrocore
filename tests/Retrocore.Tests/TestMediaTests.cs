// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Where the tests' disks and tapes are (<see cref="TestMedia"/>).
/// </summary>
[TestClass]
public sealed class TestMediaTests
{
    private const string Variable = "RETROCORE_TEST_MEDIA_TESTS";

    /// <summary>
    ///  Files are in the library, or in the folder that a variable names when it is set and not empty.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void FilesAreInTheLibraryOrTheVariablesFolder()
    {
        string library = Path.Join(ExternalTestData.Root, "Test Media");
        TestMedia.PathOf("disks", "a.dsk").Should().Be(Path.Join(library, "disks", "a.dsk"));
        TestMedia.PathOf("disks").Should().Be(Path.Join(library, "disks"));
        try
        {
            Environment.SetEnvironmentVariable(Variable, value: null);
            TestMedia.PathIn(Variable, "disks", "a.dsk").Should().Be(Path.Join(library, "disks", "a.dsk"));
            Environment.SetEnvironmentVariable(Variable, "");
            TestMedia.PathIn(Variable, "disks", "a.dsk").Should().Be(Path.Join(library, "disks", "a.dsk"));
            Environment.SetEnvironmentVariable(Variable, "named");
            TestMedia.PathIn(Variable, "disks", "sub", "a.dsk").Should().Be(Path.Join("named", "sub", "a.dsk"));
        }
        finally
        {
            Environment.SetEnvironmentVariable(Variable, value: null);
        }
    }
}
