param([string]$Only = "")
$e = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
$dir = "D:\ClaudeScratch\banners2"
foreach ($n in @("local", "regional", "state", "nationals")) {
    if ($Only -and $n -ne $Only) { continue }
    foreach ($k in @(@("wide", "2400,800"), @("badge", "1000,1000"))) {
        $html = "file:///D:/ClaudeScratch/banners2/$($n)_$($k[0]).html"
        $png = "$dir\$($n)_$($k[0]).png"
        & $e --headless=new --disable-gpu --hide-scrollbars --default-background-color=00000000 --user-data-dir="$dir\edgeprof" --screenshot="$png" --window-size=$($k[1]) $html 2>$null | Out-Null
    }
}
Get-ChildItem "$dir\*.png" | Select-Object Name, Length
