<#
.SYNOPSIS
    [EN] A PowerShell GUI application for managing Docker containers, images, and Conda environments.
    [CN] 一个用于管理 Docker 容器、镜像和 Conda 环境的 PowerShell GUI 应用程序。

.DESCRIPTION
    [EN] This tool provides a user-friendly graphical interface to perform common Docker and Conda operations,
    aiming to simplify the workflow of backing up, restoring, and synchronizing development environments.
    It saves configuration and associations between images and containers automatically.

    [CN] 本工具提供了一个用户友好的图形化界面，用于执行常见的 Docker 和 Conda 操作，
    旨在简化开发环境的备份、恢复和同步工作流程。它会自动保存配置以及镜像与容器之间的关联。

.FEATURES
    - [EN] Setup: Set a root directory for all backup files (images and environment files).
    - [CN] 设置: 设置一个用于存放所有备份文件（镜像和环境文件）的根目录。
    
    - [EN] Image Management: List local images, refresh the list, import images from .tar files, and back up selected images to .tar files.
    - [CN] 镜像管理: 列出本地镜像、刷新列表、从 .tar 文件导入镜像，以及将所选镜像备份为 .tar 文件。
    
    - [EN] Container Management: Run, start, stop, and remove containers based on selected images. The last used container name is automatically associated with the image.
    - [CN] 容器管理: 基于所选镜像来运行、启动、停止和移除容器。上次使用的容器名称会自动与镜像关联。
    
    - [EN] Conda Environment Sync: List Conda environments inside a running container. Export a selected environment to a .yml file. Update an environment from a local .yml file, with a crucial check to ensure the environment names match before proceeding.
    - [CN] Conda 环境同步: 列出运行中容器内的 Conda 环境。将选定的环境导出为 .yml 文件。从本地 .yml 文件更新环境，并在执行前进行关键检查，确保环境名称匹配。
    
    - [EN] Persistent Configuration: Automatically saves the root path and associations to an 'app_config.json' file.
    - [CN]持久化配置: 自动将根目录和各项关联保存到 'app_config.json' 文件中。
    
    - [EN] Logging: A real-time log box displays the status and output of all operations.
    - [CN] 日志记录: 一个实时日志框，用于显示所有操作的状态和输出。

.REQUIREMENTS
    - [EN] PowerShell 5.1 or higher.
    - [CN] PowerShell 5.1 或更高版本。
    
    - [EN] Docker Desktop installed and running.
    - [CN] Docker Desktop 已安装并正在运行。
    
    - [EN] Windows OS with .NET Framework (for Windows Forms GUI).
    - [CN] 带有 .NET Framework 的 Windows 操作系统 (用于 Windows Forms GUI)。

.USAGE
    1. [EN] Save this script as 'DockerManager.ps1'.
       [CN] 将此脚本另存为 'DockerManager.ps1'。
       
    2. [EN] Open a PowerShell terminal and navigate to the script's directory.
       [CN] 打开 PowerShell 终端并进入脚本所在的目录。
       
    3. [EN] It's recommended to run 'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass' to allow the script to run in the current session.
       [CN] 建议先运行 'Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass' 命令以允许脚本在当前会话中执行。
       
    4. [EN] Execute the script by running: ./DockerManager.ps1
       [CN] 运行以下命令来执行脚本: ./DockerManager.ps1
       
    5. [EN] Follow the numbered sections in the UI: 1. Setup -> 2. Image Source -> 3. Container Control -> 4. Environment Sync.
       [CN] 按照界面中的数字顺序进行操作: 1. 设置 -> 2. 镜像源 -> 3. 容器控制 -> 4. 环境同步。
#>

#Requires -Modules PowerShellGet
#Requires -Version 5.1

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- 全局变量 ---
$global:RootPath = $null
$configPath = "$PSScriptRoot\app_config.json"
$global:imageData = @{}

# --- Get-RelativePath 兼容函数定义 ---
if (-not (Get-Command Get-RelativePath -ErrorAction SilentlyContinue)) {
    function Get-RelativePath {
        param(
            [string]$Path,
            [string]$RelativeTo
        )
        $Path = Resolve-Path -LiteralPath $Path
        $RelativeTo = Resolve-Path -LiteralPath $RelativeTo
        $relativeToUri = New-Object -TypeName System.Uri -ArgumentList $RelativeTo
        $pathUri = New-Object -TypeName System.Uri -ArgumentList $Path
        $relativeUri = $relativeToUri.MakeRelativeUri($pathUri).ToString()
        return [Uri]::UnescapeDataString($relativeUri.Replace('/', [IO.Path]::DirectorySeparatorChar))
    }
}

