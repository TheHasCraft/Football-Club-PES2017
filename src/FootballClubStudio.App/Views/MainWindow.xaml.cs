using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;
using FootballClubStudio.App.ViewModels;
using Wpf.Ui.Controls;

namespace FootballClubStudio.App.Views;

public partial class MainWindow : FluentWindow
{
    private readonly MainViewModel _vm;
    private readonly DispatcherTimer _toastTimer;
    private bool _isToastHovered;

    public MainWindow()
    {
        InitializeComponent();
        _vm = new MainViewModel();
        _toastTimer = new DispatcherTimer();
        _toastTimer.Tick += (_, _) =>
        {
            if (!_isToastHovered) HideFloatingToast();
        };
        _vm.ToastShown += OnToastShown;

        bool openLangOnLoad = false;
        string? demoToastText = null;
        var args = Environment.GetCommandLineArgs();
        for (int i = 1; i < args.Length; i++)
        {
            if (args[i] == "--open-lang")
            {
                openLangOnLoad = true;
                continue;
            }
            if (i + 1 >= args.Length) break;

            if (args[i] == "--tab" && int.TryParse(args[i + 1], out int t) && t is >= 0 and <= 4)
                _vm.ActiveTabIndex = t;
            else if (args[i] == "--subtab" && int.TryParse(args[i + 1], out int st))
            {
                if (_vm.ActiveTabIndex == 1) _vm.AppearanceSubTabIndex = st;
                if (_vm.ActiveTabIndex == 2) _vm.MatchdaySubTabIndex = st;
                if (_vm.ActiveTabIndex == 3) _vm.VideoSubTabIndex = st;
            }
            else if (args[i] == "--preview-sb")
            {
                var found = _vm.ScoreboardPresets.FirstOrDefault(s => s.Id.Equals(args[i + 1], StringComparison.OrdinalIgnoreCase));
                if (found is not null)
                    _vm.ApplyPreviewBroadcastPackInMemory(found);
            }
            else if (args[i] == "--preview-tv")
            {
                _vm.TvBugMode = args[i + 1];
                foreach (var tv in _vm.TvBugPresets) tv.IsSelected = tv.Id.Equals(args[i + 1], StringComparison.OrdinalIgnoreCase);
                _vm.RefreshMatchdayStagePreview();
            }
            else if (args[i] == "--stage-mode")
            {
                _vm.StagePreviewMode = args[i + 1].Equals("wipe", StringComparison.OrdinalIgnoreCase) ? 1 : 0;
            }
            else if (args[i] == "--expand-advanced")
            {
                _vm.IsAdvancedWipeExpanded = args[i + 1].Equals("true", StringComparison.OrdinalIgnoreCase);
            }
            else if (args[i] == "--demo-toast")
            {
                demoToastText = args[i + 1];
            }
            else if (args[i] == "--lang")
            {
                FootballClubStudio.App.Localization.Loc.Instance.SetLanguage(args[i + 1]);
                _vm.RefreshEnvironmentCommand.Execute(null);
            }
        }
        DataContext = _vm;

        RootTitleBar.Loaded += (_, _) =>
        {
            AlignTitleBarCaptionButtons();
            if (openLangOnLoad) LangDropdownBtn.IsChecked = true;
            if (!string.IsNullOrWhiteSpace(demoToastText))
                _vm.ShowBanner(demoToastText);
        };
    }

    private void OnToastShown(string message, bool isError)
    {
        Dispatcher.Invoke(() =>
        {
            _toastTimer.Stop();
            FloatingToast.BeginAnimation(OpacityProperty, null);
            ToastTranslate.BeginAnimation(TranslateTransform.YProperty, null);

            FloatingToast.Visibility = Visibility.Visible;
            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            FloatingToast.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(180)) { EasingFunction = ease });
            ToastTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(14, 0, TimeSpan.FromMilliseconds(200)) { EasingFunction = ease });

            // Smart auto-close: 3.5s for info/success, 6.0s for errors
            _toastTimer.Interval = TimeSpan.FromMilliseconds(isError ? 6000 : 3500);
            _toastTimer.Start();
        });
    }

    private void HideFloatingToast()
    {
        _toastTimer.Stop();
        if (FloatingToast.Visibility != Visibility.Visible) return;

        var fade = new DoubleAnimation(FloatingToast.Opacity, 0, TimeSpan.FromMilliseconds(200))
        {
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseIn }
        };
        fade.Completed += (_, _) =>
        {
            if (!_toastTimer.IsEnabled)
            {
                FloatingToast.Visibility = Visibility.Collapsed;
                _vm.HasStatusBanner = false;
            }
        };
        FloatingToast.BeginAnimation(OpacityProperty, fade);
        ToastTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(0, 10, TimeSpan.FromMilliseconds(200)));
    }

    private void FloatingToast_MouseEnter(object sender, MouseEventArgs e)
    {
        _isToastHovered = true;
        _toastTimer.Stop();
    }

    private void FloatingToast_MouseLeave(object sender, MouseEventArgs e)
    {
        _isToastHovered = false;
        if (FloatingToast.Visibility == Visibility.Visible)
        {
            _toastTimer.Interval = TimeSpan.FromMilliseconds(_vm.StatusBannerIsError ? 3000 : 1800);
            _toastTimer.Start();
        }
    }

    private void ToastDismiss_Click(object sender, RoutedEventArgs e)
    {
        _isToastHovered = false;
        HideFloatingToast();
    }

    /// <summary>
    /// Stretches WPF-UI TitleBar's Minimize/Maximize/Close buttons to full titlebar height
    /// so their glyphs align dead-center horizontally with the brand logo, status dot, and language dropdown.
    /// </summary>
    private void AlignTitleBarCaptionButtons()
    {
        foreach (var btn in FindVisualChildren<TitleBarButton>(RootTitleBar))
        {
            btn.Height = double.NaN;
            btn.MinHeight = 41;
            btn.VerticalAlignment = VerticalAlignment.Stretch;
            btn.VerticalContentAlignment = VerticalAlignment.Center;
            btn.Padding = new Thickness(0);

            if (VisualTreeHelper.GetParent(btn) is FrameworkElement parent)
            {
                parent.Height = double.NaN;
                parent.VerticalAlignment = VerticalAlignment.Stretch;
            }
        }
    }

    private void LangMenuItem_Click(object sender, RoutedEventArgs e)
    {
        LangDropdownBtn.IsChecked = false;
    }

    private static IEnumerable<T> FindVisualChildren<T>(DependencyObject root) where T : DependencyObject
    {
        int count = VisualTreeHelper.GetChildrenCount(root);
        for (int i = 0; i < count; i++)
        {
            var child = VisualTreeHelper.GetChild(root, i);
            if (child is T typed) yield return typed;
            foreach (var sub in FindVisualChildren<T>(child)) yield return sub;
        }
    }
}
