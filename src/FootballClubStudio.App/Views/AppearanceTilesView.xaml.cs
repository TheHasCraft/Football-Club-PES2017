using System.Windows;
using System.Windows.Controls;
using FootballClubStudio.App.ViewModels;

namespace FootballClubStudio.App.Views;

public partial class AppearanceTilesView : UserControl
{
    public AppearanceTilesView() => InitializeComponent();

    private void AssetCard_DragOver(object sender, DragEventArgs e)
    {
        e.Effects = e.Data.GetDataPresent(DataFormats.FileDrop) ? DragDropEffects.Copy : DragDropEffects.None;
        e.Handled = true;
    }

    private void CoreArtworkCard_Drop(object sender, DragEventArgs e)
    {
        if (DataContext is not MainViewModel vm) return;
        if (sender is FrameworkElement fe && fe.DataContext is CoreArtworkItemVm item
            && e.Data.GetData(DataFormats.FileDrop) is string[] files && files.Length > 0)
        {
            vm.ApplyCoreArtworkReplacement(item, files[0]);
        }
    }

    private void MenuTileCard_Drop(object sender, DragEventArgs e)
    {
        if (DataContext is not MainViewModel vm) return;
        if (sender is FrameworkElement fe && fe.DataContext is MenuTileItemVm tile
            && e.Data.GetData(DataFormats.FileDrop) is string[] files && files.Length > 0)
        {
            vm.SelectedTile = tile;
            vm.ApplyCustomTilePhoto(tile, files[0]);
        }
    }

    private void SelectedTileInspector_Drop(object sender, DragEventArgs e)
    {
        if (DataContext is not MainViewModel vm || vm.SelectedTile is null) return;
        if (e.Data.GetData(DataFormats.FileDrop) is string[] files && files.Length > 0)
            vm.ApplyCustomTilePhoto(vm.SelectedTile, files[0]);
    }
}