#region Configuration Functions
function Convert-ObjectToHashtable {
    param($object)
    if ($object -is [System.Collections.IEnumerable] -and $object -isnot [string]) {
        $collection = @()
        foreach ($item in $object) { $collection += Convert-ObjectToHashtable -object $item }
        return $collection
    } elseif ($object -is [psobject] -and $object.pstypenames[0] -ne 'System.String') {
        $hashtable = @{}
        foreach ($property in $object.psobject.properties) {
            $hashtable[$property.name] = Convert-ObjectToHashtable -object $property.value
        }
        return $hashtable
    } else { return $object }
}

function Load-Config {
    if (Test-Path $configPath) {
        try {
            $jsonContent = Get-Content $configPath -Raw -ErrorAction Stop
            if (-not [string]::IsNullOrWhiteSpace($jsonContent)) {
                $configObject = $jsonContent | ConvertFrom-Json
                $global:RootPath = $configObject.RootPath
                $global:imageData = Convert-ObjectToHashtable -object $configObject.ImageData
            } else { $global:imageData = @{} }
        } catch {
            Log "❌ 配置文件 'app_config.json' 解析失败或为空，已重置。"
            $global:RootPath = $null; $global:imageData = @{}; @{} | ConvertTo-Json -Depth 5 | Out-File -FilePath $configPath -Encoding UTF8 -Force
        }
    } else { $global:imageData = @{} }
}

function Save-Config {
    $configObject = @{ RootPath = $global:RootPath; ImageData = $global:imageData }
    $configObject | ConvertTo-Json -Depth 5 | Out-File -FilePath $configPath -Encoding UTF8
}
#endregion

# --- GUI 界面构建 ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "Docker 自动化管理平台 V6.5"
$form.Size = New-Object System.Drawing.Size(800, 720)
$form.StartPosition = 'CenterScreen'
$logBox = New-Object System.Windows.Forms.TextBox; $logBox.Multiline = $true; $logBox.ScrollBars = "Vertical"; $logBox.ReadOnly = $true; $logBox.Size = New-Object System.Drawing.Size(760, 220); $logBox.Location = New-Object System.Drawing.Point(10, 450); $form.Controls.Add($logBox)
function Log($msg) { if ($msg) { $logBox.AppendText("$(Get-Date -Format 'HH:mm:ss') $msg`r`n") } }
$toolTip = New-Object System.Windows.Forms.ToolTip

