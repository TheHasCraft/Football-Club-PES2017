using System.Windows;
using System.Windows.Controls;
using FootballClubStudio.App.ViewModels;

namespace FootballClubStudio.App.Views;

public partial class DeployLoadOrderView : UserControl
{
    public DeployLoadOrderView() => InitializeComponent();

    private void ConsoleLogBox_TextChanged(object sender, TextChangedEventArgs e)
    {
        if (sender is TextBox tb) tb.ScrollToEnd();
    }

    private void CpkDropZone_DragOver(object sender, DragEventArgs e)
    {
        if (e.Data.GetDataPresent(DataFormats.FileDrop)
            && e.Data.GetData(DataFormats.FileDrop) is string[] files
            && files.Any(f => f.EndsWith(".cpk", StringComparison.OrdinalIgnoreCase)))
        {
            e.Effects = DragDropEffects.Copy;
        }
        else
        {
            e.Effects = DragDropEffects.None;
        }
        e.Handled = true;
    }

    private async void CpkDropZone_Drop(object sender, DragEventArgs e)
    {
        if (DataContext is MainViewModel vm
            && e.Data.GetDataPresent(DataFormats.FileDrop)
            && e.Data.GetData(DataFormats.FileDrop) is string[] files)
        {
            await vm.ImportExternalCpkFilesAsync(files);
        }
    }
}
