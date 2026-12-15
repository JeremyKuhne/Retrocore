// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Microsoft.Win32;
using Retrocore.Desktop;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  Retrocore Desktop's file association on Windows, registered under a test's own key in place of the user's
///  <c>Software\Classes</c>.
/// </summary>
[TestClass]
public sealed class DesktopFileAssociationTests
{
    private const string App = @"C:\Programs\Retrocore\retrocore-desktop.exe";

    /// <summary>
    ///  The association opens machine files with the app, is the extension's default when nothing else is, and is
    ///  written once: starting again writes nothing.
    /// </summary>
    [TestMethod]
    public void MachineFilesOpenWithTheApp()
    {
        if (!OperatingSystem.IsWindows()) { Assert.Inconclusive("The association is registered on Windows."); }
        WithClasses(classes =>
        {
            FileAssociation.Register(classes, App).Should().BeTrue();
            using RegistryKey command = classes.OpenSubKey($@"{FileAssociation.ProgId}\shell\open\command")
                ?? throw new InvalidOperationException("No open command.");

            command.GetValue("").Should().Be($"\"{App}\" \"%1\"");
            using RegistryKey extension = classes.OpenSubKey(MachineFile.Extension) ?? throw new InvalidOperationException("No extension.");
            extension.GetValue("").Should().Be(FileAssociation.ProgId);
            FileAssociation.Register(classes, App).Should().BeFalse("nothing changed");
            FileAssociation.Register(classes, App + ".moved").Should().BeTrue("the app moved");
        });
    }

    /// <summary>
    ///  An extension another app is the default for keeps it, and offers the app in Open With.
    /// </summary>
    [TestMethod]
    public void AnotherDefaultIsKept()
    {
        if (!OperatingSystem.IsWindows()) { Assert.Inconclusive("The association is registered on Windows."); }
        WithClasses(classes =>
        {
            using (RegistryKey taken = classes.CreateSubKey(MachineFile.Extension))
            {
                taken.SetValue("", "Other.App");
            }

            FileAssociation.Register(classes, App).Should().BeTrue();
            using RegistryKey extension = classes.OpenSubKey(MachineFile.Extension) ?? throw new InvalidOperationException("No extension.");
            extension.GetValue("").Should().Be("Other.App");
            using RegistryKey openWith = extension.OpenSubKey("OpenWithProgids") ?? throw new InvalidOperationException("No Open With.");
            openWith.GetValueNames().Should().Contain(FileAssociation.ProgId);
        });
    }

    // A classes key of the test's own, removed after.
    [System.Runtime.Versioning.SupportedOSPlatform("windows")]
    private static void WithClasses(Action<RegistryKey> test)
    {
        string name = $@"Software\RetrocoreTests\Classes-{Guid.NewGuid():N}";
        try
        {
            using RegistryKey classes = Registry.CurrentUser.CreateSubKey(name);
            test(classes);
        }
        finally
        {
            Registry.CurrentUser.DeleteSubKeyTree(name, throwOnMissingSubKey: false);
            using RegistryKey? tests = Registry.CurrentUser.OpenSubKey(@"Software\RetrocoreTests", writable: true);
            if (tests is not null && tests.SubKeyCount == 0 && tests.ValueCount == 0)
            {
                Registry.CurrentUser.DeleteSubKey(@"Software\RetrocoreTests", throwOnMissingSubKey: false);
            }
        }
    }
}
