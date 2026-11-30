# update-report.ps1 - يقرأ سجل ويندوز، يحدّث index.html، ويرفعه على GitHub
$ErrorActionPreference = 'Stop'
$repo  = $PSScriptRoot
$html  = Join-Path $repo 'index.html'
$beat  = Join-Path $repo '.last-heartbeat'
$days  = 8
$now   = Get-Date
$fmt   = 'yyyy-MM-ddTHH:mm'

# آخر مرة اشتغل فيها السكربت (علشان نقدّر وقت الإغلاق غير المتوقع)
$lastBeat = $null
if (Test-Path $beat) { try { $lastBeat = [datetime]::ParseExact((Get-Content $beat -Raw).Trim(), $fmt, $null) } catch {} }

# أحداث التشغيل (12) والإغلاق (13) من سجل النظام
$ev = Get-WinEvent -FilterHashtable @{
        LogName='System'; ProviderName='Microsoft-Windows-Kernel-General'; Id=12,13
        StartTime=$now.AddDays(-$days - 1) } | Sort-Object TimeCreated

$boots = @($ev | Where-Object Id -eq 12 | ForEach-Object TimeCreated)
$stops = @($ev | Where-Object Id -eq 13 | ForEach-Object TimeCreated)
$rows  = @()

for ($i = 0; $i -lt $boots.Count; $i++) {
    $start = $boots[$i]
    $next  = if ($i + 1 -lt $boots.Count) { $boots[$i + 1] } else { $null }
    $stop  = $stops | Where-Object { $_ -ge $start -and (-not $next -or $_ -lt $next) } | Select-Object -Last 1
    $status = 'normal'
    if ($stop) { $end = $stop }
    elseif (-not $next) { $end = $now }                                   # الجلسة الحالية
    else {
        $status = 'unexpected'
        $end = if ($lastBeat -and $lastBeat -gt $start -and $lastBeat -lt $next) { $lastBeat } else { $start.AddMinutes(1) }
    }
    if ($end -le $start) { continue }
    $rows += ('    ["{0}", "{1}"{2}]' -f $start.ToString($fmt), $end.ToString($fmt), $(if ($status -eq 'unexpected') { ', "unexpected"' } else { '' }))
}

# تحديث ملف الـ HTML
$text = [IO.File]::ReadAllText($html, [Text.Encoding]::UTF8)
$text = [regex]::Replace($text, 'var REPORT_TIME = "[^"]*";', ('var REPORT_TIME = "{0}";' -f $now.ToString('yyyy-MM-ddTHH:mm:ss')))
$text = [regex]::Replace($text, '(?s)var SESSIONS = \[.*?\n  \];', ("var SESSIONS = [`n" + ($rows -join ",`n") + "`n  ];"))
[IO.File]::WriteAllText($html, $text, (New-Object Text.UTF8Encoding($false)))
Set-Content $beat $now.ToString($fmt)

# رفع على GitHub (3 محاولات لحد ما النت يشتغل بعد التشغيل)
Set-Location $repo
for ($try = 1; $try -le 3; $try++) {
    git pull --rebase --autostash -q 2>$null
    git add index.html
    git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) { git commit -q -m ("update " + $now.ToString($fmt)) }
    git push -q 2>$null
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 60
}