#region Control Definitions
$groupSetup = New-Object System.Windows.Forms.GroupBox; $groupSetup.Text = "1. Setup"; $groupSetup.Size = New-Object System.Drawing.Size(760, 70); $groupSetup.Location = New-Object System.Drawing.Point(10, 10); $form.Controls.Add($groupSetup)
$btnSelectRoot = New-Object System.Windows.Forms.Button; $btnSelectRoot.Text = "选择根目录..."; $btnSelectRoot.Location = New-Object System.Drawing.Point(15, 25); $btnSelectRoot.Size = New-Object System.Drawing.Size(120, 30); $groupSetup.Controls.Add($btnSelectRoot)
$toolTip.SetToolTip($btnSelectRoot, "选择一个用于存放所有备份和环境文件的根目录。这是启用备份功能的前提。")
$lblRootPath = New-Object System.Windows.Forms.Label; $lblRootPath.Text = "项目根目录：未设置"; $lblRootPath.Location = New-Object System.Drawing.Point(150, 32); $lblRootPath.Size = New-Object System.Drawing.Size(590, 20); $lblRootPath.Font = New-Object System.Drawing.Font("Segoe UI", 9); $lblRootPath.ForeColor = "DarkRed"; $groupSetup.Controls.Add($lblRootPath)
$groupImage = New-Object System.Windows.Forms.GroupBox; $groupImage.Text = "2. Image Source"; $groupImage.Size = New-Object System.Drawing.Size(760, 70); $groupImage.Location = New-Object System.Drawing.Point(10, 90); $form.Controls.Add($groupImage)
$lblImage = New-Object System.Windows.Forms.Label; $lblImage.Text = "选择镜像:"; $lblImage.Location = New-Object System.Drawing.Point(15, 30);$lblImage.Size = New-Object System.Drawing.Size(60, 20);$groupImage.Controls.Add($lblImage)
$comboImage = New-Object System.Windows.Forms.ComboBox; $comboImage.Location = New-Object System.Drawing.Point(95, 28); $comboImage.Size = New-Object System.Drawing.Size(415, 20); $comboImage.DropDownWidth = 550; $comboImage.DropDownStyle = "DropDownList"; $groupImage.Controls.Add($comboImage)
$toolTip.SetToolTip($comboImage, "从本地镜像列表中选择一个作为操作目标。")
$btnRefreshImage = New-Object System.Windows.Forms.Button; $btnRefreshImage.Text = "刷新"; $btnRefreshImage.Location = New-Object System.Drawing.Point(520, 25); $btnRefreshImage.Size = New-Object System.Drawing.Size(75, 30); $groupImage.Controls.Add($btnRefreshImage)
$toolTip.SetToolTip($btnRefreshImage, "重新加载本地的 Docker 镜像列表。")
$btnImportImage = New-Object System.Windows.Forms.Button; $btnImportImage.Text = "导入..."; $btnImportImage.Location = New-Object System.Drawing.Point(605, 25); $btnImportImage.Size = New-Object System.Drawing.Size(70, 30); $groupImage.Controls.Add($btnImportImage)
$toolTip.SetToolTip($btnImportImage, "从一个 .tar 文件加载 Docker 镜像到本地。")
$btnBackupImage = New-Object System.Windows.Forms.Button; $btnBackupImage.Text = "备份..."; $btnBackupImage.Location = New-Object System.Drawing.Point(685, 25); $btnBackupImage.Size = New-Object System.Drawing.Size(65, 30); $groupImage.Controls.Add($btnBackupImage)
$toolTip.SetToolTip($btnBackupImage, "将当前选择的镜像保存为一个 .tar 文件到根目录的 'Image_Backups' 文件夹下。")
$groupContainer = New-Object System.Windows.Forms.GroupBox; $groupContainer.Text = "3. Container Control & Info"; $groupContainer.Size = New-Object System.Drawing.Size(760, 160); $groupContainer.Location = New-Object System.Drawing.Point(10, 170); $form.Controls.Add($groupContainer)
$lblContainer = New-Object System.Windows.Forms.Label; $lblContainer.Text = "容器名称:"; $lblContainer.Location = New-Object System.Drawing.Point(15, 30);$lblContainer.Size = New-Object System.Drawing.Size(60, 20);$groupContainer.Controls.Add($lblContainer)
$txtContainer = New-Object System.Windows.Forms.TextBox; $txtContainer.Location = New-Object System.Drawing.Point(95, 28); $txtContainer.Size = New-Object System.Drawing.Size(285, 20); $groupContainer.Controls.Add($txtContainer)
$toolTip.SetToolTip($txtContainer, "为容器指定一个名称。选择镜像后会自动填充上次使用的名称。")
$lblStatus = New-Object System.Windows.Forms.Label; $lblStatus.Text = "⚪ 状态未知"; $lblStatus.Location = New-Object System.Drawing.Point(390, 30); $lblStatus.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold); $lblStatus.Size = New-Object System.Drawing.Size(150, 20); $groupContainer.Controls.Add($lblStatus)
$lblLastImageFile = New-Object System.Windows.Forms.Label; $lblLastImageFile.Text = "关联镜像文件: (无)"; $lblLastImageFile.Location = New-Object System.Drawing.Point(15, 65); $lblLastImageFile.Size = New-Object System.Drawing.Size(720, 15); $lblLastImageFile.AutoEllipsis = $true; $groupContainer.Controls.Add($lblLastImageFile)
$lblLastEnvFile = New-Object System.Windows.Forms.Label; $lblLastEnvFile.Text = "关联环境文件: (无)"; $lblLastEnvFile.Location = New-Object System.Drawing.Point(15, 85); $lblLastEnvFile.Size = New-Object System.Drawing.Size(720, 15); $lblLastEnvFile.AutoEllipsis = $true; $groupContainer.Controls.Add($lblLastEnvFile)
$btnRun = New-Object System.Windows.Forms.Button; $btnRun.Text = "运行新容器"; $btnRun.Location = New-Object System.Drawing.Point(15, 115); $btnRun.Size = New-Object System.Drawing.Size(100, 30); $groupContainer.Controls.Add($btnRun)
$toolTip.SetToolTip($btnRun, "使用当前选择的镜像和指定的名称创建一个新的容器并运行。")
$btnStart = New-Object System.Windows.Forms.Button; $btnStart.Text = "启动"; $btnStart.Location = New-Object System.Drawing.Point(130, 115); $btnStart.Size = New-Object System.Drawing.Size(75, 30); $groupContainer.Controls.Add($btnStart)
$toolTip.SetToolTip($btnStart, "启动一个已经存在但处于停止状态的容器。")
$btnStop = New-Object System.Windows.Forms.Button; $btnStop.Text = "停止"; $btnStop.Location = New-Object System.Drawing.Point(220, 115); $btnStop.Size = New-Object System.Drawing.Size(75, 30); $groupContainer.Controls.Add($btnStop)
$toolTip.SetToolTip($btnStop, "停止一个正在运行的容器。")
$btnRemove = New-Object System.Windows.Forms.Button; $btnRemove.Text = "删除"; $btnRemove.Location = New-Object System.Drawing.Point(310, 115); $btnRemove.Size = New-Object System.Drawing.Size(75, 30); $groupContainer.Controls.Add($btnRemove)
$toolTip.SetToolTip($btnRemove, "强制删除一个容器，此操作不可恢复！")
$groupConda = New-Object System.Windows.Forms.GroupBox; $groupConda.Text = "4. Environment Sync (Conda)"; $groupConda.Size = New-Object System.Drawing.Size(760, 80); $groupConda.Location = New-Object System.Drawing.Point(10, 340); $form.Controls.Add($groupConda)
$lblCondaEnv = New-Object System.Windows.Forms.Label; $lblCondaEnv.Text = "选择环境:"; $lblCondaEnv.Location = New-Object System.Drawing.Point(15, 35);$lblCondaEnv.Size = New-Object System.Drawing.Size(60, 20);$groupConda.Controls.Add($lblCondaEnv)
$comboCondaEnv = New-Object System.Windows.Forms.ComboBox; $comboCondaEnv.Location = New-Object System.Drawing.Point(95, 33); $comboCondaEnv.Size = New-Object System.Drawing.Size(155, 20); $comboCondaEnv.DropDownStyle = "DropDownList"; $groupConda.Controls.Add($comboCondaEnv)
$toolTip.SetToolTip($comboCondaEnv, "自动检测容器内可用的 Conda 环境。")
$btnRefreshEnvs = New-Object System.Windows.Forms.Button; $btnRefreshEnvs.Text = "刷新"; $btnRefreshEnvs.Location = New-Object System.Drawing.Point(260, 30); $btnRefreshEnvs.Size = New-Object System.Drawing.Size(75, 30); $groupConda.Controls.Add($btnRefreshEnvs)
$toolTip.SetToolTip($btnRefreshEnvs, "手动重新扫描容器内的 Conda 环境列表。")
$btnExportEnv = New-Object System.Windows.Forms.Button; $btnExportEnv.Text = "导出环境..."; $btnExportEnv.Location = New-Object System.Drawing.Point(350, 30); $btnExportEnv.Size = New-Object System.Drawing.Size(120, 30); $groupConda.Controls.Add($btnExportEnv)
$toolTip.SetToolTip($btnExportEnv, "将容器内选择的 Conda 环境导出为 .yml 文件。")
$btnUpdateEnv = New-Object System.Windows.Forms.Button; $btnUpdateEnv.Text = "更新环境..."; $btnUpdateEnv.Location = New-Object System.Drawing.Point(485, 30); $btnUpdateEnv.Size = New-Object System.Drawing.Size(120, 30); $groupConda.Controls.Add($btnUpdateEnv)
$toolTip.SetToolTip($btnUpdateEnv, "使用一个本地的 .yml 文件来更新容器内的 Conda 环境。")
#endregion

