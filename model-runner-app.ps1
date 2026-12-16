# Docker Model Runner: a window to choose, download and chat with local AI models.
# Works with Windows PowerShell 5.1 and PowerShell 7.
# Keep this file in plain ASCII: PowerShell 5.1 misreads accents and symbols in files saved without a BOM.

# The version of this window, as on its GitHub release: the one of package.json
$appVersion = (Get-Content -Raw (Join-Path $PSScriptRoot 'package.json') | ConvertFrom-Json).version

. (Join-Path $PSScriptRoot 'window.ps1')
. (Join-Path $PSScriptRoot 'model-details.ps1')
$signal = Get-FirstWindowSignal 'ModelRunner'
if (-not $signal) { exit 0 }  # already open: that window comes to the front
Enable-SharpDisplay
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Net.Http

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Docker Model Runner" Width="1060" Height="800" MinWidth="860" MinHeight="700"
        WindowStartupLocation="CenterScreen" Background="#0C1638" Foreground="#E8EEFF" FontSize="14"
        UseLayoutRounding="True" TextOptions.TextFormattingMode="Ideal">
  <Window.Resources>
    <SolidColorBrush x:Key="Deep" Color="#00084D"/>
    <SolidColorBrush x:Key="Panel" Color="#142150"/>
    <SolidColorBrush x:Key="PanelHover" Color="#1C2D69"/>
    <SolidColorBrush x:Key="Blue" Color="#1D63ED"/>
    <SolidColorBrush x:Key="Signal" Color="#4FD8EE"/>
    <SolidColorBrush x:Key="Free" Color="#B9C8FA"/>
    <SolidColorBrush x:Key="Text" Color="#E8EEFF"/>
    <SolidColorBrush x:Key="Muted" Color="#A3B3DF"/>

    <Style x:Key="Spinner" TargetType="Ellipse">
      <Setter Property="Width" Value="34"/><Setter Property="Height" Value="34"/>
      <Setter Property="Stroke" Value="{StaticResource Signal}"/><Setter Property="StrokeThickness" Value="4"/>
      <Setter Property="StrokeDashArray" Value="16 100"/><Setter Property="StrokeDashCap" Value="Round"/>
      <Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Setter Property="RenderTransform"><Setter.Value><RotateTransform/></Setter.Value></Setter>
      <Style.Triggers>
        <Trigger Property="IsVisible" Value="True">
          <Trigger.EnterActions>
            <BeginStoryboard x:Name="Spin"><Storyboard><DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(RotateTransform.Angle)" From="0" To="360" Duration="0:0:1" RepeatBehavior="Forever"/></Storyboard></BeginStoryboard>
          </Trigger.EnterActions>
          <Trigger.ExitActions><StopStoryboard BeginStoryboardName="Spin"/></Trigger.ExitActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="Wait" TargetType="ContentControl">
      <Setter Property="Focusable" Value="False"/><Setter Property="Visibility" Value="Collapsed"/><Setter Property="Foreground" Value="{StaticResource Muted}"/>
      <Setter Property="HorizontalAlignment" Value="Center"/><Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="ContentControl">
          <StackPanel><Ellipse Style="{StaticResource Spinner}"/><ContentPresenter HorizontalAlignment="Center" Margin="0,14,0,0"/></StackPanel>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>
    <Style x:Key="WaitLine" TargetType="ContentControl">
      <Setter Property="Focusable" Value="False"/><Setter Property="Foreground" Value="{StaticResource Muted}"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="ContentControl">
          <StackPanel Orientation="Horizontal"><Ellipse Style="{StaticResource Spinner}" Width="20" Height="20" StrokeThickness="3" StrokeDashArray="12 100"/><ContentPresenter VerticalAlignment="Center" Margin="12,0,0,0"/></StackPanel>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>

    <DrawingImage x:Key="WindowsLogo">
      <DrawingImage.Drawing>
        <GeometryDrawing Brush="#1A8FE8">
          <GeometryDrawing.Geometry>
            <GeometryGroup><RectangleGeometry Rect="0,0,10,10"/><RectangleGeometry Rect="11,0,10,10"/><RectangleGeometry Rect="0,11,10,10"/><RectangleGeometry Rect="11,11,10,10"/></GeometryGroup>
          </GeometryDrawing.Geometry>
        </GeometryDrawing>
      </DrawingImage.Drawing>
    </DrawingImage>

    <Style x:Key="Icon" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="FontWeight" Value="Normal"/>
      <Setter Property="Foreground" Value="{StaticResource Muted}"/>
      <Setter Property="Margin" Value="0,0,9,0"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>

    <Style TargetType="Button">
      <Setter Property="Foreground" Value="{StaticResource Text}"/>
      <Setter Property="Background" Value="{StaticResource PanelHover}"/>
      <Setter Property="Padding" Value="16,9"/>
      <Setter Property="FontWeight" Value="Medium"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="B" Background="{TemplateBinding Background}" CornerRadius="4" BorderThickness="2" BorderBrush="Transparent" Padding="{TemplateBinding Padding}">
              <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
                <TextBlock x:Name="G" Text="{Binding Tag, RelativeSource={RelativeSource TemplatedParent}}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="15" FontWeight="Normal" Margin="0,0,9,0" VerticalAlignment="Center"/>
                <ContentPresenter VerticalAlignment="Center"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="Tag" Value="{x:Null}"><Setter TargetName="G" Property="Visibility" Value="Collapsed"/></Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{StaticResource Signal}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="{StaticResource Blue}"/>
      <Setter Property="Foreground" Value="White"/>
    </Style>

    <Style x:Key="Input" TargetType="TextBox">
      <Setter Property="Foreground" Value="{StaticResource Text}"/>
      <Setter Property="Background" Value="{StaticResource Panel}"/>
      <Setter Property="CaretBrush" Value="{StaticResource Signal}"/>
      <Setter Property="SelectionBrush" Value="{StaticResource Blue}"/>
      <Setter Property="Padding" Value="12,9"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="#33468A" BorderThickness="1.5" CornerRadius="4">
              <ScrollViewer x:Name="PART_ContentHost"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{StaticResource Signal}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Thumb" TargetType="Thumb">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Thumb"><Border Background="#3A4F96" CornerRadius="3" Margin="2,0"/></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="MinWidth" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True"><Track.Thumb><Thumb Style="{StaticResource Thumb}"/></Track.Thumb></Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="ListBox">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Foreground" Value="{StaticResource Text}"/>
      <Setter Property="ScrollViewer.HorizontalScrollBarVisibility" Value="Disabled"/>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="FontFamily" Value="{DynamicResource AppFont}"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Foreground" Value="{StaticResource Text}"/>
      <Setter Property="MaxWidth" Value="340"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToolTip">
            <Border Background="#1B2B66" BorderBrush="#4A63B8" BorderThickness="1" CornerRadius="8" Padding="14,10" UseLayoutRounding="True">
              <ContentPresenter>
                <ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style></ContentPresenter.Resources>
              </ContentPresenter>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <DataTemplate x:Key="Card">
      <StackPanel Width="250" Margin="0,2">
        <DockPanel>
          <Grid Width="30" Height="30" Margin="0,0,12,0">
            <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="24" Margin="0" HorizontalAlignment="Center"/>
            <Image Source="{Binding Logo}" RenderOptions.BitmapScalingMode="HighQuality"/>
          </Grid>
          <StackPanel>
            <TextBlock Text="{Binding Title}" FontSize="14" FontWeight="SemiBold" TextWrapping="Wrap"/>
            <TextBlock Text="{Binding Company}" FontSize="12" Foreground="{StaticResource Muted}"/>
          </StackPanel>
        </DockPanel>
        <StackPanel Visibility="{Binding Shares}">
          <DockPanel Margin="0,12,0,4">
            <TextBlock DockPanel.Dock="Right" Text="{Binding MemoryShare}" FontWeight="Medium"/>
            <TextBlock Style="{StaticResource Icon}" Text="&#xEEA0;" FontSize="14"/>
            <TextBlock Text="Memory (RAM)" Foreground="{StaticResource Muted}"/>
          </DockPanel>
          <Grid Height="6" Background="#33468A"><Border Width="{Binding MemoryWidth}" HorizontalAlignment="Left" Background="{StaticResource Signal}"/></Grid>
          <DockPanel Margin="0,10,0,4">
            <TextBlock DockPanel.Dock="Right" Text="{Binding DiskShare}" FontWeight="Medium"/>
            <TextBlock Style="{StaticResource Icon}" Text="&#xEDA2;" FontSize="14"/>
            <TextBlock Text="{DynamicResource DiskName}" Foreground="{StaticResource Muted}"/>
          </DockPanel>
          <Grid Height="6" Background="#33468A"><Border Width="{Binding DiskWidth}" HorizontalAlignment="Left" Background="{StaticResource Signal}"/></Grid>
        </StackPanel>
        <DockPanel Margin="0,12,0,0" Visibility="{Binding Badge}">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE735;" FontSize="13" Foreground="{StaticResource Signal}" VerticalAlignment="Top" Margin="0,2,9,0"/>
          <TextBlock Text="Good balance of quality and speed for the memory of this PC" FontSize="12" TextWrapping="Wrap"/>
        </DockPanel>
      </StackPanel>
    </DataTemplate>
    <DataTemplate x:Key="ModelItem">
      <DockPanel Background="Transparent">
        <DockPanel.ToolTip><ToolTip Content="{Binding}" ContentTemplate="{StaticResource Card}"/></DockPanel.ToolTip>
        <Grid Width="24" Height="24" Margin="0,0,11,0">
          <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="19" Margin="0" HorizontalAlignment="Center"/>
          <Image Source="{Binding Logo}" RenderOptions.BitmapScalingMode="HighQuality"/>
        </Grid>
        <StackPanel>
          <WrapPanel>
            <TextBlock Text="{Binding Title}" FontWeight="Medium" Margin="0,0,12,0" TextTrimming="CharacterEllipsis"/>
            <StackPanel Orientation="Horizontal" Visibility="{Binding Badge}">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE735;" FontSize="12" Foreground="{StaticResource Signal}" Margin="0,0,5,0"/>
              <TextBlock Text="Recommended" FontSize="12" Foreground="{StaticResource Signal}" VerticalAlignment="Center"/>
            </StackPanel>
          </WrapPanel>
          <TextBlock Text="{Binding Detail}" FontSize="12" Foreground="{StaticResource Muted}"/>
          <TextBlock Text="{Binding Share}" Visibility="{Binding Shares}" FontSize="12" Foreground="{StaticResource Muted}"/>
          <TextBlock Text="{Binding Used}" Visibility="{Binding UsedShown}" FontSize="12" Foreground="{StaticResource Muted}"/>
        </StackPanel>
      </DockPanel>
    </DataTemplate>
    <DataTemplate x:Key="ModelRow">
      <DockPanel Background="Transparent" Margin="0,6">
        <StackPanel DockPanel.Dock="Right" Width="250" Margin="24,0,6,0" VerticalAlignment="Center" Visibility="{Binding Shares}">
          <DockPanel Margin="0,0,0,4">
            <TextBlock DockPanel.Dock="Right" Text="{Binding MemoryShare}" FontSize="13" FontWeight="Medium"/>
            <TextBlock Style="{StaticResource Icon}" Text="&#xEEA0;" FontSize="14"/>
            <TextBlock Text="Memory (RAM)" FontSize="13" Foreground="{StaticResource Muted}"/>
          </DockPanel>
          <Grid Height="6" Background="#33468A"><Border Width="{Binding MemoryWidth}" HorizontalAlignment="Left" Background="{StaticResource Signal}"/></Grid>
          <DockPanel Margin="0,10,0,4">
            <TextBlock DockPanel.Dock="Right" Text="{Binding DiskShare}" FontSize="13" FontWeight="Medium"/>
            <TextBlock Style="{StaticResource Icon}" Text="&#xEDA2;" FontSize="14"/>
            <TextBlock Text="{DynamicResource DiskName}" FontSize="13" Foreground="{StaticResource Muted}"/>
          </DockPanel>
          <Grid Height="6" Background="#33468A"><Border Width="{Binding DiskWidth}" HorizontalAlignment="Left" Background="{StaticResource Signal}"/></Grid>
        </StackPanel>
        <Grid Width="40" Height="40" Margin="0,0,16,0" VerticalAlignment="Top">
          <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="32" Margin="0" HorizontalAlignment="Center"/>
          <Image Source="{Binding Logo}" RenderOptions.BitmapScalingMode="HighQuality"/>
        </Grid>
        <StackPanel>
          <WrapPanel>
            <TextBlock Text="{Binding Title}" FontSize="16" FontWeight="SemiBold" Margin="0,0,12,0"/>
            <StackPanel Orientation="Horizontal" Visibility="{Binding Badge}">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE735;" FontSize="12" Foreground="{StaticResource Signal}" Margin="0,0,5,0"/>
              <TextBlock Text="Recommended" FontSize="12" Foreground="{StaticResource Signal}" VerticalAlignment="Center"/>
            </StackPanel>
          </WrapPanel>
          <TextBlock Text="{Binding Company}" FontSize="13" Foreground="{StaticResource Muted}"/>
          <TextBlock Text="{Binding Detail}" FontSize="13" Foreground="{StaticResource Muted}" Margin="0,6,0,0"/>
          <TextBlock Text="{Binding Used}" Visibility="{Binding UsedShown}" FontSize="13" Foreground="{StaticResource Muted}"/>
        </StackPanel>
      </DockPanel>
    </DataTemplate>
    <DataTemplate x:Key="VersionItem">
      <DockPanel Background="Transparent">
        <DockPanel.ToolTip><ToolTip Content="{Binding}" ContentTemplate="{StaticResource Card}"/></DockPanel.ToolTip>
        <TextBlock Style="{StaticResource Icon}" Text="&#xE8EC;" FontSize="18" Margin="0,0,12,0"/>
        <StackPanel>
          <WrapPanel>
            <TextBlock Text="{Binding Title}" FontWeight="Medium" Margin="0,0,12,0" TextTrimming="CharacterEllipsis"/>
            <StackPanel Orientation="Horizontal" Visibility="{Binding Badge}">
              <TextBlock Style="{StaticResource Icon}" Text="&#xE735;" FontSize="12" Foreground="{StaticResource Signal}" Margin="0,0,5,0"/>
              <TextBlock Text="Recommended" FontSize="12" Foreground="{StaticResource Signal}" VerticalAlignment="Center"/>
            </StackPanel>
          </WrapPanel>
          <TextBlock Text="{Binding Detail}" FontSize="12" Foreground="{StaticResource Muted}"/>
          <TextBlock Text="{Binding Share}" Visibility="{Binding Shares}" FontSize="12" Foreground="{StaticResource Muted}"/>
        </StackPanel>
      </DockPanel>
    </DataTemplate>
    <DataTemplate x:Key="FactItem">
    <DockPanel Margin="0,5">
      <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="15" VerticalAlignment="Top" Margin="0,2,10,0"/>
      <TextBlock Text="{Binding Label}" Width="112" FontSize="13" Foreground="{StaticResource Muted}"/>
      <TextBlock Text="{Binding Text}" FontSize="13" TextWrapping="Wrap"/>
    </DockPanel>
    </DataTemplate>
    <DataTemplate x:Key="SkillItem">
      <DockPanel>
        <TextBlock Style="{StaticResource Icon}" Text="&#xEA86;" FontSize="18" Margin="0,0,12,0"/>
        <TextBlock DockPanel.Dock="Right" Text="{Binding Installs}" FontSize="13" VerticalAlignment="Center" Margin="12,0,6,0"/>
        <StackPanel>
          <TextBlock Text="{Binding Title}" FontWeight="Medium" TextTrimming="CharacterEllipsis"/>
          <TextBlock Text="{Binding Detail}" FontSize="12" Foreground="{StaticResource Muted}" TextTrimming="CharacterEllipsis"/>
        </StackPanel>
      </DockPanel>
    </DataTemplate>
    <DataTemplate x:Key="RankItem">
      <DockPanel>
        <TextBlock Text="{Binding Rank}" Width="44" FontSize="16" FontWeight="SemiBold" Foreground="{StaticResource Signal}" VerticalAlignment="Center"/>
        <TextBlock DockPanel.Dock="Right" Text="{Binding Score}" FontSize="16" FontWeight="Medium" VerticalAlignment="Center" Margin="12,0,6,0"/>
        <Grid Width="24" Height="24" Margin="0,0,12,0">
          <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="19" Margin="0" HorizontalAlignment="Center"/>
          <Image Source="{Binding Logo}" RenderOptions.BitmapScalingMode="HighQuality"/>
        </Grid>
        <StackPanel>
          <WrapPanel>
            <TextBlock Text="{Binding Title}" FontWeight="Medium" Margin="0,0,12,0"/>
            <TextBlock Text="Online only" Visibility="{Binding Online}" FontSize="12" Foreground="{StaticResource Muted}" VerticalAlignment="Center"/>
            <TextBlock Text="On this PC" Visibility="{Binding Here}" FontSize="12" Foreground="{StaticResource Signal}" VerticalAlignment="Center"/>
          </WrapPanel>
          <TextBlock Text="{Binding Detail}" FontSize="12" Foreground="{StaticResource Muted}"/>
        </StackPanel>
      </DockPanel>
    </DataTemplate>
    <Style TargetType="ListBoxItem">
      <Setter Property="AutomationProperties.Name" Value="{Binding Title}"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ListBoxItem">
            <Border x:Name="B" Background="Transparent" BorderThickness="3,0,0,0" BorderBrush="Transparent" Padding="13,9">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{StaticResource Panel}"/></Trigger>
              <Trigger Property="IsSelected" Value="True"><Setter TargetName="B" Property="Background" Value="{StaticResource PanelHover}"/><Setter TargetName="B" Property="BorderBrush" Value="{StaticResource Signal}"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="Background" Value="#2A3F88"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions><RowDefinition Height="112"/><RowDefinition/><RowDefinition Height="32"/></Grid.RowDefinitions>
    <Grid.ColumnDefinitions><ColumnDefinition Width="280"/><ColumnDefinition/></Grid.ColumnDefinitions>

    <Grid Grid.ColumnSpan="2" Background="{StaticResource Deep}" ClipToBounds="True">
      <Canvas x:Name="Stack" HorizontalAlignment="Right" VerticalAlignment="Bottom" Width="420" Height="112"/>
      <StackPanel Orientation="Horizontal" Margin="22,0" VerticalAlignment="Center">
        <Image x:Name="Logo" Width="68" Height="68" RenderOptions.BitmapScalingMode="HighQuality"/>
        <TextBlock Text="Docker Model Runner" FontSize="38" FontWeight="Bold" Foreground="White" Margin="18,0,0,0" VerticalAlignment="Center">
          <TextBlock.OpacityMask>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="Black" Offset="0.47"/><GradientStop Color="Transparent" Offset="0.47"/>
              <GradientStop Color="Transparent" Offset="0.495"/><GradientStop Color="Black" Offset="0.495"/>
              <GradientStop Color="Black" Offset="0.565"/><GradientStop Color="Transparent" Offset="0.565"/>
              <GradientStop Color="Transparent" Offset="0.6"/><GradientStop Color="Black" Offset="0.6"/>
              <GradientStop Color="Black" Offset="0.66"/><GradientStop Color="Transparent" Offset="0.66"/>
              <GradientStop Color="Transparent" Offset="0.705"/><GradientStop Color="Black" Offset="0.705"/>
            </LinearGradientBrush>
          </TextBlock.OpacityMask>
        </TextBlock>
        <Border x:Name="VersionChip" Margin="16,0,0,0" VerticalAlignment="Center" CornerRadius="10" BorderThickness="1" BorderBrush="#3A4560" Padding="9,2,9,3">
          <TextBlock x:Name="AppVersion" FontSize="12" FontWeight="Medium" Foreground="#B9C3DA"/>
        </Border>
      </StackPanel>
    </Grid>

    <Grid Grid.Row="1" Background="#0F1B44">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel Margin="16,14,10,4">
        <Button x:Name="ShowModels" DockPanel.Dock="Right" Padding="7,5" Background="Transparent" IsEnabled="False"
                ToolTip="Show the list in large, to compare or remove your models" AutomationProperties.Name="Show your models in large">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE740;" FontSize="14" Margin="0"/>
        </Button>
        <Button x:Name="StopModels" DockPanel.Dock="Right" Padding="7,5" Margin="0,0,4,0" Background="Transparent" IsEnabled="False"
                ToolTipService.ShowOnDisabled="True" ToolTip="No model is in memory." AutomationProperties.Name="Stop the models in memory">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE71A;" FontSize="14" Margin="0"/>
        </Button>
        <TextBlock Style="{StaticResource Icon}" Text="&#xE99A;" FontSize="18"/>
        <TextBlock Text="Your models" FontSize="16" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <ListBox x:Name="Models" Grid.Row="1" ItemTemplate="{StaticResource ModelItem}" AutomationProperties.Name="Your models"/>
      <ContentControl x:Name="ModelsWait" Grid.Row="1" Style="{StaticResource Wait}" Content="Loading&#x2026;"/>
      <StackPanel Grid.Row="2" Margin="16,12,16,0">
        <DockPanel>
          <TextBlock x:Name="MemoryTotal" DockPanel.Dock="Right" FontSize="12" Foreground="{StaticResource Muted}" VerticalAlignment="Center"/>
          <TextBlock Style="{StaticResource Icon}" Text="&#xEEA0;"/>
          <TextBlock Text="Memory (RAM)" FontWeight="Medium"/>
        </DockPanel>
        <Grid Height="8" Margin="0,4,0,6">
          <Grid.ColumnDefinitions><ColumnDefinition x:Name="MemoryUsedPart"/><ColumnDefinition x:Name="MemoryHardwarePart"/><ColumnDefinition x:Name="MemoryFreePart"/></Grid.ColumnDefinitions>
          <Border Background="{StaticResource Blue}"/>
          <Border Grid.Column="1" Background="#FFB454"/>
          <Border Grid.Column="2" Background="{StaticResource Free}"/>
        </Grid>
        <DockPanel><Border Width="9" Height="9" Margin="0,0,8,0" Background="{StaticResource Blue}"/><TextBlock x:Name="MemoryUsedText" FontSize="12" Foreground="{StaticResource Muted}"/></DockPanel>
        <DockPanel><Border Width="9" Height="9" Margin="0,0,8,0" Background="#FFB454"/><TextBlock x:Name="MemoryHardwareText" FontSize="12" Foreground="{StaticResource Muted}"/></DockPanel>
        <DockPanel><Border Width="9" Height="9" Margin="0,0,8,0" Background="{StaticResource Free}"/><TextBlock x:Name="MemoryFreeText" FontSize="12" FontWeight="Medium" Foreground="{StaticResource Text}"/></DockPanel>
        <DockPanel Margin="0,12,0,0">
          <TextBlock x:Name="DiskTotal" DockPanel.Dock="Right" FontSize="12" Foreground="{StaticResource Muted}" VerticalAlignment="Center"/>
          <TextBlock Style="{StaticResource Icon}" Text="&#xEDA2;"/>
          <TextBlock Text="{DynamicResource DiskName}" FontWeight="Medium"/>
        </DockPanel>
        <Grid Height="8" Margin="0,4,0,6">
          <Grid.ColumnDefinitions><ColumnDefinition x:Name="DiskUsedPart"/><ColumnDefinition x:Name="DiskWindowsPart"/><ColumnDefinition x:Name="DiskFreePart"/></Grid.ColumnDefinitions>
          <Border Background="{StaticResource Blue}"/>
          <Border Grid.Column="1" Background="#FFB454"/>
          <Border Grid.Column="2" Background="{StaticResource Free}"/>
        </Grid>
        <DockPanel><Border Width="9" Height="9" Margin="0,0,8,0" Background="{StaticResource Blue}"/><TextBlock x:Name="DiskUsedText" FontSize="12" Foreground="{StaticResource Muted}"/></DockPanel>
        <DockPanel x:Name="DiskWindowsLine" Visibility="Collapsed"><Border Width="9" Height="9" Margin="0,0,8,0" Background="#FFB454"/><TextBlock x:Name="DiskWindowsText" FontSize="12" Foreground="{StaticResource Muted}"/></DockPanel>
        <DockPanel><Border Width="9" Height="9" Margin="0,0,8,0" Background="{StaticResource Free}"/><TextBlock x:Name="DiskFreeText" FontSize="12" FontWeight="Medium" Foreground="{StaticResource Text}"/></DockPanel>
        <StackPanel Margin="0,10,0,0">
        <DockPanel Margin="0,2,0,0"><TextBlock Style="{StaticResource Icon}" Text="&#xEEA1;" FontSize="14" Margin="0,0,8,0"/><TextBlock Text="CPU" Width="70" FontSize="12" FontWeight="Medium"/><TextBlock x:Name="PcCpu" Text="&#x2026;" FontSize="12" Foreground="{StaticResource Muted}" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}"/></DockPanel>
        <DockPanel Margin="0,2,0,0"><TextBlock Style="{StaticResource Icon}" Text="&#xF211;" FontSize="14" Margin="0,0,8,0"/><TextBlock Text="GPU" Width="70" FontSize="12" FontWeight="Medium"/><TextBlock x:Name="PcGpu" Text="&#x2026;" FontSize="12" Foreground="{StaticResource Muted}" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}"/></DockPanel>
        <DockPanel Margin="0,2,0,0"><TextBlock Style="{StaticResource Icon}" Text="&#xE770;" FontSize="14" Margin="0,0,8,0"/><TextBlock Text="OS" Width="70" FontSize="12" FontWeight="Medium"/><Image Source="{StaticResource WindowsLogo}" Width="14" Height="14" Margin="0,0,7,0"/><TextBlock x:Name="PcSystem" Text="&#x2026;" FontSize="12" Foreground="{StaticResource Muted}" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}"/></DockPanel>
        <DockPanel Margin="0,2,0,0"><TextBlock Style="{StaticResource Icon}" Text="&#xF2B7;" FontSize="14" Margin="0,0,8,0"/><TextBlock Text="Language" Width="70" FontSize="12" FontWeight="Medium"/><Border x:Name="PcFlag" Width="14" Height="14" Margin="0,0,7,0" BorderThickness="1" BorderBrush="#8FA0D8" Visibility="Collapsed"/><TextBlock x:Name="PcLanguage" Text="&#x2026;" FontSize="12" Foreground="{StaticResource Muted}" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}"/></DockPanel>
        </StackPanel>
      </StackPanel>
      <StackPanel Grid.Row="3" Margin="16,14,16,16">
        <Button x:Name="AddModel" Tag="&#xE710;" Content="Add a model" IsEnabled="False"/>
        <Button x:Name="OpenRanking" Tag="&#xE9D2;" Content="LLM ranking" Margin="0,8,0,0"/>
      </StackPanel>
    </Grid>

    <Grid x:Name="ChatView" Grid.Row="1" Grid.Column="1">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel Margin="28,14,24,6">
        <Button x:Name="NewChat" Tag="&#xE8BD;" DockPanel.Dock="Right" Content="New chat" IsEnabled="False"/>
        <Button x:Name="ModelInfo" Tag="&#xE946;" DockPanel.Dock="Right" Content="Details" Margin="12,0,8,0" IsEnabled="False"/>
        <Grid Width="28" Height="28" Margin="0,0,12,0">
          <TextBlock x:Name="ChatGlyph" Style="{StaticResource Icon}" Text="&#xE99A;" FontSize="22" Margin="0" HorizontalAlignment="Center"/>
          <Image x:Name="ChatLogo" RenderOptions.BitmapScalingMode="HighQuality"/>
        </Grid>
        <TextBlock x:Name="ChatTitle" Text="Choose a model" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
      </DockPanel>
      <ScrollViewer x:Name="Scroll" Grid.Row="1" VerticalScrollBarVisibility="Auto" Focusable="False">
        <StackPanel x:Name="Messages" Margin="28,8,28,12"/>
      </ScrollViewer>
      <ContentControl x:Name="ChatWait" Grid.Row="1" Style="{StaticResource Wait}" Content="Loading your models. This can take a minute if Docker Desktop is closed."/>
      <DockPanel Grid.Row="2" Margin="28,6,24,18">
        <Button x:Name="Send" Tag="&#xE724;" DockPanel.Dock="Right" Content="Send" Style="{StaticResource Primary}" Margin="10,0,0,0" MinWidth="86" VerticalAlignment="Bottom" IsEnabled="False"/>
        <TextBox x:Name="Prompt" Style="{StaticResource Input}" AcceptsReturn="True" TextWrapping="Wrap" MaxHeight="140" VerticalScrollBarVisibility="Auto" IsEnabled="False" AutomationProperties.Name="Your message"/>
      </DockPanel>
    </Grid>

    <Grid x:Name="AddView" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="28,14,24,18">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel>
        <Button x:Name="Back" Tag="&#xE72B;" DockPanel.Dock="Right" Content="Back to chat"/>
        <TextBlock Style="{StaticResource Icon}" Text="&#xE710;" FontSize="20" Margin="0,0,11,0"/>
        <TextBlock Text="Add a model" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <DockPanel Grid.Row="1" Margin="0,16,0,6">
        <Button x:Name="Search" Tag="&#xE721;" DockPanel.Dock="Right" Content="Search" Style="{StaticResource Primary}" Margin="10,0,0,0" MinWidth="86"/>
        <TextBox x:Name="Term" Style="{StaticResource Input}" AutomationProperties.Name="Model to search"/>
      </DockPanel>
      <TextBlock Grid.Row="2" Foreground="{StaticResource Muted}" FontSize="12" TextWrapping="Wrap" Margin="0,0,0,12"
                 Text="Type a word such as qwen or gemma. To download an exact name, type it in full, such as ai/smollm2 or hf.co/owner/model."/>
      <Grid Grid.Row="3">
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="20"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/></Grid.RowDefinitions>
        <StackPanel Orientation="Horizontal" Margin="0,0,0,6">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE8FD;"/>
          <TextBlock Text="Results" FontWeight="SemiBold"/>
        </StackPanel>
        <StackPanel Grid.Column="2" Orientation="Horizontal" Margin="0,0,0,6">
          <TextBlock Style="{StaticResource Icon}" Text="&#xE7F8;"/>
          <TextBlock Text="Versions that fit this PC" FontWeight="SemiBold"/>
        </StackPanel>
        <StackPanel x:Name="ResultsNote" Grid.Row="1" Margin="16,26,16,0" Visibility="Collapsed">
          <TextBlock x:Name="ResultsNoteIcon" Style="{StaticResource Icon}" FontSize="30" Foreground="#FFB4A8" Margin="0,0,0,10" HorizontalAlignment="Left"/>
          <TextBlock x:Name="ResultsNoteText" TextWrapping="Wrap"/>
        </StackPanel>
        <StackPanel x:Name="TagsNote" Grid.Row="1" Grid.Column="2" Margin="16,26,16,0" Visibility="Collapsed">
          <TextBlock x:Name="TagsNoteIcon" Style="{StaticResource Icon}" FontSize="30" Foreground="#FFB4A8" Margin="0,0,0,10" HorizontalAlignment="Left"/>
          <TextBlock x:Name="TagsNoteText" TextWrapping="Wrap"/>
        </StackPanel>
        <ListBox x:Name="Results" Grid.Row="1" ItemTemplate="{StaticResource ModelItem}" AutomationProperties.Name="Results"/>
        <ContentControl x:Name="ResultsWait" Grid.Row="1" Style="{StaticResource Wait}" Content="Searching Docker Hub&#x2026;"/>
        <ListBox x:Name="Tags" Grid.Row="1" Grid.Column="2" ItemTemplate="{StaticResource VersionItem}" AutomationProperties.Name="Versions"/>
        <ContentControl x:Name="TagsWait" Grid.Row="1" Grid.Column="2" Style="{StaticResource Wait}" Content="Loading the versions&#x2026;"/>
      </Grid>
      <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,14,0,0">
        <Button x:Name="ResultInfo" Tag="&#xE946;" Content="Details" AutomationProperties.Name="Details of the selected result" Margin="0,0,8,0" IsEnabled="False"/>
        <Button x:Name="Download" Tag="&#xE896;" Content="Download" Style="{StaticResource Primary}" MinWidth="140" IsEnabled="False"/>
      </StackPanel>
    </Grid>

    <Grid x:Name="ModelsView" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="28,14,24,18">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel>
        <Button x:Name="ModelsBack" Tag="&#xE72B;" DockPanel.Dock="Right" Content="Back to chat" AutomationProperties.Name="Back to the chat from your models"/>
        <TextBlock Style="{StaticResource Icon}" Text="&#xE99A;" FontSize="22" Margin="0,0,12,0"/>
        <TextBlock Text="Your models" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <TextBlock x:Name="ModelsNote" Grid.Row="1" FontSize="12" Foreground="{StaticResource Muted}" TextWrapping="Wrap" Margin="0,12,0,10"/>
      <ListBox x:Name="AllModels" Grid.Row="2" ItemTemplate="{StaticResource ModelRow}" AutomationProperties.Name="All your models"/>
      <Border x:Name="ConfirmBar" Grid.Row="3" Background="#3A2140" BorderBrush="#FFB4A8" BorderThickness="1" CornerRadius="8" Padding="16,12" Margin="0,10,0,0" Visibility="Collapsed">
        <DockPanel>
          <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="16,0,0,0">
            <Button x:Name="ConfirmNo" Tag="&#xE711;" Content="Keep it" Margin="0,0,8,0"/>
            <Button x:Name="ConfirmYes" Tag="&#xE74D;" Content="Remove" Background="#B3261E" Foreground="White"/>
          </StackPanel>
          <TextBlock Style="{StaticResource Icon}" Text="&#xE7BA;" FontSize="20" Foreground="#FFB4A8" Margin="0,0,12,0"/>
          <TextBlock x:Name="ConfirmText" TextWrapping="Wrap" VerticalAlignment="Center"/>
        </DockPanel>
      </Border>
      <WrapPanel x:Name="ModelButtons" Grid.Row="3" HorizontalAlignment="Right" Margin="0,6,0,0">
        <Button x:Name="ModelRemove" Tag="&#xE74D;" Content="Remove from this PC" Foreground="#FFB4A8" Margin="0,8,8,0" IsEnabled="False"/>
        <Button x:Name="ModelAbout" Tag="&#xE946;" Content="Details" Margin="0,8,8,0" IsEnabled="False" AutomationProperties.Name="Details of the selected model"/>
        <Button x:Name="ModelChat" Tag="&#xE8BD;" Content="Chat with it" Style="{StaticResource Primary}" Margin="0,8,0,0" IsEnabled="False"/>
      </WrapPanel>
    </Grid>

    <Grid x:Name="SkillView" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="28,14,24,18">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel>
        <Button x:Name="SkillBack" Tag="&#xE72B;" DockPanel.Dock="Right" Content="Back" AutomationProperties.Name="Back from the skills"/>
        <TextBlock Style="{StaticResource Icon}" Text="&#xEA86;" FontSize="22" Margin="0,0,12,0"/>
        <TextBlock Text="Agent skills" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <DockPanel Grid.Row="1" Margin="0,16,0,6">
        <Button x:Name="SkillSearch" Tag="&#xE721;" DockPanel.Dock="Right" Content="Search" Style="{StaticResource Primary}" Margin="10,0,0,0" MinWidth="86" AutomationProperties.Name="Search the skills"/>
        <TextBox x:Name="SkillTerm" Style="{StaticResource Input}" AutomationProperties.Name="Skill to search"/>
      </DockPanel>
      <TextBlock Grid.Row="2" Foreground="{StaticResource Muted}" FontSize="12" TextWrapping="Wrap" Margin="0,0,0,10"
                 Text="Skills are instructions for coding agents such as Claude Code. They do not change the model in Docker. Anyone can publish one, so read it before you install it."/>
      <StackPanel x:Name="FoundNote" Grid.Row="3" Margin="16,26,16,0" Visibility="Collapsed">
        <TextBlock x:Name="FoundNoteIcon" Style="{StaticResource Icon}" FontSize="30" Foreground="#FFB4A8" Margin="0,0,0,10" HorizontalAlignment="Left"/>
        <TextBlock x:Name="FoundNoteText" TextWrapping="Wrap"/>
      </StackPanel>
      <ListBox x:Name="Found" Grid.Row="3" ItemTemplate="{StaticResource SkillItem}" AutomationProperties.Name="Skills found"/>
      <ContentControl x:Name="FoundWait" Grid.Row="3" Style="{StaticResource Wait}" Content="Searching skills&#x2026;"/>
      <WrapPanel Grid.Row="4" Margin="0,6,0,0">
        <Button x:Name="SkillPage" Tag="&#xE8A7;" Content="Read on skills.sh" Margin="0,8,8,0" IsEnabled="False"/>
        <Button x:Name="SkillCopy" Tag="&#xE8C8;" Content="Copy the install command" Margin="0,8,0,0" IsEnabled="False"/>
      </WrapPanel>
    </Grid>

    <Grid x:Name="RankView" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="28,14,24,18">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <DockPanel>
        <Button x:Name="RankBack" Tag="&#xE72B;" DockPanel.Dock="Right" Content="Back" AutomationProperties.Name="Back from the ranking"/>
        <Image Source="{DynamicResource StatsLogo}" Width="28" Height="28" Margin="0,0,12,0"/>
        <TextBlock Text="LLM Stats ranking" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center"/>
      </DockPanel>
      <DockPanel Grid.Row="1" Margin="0,12,0,0">
        <Button x:Name="RankClear" Tag="&#xE711;" DockPanel.Dock="Right" Content="Clear" Margin="12,0,0,0" Visibility="Collapsed" AutomationProperties.Name="Clear the search"/>
        <Grid>
          <TextBox x:Name="RankTerm" Style="{StaticResource Input}" Padding="38,9,12,9" AutomationProperties.Name="Model or company to find in the ranking"/>
          <TextBlock Style="{StaticResource Icon}" Text="&#xE721;" Margin="14,0,0,0" HorizontalAlignment="Left" VerticalAlignment="Center" IsHitTestVisible="False"/>
          <TextBlock Text="Search a model or a company, such as gemma or Mistral" Foreground="{StaticResource Muted}" Margin="42,0,12,0" VerticalAlignment="Center" IsHitTestVisible="False" TextTrimming="CharacterEllipsis">
            <TextBlock.Style>
              <Style TargetType="TextBlock">
                <Setter Property="Visibility" Value="Collapsed"/>
                <Style.Triggers><DataTrigger Binding="{Binding Text, ElementName=RankTerm}" Value=""><Setter Property="Visibility" Value="Visible"/></DataTrigger></Style.Triggers>
              </Style>
            </TextBlock.Style>
          </TextBlock>
        </Grid>
      </DockPanel>
      <TextBlock x:Name="RankNote" Grid.Row="2" FontSize="12" Foreground="{StaticResource Muted}" TextWrapping="Wrap" Margin="0,10,0,10"/>
      <StackPanel x:Name="RanksNote" Grid.Row="3" Margin="16,26,16,0" Visibility="Collapsed">
        <TextBlock x:Name="RanksNoteIcon" Style="{StaticResource Icon}" FontSize="30" Foreground="#FFB4A8" Margin="0,0,0,10" HorizontalAlignment="Left"/>
        <TextBlock x:Name="RanksNoteText" TextWrapping="Wrap"/>
      </StackPanel>
      <ListBox x:Name="Ranks" Grid.Row="3" ItemTemplate="{StaticResource RankItem}" AutomationProperties.Name="Ranking"/>
      <ContentControl x:Name="RanksWait" Grid.Row="3" Style="{StaticResource Wait}" Content="Reading the ranking&#x2026;"/>
      <WrapPanel Grid.Row="4" Margin="0,6,0,0">
        <Button x:Name="RankFilter" Tag="&#xE7F8;" Content="Only for this PC" Margin="0,8,8,0" IsEnabled="False"/>
        <Button x:Name="RankSearch" Tag="&#xE721;" Content="Find in Docker" Margin="0,8,8,0" IsEnabled="False"/>
        <Button x:Name="RankSite" Margin="0,8,0,0" AutomationProperties.Name="Open llm-stats.com">
          <StackPanel Orientation="Horizontal"><Image Source="{DynamicResource StatsLogo}" Width="20" Height="20" Margin="0,0,9,0"/><TextBlock Text="llm-stats.com" VerticalAlignment="Center"/></StackPanel>
        </Button>
      </WrapPanel>
    </Grid>

    <Grid x:Name="InfoView" Grid.Row="1" Grid.Column="1" Visibility="Collapsed" Margin="28,14,24,18">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition/></Grid.RowDefinitions>
      <DockPanel Margin="0,0,0,8">
        <Button x:Name="InfoBack" Tag="&#xE72B;" DockPanel.Dock="Right" Content="Back" Margin="12,0,0,0"/>
        <Grid Width="28" Height="28" Margin="0,0,12,0">
          <TextBlock x:Name="InfoGlyph" Style="{StaticResource Icon}" FontSize="22" Margin="0" HorizontalAlignment="Center"/>
          <Image x:Name="InfoLogo" RenderOptions.BitmapScalingMode="HighQuality"/>
        </Grid>
        <TextBlock x:Name="InfoTitle" FontSize="18" FontWeight="SemiBold" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
      </DockPanel>
      <Grid Grid.Row="1">
        <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="32"/><ColumnDefinition/></Grid.ColumnDefinitions>
        <DockPanel>
          <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="0,0,0,8">
            <TextBlock Style="{StaticResource Icon}" Text="&#xE946;"/>
            <TextBlock Text="About this model" FontWeight="SemiBold"/>
          </StackPanel>
          <WrapPanel DockPanel.Dock="Bottom">
            <Button x:Name="FaceLink" Margin="0,8,8,0" IsEnabled="False" AutomationProperties.Name="Hugging Face" ToolTip="Open this model on Hugging Face">
              <StackPanel Orientation="Horizontal"><Image x:Name="FaceLinkLogo" Width="20" Height="20" Margin="0,0,9,0" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Hugging Face" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Button x:Name="HubLink" Margin="0,8,8,0" IsEnabled="False" AutomationProperties.Name="Docker Hub" ToolTip="Open this model on Docker Hub">
              <StackPanel Orientation="Horizontal"><Image x:Name="HubLinkLogo" Width="20" Height="20" Margin="0,0,9,0" RenderOptions.BitmapScalingMode="HighQuality"/><TextBlock Text="Docker Hub" VerticalAlignment="Center"/></StackPanel>
            </Button>
            <Button x:Name="StatsLink" Margin="0,8,0,0" AutomationProperties.Name="LLM Stats" ToolTip="Open this model on llm-stats.com, the source of the ranking">
              <StackPanel Orientation="Horizontal"><Image Source="{DynamicResource StatsLogo}" Width="20" Height="20" Margin="0,0,9,0"/><TextBlock Text="LLM Stats" VerticalAlignment="Center"/></StackPanel>
            </Button>
          </WrapPanel>
          <ScrollViewer VerticalScrollBarVisibility="Auto" Focusable="False">
            <StackPanel Margin="0,0,8,0">
              <ItemsControl x:Name="Facts" Focusable="False" ItemTemplate="{StaticResource FactItem}"/>
              <TextBlock x:Name="FactsNote" FontSize="12" Foreground="{StaticResource Muted}" TextWrapping="Wrap" Margin="0,8,0,0">
                <TextBlock.Style>
                  <Style TargetType="TextBlock">
                    <Style.Triggers><Trigger Property="Text" Value=""><Setter Property="Visibility" Value="Collapsed"/></Trigger></Style.Triggers>
                  </Style>
                </TextBlock.Style>
              </TextBlock>
              <StackPanel x:Name="UsageBox" Margin="0,24,0,0">
                <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                  <TextBlock Style="{StaticResource Icon}" Text="&#xE9D9;"/>
                  <TextBlock Text="Usage in this app" FontWeight="SemiBold"/>
                  <TextBlock Text="free, (price if online)" FontSize="12" Foreground="{StaticResource Muted}" VerticalAlignment="Center" Margin="10,0,0,0"/>
                </StackPanel>
                <ItemsControl x:Name="Usage" Focusable="False" ItemTemplate="{StaticResource FactItem}"/>
              </StackPanel>
            </StackPanel>
          </ScrollViewer>
        </DockPanel>
        <DockPanel Grid.Column="2">
          <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="0,0,0,8">
            <TextBlock Style="{StaticResource Icon}" Text="&#xE9D5;"/>
            <TextBlock Text="Capabilities" FontWeight="SemiBold"/>
          </StackPanel>
          <WrapPanel DockPanel.Dock="Bottom">
            <Button x:Name="OpenSkills" Tag="&#xEA86;" Content="Find skills" Margin="0,8,0,0" ToolTip="Search skills.sh for skills about this model, with npx skills"/>
          </WrapPanel>
          <ScrollViewer VerticalScrollBarVisibility="Auto" Focusable="False">
            <StackPanel Margin="0,0,8,0">
              <ItemsControl x:Name="Abilities" Focusable="False">
                <ItemsControl.ItemTemplate>
                  <DataTemplate>
                    <DockPanel Margin="0,7" Background="Transparent" ToolTip="{Binding Tip}" AutomationProperties.Name="{Binding Tip}">
                      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
                        <TextBlock Style="{StaticResource Icon}" Text="{Binding Won}" FontSize="18" Foreground="#FFC247" Margin="0"/>
                        <TextBlock Style="{StaticResource Icon}" Text="{Binding Lost}" FontSize="18" Foreground="#6478BF" Margin="0"/>
                      </StackPanel>
                      <TextBlock DockPanel.Dock="Right" Text="{Binding Place}" FontSize="12" Foreground="{StaticResource Muted}" VerticalAlignment="Center" Margin="0,0,12,0"/>
                      <TextBlock Style="{StaticResource Icon}" Text="{Binding Glyph}" FontSize="15"/>
                      <TextBlock Text="{Binding Name}" FontSize="13" VerticalAlignment="Center"/>
                    </DockPanel>
                  </DataTemplate>
                </ItemsControl.ItemTemplate>
              </ItemsControl>
              <DockPanel x:Name="SpeedLine" Margin="0,14,0,0">
                <TextBlock Style="{StaticResource Icon}" Text="&#xEC4A;" FontSize="15" VerticalAlignment="Top" Margin="0,1,9,0"/>
                <TextBlock x:Name="SpeedNote" FontSize="12" Foreground="{StaticResource Muted}" TextWrapping="Wrap"/>
              </DockPanel>
              <DockPanel Margin="0,10,0,0">
                <TextBlock x:Name="AbilitiesIcon" Style="{StaticResource Icon}" FontSize="15" VerticalAlignment="Top" Margin="0,1,9,0"/>
                <TextBlock x:Name="AbilitiesNote" FontSize="12" Foreground="{StaticResource Muted}" TextWrapping="Wrap"/>
              </DockPanel>
            </StackPanel>
          </ScrollViewer>
        </DockPanel>
      </Grid>
    </Grid>

    <Border Grid.Row="2" Grid.ColumnSpan="2" Background="{StaticResource Deep}">
      <DockPanel Margin="18,0">
        <TextBlock x:Name="Tokens" DockPanel.Dock="Right" FontSize="12" Foreground="{StaticResource Muted}" Margin="16,0,0,0" VerticalAlignment="Center"/>
        <Ellipse x:Name="StatusSpin" Style="{StaticResource Spinner}" Width="14" Height="14" StrokeThickness="2" StrokeDashArray="12 100" Margin="0,0,8,0" VerticalAlignment="Center" Visibility="Collapsed"/>
        <TextBlock x:Name="StatusIcon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="14" Margin="0,0,8,0" VerticalAlignment="Center"/>
        <TextBlock x:Name="Status" FontSize="12" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
      </DockPanel>
    </Border>
  </Grid>
