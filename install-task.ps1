# install-task.ps1 - شغّله مرة واحدة بس (PowerShell عادي، مش لازم Admin)
$script = Join-Path $PSScriptRoot 'update-report.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
          -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`"" -WorkingDirectory $PSScriptRoot
$t1 = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$t2 = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 30)
$set = New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
Register-ScheduledTask -TaskName 'PCUsageReport' -Action $action -Trigger @($t1,$t2) -Settings $set -Force | Out-Null
Start-ScheduledTask -TaskName 'PCUsageReport'
Write-Host 'تم. المهمة هتشتغل مع تسجيل الدخول وكل 30 دقيقة.'