#region Helper Functions
function Sanitize-NameForPath($name) { return $name -replace "[:/]", "_" }

function Populate-CondaEnvsComboBox {
    param($containerName)
    $comboCondaEnv.Items.Clear()
    $envNames = @(); try { $jsonOutput = docker exec $containerName conda env list --json 2>$null; if ($jsonOutput) { $condaInfo = $jsonOutput | ConvertFrom-Json; $envNames = $condaInfo.envs | ForEach-Object { Split-Path $_ -Leaf } } else { Log "🟡 容器 '$containerName' 中未找到 Conda 或无法列出环境。" } } catch { Log "🟡 无法在容器 '$containerName' 中执行 Conda 命令。" }
    if ($envNames.Count -gt 0) { $envNames | ForEach-Object { $comboCondaEnv.Items.Add($_) }; $comboCondaEnv.SelectedIndex = 0 }
}

function Update-UIState {
    $isRootSet = -not [string]::IsNullOrWhiteSpace($global:RootPath)
    $isImageSelected = -not [string]::IsNullOrWhiteSpace($comboImage.Text)
    $isContainerNameSet = -not [string]::IsNullOrWhiteSpace($txtContainer.Text)
    $containerStatus = $null
    if ($isContainerNameSet) { $containerStatus = (docker inspect -f '{{.State.Status}}' $txtContainer.Text 2>$null) }
    if ($isContainerNameSet) {
        if ($containerStatus) {
            switch ($containerStatus) {
                "running" { $lblStatus.Text = "🟢 运行中"; $lblStatus.ForeColor = "DarkGreen" }
                "exited"  { $lblStatus.Text = "🔴 已停止"; $lblStatus.ForeColor = "Red" }
                default   { $lblStatus.Text = "⚪ $($containerStatus)"; $lblStatus.ForeColor = "Gray" }
            }
        } else { $lblStatus.Text = "⚪ 容器不存在"; $lblStatus.ForeColor = "Gray" }
    } else { $lblStatus.Text = "⚪ 未指定容器"; $lblStatus.ForeColor = "Gray" }
    if ($containerStatus -eq 'running') { Populate-CondaEnvsComboBox -containerName $txtContainer.Text } else { $comboCondaEnv.Items.Clear() }
    $isCondaEnvSelected = $comboCondaEnv.Items.Count -gt 0
    $btnBackupImage.Enabled = $isRootSet -and $isImageSelected
    $btnRun.Enabled = $isImageSelected -and $isContainerNameSet
    $btnStart.Enabled = $isContainerNameSet -and ($containerStatus -eq 'exited' -or $containerStatus -eq 'created')
    $btnStop.Enabled = $isContainerNameSet -and $containerStatus -eq 'running'
    $btnRemove.Enabled = $isContainerNameSet
    $comboCondaEnv.Enabled = $isCondaEnvSelected
    $btnRefreshEnvs.Enabled = $containerStatus -eq 'running'
    $btnExportEnv.Enabled = $isRootSet -and $isCondaEnvSelected
    $btnUpdateEnv.Enabled = $isRootSet -and $isCondaEnvSelected
}

