# NEUTRO Switcher Browser - Automatización de apertura de exploradores web en Windows
# Versión completa con todas las funcionalidades solicitadas
param(
    [string]$DispatchUrl
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Drawing

# Ocultar la ventana de consola sin afectar la GUI
Add-Type -Name Window -Namespace Console -MemberDefinition '
[DllImport("kernel32.dll")]
public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")]
public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
'
$consolePtr = [Console.Window]::GetConsoleWindow()
[Console.Window]::ShowWindow($consolePtr, 0) # 0 = SW_HIDE

# Configuración global
$Script:AppKey = 'NEUTROSwitcherBrowser'
$Script:ProgId = 'NEUTROSwitcherBrowserURL'
$Script:StatePath = "HKCU:\Software\$Script:AppKey"
$Script:ProgIdPath = "HKCU:\Software\Classes\$Script:ProgId"
$Script:CapabilitiesPath = "HKCU:\Software\$Script:AppKey\Capabilities"
$Script:PendingUrl = $null

# Definición de navegadores soportados
$Script:BrowserDefinitions = @(
    @{
        Name = 'Google Chrome'
        ShortName = 'Chrome'
        ProgIds = @('ChromeHTML', 'ChromeHTM', 'MSEdgeHTM') # MSEdgeHTM es para compatibilidad
        ExeNames = @('chrome.exe')
        DefaultPaths = @(
            "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
            "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe",
            "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe"
        )
        UserDataPath = "$env:LOCALAPPDATA\Google\Chrome\User Data"
        RegistryKeys = @(
            'HKCU:\Software\Clients\StartMenuInternet\Google Chrome',
            'HKLM:\Software\Clients\StartMenuInternet\Google Chrome',
            'HKLM:\Software\WOW6432Node\Clients\StartMenuInternet\Google Chrome'
        )
    },
    @{
        Name = 'Opera'
        ShortName = 'Opera'
        ProgIds = @('OperaStable', 'OperaHTML')
        ExeNames = @('opera.exe')
        DefaultPaths = @(
            "$env:LOCALAPPDATA\Programs\Opera\launcher.exe",
            "${env:ProgramFiles}\Opera\launcher.exe",
            "D:\OPERA\opera.exe"
        )
        UserDataPath = "$env:APPDATA\Opera Software\Opera Stable"
        RegistryKeys = @(
            'HKCU:\Software\Clients\StartMenuInternet\OperaStable',
            'HKLM:\Software\Clients\StartMenuInternet\OperaStable',
            'HKLM:\Software\WOW6432Node\Clients\StartMenuInternet\OperaStable'
        )
    },
    @{
        Name = 'Opera Air'
        ShortName = 'OperaAir'
        ProgIds = @('OperaAir', 'OperaAirHTML', 'OperaAirURL')
        ExeNames = @('opera_air.exe', 'opera-air.exe', 'opera.exe', 'launcher.exe')
        DefaultPaths = @(
            "$env:LOCALAPPDATA\Programs\Opera Air\launcher.exe",
            "$env:LOCALAPPDATA\Programs\Opera Air\opera.exe",
            "${env:ProgramFiles}\Opera Air\launcher.exe",
            "${env:ProgramFiles}\Opera Air\opera.exe",
            "${env:ProgramFiles(x86)}\Opera Air\launcher.exe",
            "${env:ProgramFiles(x86)}\Opera Air\opera.exe"
        )
        UserDataPath = "$env:APPDATA\Opera Software\Opera Air"
        RegistryKeys = @(
            'HKCU:\Software\Clients\StartMenuInternet\OperaAir',
            'HKLM:\Software\Clients\StartMenuInternet\OperaAir',
            'HKLM:\Software\WOW6432Node\Clients\StartMenuInternet\OperaAir',
            'HKCU:\Software\Opera Software\Opera Air',
            'HKLM:\Software\Opera Software\Opera Air'
        )
    },
    @{
        Name = 'Microsoft Edge'
        ShortName = 'Edge'
        ProgIds = @('MSEdgeHTM', 'MSEdgeHTML')
        ExeNames = @('msedge.exe')
        DefaultPaths = @(
            "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
            "${env:ProgramFiles}\Microsoft\Edge\Application\msedge.exe"
        )
        UserDataPath = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
        RegistryKeys = @(
            'HKCU:\Software\Clients\StartMenuInternet\Microsoft Edge',
            'HKLM:\Software\Clients\StartMenuInternet\Microsoft Edge',
            'HKLM:\Software\WOW6432Node\Clients\StartMenuInternet\Microsoft Edge'
        )
    },
    @{
        Name = 'Mozilla Firefox'
        ShortName = 'Firefox'
        ProgIds = @('FirefoxURL', 'FirefoxHTML')
        ExeNames = @('firefox.exe')
        DefaultPaths = @(
            "${env:ProgramFiles}\Mozilla Firefox\firefox.exe",
            "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe"
        )
        UserDataPath = "$env:APPDATA\Mozilla\Firefox\Profiles"
        RegistryKeys = @(
            'HKCU:\Software\Clients\StartMenuInternet\FIREFOX.EXE',
            'HKLM:\Software\Clients\StartMenuInternet\FIREFOX.EXE',
            'HKLM:\Software\WOW6432Node\Clients\StartMenuInternet\FIREFOX.EXE'
        )
    }
)

# Función para detectar navegadores instalados
function Find-InstalledBrowsers {
    $installed = @()
    
    foreach ($def in $Script:BrowserDefinitions) {
        $exePath = $null
        
        # 1. Buscar en el registro
        foreach ($regKey in $def.RegistryKeys) {
            if (Test-Path -LiteralPath $regKey) {
                $cmdPath = Join-Path $regKey 'shell\open\command'
                if (Test-Path -LiteralPath $cmdPath) {
                    $cmd = (Get-ItemProperty -LiteralPath $cmdPath).'(default)'
                    if ($cmd) {
                        $match = [regex]::Match($cmd, '^"?(?<Exe>[^"?]+)"?')
                        if ($match.Success -and (Test-Path -LiteralPath $match.Groups['Exe'].Value)) {
                            $exePath = $match.Groups['Exe'].Value
                            break
                        }
                    }
                }
            }
        }
        
        # 2. Si no en registro, buscar en rutas predeterminadas
        if (-not $exePath) {
            foreach ($path in $def.DefaultPaths) {
                if (Test-Path -LiteralPath $path) {
                    $exePath = $path
                    break
                }
            }
        }
        
        if ($exePath) {
            $installed += @{
                Definition = $def
                ExePath = $exePath
                IsDefault = $false
            }
        }
    }
    
    return $installed
}

# Función para detectar el navegador predeterminado
function Get-DefaultBrowser {
    $schemes = @('http', 'https')
    $defaultProgId = $null
    
    foreach ($scheme in $schemes) {
        $path = "HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\$scheme\UserChoice"
        if (Test-Path -LiteralPath $path) {
            $progId = (Get-ItemProperty -LiteralPath $path).ProgId
            if ($progId) {
                $defaultProgId = $progId
                break
            }
        }
    }
    
    return $defaultProgId
}

# Función para marcar qué navegador es el predeterminado
function Mark-DefaultBrowser {
    param([Parameter(Mandatory)][array]$Browsers)
    
    $defaultProgId = Get-DefaultBrowser
    
    foreach ($browser in $Browsers) {
        $browser.IsDefault = $false
        if ($browser.Definition.ProgIds -contains $defaultProgId) {
            $browser.IsDefault = $true
        }
    }
    
    return $Browsers
}

# Función para obtener perfiles de Chrome/Edge (basados en Local State)
function Get-ChromiumProfiles {
    param([Parameter(Mandatory)][string]$UserDataPath)
    
    $localStatePath = Join-Path $UserDataPath 'Local State'
    if (-not (Test-Path -LiteralPath $localStatePath)) {
        return @()
    }
    
    try {
        $localState = Get-Content -Raw -LiteralPath $localStatePath | ConvertFrom-Json
    }
    catch {
        return @()
    }
    
    $infoCache = $localState.profile.info_cache
    if (-not $infoCache) {
        return @()
    }
    
    $profiles = foreach ($property in $infoCache.PSObject.Properties) {
        $profile = $property.Value
        $label = if ($profile.name) { [string]$profile.name }
        elseif ($profile.gaia_name) { [string]$profile.gaia_name }
        elseif ($profile.user_name) { [string]$profile.user_name }
        else { [string]$property.Name }
        
        [pscustomobject]@{
            Directory = [string]$property.Name
            Label = $label
            FullLabel = "$label  ($($property.Name))"
        }
    }
    
    return @($profiles | Sort-Object Label)
}

# Función para obtener perfiles de Firefox
function Get-FirefoxProfiles {
    param([Parameter(Mandatory)][string]$ProfilesPath)
    
    $iniPath = Join-Path (Split-Path -Parent $ProfilesPath) 'profiles.ini'
    if (-not (Test-Path -LiteralPath $iniPath)) {
        return @()
    }
    
    $profiles = @()
    $currentProfile = $null
    
    foreach ($line in Get-Content -LiteralPath $iniPath) {
        if ($line -match '^\[Profile(\d+)\]$') {
            if ($currentProfile) {
                $profiles += $currentProfile
            }
            $currentProfile = @{ Directory = $null; Label = 'Perfil Firefox' }
        }
        elseif ($currentProfile -and $line -match '^Name=(.+)$') {
            $currentProfile.Label = $matches[1]
        }
        elseif ($currentProfile -and $line -match '^Path=(.+)$') {
            $currentProfile.Directory = $matches[1]
        }
        elseif ($currentProfile -and $line -match '^IsRelative=1$') {
            # Path es relativo
        }
    }
    
    if ($currentProfile) {
        $profiles += $currentProfile
    }
    
    return $profiles
}

# Función para obtener perfiles de un navegador
function Get-BrowserProfiles {
    param([Parameter(Mandatory)]$Browser)
    
    $def = $Browser.Definition
    $userDataPath = $def.UserDataPath
    $profiles = @()
    
    switch ($def.ShortName) {
        'Chrome' { 
            $profiles = Get-ChromiumProfiles -UserDataPath $userDataPath 
        }
        'Edge' { 
            $profiles = Get-ChromiumProfiles -UserDataPath $userDataPath 
        }
        'Opera' { 
            # Opera Stable usa estructura similar a Chromium
            $operaLocalState = Join-Path $userDataPath 'Local State'
            if (Test-Path -LiteralPath $operaLocalState) {
                $profiles = Get-ChromiumProfiles -UserDataPath $userDataPath
            }
        }
        'OperaAir' {
            # Opera Air - intentamos detectar perfiles también
            $operaLocalState = Join-Path $userDataPath 'Local State'
            if (Test-Path -LiteralPath $operaLocalState) {
                $profiles = Get-ChromiumProfiles -UserDataPath $userDataPath
            }
        }
        'Firefox' { 
            $profiles = Get-FirefoxProfiles -ProfilesPath $userDataPath 
        }
    }
    
    # Si no se encontraron perfiles, agregar el perfil por defecto
    if (-not $profiles -or $profiles.Count -eq 0) {
        $profiles = @([PSCustomObject]@{ Directory = $null; Label = 'Perfil por defecto'; FullLabel = 'Perfil por defecto' })
    }
    
    # Asegurarse de que todos los perfiles sean PSCustomObject y tengan la propiedad FullLabel
    $fixedProfiles = @()
    foreach ($prof in $profiles) {
        if (-not ($prof -is [PSCustomObject])) {
            $prof = [PSCustomObject]$prof
        }
        if (-not $prof.FullLabel) {
            $prof | Add-Member -MemberType NoteProperty -Name 'FullLabel' -Value $prof.Label -Force
        }
        $fixedProfiles += $prof
    }
    
    return $fixedProfiles
}

# Función para abrir un navegador con perfil y URL opcional
function Open-BrowserWithProfile {
    param(
        [Parameter(Mandatory)]$Browser,
        $Profile,
        [string]$Url
    )
    
    $exePath = $Browser.ExePath
    $argList = @()
    
    $def = $Browser.Definition
    
    switch ($def.ShortName) {
        'Chrome' {
            if ($Profile -and $Profile.Directory) {
                $argList += "--profile-directory=`"$($Profile.Directory)`""
            }
        }
        'Edge' {
            if ($Profile -and $Profile.Directory) {
                $argList += "--profile-directory=`"$($Profile.Directory)`""
            }
        }
        'Opera' {
            if ($Profile -and $Profile.Directory) {
                $argList += "--profile-directory=`"$($Profile.Directory)`""
            }
        }
        'OperaAir' {
            if ($Profile -and $Profile.Directory) {
                $argList += "--profile-directory=`"$($Profile.Directory)`""
            }
        }
        'Firefox' {
            if ($Profile -and $Profile.Directory) {
                $argList += "-P `"$($Profile.Label)`""
            }
        }
    }
    
    if ($Url) {
        $argList += "`"$Url`""
    }
    
    $arguments = $argList -join ' '
    
    try {
        if ($arguments -and $arguments.Trim()) {
            Start-Process -FilePath $exePath -ArgumentList $arguments
        }
        else {
            Start-Process -FilePath $exePath
        }
    }
    catch {
        [System.Windows.MessageBox]::Show("Error al abrir el navegador: $($_.Exception.Message)", "Error", [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Error)
    }
}

# Función para mostrar la interfaz principal
function Show-MainWindow {
    param(
        [Parameter(Mandatory)][array]$Browsers,
        [string]$PendingUrl
    )
    
    $window = New-Object System.Windows.Window
    $window.Title = 'NEUTRO Switcher Browser - Selector de Navegadores'
    $window.Width = 900
    $window.Height = 600
    $window.MinWidth = 700
    $window.MinHeight = 450
    $window.WindowStartupLocation = [System.Windows.WindowStartupLocation]::CenterScreen
    $window.Background = [System.Windows.Media.Brushes]::White
    
    # Grid principal
    $mainGrid = New-Object System.Windows.Controls.Grid
    $mainGrid.Margin = '15'
    $window.Content = $mainGrid
    
    # Row definitions
    $row0 = New-Object System.Windows.Controls.RowDefinition
    $row0.Height = New-Object System.Windows.GridLength(0, [System.Windows.GridUnitType]::Auto)
    $row1 = New-Object System.Windows.Controls.RowDefinition
    $row1.Height = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
    $row2 = New-Object System.Windows.Controls.RowDefinition
    $row2.Height = New-Object System.Windows.GridLength(0, [System.Windows.GridUnitType]::Auto)
    $mainGrid.RowDefinitions.Add($row0)
    $mainGrid.RowDefinitions.Add($row1)
    $mainGrid.RowDefinitions.Add($row2)
    
    # Título y estado
    $titlePanel = New-Object System.Windows.Controls.StackPanel
    [System.Windows.Controls.Grid]::SetRow($titlePanel, 0)
    $mainGrid.Children.Add($titlePanel)
    
    $titleText = New-Object System.Windows.Controls.TextBlock
    $titleText.Text = 'Navegadores Detectados'
    $titleText.FontSize = 22
    $titleText.FontWeight = [System.Windows.FontWeights]::Bold
    $titleText.Margin = '0,0,0,5'
    $titlePanel.Children.Add($titleText)
    
    if ($PendingUrl) {
        $urlPanel = New-Object System.Windows.Controls.StackPanel
        $urlPanel.Orientation = [System.Windows.Controls.Orientation]::Vertical
        $urlPanel.Margin = '0,0,0,10'
        
        # Etiqueta "URL pendiente"
        $urlLabel = New-Object System.Windows.Controls.TextBlock
        $urlLabel.Text = 'URL pendiente:'
        $urlLabel.FontSize = 12
        $urlLabel.FontWeight = [System.Windows.FontWeights]::Bold
        $urlLabel.Margin = '0,0,0,5'
        $urlLabel.Foreground = [System.Windows.Media.Brushes]::DarkOrange
        $urlPanel.Children.Add($urlLabel)
        
        # Recuadro con la URL
        $urlBorder = New-Object System.Windows.Controls.Border
        $urlBorder.BorderBrush = [System.Windows.Media.Brushes]::DarkOrange
        $urlBorder.BorderThickness = '1'
        $urlBorder.Background = [System.Windows.Media.Brushes]::LightYellow
        $urlBorder.Padding = '8'
        $urlBorder.Margin = '0,0,0,5'
        $urlBorder.CornerRadius = '3'
        
        $urlText = New-Object System.Windows.Controls.TextBlock
        $urlText.Text = $PendingUrl
        $urlText.FontSize = 12
        $urlText.Foreground = [System.Windows.Media.Brushes]::Black
        $urlText.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $urlText.IsEnabled = $false  # Permite saltos de línea
        $urlBorder.Child = $urlText
        $urlPanel.Children.Add($urlBorder)
        
        $copyButton = New-Object System.Windows.Controls.Button
        $copyButton.Content = 'Copiar URL'
        $copyButton.Padding = '8,3'
        $copyButton.Width = 100
        $copyButton.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Left
        $copyButton.Tag = $PendingUrl
        $copyButton.Add_Click({
            param($sender, $e)
            [System.Windows.Clipboard]::SetText($sender.Tag)
        })
        $urlPanel.Children.Add($copyButton)
        
        $titlePanel.Children.Add($urlPanel)
    }
    
    # Grid para navegadores (columnas paralelas)
    $browserGrid = New-Object System.Windows.Controls.Grid
    $browserGrid.Margin = '0,10,0,10'
    [System.Windows.Controls.Grid]::SetRow($browserGrid, 1)
    $mainGrid.Children.Add($browserGrid)
    
    # Crear columnas para cada navegador
    foreach ($browser in $Browsers) {
        $colDef = New-Object System.Windows.Controls.ColumnDefinition
        $colDef.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $browserGrid.ColumnDefinitions.Add($colDef)
    }
    
    $colIndex = 0
    foreach ($browser in $Browsers) {
        $panel = New-Object System.Windows.Controls.StackPanel
        $panel.Margin = '5'
        [System.Windows.Controls.Grid]::SetColumn($panel, $colIndex)
        $browserGrid.Children.Add($panel)
        
        # Encabezado del navegador
        $header = New-Object System.Windows.Controls.Border
        $header.Background = [System.Windows.Media.Brushes]::White
        if ($browser.IsDefault) {
            $header.BorderBrush = [System.Windows.Media.Brushes]::Green
            $header.BorderThickness = [System.Windows.Thickness]::new(2)
        } else {
            $header.BorderBrush = [System.Windows.Media.Brushes]::Gray
            $header.BorderThickness = [System.Windows.Thickness]::new(1)
        }
        $header.Padding = '10'
        $header.CornerRadius = [System.Windows.CornerRadius]::new(5)
        $panel.Children.Add($header)
        
        $headerStack = New-Object System.Windows.Controls.StackPanel
        $headerStack.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $headerStack.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Center
        
        # Extraer y agregar ícono del navegador
        try {
            $iconExtract = [System.Drawing.Icon]::ExtractAssociatedIcon($browser.ExePath)
            if ($iconExtract) {
                $bitmap = $iconExtract.ToBitmap()
                $bitmapStream = New-Object System.IO.MemoryStream
                $bitmap.Save($bitmapStream, [System.Drawing.Imaging.ImageFormat]::Png)
                $bitmapStream.Position = 0
                
                $iconImage = New-Object System.Windows.Controls.Image
                $iconImage.Width = 32
                $iconImage.Height = 32
                $iconImage.Margin = '0,0,10,0'
                
                $imageSource = New-Object System.Windows.Media.Imaging.BitmapImage
                $imageSource.BeginInit()
                $imageSource.StreamSource = $bitmapStream
                $imageSource.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
                $imageSource.EndInit()
                $iconImage.Source = $imageSource
                
                $headerStack.Children.Add($iconImage)
            }
        } catch {
            # Si no se puede extraer el ícono, continuamos sin él
        }
        
        $headerText = New-Object System.Windows.Controls.TextBlock
        $headerText.Text = $browser.Definition.Name
        if ($browser.IsDefault) {
            $headerText.Text += ' (PREDERTERMINADO)'
            $headerText.FontWeight = [System.Windows.FontWeights]::Bold
        }
        $headerText.FontSize = 14
        $headerText.VerticalAlignment = [System.Windows.VerticalAlignment]::Center
        
        $headerStack.Children.Add($headerText)
        $header.Child = $headerStack
        
        # Lista de perfiles
        $profiles = Get-BrowserProfiles -Browser $browser
        $listBox = New-Object System.Windows.Controls.ListBox
        $listBox.Height = 400
        $listBox.Margin = '0,10,0,0'
        $listBox.DisplayMemberPath = 'FullLabel'
        
        foreach ($prof in $profiles) {
            $listBox.Items.Add($prof)
        }
        
        # Almacenar referencias en el Tag del ListBox para acceso fiable
        $listBox.Tag = @{
            Browser = $browser
            PendingUrl = $PendingUrl
            Window = $window
        }
        
        # Evento de selección instantánea
        $listBox.Add_SelectionChanged({
            param($sender, $e)
            if ($sender.SelectedItem) {
                $tag = $sender.Tag
                Open-BrowserWithProfile -Browser $tag.Browser -Profile $sender.SelectedItem -Url $tag.PendingUrl
                $tag.Window.Close()
            }
        })
        
        $panel.Children.Add($listBox)
        
        $colIndex++
    }
    
    # Botón para establecer como navegador predeterminado
    $btnPanel = New-Object System.Windows.Controls.StackPanel
    $btnPanel.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $btnPanel.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
    [System.Windows.Controls.Grid]::SetRow($btnPanel, 2)
    $mainGrid.Children.Add($btnPanel)
    
    $btnSetAsDefault = New-Object System.Windows.Controls.Button
    $btnSetAsDefault.Content = 'Establecer NEUTRO Switcher Browser como Predeterminado'
    $btnSetAsDefault.Padding = '15,8'
    $btnSetAsDefault.Margin = '5'
    $btnSetAsDefault.Add_Click({
        Set-AsDefaultBrowser
    })
    $btnPanel.Children.Add($btnSetAsDefault)
    
    $window.ShowDialog() | Out-Null
}

# Función para registrar el programa en Windows
function Register-SwitchBrowser {
    param([string]$ScriptPath = $null)
    
    # Obtener la ruta del ejecutable/script correctamente
    if (-not $ScriptPath) {
        if ($PSCommandPath) {
            $ScriptPath = $PSCommandPath
        }
        else {
            # Para el .exe compilado
            try {
                $ScriptPath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
            }
            catch {
                $ScriptPath = [Environment]::GetCommandLineArgs()[0]
            }
        }
    }
    
    # Usar el .exe si está disponible, si no, el script
    $scriptDir = Split-Path -Parent $ScriptPath
    $exePath = Join-Path $scriptDir 'NEUTROSwitcherBrowser.exe'
    $commandPath = if (Test-Path -LiteralPath $exePath) { $exePath } else { $ScriptPath }
    
    # Crear estructura del ProgID
    New-Item -Path $Script:ProgIdPath -Force | Out-Null
    Set-Item -Path $Script:ProgIdPath -Value 'NEUTRO Switcher Browser URL Handler'
    New-ItemProperty -Path $Script:ProgIdPath -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
    
    # Comando de apertura
    $cmdPath = "$Script:ProgIdPath\shell\open\command"
    New-Item -Path $cmdPath -Force | Out-Null
    if (Test-Path -LiteralPath $exePath) {
        $cmd = '"' + $exePath.Replace('"', '\"') + '" "%1"'
    }
    else {
        $cmd = 'powershell.exe -NoProfile -WindowStyle Normal -ExecutionPolicy Bypass -File "' + $ScriptPath.Replace('"', '\"') + '" "%1"'
    }
    Set-Item -Path $cmdPath -Value $cmd
    
    # Capacidades para Windows
    New-Item -Path $Script:CapabilitiesPath -Force | Out-Null
    New-ItemProperty -Path $Script:CapabilitiesPath -Name 'ApplicationName' -Value 'NEUTRO Switcher Browser' -PropertyType String -Force | Out-Null
    New-ItemProperty -Path $Script:CapabilitiesPath -Name 'ApplicationDescription' -Value 'Selector de navegadores web para Windows' -PropertyType String -Force | Out-Null
    
    $urlAssocPath = "$Script:CapabilitiesPath\URLAssociations"
    New-Item -Path $urlAssocPath -Force | Out-Null
    New-ItemProperty -Path $urlAssocPath -Name 'http' -Value $Script:ProgId -PropertyType String -Force | Out-Null
    New-ItemProperty -Path $urlAssocPath -Name 'https' -Value $Script:ProgId -PropertyType String -Force | Out-Null
    
    $fileAssocPath = "$Script:CapabilitiesPath\FileAssociations"
    New-Item -Path $fileAssocPath -Force | Out-Null
    New-ItemProperty -Path $fileAssocPath -Name '.html' -Value $Script:ProgId -PropertyType String -Force | Out-Null
    New-ItemProperty -Path $fileAssocPath -Name '.htm' -Value $Script:ProgId -PropertyType String -Force | Out-Null
    
    # Registrar aplicación
    New-Item -Path 'HKCU:\Software\RegisteredApplications' -Force | Out-Null
    New-ItemProperty -Path 'HKCU:\Software\RegisteredApplications' -Name 'NEUTRO Switcher Browser' -Value "Software\$Script:AppKey\Capabilities" -PropertyType String -Force | Out-Null
}

# Función principal
function Main {
    param(
        [string]$DispatchUrl
    )
    
    # Registrar siempre para asegurar compatibilidad
    Register-SwitchBrowser
    
    # Almacenar URL pendiente si existe
    $Script:PendingUrl = if ($DispatchUrl) { $DispatchUrl.Trim().Trim('"', "'") } else { $null }
    
    # Detectar navegadores
    $browsers = Find-InstalledBrowsers
    if ($browsers.Count -eq 0) {
        [System.Windows.MessageBox]::Show(
            'No se detectaron navegadores instalados en el sistema.',
            'NEUTRO Switcher Browser',
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Warning
        )
        exit 0
    }
    
    $browsers = Mark-DefaultBrowser -Browsers $browsers
    
    # Mostrar la ventana principal
    Show-MainWindow -Browsers $browsers -PendingUrl $Script:PendingUrl
}

# Función para establecer NEUTRO Switcher Browser como navegador predeterminado
function Set-AsDefaultBrowser {
    # Primero aseguramos que esté registrado correctamente
    Register-SwitchBrowser
    
    # Usar la aplicación de configuración de Windows para que el usuario lo seleccione
    Start-Process "ms-settings:defaultapps"
}

# Ejecutar la función principal
Main -DispatchUrl $DispatchUrl
