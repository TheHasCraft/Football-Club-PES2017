using System.Windows.Controls;

namespace FootballClubStudio.App.Views;

public partial class DeployLoadOrderView : UserControl
{
    public DeployLoadOrderView() => InitializeComponent();

    private void ConsoleLogBox_TextChanged(object sender, TextChangedEventArgs e)
    {
        if (sender is TextBox tb) tb.ScrollToEnd();
    }
}