function Update-DisplayForSelectedImage {
    param($imageName)
    $data = $global:imageData[$imageName]
    if ($data) {
        $txtContainer.Text = $data['ContainerName']
        $fullImageFilePath = if ($global:RootPath -and $data['LastImageFile']) { Join-Path $global:RootPath $data['LastImageFile'] } else { $null }
        $fullEnvFilePath = if ($global:RootPath -and $data['LastEnvFile']) { Join-Path $global:RootPath $data['LastEnvFile'] } else { $null }
        $imageFileDisplayText = if ($fullImageFilePath -and (Test-Path $fullImageFilePath)) { (Get-Item $fullImageFilePath).Name } else { '(无)' }; $lblLastImageFile.Text = "关联镜像文件: " + $imageFileDisplayText; $toolTip.SetToolTip($lblLastImageFile, $fullImageFilePath)
        $envFileDisplayText = if ($fullEnvFilePath -and (Test-Path $fullEnvFilePath)) { (Get-Item $fullEnvFilePath).Name } else { '(无)' }; $lblLastEnvFile.Text = "关联环境文件: " + $envFileDisplayText; $toolTip.SetToolTip($lblLastEnvFile, $fullEnvFilePath)
    } else {
        $txtContainer.Text = ""; $lblLastImageFile.Text = "关联镜像文件: (无)"; $lblLastEnvFile.Text = "关联环境文件: (无)"; $toolTip.SetToolTip($lblLastImageFile, $null); $toolTip.SetToolTip($lblLastEnvFile, $null)
    }
}

# --- Asynchronous Task Execution Helper ---
# For long-running operations like image import/export to prevent GUI from freezing.
function Invoke-LongRunningOperation {
    param(
        [Parameter(Mandatory=$true)][System.Windows.Forms.Form] $Form,
        [Parameter(Mandatory=$true)][ScriptBlock] $ActionScriptBlock,
        [array] $ArgumentList = @(),
        [ScriptBlock] $OnStart,
        [ScriptBlock] $OnSuccess,
        [ScriptBlock] $OnFailure,
        [ScriptBlock] $OnFinally
    )
    if ($OnStart) { & $OnStart }

    $job = Start-Job -ScriptBlock $ActionScriptBlock -ArgumentList $ArgumentList
    if (-not $job) {
        if ($OnFailure) { & $OnFailure -ArgumentList "作业未能启动。" }
        if ($OnFinally) { & $OnFinally }
        return
    }

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 250

    # Use a PSCustomObject as a state container for stable scope passing in event handlers.
    $state = [PSCustomObject]@{
        CleanupHasRun = $false
        Job           = $job
        Timer         = $timer
        TickHandler   = $null
    }

    # This event handler scriptblock captures the $state variable via closure.
    $tickHandler = {
        if ($state.CleanupHasRun) { return }

        try {
            if ($state.Job.State -eq 'Running') { return }
        } catch { /* Job object might be invalid if already cleaned up, proceed to finalize. */ }

        $state.CleanupHasRun = $true
        
        try {
            $state.Timer.Stop()
            $state.Timer.Remove_Tick($state.TickHandler)
        } catch { /* Ignore errors, timer might already be disposed. */ }

        try {
            if ($state.Job.State -eq 'Completed') {
                $result = Receive-Job $state.Job
                if ($OnSuccess) { & $OnSuccess -ArgumentList $result }
            } else { # Job Failed or was Stopped
                $errorMessages = @()
                if ($state.Job.ChildJobs) {
                    $state.Job.ChildJobs | ForEach-Object {
                        if ($_.Error) { $errorMessages += $_.Error | ForEach-Object { $_.ToString() } }
                    }
                }
                if ($state.Job.Error) {
                     $errorMessages += $state.Job.Error | ForEach-Object { $_.ToString() }
                }

                if ($errorMessages.Count -gt 0) {
                    if ($OnFailure) { & $OnFailure -ArgumentList ($errorMessages -join "`r`n") }
                } else {
                    if ($OnFailure) { & $OnFailure -ArgumentList "作业执行失败，但未提供详细错误信息。" }
                }
            }
        }
        finally {
            if ($OnFinally) { & $OnFinally }
            Remove-Job $state.Job -Force -ErrorAction SilentlyContinue
            $state.Timer.Dispose()
        }
    }

    # Store a self-reference to the handler inside the state object.
    # This is crucial for the handler to be able to un-register itself reliably.
    $state.TickHandler = $tickHandler

    $timer.Add_Tick($state.TickHandler)
    $timer.Start()
}
#endregion

