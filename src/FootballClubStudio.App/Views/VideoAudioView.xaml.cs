using System.ComponentModel;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Threading;
using FootballClubStudio.App.ViewModels;
using Wpf.Ui.Controls;

namespace FootballClubStudio.App.Views;

public partial class VideoAudioView : UserControl
{
    private readonly DispatcherTimer _timer;
    private MainViewModel? _vm;
    private string? _loadedSourcePath;
    private bool _isPlaying;
    private bool _isDraggingSlider;
    private bool _isMuted;
    private double? _trimStopAtSec;

    public VideoAudioView()
    {
        InitializeComponent();
        _timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(150) };
        _timer.Tick += Timer_Tick;

        DataContextChanged += OnDataContextChanged;
        IsVisibleChanged += OnIsVisibleChanged;
        Unloaded += (_, _) => ReleaseMedia();
    }

    private void OnDataContextChanged(object sender, DependencyPropertyChangedEventArgs e)
    {
        if (_vm is not null)
        {
            _vm.PropertyChanged -= Vm_PropertyChanged;
            _vm.ReleaseVideoPlayerRequested -= ReleaseMedia;
        }
        _vm = DataContext as MainViewModel;
        if (_vm is not null)
        {
            _vm.PropertyChanged += Vm_PropertyChanged;
            _vm.ReleaseVideoPlayerRequested += ReleaseMedia;
        }
    }

    private void OnIsVisibleChanged(object sender, DependencyPropertyChangedEventArgs e)
    {
        if (!IsVisible) ReleaseMedia();
    }

    private void Vm_PropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        if (e.PropertyName == nameof(MainViewModel.ActiveVideoSourcePath))
        {
            ReleaseMedia();
        }
        else if (e.PropertyName == nameof(MainViewModel.IntroNoAudio) && _vm is not null && _vm.IsIntroVideoSubTab)
        {
            _isMuted = _vm.IntroNoAudio;
            ApplyMuteState();
        }
        else if (e.PropertyName == nameof(MainViewModel.IsBuilding) && _vm is { IsBuilding: true })
        {
            ReleaseMedia();
        }
    }

    private bool EnsureMediaLoaded()
    {
        string? src = _vm?.ActiveVideoSourcePath;
        if (string.IsNullOrWhiteSpace(src) || !File.Exists(src)) return false;

        if (!string.Equals(_loadedSourcePath, src, StringComparison.OrdinalIgnoreCase) || VideoPlayer.Source is null)
        {
            VideoPlayer.Stop();
            VideoPlayer.Source = new Uri(src, UriKind.Absolute);
            _loadedSourcePath = src;
            if (_vm is not null && _vm.IsIntroVideoSubTab)
                _isMuted = _vm.IntroNoAudio;
            ApplyMuteState();
        }
        return true;
    }

    private void TogglePlayPause()
    {
        if (_isPlaying)
        {
            VideoPlayer.Pause();
            _isPlaying = false;
            _trimStopAtSec = null;
            _timer.Stop();
            UpdatePlayUi();
            return;
        }

        if (!EnsureMediaLoaded()) return;
        VideoPlayer.Visibility = Visibility.Visible;
        PosterImage.Visibility = Visibility.Collapsed;
        VideoPlayer.Play();
        _isPlaying = true;
        _timer.Start();
        UpdatePlayUi();
    }

    private void PlayPauseBtn_Click(object sender, RoutedEventArgs e) => TogglePlayPause();
    private void VideoSurface_MouseLeftButtonDown(object sender, MouseButtonEventArgs e) => TogglePlayPause();

    private void PreviewTrimBtn_Click(object sender, RoutedEventArgs e)
    {
        if (_vm is null || !_vm.IsIntroVideoSubTab) return;
        if (!EnsureMediaLoaded()) return;

        double start = Math.Max(0, _vm.IntroStartSec);
        double dur = Math.Max(0, _vm.IntroDurationSec);
        _trimStopAtSec = dur > 0.1 ? start + dur : null;

        VideoPlayer.Visibility = Visibility.Visible;
        PosterImage.Visibility = Visibility.Collapsed;
        VideoPlayer.Position = TimeSpan.FromSeconds(start);
        VideoPlayer.Play();
        _isPlaying = true;
        _timer.Start();
        UpdatePlayUi();
    }

    private void MuteBtn_Click(object sender, RoutedEventArgs e)
    {
        _isMuted = !_isMuted;
        ApplyMuteState();
    }

    private void ApplyMuteState()
    {
        VideoPlayer.IsMuted = _isMuted;
        MuteIcon.Symbol = _isMuted ? SymbolRegular.SpeakerMute16 : SymbolRegular.Speaker216;
    }

    private void UpdatePlayUi()
    {
        PlayPauseIcon.Symbol = _isPlaying ? SymbolRegular.Pause16 : SymbolRegular.Play16;
        PlayOverlay.Visibility = _isPlaying ? Visibility.Collapsed : Visibility.Visible;
    }

    private void VideoPlayer_MediaOpened(object sender, RoutedEventArgs e)
    {
        if (VideoPlayer.NaturalDuration.HasTimeSpan)
        {
            double total = VideoPlayer.NaturalDuration.TimeSpan.TotalSeconds;
            TimelineSlider.Maximum = Math.Max(0.1, total);
            UpdateTimecode(VideoPlayer.Position.TotalSeconds, total);
        }
    }

    private void VideoPlayer_MediaEnded(object sender, RoutedEventArgs e)
    {
        VideoPlayer.Stop();
        VideoPlayer.Position = TimeSpan.Zero;
        _isPlaying = false;
        _trimStopAtSec = null;
        _timer.Stop();
        TimelineSlider.Value = 0;
        if (VideoPlayer.NaturalDuration.HasTimeSpan)
            UpdateTimecode(0, VideoPlayer.NaturalDuration.TimeSpan.TotalSeconds);
        UpdatePlayUi();
    }

    private void VideoPlayer_MediaFailed(object? sender, ExceptionRoutedEventArgs e)
    {
        // Graceful fallback to FFmpeg poster thumbnail if video codec isn't supported natively
        ReleaseMedia();
    }

    private void Timer_Tick(object? sender, EventArgs e)
    {
        if (!_isPlaying || !VideoPlayer.NaturalDuration.HasTimeSpan) return;
        double pos = VideoPlayer.Position.TotalSeconds;
        double total = VideoPlayer.NaturalDuration.TimeSpan.TotalSeconds;

        if (_trimStopAtSec.HasValue && pos >= _trimStopAtSec.Value)
        {
            VideoPlayer.Pause();
            _isPlaying = false;
            _trimStopAtSec = null;
            _timer.Stop();
            UpdatePlayUi();
        }

        if (!_isDraggingSlider)
            TimelineSlider.Value = Math.Clamp(pos, 0, Math.Max(0.1, total));
        UpdateTimecode(pos, total);
    }

    private void TimelineSlider_DragStart(object sender, MouseButtonEventArgs e) => _isDraggingSlider = true;

    private void TimelineSlider_DragEnd(object sender, MouseButtonEventArgs e)
    {
        _isDraggingSlider = false;
        if (EnsureMediaLoaded())
        {
            VideoPlayer.Visibility = Visibility.Visible;
            PosterImage.Visibility = Visibility.Collapsed;
            VideoPlayer.Position = TimeSpan.FromSeconds(TimelineSlider.Value);
            if (!_isPlaying) VideoPlayer.Pause();
            if (VideoPlayer.NaturalDuration.HasTimeSpan)
                UpdateTimecode(TimelineSlider.Value, VideoPlayer.NaturalDuration.TimeSpan.TotalSeconds);
        }
    }

    private void TimelineSlider_ValueChanged(object sender, RoutedPropertyChangedEventArgs<double> e)
    {
        if (_isDraggingSlider && VideoPlayer.NaturalDuration.HasTimeSpan)
            UpdateTimecode(e.NewValue, VideoPlayer.NaturalDuration.TimeSpan.TotalSeconds);
    }

    private void UpdateTimecode(double currentSec, double totalSec)
    {
        TimecodeText.Text = $"{FormatTs(currentSec)} / {FormatTs(totalSec)}";
    }

    private static string FormatTs(double sec)
    {
        if (double.IsNaN(sec) || sec < 0) sec = 0;
        var ts = TimeSpan.FromSeconds(sec);
        return $"{(int)ts.TotalMinutes:00}:{ts.Seconds:00}";
    }

    private void ReleaseMedia()
    {
        _timer.Stop();
        _isPlaying = false;
        _trimStopAtSec = null;
        try
        {
            VideoPlayer.Stop();
            VideoPlayer.Source = null;
        }
        catch { }
        _loadedSourcePath = null;
        VideoPlayer.Visibility = Visibility.Collapsed;
        PosterImage.Visibility = Visibility.Visible;
        TimelineSlider.Value = 0;
        TimecodeText.Text = "00:00 / 00:00";
        UpdatePlayUi();
    }
}