</Window>
'@

Add-Type -Namespace DockerShortcuts -Name Machine -MemberDefinition @"
[StructLayout(LayoutKind.Sequential)] public struct MemoryStatus {
    public uint Length; public uint Load; public ulong Total; public ulong Available;
    public ulong TotalPage; public ulong AvailablePage; public ulong TotalVirtual; public ulong AvailableVirtual; public ulong Extended;
}
[DllImport("kernel32.dll")] public static extern bool GlobalMemoryStatusEx(ref MemoryStatus status);
[DllImport("kernel32.dll")] public static extern bool GetPhysicallyInstalledSystemMemory(out long kilobytes);
"@

# ---------- State ----------

$window = $null
$ui = @{}
$queue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
$sync = [hashtable]::Synchronized(@{ Cancelled = $false; Source = $null; Response = $null })
$jobs = New-Object System.Collections.ArrayList
$state = @{ Model = ''; History = @(); Reply = $null; Busy = $false; Pulling = ''; Removing = ''; Confirm = ''; Repo = ''; Term = ''; Select = ''; Memory = 0; DiskSize = 0; Tick = 0; Info = $null; Wait = $null; Ranking = @(); RankDate = ''; RankState = ''; RankFrom = 'chat'; RankFit = $false; SkillTerm = ''; Usage = @{}; Session = @{}; Quiet = $false; Loaded = @(); Stopping = $false }
$blocks = New-Object System.Collections.ArrayList
$common = Join-Path $PSScriptRoot 'common.ps1'
$dots = [string][char]0x2026
$sync.Common = $common
$rankFile = Join-Path $PSScriptRoot 'llm-stats.json'  # the last ranking, kept for the day
$usageFile = Join-Path $PSScriptRoot 'model-usage.json'  # tokens and last use of each model, counted by this app

