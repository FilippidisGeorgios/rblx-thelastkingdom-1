param([string]$Dir)
$edge='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$prof=Join-Path $Dir 'prof'
foreach($s in @(@('flat',1792,256),@('steel',1792,256),@('line',1792,256),@('plate_steel',128,128))){
 $o=Join-Path $Dir ($s[0]+'.png'); $u='file:///'+((Join-Path $Dir ($s[0]+'.html')) -replace '\\','/')
 Start-Process $edge -ArgumentList '--headless=new','--disable-gpu','--hide-scrollbars',"--user-data-dir=`"$prof`"","--window-size=$($s[1]),$([math]::Max($s[2],300))",'--default-background-color=00000000',"--screenshot=`"$o`"","`"$u`"" -Wait -WindowStyle Hidden
}
Add-Type -AssemblyName System.Drawing
$names='person','gear','sword','axe','spear','mace','bow'
foreach($set in 'flat','steel','line'){ $b=New-Object System.Drawing.Bitmap (Join-Path $Dir "$set.png")
 for($i=0;$i -lt 7;$i++){ $c=$b.Clone((New-Object System.Drawing.Rectangle ($i*256),0,256,256),[System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $c.Save((Join-Path $Dir "${set}_$($names[$i]).png")); $c.Dispose() }
 "$set $($b.Width)x$($b.Height) alpha0=$($b.GetPixel(0,0).A)"; $b.Dispose() }
$b=New-Object System.Drawing.Bitmap (Join-Path $Dir 'plate_steel.png'); $c=$b.Clone((New-Object System.Drawing.Rectangle 0,0,128,128),[System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $c.Save((Join-Path $Dir 'plate.png')); $c.Dispose();$b.Dispose()
# a sheet to look at
$sheet=New-Object System.Drawing.Bitmap 1120,520;$g=[System.Drawing.Graphics]::FromImage($sheet);$g.Clear([System.Drawing.Color]::FromArgb(58,59,62));$g.InterpolationMode='HighQualityBicubic'
$r=0;foreach($set in 'flat','steel','line'){for($i=0;$i -lt 7;$i++){$im=[System.Drawing.Image]::FromFile((Join-Path $Dir "${set}_$($names[$i]).png"));$g.DrawImage($im,10+$i*150,10+$r*165,140,140);$im.Dispose()};$r++}
$g.Dispose();$sheet.Save((Join-Path $Dir 'sheet.png'));$sheet.Dispose()
