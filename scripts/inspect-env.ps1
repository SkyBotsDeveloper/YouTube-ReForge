[CmdletBinding()]
param(
    [string] $ProjectRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path

Write-Output "ProjectRoot=$ProjectRoot"
Write-Output "ProjectGit=$(Test-Path -LiteralPath (Join-Path $ProjectRoot '.git'))"

$driveLetter = [System.IO.Path]::GetPathRoot($ProjectRoot).TrimEnd('\')
$drive = [System.IO.DriveInfo]::new($driveLetter)
Write-Output ("ProjectDriveFreeGB={0:N2}" -f ($drive.AvailableFreeSpace / 1GB))
Write-Output ("ProjectDriveSizeGB={0:N2}" -f ($drive.TotalSize / 1GB))

$tools = 'git', 'gh', 'java', 'gradle', 'adb', 'sdkmanager', 'apksigner', 'keytool'
foreach ($toolName in $tools) {
    $tool = Get-Command $toolName -ErrorAction SilentlyContinue
    if ($tool) {
        Write-Output "$toolName=$($tool.Source)"
    } else {
        Write-Output "$toolName=unavailable"
    }
}

if ($env:ANDROID_SDK_ROOT) {
    $sdkPath = $env:ANDROID_SDK_ROOT
} elseif ($env:ANDROID_HOME) {
    $sdkPath = $env:ANDROID_HOME
} else {
    $sdkPath = ''
}

if ($sdkPath) {
    Write-Output "AndroidSdkPath=$sdkPath"
    $sdkItem = Get-Item -Force -LiteralPath $sdkPath -ErrorAction SilentlyContinue
    $sdkExists = Test-Path -LiteralPath $sdkPath -PathType Container
    if ($sdkItem -and ($sdkItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        $targetExists = $false
        foreach ($target in @($sdkItem.Target)) {
            if ($target -and (Test-Path -LiteralPath $target -PathType Container)) {
                $targetExists = $true
                break
            }
        }
        $sdkExists = $targetExists
        if ($sdkItem.Target) {
            Write-Output "AndroidSdkJunctionTarget=$($sdkItem.Target -join ',')"
        }
    }
    Write-Output "AndroidSdkExists=$sdkExists"
} else {
    Write-Output 'AndroidSdkPath=unset'
    Write-Output 'AndroidSdkExists=False'
}

$projectBytes = (Get-ChildItem -LiteralPath $ProjectRoot -File -Recurse -Force -ErrorAction SilentlyContinue |
    Measure-Object -Property Length -Sum).Sum
if ($null -eq $projectBytes) { $projectBytes = 0 }
Write-Output "ProjectFileBytes=$projectBytes"
Write-Output 'No software was downloaded or installed by this script.'
