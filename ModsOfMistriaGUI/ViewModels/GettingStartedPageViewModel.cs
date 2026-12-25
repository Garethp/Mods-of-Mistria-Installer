using System.Runtime.InteropServices;
using Avalonia.Platform.Storage;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using Garethp.ModsOfMistriaGUI.Models;
using Garethp.ModsOfMistriaInstallerLib;
using Garethp.ModsOfMistriaInstallerLib.Lang;

namespace Garethp.ModsOfMistriaGUI.ViewModels;

public partial class GettingStartedPageViewModel(Settings settings) : PageViewBase
{
    [ObservableProperty] private Settings _settings = settings;

    public bool CanCreateModsFolder => Settings.ValidMistriaLocation() && !Settings.ValidModsLocation();

    public bool WrongMistriaVersion => Settings.WrongMistriaVersion(); 

    [RelayCommand]
    private async Task SelectMistriaLocation()
    {
        var topLevel = App.TopLevel;
        if (topLevel is null) return;

        var location = RuntimeInformation.IsOSPlatform(OSPlatform.OSX)
            ? await PickMistriaFolder(topLevel.StorageProvider)
            : await PickMistriaExe(topLevel.StorageProvider);

        if (location is not null)
        {
            Settings.MistriaLocation = location;

            if (Settings.ValidMistriaLocation() && !Settings.ValidModsLocation())
            {
                Settings.ModsLocation = MistriaLocator.GetModsLocation(Settings.MistriaLocation) ?? "";
            }
        }
        
        OnPropertyChanged(nameof(CanCreateModsFolder));
        OnPropertyChanged(nameof(WrongMistriaVersion));
    }

    private static async Task<string?> PickMistriaExe(IStorageProvider storageProvider)
    {
        var files = await storageProvider.OpenFilePickerAsync(new FilePickerOpenOptions
        {
            Title = Resources.GUIFoMPickerTitle,
            FileTypeFilter =
            [
                new FilePickerFileType("FieldsOfMistria.exe")
                {
                    Patterns = ["FieldsOfMistria.exe"]
                }
            ],
            AllowMultiple = false
        });

        if (files.Count != 1) return null;

        var path = files[0].TryGetLocalPath();
        if (path is null) return null;

        return Path.GetDirectoryName(Path.GetFullPath(path)) ?? "";
    }

    // The native macOS game is an app bundle with no exe to pick, so the
    // picker asks for the game folder on macOS. A CrossOver install has the
    // exe in that folder and resolves the same way.
    private static async Task<string?> PickMistriaFolder(IStorageProvider storageProvider)
    {
        var folders = await storageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = Resources.GUIFoMFolderPickerTitle,
            AllowMultiple = false
        });

        if (folders.Count != 1) return null;

        var path = folders[0].TryGetLocalPath();
        if (path is null) return null;

        path = Path.GetFullPath(path);
        return MistriaLocator.ResolveGameLocation(path) ?? path;
    }
    
    [RelayCommand]
    private async Task SelectModsLocation()
    {
        var topLevel = App.TopLevel;
        if (topLevel is null) return;

        var files = await topLevel.StorageProvider.OpenFolderPickerAsync(new FolderPickerOpenOptions
        {
            Title = Resources.GUIModsFolderPickerTitle,
            AllowMultiple = false
        });

        if (files.Count == 1)
        {
            var path = files[0].TryGetLocalPath();
            if (path is null) return;
            
            Settings.ModsLocation = Path.GetFullPath(path);
        }
    }

    [RelayCommand]
    private void CreateModsFolder()
    {
        if (Settings.ValidModsLocation()) return;

        string path;
        
        if (RuntimeInformation.IsOSPlatform(OSPlatform.Linux) ||
            MistriaLocator.IsInsideAppBundle(Settings.MistriaLocation))
        {
            path = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "mistria-mods");
        }
        else
        {
            if (!Settings.ValidMistriaLocation()) return;
            path = Path.Combine(Settings.MistriaLocation, "mods");
        }
        
        Directory.CreateDirectory(path);
        Settings.ModsLocation = path;
    }
}