#region Event Handlers
$btnSelectRoot.Add_Click({ $folderBrowser = New-Object System.Windows.Forms.FolderBrowserDialog; if ($folderBrowser.ShowDialog() -eq "OK") { $global:RootPath = $folderBrowser.SelectedPath; $lblRootPath.Text = "项目根目录: $($global:RootPath)"; $lblRootPath.ForeColor = "DarkGreen"; Log "✅ 根目录已设置为: $($global:RootPath)"; Save-Config; Update-UIState } })
$btnRefreshImage.Add_Click({ $comboImage.Items.Clear(); try { docker images --format "{{.Repository}}:{{.Tag}}" | ForEach-Object { $comboImage.Items.Add($_) }; Log "镜像列表已刷新。" } catch { Log "❌ 刷新失败，请检查 Docker。" }; Update-UIState })
$comboImage.Add_SelectedIndexChanged({ Update-DisplayForSelectedImage -imageName $comboImage.Text; Update-UIState })
$txtContainer.Add_TextChanged({ Update-UIState })
$btnRefreshEnvs.Add_Click({ Update-UIState })

$btnImportImage.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog; $ofd.Filter = "Docker 镜像 (*.tar)|*.tar"
    if ($ofd.ShowDialog() -eq "OK") {
        $localFile = $ofd.FileName
        Invoke-LongRunningOperation -Form $form -OnStart { Log "正在导入镜像，请稍候..."; $form.Cursor = 'WaitCursor'; $btnImportImage.Enabled = $false } -ActionScriptBlock { param($filePath) ; docker load -i $filePath | Out-String } -ArgumentList $localFile -OnSuccess { param($result) ; $result | ForEach-Object { Log $_ }; $imageName = $comboImage.Text; if ($imageName) { if (-not $global:imageData.ContainsKey($imageName)) { $global:imageData[$imageName] = @{} }; $global:imageData[$imageName]['LastImageFile'] = if ($global:RootPath) { Get-RelativePath -Path $localFile -RelativeTo $global:RootPath } else { $localFile }; Save-Config; Update-DisplayForSelectedImage -imageName $imageName }; Log "✅ 镜像导入完成。" } -OnFailure { param($errors) ; Log "❌ 镜像导入失败: $errors" } -OnFinally { $form.Cursor = 'Default'; $btnImportImage.Enabled = $true }
    }
})

$btnBackupImage.Add_Click({
    $imageName = $comboImage.Text; if ([string]::IsNullOrWhiteSpace($imageName)) { Log "❌ 请先选择一个要备份的镜像。"; return }
    $sanitizedName = Sanitize-NameForPath $imageName; $imageDir = Join-Path $global:RootPath "Image_Backups\$sanitizedName"; New-Item -ItemType Directory -Path $imageDir -Force | Out-Null
    $fileName = "$(Get-Date -Format 'yyyyMMddHHmm')_$($sanitizedName).tar"; $fullPath = Join-Path $imageDir $fileName
    Invoke-LongRunningOperation -Form $form -OnStart { Log "正在备份镜像 '$imageName' 到 '$fullPath'... (这可能需要一些时间)"; $form.Cursor = 'WaitCursor'; $btnBackupImage.Enabled = $false } -ActionScriptBlock { param($path, $img) ; docker save -o $path $img } -ArgumentList $fullPath, $imageName -OnSuccess { if (-not $global:imageData.ContainsKey($imageName)) { $global:imageData[$imageName] = @{} }; $global:imageData[$imageName]['LastImageFile'] = Get-RelativePath -Path $fullPath -RelativeTo $global:RootPath; Save-Config; Update-DisplayForSelectedImage -imageName $imageName; Log "✅ 镜像备份成功！" } -OnFailure { param($errors) ; Log "❌ 镜像备份失败: $errors" } -OnFinally { $form.Cursor = 'Default'; $btnBackupImage.Enabled = $true }
})

