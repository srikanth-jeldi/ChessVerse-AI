param(
    [ValidatePattern('^emulator-[0-9]+$')][string]$Serial = 'emulator-5554',
    [ValidateRange(1,10)][int]$Attempts = 3,
    [ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Label = 'isolated'
)
$ErrorActionPreference = 'Stop'
$adb = 'C:/platform-tools/adb.exe'
$root = Split-Path $PSScriptRoot -Parent
$records = @()
foreach ($attempt in 1..$Attempts) {
    $freeMb = [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
    if ($freeMb -lt 1500) { throw "Insufficient host memory for comparable timing: $freeMb MB free" }
    foreach ($component in @('com.android.settings/.Settings', 'com.epitomehub.chessverse/.StartupActivity')) {
        $package = $component.Split('/')[0]
        & $adb -s $Serial shell am force-stop $package
        if ($LASTEXITCODE -ne 0) { throw 'Device unavailable' }
        $result = & $adb -s $Serial shell am start -W -n $component
        $ok = $LASTEXITCODE -eq 0 -and ($result -join "`n") -match '(?m)^Status: ok\s*$'
        $records += [pscustomobject]@{ attempt=$attempt; component=$component; freeHostMB=$freeMb; passed=$ok; output=($result -join "`n") }
        $records | ConvertTo-Json -Depth 3 | Set-Content "$root/.build-tmp/startup-$Label.json"
        Start-Sleep -Seconds 5
    }
}
$records | Format-Table attempt,component,freeHostMB,passed
if ($records.passed -contains $false) { throw 'Startup performance gate failed; see saved measurements' }