# ---------- Background work: never blocks the window, answers through the queue ----------

# Lists the GGUF versions (llama.cpp) of a model that fit in half of the memory of this PC, and recommends one:
# the largest that takes at most a quarter of the memory, in the Q4_K_M format when there is one.
$getVersions = {
    param($repo, $memory)
    $fitting = @((Invoke-RestMethod "https://hub.docker.com/v2/namespaces/ai/repositories/$repo/tags?page_size=100" -TimeoutSec 20).results |
        Where-Object { $_.name -notmatch 'safetensors|mlx|vllm|latest|nvfp4|mxfp8|mtp|f16|iq\d|_XL' -and $_.full_size -gt 0 -and $_.full_size -le ($memory / 2) })
    $versions = @($fitting | Group-Object full_size | ForEach-Object {
        $shortest = $_.Group | Sort-Object { $_.name.Length } | Select-Object -First 1
        [pscustomobject]@{
            Title = $shortest.name; Value = "ai/${repo}:$($shortest.name)"; Size = [double]$shortest.full_size; Badge = 'Collapsed'
            Detail = [string]::Format([cultureinfo]::InvariantCulture, '{0:N1} GB', $shortest.full_size / 1GB)
            Balanced = [bool]($_.Group.name -match 'q4_k_m')
        }
    } | Sort-Object Size)
    $best = $versions | Where-Object { $_.Size -le $memory / 4 } | Sort-Object Balanced, Size | Select-Object -Last 1
    if ($best) { $best.Badge = 'Visible' }
    $versions | Sort-Object { $_.Badge -ne 'Visible' }, Size  # the recommended one comes first
}