$btnRun.Add_Click({ $image = $comboImage.Text; $container = $txtContainer.Text; Log "正在运行容器 '$container'..."; docker run -dit --name $container $image | Out-String | Log; if (-not $global:imageData.ContainsKey($image)) { $global:imageData[$image] = @{} }; $global:imageData[$image]['ContainerName'] = $container; Save-Config; Start-Sleep -s 1; Update-UIState })
$btnStart.Add_Click({ $c = $txtContainer.Text; docker start $c; Start-Sleep -s 1; Update-UIState; Log "已发送启动命令到 '$c'" })
$btnStop.Add_Click({ $c = $txtContainer.Text; docker stop $c; Start-Sleep -s 1; Update-UIState; Log "已发送停止命令到 '$c'" })
$btnRemove.Add_Click({ $c = $txtContainer.Text; if ([System.Windows.Forms.MessageBox]::Show("确定要永久删除容器 '$c' 吗？", "确认删除", "YesNo", "Warning") -eq "Yes") { docker rm -f $c; Start-Sleep -s 1; Update-UIState; Log "已删除容器 '$c'" } })

# --- Event Handler: Export Environment ---
$btnExportEnv.Add_Click({
    $containerName = $txtContainer.Text
    $envName = $comboCondaEnv.Text

    if ([string]::IsNullOrWhiteSpace($containerName) -or [string]::IsNullOrWhiteSpace($envName)) {
        Log "❌ 错误：请确保已指定容器名称，并选择了要导出的环境。"
        [System.Windows.Forms.MessageBox]::Show("请确保已指定容器名称，并选择了要导出的环境。", "操作失败", "OK", "Error")
        return
    }
    
    $envDir = Join-Path $global:RootPath "Env_Backups\$($containerName)_env"
    New-Item -ItemType Directory -Path $envDir -Force | Out-Null
    $fileName = "$(Get-Date -Format 'yyyyMMddHHmm')_$($envName)_environment.yml"
    $fullPath = Join-Path $envDir $fileName

    Log "➡️ 正在导出环境 '$envName' 从容器 '$containerName'..."
    Log "   目标文件: $fullPath"
    $form.Cursor = 'WaitCursor'
    $btnExportEnv.Enabled = $false
    
    try {
        $exportOutput = docker exec $containerName conda env export -n $envName
        
        if ($LASTEXITCODE -eq 0 -and $exportOutput) {
            $exportOutput | Out-File -FilePath $fullPath -Encoding UTF8
            Log "✅ 环境导出成功！文件已保存。"
            
            $imageName = $comboImage.Text
            if ($imageName) {
                if (-not $global:imageData.ContainsKey($imageName)) { $global:imageData[$imageName] = @{} }
                $global:imageData[$imageName]['LastEnvFile'] = Get-RelativePath -Path $fullPath -RelativeTo $global:RootPath
                Save-Config
                Update-DisplayForSelectedImage -imageName $imageName
            }
        } else {
            Log "❌ 环境导出失败。Docker 命令返回了错误。"
            Log "   错误信息: $($exportOutput | Out-String)"
            [System.Windows.Forms.MessageBox]::Show("环境导出失败，请检查日志获取详细信息。", "操作失败", "OK", "Error")
        }
    } catch {
        Log "❌ 执行导出命令时发生严重错误: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show("执行导出命令时发生严重错误: $($_.Exception.Message)", "操作失败", "OK", "Error")
    } finally {
        $form.Cursor = 'Default'
        $btnExportEnv.Enabled = $true
    }
})

# --- Event Handler: Update Environment ---
$btnUpdateEnv.Add_Click({
    $containerName = $txtContainer.Text
    $targetEnvName = $comboCondaEnv.Text

    if ([string]::IsNullOrWhiteSpace($containerName) -or [string]::IsNullOrWhiteSpace($targetEnvName)) {
        Log "❌ 错误：请确保已指定容器名称，并选择了要更新的目标环境。"
        [System.Windows.Forms.MessageBox]::Show("请确保已指定容器名称，并选择了要更新的目标环境。", "操作失败", "OK", "Error")
        return
    }

    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Filter = "Conda 环境文件 (*.yml)|*.yml|所有文件 (*.*)|*.*"
    $ofd.Title = "请选择用于更新环境的 YML 文件"
    if ($ofd.ShowDialog() -ne "OK") {
        Log "🟡 用户取消了文件选择。"
        return
    }
    $localFilePath = $ofd.FileName
    Log "➡️ 用户选择了环境文件: $localFilePath"

    try {
        # Conda YML files usually have 'name: env_name' in the first few lines.
        $ymlContent = Get-Content -Path $localFilePath -TotalCount 5
        $ymlEnvNameLine = $ymlContent | Select-String -Pattern '^\s*name:\s*(.+)'
        
        if (-not $ymlEnvNameLine) {
            Log "❌ 无法从 YML 文件中解析出环境名称。"
            [System.Windows.Forms.MessageBox]::Show("无法从指定的 YML 文件中找到环境名称 (格式应为 'name: aaaa')。", "文件格式错误", "OK", "Error")
            return
        }
        
        $ymlEnvName = ($ymlEnvNameLine.Matches[0].Groups[1].Value).Trim()
        Log "   文件中的环境名为: '$ymlEnvName'"
        Log "   目标更新的环境名为: '$targetEnvName'"

        if ($ymlEnvName -ne $targetEnvName) {
            $msg = "文件中的环境 ('$ymlEnvName') 与您选择的目标环境 ('$targetEnvName') 名称不匹配。请选择正确的文件或在UI上选择正确的环境。"
            Log "❌ $msg"
            [System.Windows.Forms.MessageBox]::Show($msg, "环境名称不匹配", "OK", "Warning")
            return
        }
        Log "✅ 环境名称匹配，准备执行更新。"

    } catch {
        Log "❌ 读取或解析 YML 文件时出错: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show("读取或解析 YML 文件 '$localFilePath' 时发生错误。", "文件读取失败", "OK", "Error")
        return
    }
    
    $containerPath = "/tmp/environment_update_$(Get-Random).yml"
    Log "   正在将文件复制到容器中: $containerPath"
    
    $form.Cursor = 'WaitCursor'
    $btnUpdateEnv.Enabled = $false

    try {
        docker cp $localFilePath "$($containerName):$($containerPath)"
        if ($LASTEXITCODE -ne 0) { throw "将文件复制到容器失败！" }
        Log "   文件复制成功。"

        Log "   正在容器内执行 'conda env update'..."
        # Using --prune removes packages from the environment that are not in the YML file.
        $updateOutput = docker exec $containerName conda env update -n $targetEnvName -f $containerPath --prune
        
        if ($LASTEXITCODE -eq 0) {
            Log "✅ 环境更新命令已成功执行。请查看下方conda输出了解详情。"
            Log "--- Conda 输出 ---"
            $updateOutput | ForEach-Object { Log $_ }
            Log "--- 输出结束 ---"
            
            $imageName = $comboImage.Text
            if ($imageName) {
                if (-not $global:imageData.ContainsKey($imageName)) { $global:imageData[$imageName] = @{} }
                $global:imageData[$imageName]['LastEnvFile'] = if ($global:RootPath) { Get-RelativePath -Path $localFilePath -RelativeTo $global:RootPath } else { $localFilePath }
                Save-Config
                Update-DisplayForSelectedImage -imageName $imageName
            }
        } else {
            Log "❌ 环境更新失败。Docker 命令返回了错误。"
            Log "   错误信息: $($updateOutput | Out-String)"
            [System.Windows.Forms.MessageBox]::Show("环境更新失败，请检查日志获取详细信息。", "操作失败", "OK", "Error")
        }

    } catch {
        Log "❌ 执行更新操作时发生严重错误: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show("执行更新操作时发生严重错误: $($_.Exception.Message)", "操作失败", "OK", "Error")
    } finally {
        docker exec $containerName rm -f $containerPath 2>$null # Clean up temp file
        $form.Cursor = 'Default'
        $btnUpdateEnv.Enabled = $true
        Log "   操作流程结束。"
    }
})
#endregion

# --- 窗体加载与显示 ---
$form.Add_Load({ 
    Log "程序启动..."; Load-Config
    if ($global:RootPath -and (Test-Path $global:RootPath)) { $lblRootPath.Text = "项目根目录: $($global:RootPath)"; $lblRootPath.ForeColor = "DarkGreen"; Log "✅ 已自动加载上次设置的根目录。" } else { Log "🟡 请先选择根目录以启用全部功能。" }
    $btnRefreshImage.PerformClick(); Log "初始化完成。" 
})
$form.ShowDialog() | Out-Null