function Start-Work([string]$Name, [scriptblock]$Code, [object[]]$Arguments) {
    $ps = [powershell]::Create()
    $wrapper = @"
param(`$queue, `$sync, `$arguments)
`$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
function Send(`$type, `$data) { `$queue.Enqueue(@{ Type = `$type; Data = `$data }) }
function Get-Version { $getVersions }
. `$sync.Common
try { & { $Code } @arguments } catch { `$problem = Resolve-Problem `$_; `$problem.Name = '$Name'; Send 'error' `$problem }
"@
    [void]$ps.AddScript($wrapper).AddArgument($queue).AddArgument($sync).AddArgument($Arguments)
    [void]$jobs.Add(@{ Shell = $ps; Handle = $ps.BeginInvoke() })
}

$loadModels = {
    Start-DockerEngine
    $json = docker model ls --json | Out-String
    if ($LASTEXITCODE -ne 0) { throw 'Docker Model Runner is not responding. Turn it on in the Docker Desktop settings, under AI.' }
    $models = @(foreach ($model in ($json | ConvertFrom-Json)) {
        foreach ($tag in $model.tags) {
            $name = $tag -replace '^docker\.io/', ''
            [pscustomobject]@{ Title = $name; Detail = "$($model.config.parameters) parameters, $($model.config.size)"; Value = $name }
        }
    })
    Send 'models' @{ Models = @($models | Sort-Object Title); OnCpu = [bool](docker model status 2>$null | Select-String 'llama\.cpp\s.*-cpu\b') }
}

# Size of the whole disk minus the other lettered drives on it; Windows needs about a second to answer
$measureDisk = {
    $partition = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" | Get-CimAssociatedInstance -ResultClassName Win32_DiskPartition
    $drive = $partition | Get-CimAssociatedInstance -ResultClassName Win32_DiskDrive
    $others = $drive | Get-CimAssociatedInstance -ResultClassName Win32_DiskPartition |
        Get-CimAssociatedInstance -ResultClassName Win32_LogicalDisk | Where-Object DeviceID -ne $env:SystemDrive
    Send 'disk' ([double]$drive.Size - [double]($others | Measure-Object Size -Sum).Sum)
}

$searchHub = {
    param($term, $memory)
    $url = "https://hub.docker.com/v2/namespaces/ai/repositories?page_size=100&name=$([uri]::EscapeDataString($term))"
    $found = @((Invoke-RestMethod $url -TimeoutSec 20).results |
        Where-Object { $_.name -notmatch 'vllm|safetensors|mlx|embed|rerank|image' } |
        Sort-Object pull_count -Descending | Select-Object -First 40 |
        ForEach-Object { [pscustomobject]@{ Title = "ai/$($_.name)"; Detail = [string]::Format([cultureinfo]::InvariantCulture, '{0:N0} downloads', $_.pull_count); Value = $_.name } })
    Send 'results' @{ Term = $term; Items = $found }

    # Recommends the three most downloaded general models that have a comfortable version: 1 GB to a quarter of the memory
    $count = 0
    $special = 'guard|ocr|function|translate|docling|decider|jev|medgemma|llmman|diffusion|flux|audio|omni'
    $general = @($found.Value | Where-Object { $_ -and $_ -notmatch $special } | Select-Object -First 10)
    foreach ($repo in $general) {
        try { $best = Get-Version $repo $memory | Where-Object Badge -eq 'Visible' } catch { break }
        if ($best -and $best.Size -ge 1GB) { $count++; Send 'recommended' @{ Term = $term; Repo = $repo } }
        if ($count -eq 3) { break }
    }
}

$loadTags = {
    param($repo, $memory)
    Send 'tags' @{ Repo = $repo; Items = @(Get-Version $repo $memory) }
}
$pullModel = {
    param($name)
    $last = ''
    docker model pull $name 2>&1 | ForEach-Object {
        $line = ("$_" -split "`r" | Where-Object { $_.Trim() } | Select-Object -Last 1) -replace '\x1b\[[0-9;?]*[A-Za-z]', ''
        if ($line) { $last = $line.Trim(); Send 'progress' $last }
    }
    if ($LASTEXITCODE -ne 0) {
        if ($last -match 'no space|not enough space') { throw "The disk is full: $name was not downloaded. Free some space, then try again." }
        if ($last -match 'does not exist|not found|access denied') { throw "$name does not exist. Check the name, then try again." }
        if ($last -match 'no such host|dial tcp|timeout|connection') { throw "$name was not downloaded. Check your Internet connection, then try again." }
        throw "$name could not be downloaded. $(if ($last.Length -gt 160) { $last.Substring(0, 160) } else { $last })"
    }
    Send 'pulled' $name
}

$removeModel = {
    param($name)
    $answer = (docker model rm $name 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        if ($answer -match 'no such model|not found') { throw "$name is no longer on this PC. The list is up to date again." }
        throw "$name could not be removed. Close the other programs that use it, then try again. $(if ($answer.Length -gt 160) { $answer.Substring(0, 160) } else { $answer })"
    }
    Send 'removed' $name
}

# The models that Docker keeps in memory, from docker model ps: its first line is the header
$readLoaded = {
    $lines = @(docker model ps 2>$null | Select-Object -Skip 1 | Where-Object { "$_".Trim() })
    Send 'loaded' @($lines | ForEach-Object { ("$_".Trim() -split '\s+')[0] })
}

# Unloads every model from the memory; their files stay on the disk
$unloadModels = {
    $answer = (docker model unload --all 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw "The models could not be stopped. Check that Docker Desktop is running, then try again. $(if ($answer.Length -gt 160) { $answer.Substring(0, 160) } else { $answer })"
    }
    Send 'unloaded' $null
}

$sendChat = {
    param($model, $history)
    Add-Type -AssemblyName System.Net.Http
    $client = New-Object System.Net.Http.HttpClient
    $client.Timeout = [Threading.Timeout]::InfiniteTimeSpan
    $usage = $null
    $pieces = 0
    try {
        $body = @{ model = $model; messages = @($history); stream = $true; stream_options = @{ include_usage = $true } } | ConvertTo-Json -Depth 6 -Compress
        $request = New-Object System.Net.Http.HttpRequestMessage ([System.Net.Http.HttpMethod]::Post), 'http://localhost:12434/engines/v1/chat/completions'
        $request.Content = New-Object System.Net.Http.StringContent $body, ([Text.Encoding]::UTF8), 'application/json'
        $response = $client.SendAsync($request, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead, $sync.Source.Token).GetAwaiter().GetResult()
        $sync.Response = $response
        if (-not $response.IsSuccessStatusCode) { throw "The model answered with error $([int]$response.StatusCode): $($response.Content.ReadAsStringAsync().Result)" }
        $reader = New-Object System.IO.StreamReader ($response.Content.ReadAsStreamAsync().Result), ([Text.Encoding]::UTF8)
        while (-not $sync.Cancelled -and $null -ne ($line = $reader.ReadLine())) {
            if (-not $line.StartsWith('data: ') -or $line -eq 'data: [DONE]') { continue }
            $chunk = $line.Substring(6) | ConvertFrom-Json
            if ($chunk.usage) { $usage = @{ Model = $model; In = [long]$chunk.usage.prompt_tokens; Out = [long]$chunk.usage.completion_tokens; Speed = if ($chunk.timings.predicted_n -ge 10) { [Math]::Round([double]$chunk.timings.predicted_per_second, 1) } } }
            $piece = $chunk.choices
            if ($piece -and ($piece[0].delta.content -or $piece[0].delta.reasoning_content)) { $pieces++ }
            if ($piece -and $piece[0].delta.content) { Send 'token' $piece[0].delta.content }
            elseif ($piece -and $piece[0].delta.reasoning_content) { Send 'thinking' $null }
        }
        Send 'done' $null
    }
    catch {
        if ($sync.Cancelled) { Send 'done' $null }
        elseif ($_.Exception.GetBaseException() -is [System.Net.Sockets.SocketException]) { throw 'The model cannot be reached. Check that Docker Desktop is open, with host-side TCP support turned on in its settings, under AI.' }
        else { throw }
    }
    finally {
        $client.Dispose()
        # A stopped answer has no official count: one piece is about one token, and a token is about four letters
        if (-not $usage -and $pieces) { $usage = @{ Model = $model; In = [long](($history | ForEach-Object { $_.content.Length } | Measure-Object -Sum).Sum / 4); Out = [long]$pieces } }
        if ($usage) { Send 'usage' $usage }
    }
}

# ---------- Display ----------

# $Problem is empty when all is well, or the kind of problem: docker, network, disk, wait, missing or warning
function Set-Status([string]$Text, [string]$Problem = '') {
    $kind = if ($Problem) { $Problem } elseif ($Text -eq 'Ready') { 'ok' } elseif ($Text -like 'Download*') { 'download' } elseif ($Text.Contains($dots)) { 'busy' } else { 'info' }
    $ui.Status.Text = $Text
    $ui.Status.ToolTip = $Text
    # Stopped is an icon, not a problem
    $ui.Status.Foreground = if ($Problem -and $Problem -ne 'stopped') { '#FFB4A8' } elseif ($kind -eq 'ok') { '#5FE39A' } else { '#A3B3DF' }
    $waiting = $kind -in 'busy', 'download'
    $ui.StatusSpin.Visibility = if ($waiting) { 'Visible' } else { 'Collapsed' }
    $ui.StatusIcon.Visibility = if ($waiting) { 'Collapsed' } else { 'Visible' }
    $ui.StatusIcon.Text = Get-StatusGlyph $kind
    $ui.StatusIcon.Foreground = $ui.Status.Foreground
}

# Explains in an empty list why there is nothing to see; without text, hides the explanation
function Set-Note([string]$List, [string]$Text = '', [string]$Problem = '') {
    $ui["${List}Note"].Visibility = if ($Text) { 'Visible' } else { 'Collapsed' }
    $ui["${List}NoteIcon"].Text = Get-StatusGlyph $Problem
    $ui["${List}NoteText"].Text = $Text
}

# Shows or hides the spinner of a list that is loading
function Set-Wait([string]$List, [bool]$On) { $ui["${List}Wait"].Visibility = if ($On) { 'Visible' } else { 'Collapsed' } }

# The spinner in the conversation, from the question to the first word of the answer; without text, removes it
function Set-ReplyWait([string]$Text = '') {
    if (-not $Text) {
        if ($state.Wait) { $ui.Messages.Children.Remove($state.Wait); $state.Wait = $null }
        if ($state.Reply) { $state.Reply.Parent.Visibility = 'Visible' }
        return
    }
    if (-not $state.Wait) {
        $state.Wait = New-Object Windows.Controls.ContentControl
        $state.Wait.Style = $window.FindResource('WaitLine')
        $state.Wait.Margin = '0,6,40,14'
        $state.Reply.Parent.Visibility = 'Collapsed'
        [void]$ui.Messages.Children.Add($state.Wait)
        $ui.Scroll.ScrollToEnd()
    }
    $state.Wait.Content = $Text
}

# Shows a problem in the conversation, with a button to try again when that can help
function Add-Problem([string]$Text, [string]$Problem, [scriptblock]$Retry) {
    $row = New-Object Windows.Controls.DockPanel
    $row.Margin = '0,6,40,14'; $row.MaxWidth = 640; $row.HorizontalAlignment = 'Left'
    $icon = New-Object Windows.Controls.TextBlock
    $icon.Style = $window.FindResource('Icon')
    $icon.Text = Get-StatusGlyph $Problem
    $icon.Foreground = '#FFB4A8'; $icon.FontSize = 20; $icon.Margin = '0,1,12,0'; $icon.VerticalAlignment = 'Top'
    $words = New-Object Windows.Controls.TextBlock
    $words.Text = $Text; $words.TextWrapping = 'Wrap'; $words.Foreground = '#FFB4A8'
    $column = New-Object Windows.Controls.StackPanel
    [void]$column.Children.Add($words)
    if ($Retry) {
        $button = New-Object Windows.Controls.Button
        $button.Tag = [string][char]0xE72C; $button.Content = 'Try again'
        $button.HorizontalAlignment = 'Left'; $button.Margin = '0,14,0,0'
        $button.Add_Click($Retry)
        [void]$column.Children.Add($button)
    }
    [void]$row.Children.Add($icon)
    [void]$row.Children.Add($column)
    [void]$ui.Messages.Children.Add($row)
    $ui.Scroll.ScrollToEnd()
}

# Draws one gauge: each part is @(name, bytes, label), and the parts add up to the total
function Set-Gauge([string]$Gauge, [object[]]$Parts) {
    $total = ($Parts | ForEach-Object { $_[1] } | Measure-Object -Sum).Sum
    foreach ($part in $Parts) {
        $name, $bytes, $label = $part
        $column = $ui["$Gauge${name}Part"]
        $column.Width = New-Object Windows.GridLength $bytes, 'Star'
        $column.MinWidth = if ($bytes -gt 0) { 3 } else { 0 }  # a tiny part must stay visible
        $ui["$Gauge${name}Text"].Text = [string]::Format([cultureinfo]::InvariantCulture, '{0:N1} GB {1} ({2:0.0}%)', $bytes / 1GB, $label, 100 * $bytes / $total)
    }
    $ui["${Gauge}Total"].Text = [string]::Format([cultureinfo]::InvariantCulture, '{0:0.#} GB', $total / 1GB)
}

# Memory and disk of this PC, read directly from Windows
function Update-Machine {
    $memory = New-Object DockerShortcuts.Machine+MemoryStatus
    $memory.Length = [Runtime.InteropServices.Marshal]::SizeOf($memory)
    if ([DockerShortcuts.Machine]::GlobalMemoryStatusEx([ref]$memory)) {
        $usable = [double]$memory.Total
        $state.Memory = $usable
        $kilobytes = [long]0
        $installed = $usable
        if ([DockerShortcuts.Machine]::GetPhysicallyInstalledSystemMemory([ref]$kilobytes)) { $installed = [Math]::Max($usable, $kilobytes * 1KB) }
        $state.Installed = $installed
        Set-Gauge 'Memory' @(
            @('Used', ($usable - $memory.Available), 'used'),
            @('Free', [double]$memory.Available, 'free'),
            @('Hardware', ($installed - $usable), 'kept for hardware'))
    }
    $disk = New-Object System.IO.DriveInfo $env:SystemDrive
    $hidden = [Math]::Max([double]0, [double]$state.DiskSize - $disk.TotalSize)  # start-up and recovery partitions
    $ui.DiskWindowsLine.Visibility = if ($hidden) { 'Visible' } else { 'Collapsed' }
    Set-Gauge 'Disk' @(
        @('Used', [double]($disk.TotalSize - $disk.AvailableFreeSpace), 'used'),
        @('Free', [double]$disk.AvailableFreeSpace, 'free'),
        @('Windows', [double]$hidden, 'kept for Windows'))
}
# Who designed each family of models: the first pattern found in the name wins, so derived models come before their base
$companies = @(
    @('deepseek', 'deepseek', 'DeepSeek'), @('claude', 'claude', 'Anthropic'), @('grok', 'xai', 'xAI'), @('minimax', 'minimax', 'MiniMax'), @('^hy\d|hunyuan', 'tencent', 'Tencent'), @('nemotron|cosmos', 'nvidia', 'NVIDIA'), @('d1-omni|lfm', 'liquid', 'Liquid AI'),
    @('ernie', 'baidu', 'Baidu'), @('^step-?\d', 'stepfun', 'StepFun'), @('longcat', 'meituan', 'Meituan'), @('inkling', 'thinkingmachines', 'Thinking Machines Lab'),
    @('^k2-horizon', 'ifm', 'Institute of Foundation Models'), @('^solar', 'upstage', 'Upstage'), @('^(ling|ring)-', 'inclusionai', 'InclusionAI'), @('sarvam', 'sarvam', 'Sarvam AI'),
    @('^mercury', 'inception', 'Inception'), @('hermes', 'nous', 'Nous Research'), @('jamba', 'ai21', 'AI21 Labs'), @('exaone', 'lg', 'LG AI Research'), @('^swe-\d', 'cognition', 'Cognition'),
    @('minicpm', 'openbmb', 'OpenBMB'), @('^particle', 'particle', 'Particle AI'), @('^u2$', 'unisound', 'Unisound'), @('^flint', 'recursive', 'Recursive'), @('^beam-', 'reflection', 'Reflection AI'),
    @('sakana', 'sakana', 'Sakana AI'), @('^ember-', 'fireworks', 'Fireworks AI'), @('^jev$', 'typesafe', 'TypeSafe AI'), @('daisyrose', 'radixark', 'RadixArk'),
    @('mimo', 'xiaomi', 'Xiaomi'), @('pplx', 'perplexity', 'Perplexity'), @('tev1', 'together', 'Together AI'),
    @('gemma|gemini', 'google', 'Google'), @('llama|muse', 'meta', 'Meta'), @('qwen|qwq|qvq|z-image', 'alibaba', 'Alibaba'),
    @('mistral|ministral|magistral|devstral|codestral|shieldstral|mixtral|pixtral', 'mistral', 'Mistral AI'), @('phi-?\d|^mai-|^aion-', 'microsoft', 'Microsoft'),
    @('granite', 'ibm', 'IBM'), @('gpt|^o\d', 'openai', 'OpenAI'), @('glm', 'zai', 'Z.ai'), @('kimi', 'moonshot', 'Moonshot AI'),
    @('smollm|smolvlm', 'huggingface', 'Hugging Face'), @('seed-oss|^seed-\d', 'bytedance', 'ByteDance'), @('stable-diffusion', 'stability', 'Stability AI'),
    @('snowflake|arctic', 'snowflake', 'Snowflake'), @('laguna', 'poolside', 'Poolside'), @('^north-mi|^command-|^(embed|parse)-v\d|\baya', 'cohere', 'Cohere'),
    @('molmo|olmo', 'ai2', 'Ai2'), @('flux', 'bfl', 'Black Forest Labs'), @('\bclef', 'cloudflare', 'Cloudflare'), @('strands|^nova-|^ergo-', 'aws', 'Amazon Web Services'))
# Families that their designers keep online: a search in Docker finds nothing
$onlineOnly = @(
    @('claude|anthropic|\b(opus|sonnet|haiku|fable|mythos)\b', 'Claude', 'Anthropic'), @('gemini', 'Gemini', 'Google'),
    @('chatgpt|^gpt-?\s?\d', 'ChatGPT', 'OpenAI'))
$logos = @{}

# The first designer whose pattern matches the name of the model, or nothing
function Find-Company([string]$Title) {
    $name = $Title -replace '^.*/', ''
    foreach ($entry in $companies) { if ($name -match $entry[0]) { return , $entry } }
}

# Reads a logo once and keeps it; a missing or damaged picture stays empty, and the robot icon is shown instead
function Read-Logo([string]$File) {
    if ($logos.ContainsKey($File)) { return }
    $logos[$File] = $null
    try {
        $picture = New-Object Windows.Media.Imaging.BitmapImage
        $picture.BeginInit()
        $picture.UriSource = New-Object System.Uri $File
        $picture.DecodePixelWidth = 96
        $picture.CacheOption = 'OnLoad'
        $picture.EndInit()
        $logos[$File] = $picture.PSObject.BaseObject  # WPF shows no picture that PowerShell has wrapped
    }
    catch { Write-Verbose "No logo: $File" }
}

# Adds the logo of its designer to each model, or the robot icon when the designer is not in the list
function Add-Logo([object[]]$Items) {
    foreach ($item in $Items) {
        $company = Find-Company $item.Title
        $image = $null; $publisher = ''; $maker = 'Unknown designer'
        if ($company) {
            $file = Join-Path $PSScriptRoot "assets\logos\$($company[1]).png"
            Read-Logo $file
            $image = $logos[$file]; $publisher = $publishers[$company[1]]; $maker = $company[2]
        }
        if (-not $item.PSObject.Properties['Badge']) { $item | Add-Member -NotePropertyName Badge -NotePropertyValue 'Collapsed' }
        $glyph = if ($image) { '' } else { [string][char]0xE99A }
        $item | Add-Member -Force -NotePropertyMembers @{
            Logo = $image; Glyph = $glyph
            Shares = 'Collapsed'; Used = ''; UsedShown = 'Collapsed'
            Publisher = $publisher; Company = $maker
        }
        $item
    }
}

# Adds the part of the memory and of the disk of this PC that each model takes, from the size of its file
function Add-Share([object[]]$Items) {
    $disk = [Math]::Max([double]$state.DiskSize, [double](New-Object System.IO.DriveInfo $env:SystemDrive).TotalSize)
    foreach ($item in $Items) {
        if ($item.Size -gt 0 -and $state.Installed) {
            $memoryPart = $item.Size / $state.Installed
            $diskPart = $item.Size / $disk
            $texts = foreach ($part in $memoryPart, $diskPart) {
                if ($part -lt 0.001) { 'under 0.1%' } else { [string]::Format([cultureinfo]::InvariantCulture, '{0:0.0}%', 100 * $part) }
            }
            # Widths of the two bars, as text: WPF ignores a number that PowerShell has wrapped
            $item | Add-Member -Force -NotePropertyMembers @{
                Shares = 'Visible'; Share = "$($texts[0]) of RAM, $($texts[1]) of disk"
                MemoryShare = $texts[0]; MemoryWidth = [string][int][Math]::Min(250, [Math]::Max(3, 250 * $memoryPart))
                DiskShare = $texts[1]; DiskWidth = [string][int][Math]::Min(250, [Math]::Max(3, 250 * $diskPart))
            }
        }
        $item
    }
}

# The stack of containers in the title bar: it lights up while a model answers or downloads
function Initialize-Stack {
    $heights = 1, 2, 1, 3, 2, 4, 3, 5, 4, 6, 5, 6, 4, 6, 6, 5
    for ($x = 0; $x -lt $heights.Count; $x++) {
        for ($y = 0; $y -lt $heights[$x]; $y++) {
            $block = New-Object Windows.Shapes.Rectangle
            $block.Width = 22; $block.Height = 13
            $block.Fill = '#1D63ED'
            $block.Opacity = 0.16 + 0.04 * $x
            [Windows.Controls.Canvas]::SetLeft($block, 4 + $x * 26)
            [Windows.Controls.Canvas]::SetBottom($block, $y * 17)
            [void]$ui.Stack.Children.Add($block)
            [void]$blocks.Add(@{ Shape = $block; X = $x; Y = $y; Rest = $block.Opacity })
        }
    }
}

function Update-Stack {
    $active = $state.Busy -or $state.Pulling
    if (-not $active -and $state.Tick -eq 0) { return }
    $state.Tick = if ($active) { $state.Tick + 1 } else { 0 }
    $wave = [int][Math]::Floor($state.Tick / 2) % 24
    foreach ($b in $blocks) {
        $lit = $active -and [Math]::Abs($b.X + $b.Y - $wave) -le 1
        $b.Shape.Fill = if ($lit) { '#4FD8EE' } else { '#1D63ED' }
        $b.Shape.Opacity = if ($lit) { 1 } else { $b.Rest }
    }
}

function Add-Message([string]$Text, [bool]$Mine) {
    $box = New-Object Windows.Controls.TextBox
    $box.Text = $Text
    $box.IsReadOnly = $true
    $box.TextWrapping = 'Wrap'
    $box.BorderThickness = 0
    $box.Background = 'Transparent'
    $box.Foreground = if ($Mine) { 'White' } else { '#E8EEFF' }
    $box.SelectionBrush = '#4FD8EE'
    $box.IsTabStop = $false
    $frame = New-Object Windows.Controls.Border
    $frame.Child = $box
    $frame.MaxWidth = 640
    if ($Mine) {
        $frame.HorizontalAlignment = 'Right'; $frame.Background = '#1D63ED'
        $frame.CornerRadius = '12,12,2,12'; $frame.Padding = '12,8'; $frame.Margin = '60,10,0,10'
    }
    else { $frame.HorizontalAlignment = 'Left'; $frame.Margin = '0,6,40,14' }
    [void]$ui.Messages.Children.Add($frame)
    $ui.Scroll.ScrollToEnd()
    return $box
}

function Update-Controls {
    $ready = [bool]$state.Model
    $ui.Prompt.IsEnabled = $ready
    $ui.Send.IsEnabled = $ready
    $ui.Send.Tag = [string][char]$(if ($state.Busy) { 0xE71A } else { 0xE724 })  # stop or paper plane
    $ui.Send.Content = if ($state.Busy) { 'Stop' } else { 'Send' }
    $ui.NewChat.IsEnabled = $ready -and -not $state.Busy
    $ui.Models.IsHitTestVisible = -not $state.Busy
    $ui.ModelInfo.IsEnabled = [bool]$state.Model
    $ui.ResultInfo.IsEnabled = $null -ne $ui.Results.SelectedItem
    $ui.Download.IsEnabled = -not $state.Pulling -and $null -ne $ui.Tags.SelectedItem
    $ui.Download.Content = if ($state.Pulling) { "Downloading$dots" } else { 'Download' }
    $chosen = $ui.AllModels.SelectedItem
    $ui.ModelChat.IsEnabled = $ui.ModelAbout.IsEnabled = $null -ne $chosen
    $ui.ModelRemove.IsEnabled = $chosen -and -not $state.Removing -and -not ($state.Busy -and $chosen.Value -eq $state.Model)
    $ui.ModelRemove.Content = if ($state.Removing) { "Removing$dots" } else { 'Remove from this PC' }
    Update-StopModels
}

# Stop the models: enabled while a model is in memory, with a tooltip that names them
function Update-StopModels {
    $loaded = @($state.Loaded)
    $ui.StopModels.IsEnabled = $loaded.Count -gt 0 -and -not $state.Stopping
    $ui.StopModels.ToolTip = if ($state.Stopping) { "Stopping the models$dots" }
        elseif ($loaded.Count) { "Stop $($loaded -join ', ') to free the memory. It stays on this PC: the next message loads it again." }
        else { 'No model is in memory.' }
}

# Frees the memory: the answer being written stops, as with Stop, then Docker unloads every model
function Stop-Models {
    if ($state.Stopping -or -not @($state.Loaded).Count) { return }
    if ($state.Busy) { Send-Prompt }
    $state.Stopping = $true
    Set-Status "Stopping the models$dots"
    Update-Controls
    Start-Work 'unload' $unloadModels @()
}

function Receive-Unloaded {
    $state.Stopping = $false
    $state.Loaded = @()
    Update-Controls
    Update-Machine
    Set-Status 'The models are stopped and their memory is free; they stay on this PC. Docker Desktop is still open: quit it from its icon near the clock to free more memory.' 'stopped'
}

# Asks Docker which models are in memory, for the button that stops them
function Find-Loaded { Start-Work 'loaded' $readLoaded @() }

# The sentence above the large list: how many models, and the room they take
function Show-ModelsNote {
    $list = @($ui.Models.ItemsSource)
    $size = ($list | Measure-Object Size -Sum).Sum
    $ui.ModelsNote.Text = [string]::Format([cultureinfo]::InvariantCulture, '{0} {1} on this PC, {2:N1} GB on the disk. Choose one to chat with it, read its details or remove it to free some space.',
        $list.Count, $(if ($list.Count -eq 1) { 'model' } else { 'models' }), $size / 1GB)
}

# Asks first, in the large list, then removes the model from Docker: its file is deleted from the disk
function Request-Removal($Item) {
    if (-not $Item -or $state.Removing) { return }
    if ($state.Busy -and $Item.Value -eq $state.Model) { Set-Status "Wait for $($Item.Value) to finish its answer, then remove it." 'wait'; return }
    $state.Confirm = $Item.Value
    $ui.AllModels.SelectedItem = $Item
    Show-View 'models'
    $room = if ($Item.Size -gt 0) { [string]::Format([cultureinfo]::InvariantCulture, ' This frees {0:N1} GB on the disk.', $Item.Size / 1GB) } else { '' }
    $ui.ConfirmText.Text = "Remove $($Item.Value) from this PC?$room You can download it again later with Add a model."
    $ui.ConfirmBar.Visibility = 'Visible'
    $ui.ModelButtons.Visibility = 'Collapsed'
    [void]$ui.ConfirmNo.Focus()  # the safe choice comes first
}

function Close-Removal {
    $state.Confirm = ''
    $ui.ConfirmBar.Visibility = 'Collapsed'
    $ui.ModelButtons.Visibility = 'Visible'
}

function Remove-Model {
    $name = $state.Confirm
    Close-Removal
    if (-not $name -or $state.Removing) { return }
    if ($state.Busy -and $name -eq $state.Model) { Set-Status "Wait for $name to finish its answer, then remove it." 'wait'; return }
    $state.Removing = $name
    Set-Status "Removing $name$dots"
    Update-Controls
    Start-Work 'remove' $removeModel (, $name)
}

# Each page of the right side, with the control that takes the keyboard when it opens
$views = [ordered]@{ chat = 'ChatView', 'Prompt'; add = 'AddView', 'Term'; info = 'InfoView', 'InfoBack'; rank = 'RankView', 'RankTerm'; skills = 'SkillView', 'SkillTerm'; models = 'ModelsView', 'AllModels' }

# The large list starts on the model of the conversation
function Open-ModelsView {
    if (-not $ui.AllModels.SelectedItem) { $ui.AllModels.SelectedItem = $ui.Models.SelectedItem }
    if ($ui.AllModels.SelectedItem) { $ui.AllModels.ScrollIntoView($ui.AllModels.SelectedItem) }
}

function Show-View([string]$Name) {
    foreach ($view in $views.Keys) { $ui[$views[$view][0]].Visibility = if ($view -eq $Name) { 'Visible' } else { 'Collapsed' } }
    if ($Name -eq 'models') { Open-ModelsView } elseif ($state.Confirm) { Close-Removal }
    [void]$ui[$views[$Name][1]].Focus()
}

# The panel at the top of a new conversation: what to do, then the two keys to know
function Add-Tip {
    $icon = New-Object Windows.Controls.TextBlock
    $icon.Style = $window.FindResource('Icon')
    $icon.Text = [string][char]0xEA80  # light bulb
    $icon.Foreground = '#4FD8EE'; $icon.FontSize = 20; $icon.Margin = '0,1,14,0'; $icon.VerticalAlignment = 'Top'
    $words = New-Object Windows.Controls.TextBlock
    $words.Text = "Ask $($state.Model) anything. It runs on this PC, so your messages stay here."
    $words.TextWrapping = 'Wrap'; $words.Foreground = '#E8EEFF'
    $keys = New-Object Windows.Controls.WrapPanel
    $keys.Margin = '0,10,0,0'
    foreach ($pair in @('Enter', 'sends'), @('Shift+Enter', 'starts a new line')) {
        $name = New-Object Windows.Controls.TextBlock
        $name.Text = $pair[0]; $name.FontSize = 12; $name.FontWeight = 'Medium'; $name.Foreground = 'White'
        $key = New-Object Windows.Controls.Border
        $key.Child = $name; $key.Background = '#2A3D7C'; $key.CornerRadius = 4; $key.Padding = '8,2'
        $use = New-Object Windows.Controls.TextBlock
        $use.Text = $pair[1]; $use.FontSize = 12; $use.Foreground = '#A3B3DF'; $use.Margin = '8,0,20,0'; $use.VerticalAlignment = 'Center'
        [void]$keys.Children.Add($key)
        [void]$keys.Children.Add($use)
    }
    $column = New-Object Windows.Controls.StackPanel
    [void]$column.Children.Add($words)
    [void]$column.Children.Add($keys)
    $row = New-Object Windows.Controls.DockPanel
    [void]$row.Children.Add($icon)
    [void]$row.Children.Add($column)
    $panel = New-Object Windows.Controls.Border
    $panel.Child = $row; $panel.Background = '#17244F'; $panel.CornerRadius = 8
    $panel.Padding = '16,14'; $panel.Margin = '0,6,0,14'
    [void]$ui.Messages.Children.Add($panel)
}

function Reset-Chat {
    $state.History = @()
    $state.Reply = $null
    $ui.Messages.Children.Clear()
    Add-Tip
    Update-Controls
}

# ---------- Actions ----------

function Send-Prompt {
    if ($state.Busy) {
        $sync.Cancelled = $true
        if ($sync.Source) { $sync.Source.Cancel() }
        if ($sync.Response) { $sync.Response.Dispose() }
        return
    }
    $text = $ui.Prompt.Text.Trim()
    if (-not $text -or -not $state.Model) { return }
    $ui.Prompt.Clear()
    [void](Add-Message $text $true)
    $state.History += @{ role = 'user'; content = $text }
    $state.Reply = Add-Message '' $false
    $state.Busy = $true
    $sync.Cancelled = $false
    $sync.Response = $null
    $sync.Source = New-Object System.Threading.CancellationTokenSource
    Set-Status "$($state.Model) is getting ready$dots"
    Set-ReplyWait "$($state.Model) is getting ready$dots"
    Update-Controls
    Start-Work 'chat' $sendChat @($state.Model, $state.History)
}

# Opens the page of a model: an item of the list, or a search result with the version chosen next to it
function Show-Details($Item, [string]$Model, [bool]$Installed, [string]$From) {
    $state.Info = @{ Model = $Model; Installed = $Installed; From = $From; Company = $Item.Company }
    $ui.InfoTitle.Text = $Model
    $ui.InfoLogo.Source = $Item.Logo
    $ui.InfoGlyph.Text = $Item.Glyph
    $ui.FaceLink.IsEnabled = $false
    $ui.HubLink.IsEnabled = $false
    Get-Ranking
    Show-Facts ([ordered]@{ 'Designed by' = $Item.Company }) "Reading the model card$dots"
    Show-Usage
    Show-View 'info'
    Update-Controls
    Start-Work 'details' $loadDetails @($Model, $Installed, $Item.Publisher)
}

function Show-Facts($Facts, [string]$Note) {
    $state.Info.Facts = $Facts
    $state.Info.Note = $Note
    $ranked = if ($state.Ranking) { Find-Ranked $state.Ranking $state.Info.Model }
    $state.Info.Ranked = $ranked
    $total = $state.Ranking.Count
    $Facts = [ordered]@{} + $Facts
    $Facts['LLM Stats rank'] = if ($ranked -and $ranked.Rank -ne '-') { "$($ranked.Rank) of $total, score $($ranked.Score)" }  # among all models, open or not
        elseif ($state.RankState -eq 'failed') { 'Not available now' }
        elseif (-not $state.Ranking) { "Reading$dots" }
        elseif ($state.Info.Model -notmatch ':' -and -not $ranked) { 'Choose a version to see it' }
        else { 'Not ranked' }
    $ui.Facts.ItemsSource = @($Facts.GetEnumerator() | ForEach-Object { [pscustomobject]@{ Label = "$($_.Key)"; Text = "$($_.Value)"; Glyph = [string][char]$factIcons["$($_.Key)"] } })
    $ui.FactsNote.Text = $Note
    Show-Abilities
}

# Asks for the ranking the first time it is needed, or again after a failure
function Get-Ranking {
    if ($state.RankState -in 'reading', 'done') { return }
    $state.RankState = 'reading'
    Set-Wait 'Ranks' $true
    Start-Work 'ranking' $loadRanking (, $rankFile)
}

function Search-Skills {
    $term = $ui.SkillTerm.Text.Trim()
    if ($term -notmatch '^\w[\w .-]*$') { Set-Status 'Type one or more words made of letters and digits, such as gemma.' 'warning'; return }  # also keeps the command line safe
    $state.SkillTerm = $term
    $ui.Found.ItemsSource = $null
    Set-Note 'Found'
    Set-Wait 'Found' $true
    Set-Status "Searching skills for $term$dots"
    Start-Work 'skills' $findSkills (, $term)
}

# Keeps the models whose name or company contains every word, whatever the spaces and dashes: gemma3 also finds Gemma 3
function Select-Ranked([object[]]$Items, [string]$Term) {
    $words = @($Term.ToLowerInvariant() -split '\s+' | ForEach-Object { $_ -replace '[-_]' } | Where-Object { $_ })
    foreach ($item in $Items) {
        $text = "$($item.Name)|$($item.Id)|$($item.Maker)|$($item.Company)".ToLowerInvariant() -replace '[-_\s]'
        if (-not ($words | Where-Object { -not $text.Contains($_) })) { $item }
    }
}

# Marks the models of the ranking that are on this PC
function Update-RankHere {
    $here = @($ui.Models.ItemsSource | Where-Object { $_ } | ForEach-Object { (Find-Ranked $state.Ranking $_.Value).Id } | Where-Object { $_ })
    foreach ($item in $state.Ranking) { $item.Here = if ($item.Id -in $here) { 'Visible' } else { 'Collapsed' } }
}

# How many models the ranking shows, and why
function Get-RankCount([object[]]$List, [string]$Term) {
    $total = $state.Ranking.Count
    if ($Term) {
        $verb = if ($List.Count -eq 1) { 'matches' } else { 'match' }
        $fit = if ($state.RankFit) { ' and can run on this PC' } else { '' }
        return "$($List.Count) of the $total models $verb `"$Term`"$fit"
    }
    if ($state.RankFit) { return "$($List.Count) of the $total models can run on this PC" }
    return "$total models. Those marked Online only, such as Claude, cannot be downloaded"
}

function Show-Ranking {
    Update-RankHere
    $list = @(if ($state.RankFit) { Get-Fitting } else { $state.Ranking })
    $term = $ui.RankTerm.Text.Trim()
    if ($term) { $list = @(Select-Ranked $list $term) }
    $ui.Ranks.ItemsSource = $list
    if ($list) { $ui.Ranks.ScrollIntoView($list[0]) }
    $where = if ($state.RankFit) { ' that can run on this PC. Choose Show all models to search the whole ranking' } else { '. Check the spelling, or type fewer words' }
    $empty = $term -and $state.Ranking -and -not $list
    Set-Note 'Ranks' $(if ($empty) { "No model matches `"$term`"$where." }) 'missing'
    $ui.RankFilter.Content = if ($state.RankFit) { 'Show all models' } else { 'Only for this PC' }
    $ui.RankFilter.IsEnabled = [bool]$state.Ranking
    $ui.RankNote.Text = if ($state.Ranking) { "$(Get-RankCount $list $term). Ordered by LLM Stats Score: the higher, the better. Source: llm-stats.com, read on $($state.RankDate)." } else { "Reading the ranking$dots" }
}

function Read-Usage {
    if (-not (Test-Path -LiteralPath $usageFile)) { return }
    try {
        foreach ($entry in (Get-Content -LiteralPath $usageFile -Raw | ConvertFrom-Json).PSObject.Properties) {
            $state.Usage[$entry.Name] = @{ Last = "$($entry.Value.Last)"; In = [long]$entry.Value.In; Out = [long]$entry.Value.Out; Speed = [double]$entry.Value.Speed }
        }
    }
    catch { Write-Verbose 'Unreadable counts: they start again from zero' }
}

function Add-Usage($Data) {
    foreach ($counts in $state.Usage, $state.Session) {
        if (-not $counts[$Data.Model]) { $counts[$Data.Model] = @{ Last = ''; In = [long]0; Out = [long]0 } }
        $counts[$Data.Model].In += $Data.In
        $counts[$Data.Model].Out += $Data.Out
        $counts[$Data.Model].Last = [DateTime]::Now.ToString('yyyy-MM-dd HH:mm')
    }
    if ($Data.Speed) { $state.Usage[$Data.Model].Speed = $Data.Speed }
    try { [IO.File]::WriteAllText($usageFile, ($state.Usage | ConvertTo-Json -Depth 3)) } catch { Write-Verbose 'The counts could not be saved this time' }
    Show-Usage
    Show-LastUse
}

function Get-LastUse([string]$Model) {
    $last = $state.Usage[$Model].Last
    if (-not $last) { return 'Not used yet' }
    $day, $time = $last -split ' '
    if ($day -eq [DateTime]::Now.ToString('yyyy-MM-dd')) { return "Today at $time" }
    if ($day -eq [DateTime]::Now.AddDays(-1).ToString('yyyy-MM-dd')) { return "Yesterday at $time" }
    return "$day at $time"
}

# The last use of each model in the list, without moving to another page
function Show-LastUse {
    foreach ($item in $ui.Models.ItemsSource) { $item.Used = (Get-LastUse $item.Value) -replace '^(Today|Yesterday|\d)', 'Last used: $1'; $item.UsedShown = 'Visible' }
    $state.Quiet = $true
    try { $ui.Models.Items.Refresh(); $ui.AllModels.Items.Refresh() } finally { $state.Quiet = $false }
}

# The price of some tokens with an online model, from the prices published by LLM Stats; nothing when unknown
function Get-Worth($Count, $Ranked) {
    if (-not $Count -or -not $Ranked -or $null -eq $Ranked.PriceIn -or $null -eq $Ranked.PriceOut) { return }
    $dollars = ($Count.In * $Ranked.PriceIn + $Count.Out * $Ranked.PriceOut) / 1e6
    if ($dollars -lt 0.0001) { return 'under $0.0001' }
    return [string]::Format([cultureinfo]::InvariantCulture, $(if ($dollars -lt 0.1) { '${0:0.####}' } else { '${0:N2}' }), $dollars)
}

function Format-Count($Count, $Ranked) {
    $text = [string]::Format([cultureinfo]::InvariantCulture, '{0:N0} tokens', [long]$(if ($Count) { $Count.In + $Count.Out } else { 0 }))
    $worth = Get-Worth $Count $Ranked
    if ($worth) { "$text ($worth)" } else { $text }
}

function Show-Usage {
    $session = ($state.Session.Values | ForEach-Object { $_.In + $_.Out } | Measure-Object -Sum).Sum
    $total = ($state.Usage.Values | ForEach-Object { $_.In + $_.Out } | Measure-Object -Sum).Sum
    $ui.Tokens.Text = [string]::Format([cultureinfo]::InvariantCulture, 'Tokens: {0:N0} this session, {1:N0} in total', [long]$session, [long]$total)
    if (-not $state.Info) { return }
    $model = $state.Info.Model
    $count = $state.Usage[$model]
    $ui.UsageBox.Visibility = if ($state.Info.Installed -or $count) { 'Visible' } else { 'Collapsed' }
    $speed = [double]$count.Speed
    $ui.SpeedLine.Visibility = if ($speed) { 'Visible' } else { 'Collapsed' }
    $ui.SpeedNote.Text = [string]::Format([cultureinfo]::InvariantCulture, 'Last answer on this PC: {0:0.#} tokens per second, about {1:0} words per minute', $speed, $speed * 45)
    $ranked = $state.Info.Ranked
    $opus = $state.Ranking | Where-Object Id -eq 'claude-opus-5-5' | Select-Object -First 1
    $rows = [ordered]@{
        'Last used' = Get-LastUse $model
        'This session' = Format-Count $state.Session[$model] $ranked
        'In total' = Format-Count $count $ranked
    }
    $worth = Get-Worth $count $opus
    if ($worth) { $rows['With Claude'] = "$worth with $($opus.Name -replace '^Claude ', '')" }
    $ui.Usage.ItemsSource = @($rows.GetEnumerator() | ForEach-Object { [pscustomobject]@{ Label = $_.Key; Text = "$($_.Value)"; Glyph = [string][char]$factIcons[$_.Key] } })
}

# The models of the ranking that can run here: about 0.6 byte per parameter in the usual Q4 versions, and the same limit as the search, half of the memory
function Get-Fitting {
    $state.Ranking | Where-Object { -not $_.Closed -and $_.Parameters -gt 0 -and $_.Parameters * 0.6 -le $state.Memory / 2 }
}

# The abilities measured by LLM Stats. The stars compare the model with those that can run on this PC; the place counts all models.
function New-AbilityRow([string]$Name, [int]$Glyph, [string]$Place, [string]$Tip) {
    [pscustomobject]@{ Name = $Name; Glyph = [string][char]$Glyph; Won = ''; Lost = ''; Place = $Place; Tip = $Tip }
}

# One capability scored by LLM Stats: its place among all models, and stars against the open models that can run on this PC
function Get-AbilityRow([string]$Name, $Ranked, [object[]]$Fitting) {
    $score = if ($Ranked) { $Ranked.Abilities.$Name }
    $row = New-AbilityRow $Name $abilities[$Name] 'Not published' "${Name}: LLM Stats has no score for this model"
    if ($null -eq $score) { return $row }
    $scores = @($state.Ranking | ForEach-Object { $_.Abilities.$Name } | Where-Object { $null -ne $_ })
    $place = 1 + @($scores | Where-Object { $_ -gt $score }).Count
    $rivals = @($Fitting | Where-Object { $_.Id -ne $Ranked.Id } | ForEach-Object { $_.Abilities.$Name } | Where-Object { $null -ne $_ })
    $below = @($rivals | Where-Object { $_ -lt $score }).Count
    $stars = if ($rivals.Count) { [Math]::Min(5, 1 + [int][Math]::Floor(5 * $below / $rivals.Count)) } else { 0 }
    $row.Won = ([string][char]0xE735) * $stars; $row.Lost = ([string][char]0xE734) * (5 - $stars)  # full and empty stars
    $row.Place = "$place of $($scores.Count)"
    $row.Tip = [string]::Format([cultureinfo]::InvariantCulture, '{0}: score {1:0.0}, number {2} of {3} models. Better than {4} of the {5} other models that can run on this PC.', $Name, $score, $place, $scores.Count, $below, $rivals.Count)
    $row
}

# Voice, audio, video and design: LLM Stats does not score them, so the window says what the model card tells
function Get-MediaRow([string]$Name) {
    if ($null -eq $state.Info.Media) { return New-AbilityRow $Name $media[$Name] "Reading$dots" "${Name}: reading the model card$dots" }
    $value = $state.Info.Media[$Name]
    if (-not $value) { return New-AbilityRow $Name $media[$Name] 'Not stated' "${Name}: the model card could not be read" }
    $tip = if ($value -eq 'No') { "${Name}: its model card does not mention it. LLM Stats gives no score for it." } else { "${Name}: $value, according to its model card. LLM Stats gives no score for it." }
    New-AbilityRow $Name $media[$Name] $value $tip
}

function Get-AbilitiesNote([bool]$Known) {
    if ($Known) { return "The stars compare it with the open models that can run on this PC, the numbers with all models. Source: llm-stats.com, read on $($state.RankDate)." }
    if ($state.RankState -eq 'failed') { return 'The scores of LLM Stats cannot be read. Check your Internet connection.' }
    if (-not $state.Ranking) { return "Reading the scores of LLM Stats$dots" }
    'LLM Stats has no scores for this model. Its Hugging Face page may give the results published by its designer.'
}

function Show-Abilities {
    $ranked = $state.Info.Ranked
    $fitting = if ($ranked) { @(Get-Fitting) }
    $rows = @(foreach ($name in $abilities.Keys) { Get-AbilityRow $name $ranked $fitting })
    $known = [bool]($rows | Where-Object { $_.Won -or $_.Lost })
    $ui.Abilities.ItemsSource = $rows + @(foreach ($name in $media.Keys) { Get-MediaRow $name })
    $ui.AbilitiesIcon.Text = [string][char]0xE946
    $ui.AbilitiesNote.Text = Get-AbilitiesNote $known
}

function Start-Download([string]$Name) {
    if ($state.Pulling) { Set-Status "Wait for $($state.Pulling) to finish downloading." 'wait'; return }
    $state.Pulling = $Name
    Set-Status "Downloading $Name$dots"
    Update-Controls
    Start-Work 'pull' $pullModel (, $Name)
}

function Start-Search {
    $term = $ui.Term.Text.Trim()
    if ($term -match '^\w[\w.-]*/[\w./:-]+$') { Start-Download $term; return }
    if ($term -notmatch '^\w[\w .-]*$') { Set-Status 'Type a word made of letters and digits, such as qwen.' 'warning'; return }
    $state.Term = $term
    $ui.Results.ItemsSource = $null
    $ui.Tags.ItemsSource = $null
    Set-Note 'Results'
    Set-Note 'Tags'
    Set-Wait 'Tags' $false
    Set-Wait 'Results' $true
    Set-Status "Searching for $term$dots"
    Start-Work 'search' $searchHub @($term, $state.Memory)
}

function Complete-Reply {
    Set-ReplyWait
    if ($state.Reply -and $state.Reply.Text) { $state.History += @{ role = 'assistant'; content = $state.Reply.Text } }
    elseif ($state.History.Count) {
        $state.History = @($state.History | Select-Object -SkipLast 1)
        if ($state.Reply) { $ui.Messages.Children.Remove($state.Reply.Parent) }  # no empty answer
    }
    $state.Reply = $null
    $state.Busy = $false
    Update-Controls
    [void]$ui.Prompt.Focus()
}

# Adds the size of the file of each model, and the badge when it is comfortable in the memory of this PC, as in the search
function Add-Size([object[]]$Items) {
    $units = @{ G = 1GB; M = 1MB }
    foreach ($item in $Items) {
        $size = 0
        if ($item.Detail -match '([\d.]+) ?([MG])iB$') { $size = [double]$Matches[1] * $units[$Matches[2]] }
        $item | Add-Member -Force -NotePropertyName Size -NotePropertyValue $size
        if ($size -ge 1GB -and $size -le $state.Memory / 4) { $item.Badge = 'Visible' }
        $item
    }
}

function Receive-Models($Data) {
    Set-Wait 'Models' $false
    Set-Wait 'Chat' $false
    Update-Machine
    $state.OnCpu = $Data.OnCpu
    Show-Gpu
    Find-Loaded
    $ui.AddModel.IsEnabled = $true
    $wanted = if ($state.Select) { $state.Select } else { $state.Model }
    $state.Select = ''
    $list = @(Add-Size @(Add-Logo $Data.Models))
    $stay = $ui.ModelsView.Visibility -eq 'Visible'
    $ui.Models.ItemsSource = @(Add-Share $list)
    $ui.AllModels.ItemsSource = $ui.Models.ItemsSource
    $ui.ShowModels.IsEnabled = $list.Count -gt 0
    Show-ModelsNote
    Show-LastUse
    if ($list.Count -eq 0) { $ui.ChatTitle.Text = 'Add a model to start'; Show-View 'add'; Set-Status 'No model on this PC yet. Search for one to start.'; return }
    $pick = $list | Where-Object { $_.Value -eq $wanted -or $_.Value -like "${wanted}:*" } | Select-Object -First 1
    if (-not $pick) { $pick = $list[0] }
    $ui.Models.SelectedItem = $pick
    if ($stay) { Show-View 'models' }
    Set-Status 'Ready'
}

function Receive-Results($Data) {
    Set-Wait 'Results' $false
    $ui.Results.ItemsSource = @(Add-Logo $Data.Items)
    if (@($Data.Items).Count) { Set-Status 'Choose a model to see its versions.'; return }
    $online = $onlineOnly | Where-Object { $Data.Term -match $_[0] } | Select-Object -First 1
    if ($online) {
        Set-Status "$($online[1]) cannot be downloaded: it runs only online." 'missing'
        Set-Note 'Results' "$($online[1]) runs only online, at $($online[2]). It cannot be downloaded, so Docker cannot run it on this PC.`n`nOpen LLM ranking to see its place, then choose Only for this PC to find models that you can download." 'missing'
        return
    }
    Set-Status "No model found for $($Data.Term). Try a shorter word." 'missing'
    Set-Note 'Results' "No model found for $($Data.Term). Try a shorter word." 'missing'
}

function Receive-Recommended($Data) {
    $item = @($ui.Results.ItemsSource) | Where-Object { $_.Value -eq $Data.Repo } | Select-Object -First 1
    if ($item -and $Data.Term -eq $state.Term) { $item.Badge = 'Visible'; $ui.Results.Items.Refresh() }
}

function Receive-Tags($Data) {
    if ($Data.Repo -ne $state.Repo) { return }
    Set-Wait 'Tags' $false
    $model = @($ui.Results.ItemsSource) | Where-Object { $_.Value -eq $Data.Repo } | Select-Object -First 1
    foreach ($item in $Data.Items) {
        $item | Add-Member -Force -NotePropertyMembers @{ Logo = $model.Logo; Glyph = $model.Glyph; Company = $model.Company; Shares = 'Collapsed' }
    }
    $ui.Tags.ItemsSource = @(Add-Share $Data.Items)
    if (@($Data.Items).Count) { Set-Status 'Choose a version. Larger ones answer better but more slowly.'; return }
    Set-Status "No version of ai/$($Data.Repo) fits in the memory of this PC." 'warning'
    Set-Note 'Tags' 'All versions are too large for the memory of this PC. Choose another model.' 'warning'
}

function Receive-Machine($Data) {
    $state.Gpu = $Data.Gpu
    if ($Data.Disk) { $window.Resources['DiskName'] = "Disk ($($Data.Disk))" }
    $ui.PcCpu.Text = $Data.Cpu; $ui.PcSystem.Text = $Data.System; $ui.PcLanguage.Text = $Data.Language
    Show-Flag $Data.Country
    Show-Gpu
}

function Receive-Details($Data) {
    if (-not $state.Info -or $Data.Model -ne $state.Info.Model) { return }
    $facts = [ordered]@{ 'Designed by' = $state.Info.Company }
    foreach ($key in $Data.Facts.Keys) { $facts[$key] = $Data.Facts[$key] }
    if ($Data.Done) { $state.Info.Media = $Data.Media }
    $note = if (-not $Data.Done) { "Reading the model card$dots" } elseif ($Data.Offline) { 'Some details are missing: the model card could not be read. Check your Internet connection.' } else { '' }
    Show-Facts $facts $note
    $state.Info.Links = $Data.Links
    $ui.HubLink.IsEnabled = [bool]$Data.Links.Hub
    $ui.FaceLink.IsEnabled = [bool]$Data.Links.Face
}

function Receive-Skills($Data) {
    if ($Data.Term -ne $state.SkillTerm) { return }
    Set-Wait 'Found' $false
    $ui.Found.ItemsSource = @($Data.Items)
    if (@($Data.Items).Count) { Set-Status "$(@($Data.Items).Count) skills found for $($Data.Term)."; return }
    Set-Status "No skill found for $($Data.Term). Try another word." 'missing'
    Set-Note 'Found' "No skill found for $($Data.Term). Try another word, such as a task: translation, writing or code review." 'missing'
}

function Receive-Ranking($Data) {
    $state.Ranking = @(Add-Logo $Data.Models)
    foreach ($item in $state.Ranking) { $item.Title = $item.Name; $item | Add-Member -Force -NotePropertyName Here -NotePropertyValue 'Collapsed' }
    $state.RankDate = $Data.Date
    $state.RankState = 'done'
    Set-Wait 'Ranks' $false
    Show-Ranking
    if ($state.Info) { Show-Facts $state.Info.Facts $state.Info.Note; Show-Usage }
}

# Runs again the list of the models, after a download or a removal
function Update-Models([string]$Text) {
    Set-Status $Text
    Update-Controls
    Start-Work 'models' $loadModels @()
}

function Receive-Pulled($Data) {
    $state.Pulling = ''
    if (-not $state.Busy) { $state.Select = $Data; Show-View 'chat' }
    Update-Models "$Data is downloaded."
}

function Receive-Thinking {
    Set-Status "$($state.Model) is thinking$dots"
    if ($state.Wait) { Set-ReplyWait "$($state.Model) is thinking$dots" }
}

function Receive-Token($Data) {
    if (-not $state.Reply) { return }
    $atEnd = $ui.Scroll.VerticalOffset -ge $ui.Scroll.ScrollableHeight - 40
    if (-not $state.Reply.Text) { Set-ReplyWait; Set-Status "$($state.Model) is answering$dots" }
    $state.Reply.AppendText($Data)
    if ($atEnd) { $ui.Scroll.ScrollToEnd() }
}

# Without Docker and without a model, the conversation explains the problem, with a button to try again
function Show-NoDocker($Data) {
    if ($state.Model) { return }
    $ui.ChatTitle.Text = 'No connection to Docker'
    $ui.ChatLogo.Source = $null
    $ui.ChatGlyph.Text = Get-StatusGlyph 'docker'
    $ui.Messages.Children.Clear()
    Add-Problem $Data.Text $Data.Kind { Connect-Docker }
}

function Receive-RankingError($Data) {
    $state.RankState = 'failed'
    Set-Wait 'Ranks' $false
    $ui.RankNote.Text = $Data.Text
    if ($state.Info) { Show-Facts $state.Info.Facts $state.Info.Note }
}

function Receive-Error($Data) {
    $alarm = $true
    switch ($Data.Name) {
        'disk' { $alarm = $false }  # the gauge simply keeps two parts
        'machine' { $alarm = $false; foreach ($name in 'Cpu', 'Gpu', 'System', 'Language') { $ui["Pc$name"].Text = 'Unknown' } }
        'details' { $ui.FactsNote.Text = $Data.Text }
        'skills' { Set-Wait 'Found' $false; Set-Note 'Found' $Data.Text $Data.Kind }
        'ranking' { Receive-RankingError $Data; $alarm = $ui.RankView.Visibility -eq 'Visible' }  # secondary information: no alarm on the other pages
        'chat' { Complete-Reply; Add-Problem $Data.Text $Data.Kind; Find-Loaded }
        'unload' { $state.Stopping = $false; Find-Loaded }
        'loaded' { $alarm = $false }
        'pull' { $state.Pulling = '' }
        'remove' { $state.Removing = ''; Start-Work 'models' $loadModels @() }
        'search' { Set-Wait 'Results' $false; Set-Note 'Results' $Data.Text $Data.Kind }
        'tags' { Set-Wait 'Tags' $false; Set-Note 'Tags' $Data.Text $Data.Kind }
        'models' { Set-Wait 'Models' $false; Set-Wait 'Chat' $false; Show-NoDocker $Data }
    }
    if (-not $alarm) { return }
    Set-Status $Data.Text $Data.Kind
    Update-Controls
}

# Each message of the background work goes to the function that shows it
function Receive-Message($Message) {
    $data = $Message.Data
    switch ($Message.Type) {
        'models' { Receive-Models $data }
        'results' { Receive-Results $data }
        'recommended' { Receive-Recommended $data }
        'tags' { Receive-Tags $data }
        'disk' { $state.DiskSize = $data; Update-Machine }
        'machine' { Receive-Machine $data }
        'details' { Receive-Details $data }
        'skills' { Receive-Skills $data }
        'usage' { Add-Usage $data }
        'ranking' { Receive-Ranking $data }
        'progress' { Set-Status "Downloading $($state.Pulling): $data" }
        'removed' { $state.Removing = ''; Update-Models "$data is removed from this PC." }
        'pulled' { Receive-Pulled $data }
        'thinking' { Receive-Thinking }
        'token' { Receive-Token $data }
        'done' { Complete-Reply; if (-not $state.Stopping) { Set-Status 'Ready'; Find-Loaded } }
        'loaded' { $state.Loaded = @($data | Where-Object { $_ }); Update-Controls }
        'unloaded' { Receive-Unloaded }
        'error' { Receive-Error $data }
    }
}

# Draws the flag of the country next to the language
function Show-Flag([string]$Country) {
    $flag = $flags[$Country]
    if (-not $flag) { return }
    $bands = New-Object Windows.Controls.Primitives.UniformGrid
    if ($flag[0] -eq 'upright') { $bands.Rows = 1 } else { $bands.Columns = 1 }
    foreach ($color in $flag[1..3]) {
        $band = New-Object Windows.Controls.Border
        $band.Background = $color
        [void]$bands.Children.Add($band)
    }
    $ui.PcFlag.Child = $bands
    $ui.PcFlag.Visibility = 'Visible'
}

# Tells when Docker runs the models on the CPU only
function Show-Gpu {
    if (-not $state.Gpu) { return }
    $ui.PcGpu.Text = if ($state.OnCpu) { "$($state.Gpu), not used" } else { $state.Gpu }
    $ui.PcGpu.ToolTip = if ($state.OnCpu) { "$($state.Gpu). Docker runs the models on the CPU of this PC, not on the GPU." } else { $state.Gpu }
}

function Connect-Docker {
    $ui.Messages.Children.Clear()
    $ui.ChatTitle.Text = 'Choose a model'
    $ui.ChatGlyph.Text = [string][char]0xE99A
    Set-Wait 'Models' $true
    Set-Wait 'Chat' $true
    Set-Status "Connecting to Docker$dots This can take a minute if Docker Desktop is closed."
    Start-Work 'models' $loadModels @()
}

# ---------- Start ----------

try {
    $window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
    foreach ($node in $xaml.SelectNodes('//*[@*[local-name()="Name"]]')) {
        $name = $node.GetAttribute('Name', 'http://schemas.microsoft.com/winfx/2006/xaml')
        if ($name -and $window.FindName($name)) { $ui[$name] = $window.FindName($name) }
    }
    $ui.AppVersion.Text = "v$appVersion"
    $ui.VersionChip.ToolTip = "Docker Model Runner window, version $appVersion"
    $assets = Join-Path $PSScriptRoot 'assets'
    $fonts = New-Object System.Uri ((Join-Path $assets 'fonts') + '\')
    $window.FontFamily = New-Object Windows.Media.FontFamily $fonts, './#Poppins, Segoe UI'
    $window.Resources['DiskName'] = 'Disk'  # completed with SSD or HDD once Windows has answered
    $window.Resources['AppFont'] = $window.FontFamily  # tooltips open in their own window and do not inherit it
    $logo = Join-Path $assets 'docker.png'
    if (Test-Path -LiteralPath $logo) {
        $image = New-Object Windows.Media.Imaging.BitmapImage (New-Object System.Uri $logo)
        $ui.Logo.Source = $image
        $ui.HubLinkLogo.Source = $image
    }
    $logo = Join-Path $assets 'logos\huggingface.png'
    if (Test-Path -LiteralPath $logo) { $ui.FaceLinkLogo.Source = New-Object Windows.Media.Imaging.BitmapImage (New-Object System.Uri $logo) }
    $logo = Join-Path $assets 'logos\llm-stats.png'
    if (Test-Path -LiteralPath $logo) { $window.Resources['StatsLogo'] = (New-Object Windows.Media.Imaging.BitmapImage (New-Object System.Uri $logo)).PSObject.BaseObject }  # WPF refuses the object as PowerShell wraps it
    # The .ico holds one sharp picture per size, so Windows never has to shrink a large one
    $icon = Join-Path $assets 'docker-desktop.ico'
    if (Test-Path -LiteralPath $icon) {
        $window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create((New-Object System.Uri $icon))
    }
    Initialize-Stack
    Update-Machine
    Read-Usage
    Show-Usage

    $ui.Models.Add_SelectionChanged({
        $item = $ui.Models.SelectedItem
        if (-not $item -or $state.Quiet) { return }
        $ui.ChatTitle.Text = $item.Title
        $ui.ChatLogo.Source = $item.Logo
        $ui.ChatGlyph.Text = $item.Glyph
        if ($item.Value -ne $state.Model) { $state.Model = $item.Value; Reset-Chat }
        Update-Controls
        Show-View 'chat'
    })
    $ui.Models.Add_PreviewKeyDown({ if ($state.Busy -and $_.Key -ne 'Tab') { $_.Handled = $true } })
    $ui.Models.Add_KeyDown({ if ($_.Key -eq 'Delete') { $_.Handled = $true; Request-Removal $ui.Models.SelectedItem } })
    $ui.ShowModels.Add_Click({ Show-View 'models' })
    $ui.StopModels.Add_Click({ Stop-Models })
    $ui.ModelsBack.Add_Click({ Show-View 'chat' })
    $ui.AllModels.Add_SelectionChanged({ if ($state.Confirm -and $ui.AllModels.SelectedItem.Value -ne $state.Confirm) { Close-Removal }; Update-Controls })
    $ui.AllModels.Add_KeyDown({
        if ($_.Key -eq 'Delete') { $_.Handled = $true; Request-Removal $ui.AllModels.SelectedItem }
        if ($_.Key -eq 'Return' -and $ui.AllModels.SelectedItem) { $_.Handled = $true; $ui.Models.SelectedItem = $ui.AllModels.SelectedItem; Show-View 'chat' }
    })
    $ui.AllModels.Add_MouseDoubleClick({ if ($ui.AllModels.SelectedItem) { $ui.Models.SelectedItem = $ui.AllModels.SelectedItem; Show-View 'chat' } })
    $ui.ModelChat.Add_Click({ $ui.Models.SelectedItem = $ui.AllModels.SelectedItem; Show-View 'chat' })
    $ui.ModelAbout.Add_Click({ $item = $ui.AllModels.SelectedItem; Show-Details $item $item.Value $true 'models' })
    $ui.ModelRemove.Add_Click({ Request-Removal $ui.AllModels.SelectedItem })
    $ui.ConfirmYes.Add_Click({ Remove-Model })
    $ui.ConfirmNo.Add_Click({ Close-Removal; [void]$ui.AllModels.Focus() })
    $ui.AddModel.Add_Click({ Show-View 'add' })
    $ui.Back.Add_Click({ Show-View 'chat' })
    $ui.ModelInfo.Add_Click({ Show-Details $ui.Models.SelectedItem $state.Model $true 'chat' })
    $ui.ResultInfo.Add_Click({
        $item = $ui.Results.SelectedItem
        $version = $ui.Tags.SelectedItem
        $model = if ($version) { $version.Value } else { $item.Title }
        $installed = @($ui.Models.ItemsSource | ForEach-Object Value) -contains $model
        Show-Details $item $model $installed 'add'
    })
    $ui.OpenRanking.Add_Click({
        if ($ui.RankView.Visibility -eq 'Visible') { return }
        $state.RankFrom = if ($ui.AddView.Visibility -eq 'Visible') { 'add' } elseif ($ui.InfoView.Visibility -eq 'Visible') { 'info' } else { 'chat' }
        Get-Ranking
        Show-Ranking
        Show-View 'rank'
    })
    $ui.RankBack.Add_Click({ Show-View $state.RankFrom })
    $ui.RankTerm.Add_TextChanged({
        $ui.RankClear.Visibility = if ($ui.RankTerm.Text) { 'Visible' } else { 'Collapsed' }
        if ($state.Ranking) { Show-Ranking }  # not read yet: the search applies as soon as it is
    })
    $ui.RankTerm.Add_KeyDown({ if ($_.Key -eq 'Escape') { $_.Handled = $true; $ui.RankTerm.Clear() } })
    $ui.RankClear.Add_Click({ $ui.RankTerm.Clear(); [void]$ui.RankTerm.Focus() })
    $ui.RankFilter.Add_Click({ $state.RankFit = -not $state.RankFit; Show-Ranking })
    $ui.Ranks.Add_SelectionChanged({ $ui.RankSearch.IsEnabled = $ui.Ranks.SelectedItem -and -not $ui.Ranks.SelectedItem.Closed -and $ui.AddModel.IsEnabled })
    $ui.RankSearch.Add_Click({
        $ui.Term.Text = [regex]::Match($ui.Ranks.SelectedItem.Id, '^[a-zA-Z]+').Value  # the family, such as gemma
        Show-View 'add'
        Start-Search
    })
    $ui.OpenSkills.Add_Click({
        $family = [regex]::Match(($state.Info.Model -replace '^.*/', ''), '^(gpt-oss|[a-zA-Z]+)').Value.ToLower()  # such as gemma
        Show-View 'skills'
        if ($family -ne $state.SkillTerm) { $ui.SkillTerm.Text = $family; Search-Skills }
    })
    $ui.SkillBack.Add_Click({ Show-View 'info' })
    $ui.SkillSearch.Add_Click({ Search-Skills })
    $ui.SkillTerm.Add_KeyDown({ if ($_.Key -eq 'Return') { $_.Handled = $true; Search-Skills } })
    $ui.Found.Add_SelectionChanged({ $ui.SkillPage.IsEnabled = $ui.SkillCopy.IsEnabled = $null -ne $ui.Found.SelectedItem })
    $ui.SkillPage.Add_Click({ Start-Process $ui.Found.SelectedItem.Page })
    $ui.SkillCopy.Add_Click({
        $command = $ui.Found.SelectedItem.Command
        try { [Windows.Clipboard]::SetText($command); Set-Status "Copied: $command" }
        catch { Set-Status "The clipboard is busy. Type this command: $command" 'warning' }
    })
    $ui.RankSite.Add_Click({ Start-Process 'https://llm-stats.com/leaderboards/llm-leaderboard' })
    $ui.StatsLink.Add_Click({
        $ranked = $state.Info.Ranked
        Start-Process $(if ($ranked) { "https://llm-stats.com/models/$([uri]::EscapeDataString($ranked.Id))" } else { 'https://llm-stats.com/leaderboards/llm-leaderboard' })
    })
    $ui.InfoBack.Add_Click({ Show-View $state.Info.From })
    $ui.FaceLink.Add_Click({ Start-Process $state.Info.Links.Face })
    $ui.HubLink.Add_Click({ Start-Process $state.Info.Links.Hub })
    $ui.NewChat.Add_Click({ Reset-Chat; [void]$ui.Prompt.Focus() })
    $ui.Send.Add_Click({ Send-Prompt })
    $ui.Prompt.Add_PreviewKeyDown({
        if ($_.Key -eq 'Return' -and [Windows.Input.Keyboard]::Modifiers -eq 'None') {
            $_.Handled = $true
            if (-not $state.Busy) { Send-Prompt }
        }
    })
    $ui.Search.Add_Click({ Start-Search })
    $ui.Term.Add_KeyDown({ if ($_.Key -eq 'Return') { $_.Handled = $true; Start-Search } })
    $ui.Results.Add_SelectionChanged({
        $item = $ui.Results.SelectedItem
        if (-not $item) { return }
        $state.Repo = $item.Value
        $ui.Tags.ItemsSource = $null
        Update-Controls
        Set-Note 'Tags'
        Set-Wait 'Tags' $true
        Set-Status "Loading the versions of $($item.Title)$dots"
        Start-Work 'tags' $loadTags @($item.Value, $state.Memory)
    })
    $ui.Tags.Add_SelectionChanged({ Update-Controls })
    $ui.Download.Add_Click({ if ($ui.Tags.SelectedItem) { Start-Download $ui.Tags.SelectedItem.Value } })
    $ui.Scroll.Add_PreviewMouseWheel({ $ui.Scroll.ScrollToVerticalOffset($ui.Scroll.VerticalOffset - $_.Delta); $_.Handled = $true })

    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(50)
    $timer.Add_Tick({
        $message = $null
        for ($i = 0; $i -lt 200 -and $queue.TryDequeue([ref]$message); $i++) { Receive-Message $message }
        Update-Stack
        if ($signal.WaitOne(0)) {
            if ($window.WindowState -eq 'Minimized') { $window.WindowState = 'Normal' }
            [void]$window.Activate()
        }
        foreach ($job in @($jobs)) { if ($job.Handle.IsCompleted) { $job.Shell.Dispose(); $jobs.Remove($job) } }
    })
    if (Test-Path -LiteralPath $icon) {
        $window.Add_SourceInitialized({ Set-SharpIcon $window $icon })
        $window.Add_DpiChanged({ Set-SharpIcon $window $icon })
    }
    $gauge = New-Object Windows.Threading.DispatcherTimer
    $gauge.Interval = [TimeSpan]::FromSeconds(5)
    $gauge.Add_Tick({ Update-Machine })
    $gauge.Start()
    $window.Add_ContentRendered({
        $timer.Start()
        Start-Work 'disk' $measureDisk @()
        Start-Work 'machine' $readMachine @()
        Connect-Docker
    })
    $window.Add_Closing({
        if ($state.Pulling) {
            $answer = [Windows.MessageBox]::Show("$($state.Pulling) is still downloading. Close anyway?", 'Docker Model Runner', 'YesNo', 'Question')
            if ($answer -ne 'Yes') { $_.Cancel = $true; return }
        }
        $sync.Cancelled = $true
        if ($sync.Source) { $sync.Source.Cancel() }
    })
    [void]$window.ShowDialog()
    $timer.Stop()
    [Environment]::Exit(0)
}
catch {
    [void][Windows.MessageBox]::Show("Docker Model Runner could not open.`n`n$($_.Exception.Message)", 'Docker Model Runner', 'OK', 'Error')
    exit 1
}
