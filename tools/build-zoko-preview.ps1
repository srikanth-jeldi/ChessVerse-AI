param(
    [string] $ApiBaseUrl = 'https://api.chessverseai.com',
    [string] $OutputName = 'zokogames-preview',
    [string] $PreparedWeb,
    [string] $CompiledWeb,
    [switch] $Wasm
)

$ErrorActionPreference = 'Stop'
if ($OutputName -cnotmatch '^[a-zA-Z0-9][a-zA-Z0-9-]*$') {
    throw 'OutputName must use letters, digits and hyphens.'
}

$repo = Split-Path -Parent $PSScriptRoot
$output = Join-Path (Join-Path $repo 'output') $OutputName
$build = Join-Path $output 'web'
$zip = Join-Path $output 'ChessVerseAI-ZokoGames-Private-Preview.zip'
New-Item -ItemType Directory -Force $output | Out-Null

if ($PreparedWeb -and $CompiledWeb) { throw 'Select one web input.' }
if ($Wasm -and ($PreparedWeb -or $CompiledWeb)) {
    throw 'Use -Wasm only for fresh builds. Existing exports retain their renderer.'
}
# A raw Flutter export still needs all portal transformations below.
if ($PreparedWeb -or $CompiledWeb) {
    $inputPath = if ($CompiledWeb) { $CompiledWeb } else { $PreparedWeb }
    $source = (Resolve-Path -LiteralPath $inputPath).Path
    if (Test-Path -LiteralPath $build) { throw 'Choose a new OutputName when repackaging.' }
    Copy-Item -LiteralPath $source -Destination $build -Recurse
} else {
    Push-Location (Join-Path $repo 'mobile')
    try {
        $rendererFlags = @()
        if ($Wasm) { $rendererFlags += '--wasm' }
        flutter build web --release @rendererFlags --no-pub --no-web-resources-cdn --output=$build --dart-define=ZOKO_PREVIEW=true --dart-define=API_BASE_URL=$ApiBaseUrl
        if ($LASTEXITCODE -ne 0) { throw "Flutter web build failed ($LASTEXITCODE)." }
    }
    finally {
        Pop-Location
    }
}

$indexPath = Join-Path $build 'index.html'
$index = [IO.File]::ReadAllText($indexPath)
$startupTag = '<script src="startup.js'
$coinVideoTag = '<script src="coin-video.js" defer></script>'
if (!$index.Contains($startupTag)) {
    throw 'Flutter web entrypoint changed. Review the portal HTML before packaging.'
}
if ($PreparedWeb) {
    if (!$index.Contains('<base href="./">') -or !$index.Contains('src="zoko-preview.js"') -or $index.Contains($coinVideoTag)) {
        throw 'PreparedWeb must be a previously packaged ZokoGames web export.'
    }
} else {
    if (!$index.Contains('<base href="/">') -or !$index.Contains($coinVideoTag)) {
        throw 'Flutter web entrypoint changed. Review the portal HTML before packaging.'
    }
    $checkoutScript = '(?s)<script>\s*// Only provider-issued IDs/signatures.*?</script>'
    $facebookScript = '(?s)<script>\s*// flutter_facebook_auth can expose.*?</script>'
    foreach ($unneeded in @($checkoutScript, $facebookScript)) {
        if ([regex]::Matches($index, $unneeded).Count -ne 1) {
            throw 'An optional web integration changed. Review the portal HTML before packaging.'
        }
        $index = [regex]::Replace($index, $unneeded, '')
    }
    # Discover both critical scripts before startup.js inserts the loader.
    # Match the exact URLs so the browser reuses the in-flight requests.
    $portalHead = @'
<base href="./">
  <link rel="preconnect" href="https://api.chessverseai.com" crossorigin>
  <link rel="preload" as="script" href="https://sdk.zokogames.com/zokogames-sdk-v1.js">
  <link rel="preload" as="script" fetchpriority="high" href="flutter_bootstrap.js?v=daily-coin-rewards">
  <link rel="preload" as="fetch" crossorigin fetchpriority="high" href="assets/assets/branding/app_icon.png">
  <link rel="preload" as="fetch" crossorigin href="assets/assets/branding/loading-cinematic-v1.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" href="assets/assets/backgrounds/home-computer-hero-v1.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(min-width: 760px)" href="assets/assets/backgrounds/onboarding-mastery-wide-v2.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(max-width: 759.98px)" href="assets/assets/backgrounds/onboarding-mastery-v1.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(min-width: 760px)" href="assets/assets/backgrounds/onboarding-ai-coach-wide-v2.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(max-width: 759.98px)" href="assets/assets/backgrounds/onboarding-ai-coach-v1.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(min-width: 760px)" href="assets/assets/backgrounds/onboarding-worldwide-wide-v2.webp">
  <link rel="preload" as="fetch" crossorigin fetchpriority="low" media="(max-width: 759.98px)" href="assets/assets/backgrounds/onboarding-worldwide-v1.webp">
  <link rel="preload" as="script" href="main.dart.js?v=daily-coin-rewards">
  <link rel="preload" as="fetch" crossorigin href="assets/FontManifest.json">
  <link rel="preload" as="fetch" crossorigin href="assets/AssetManifest.bin.json">
  <link rel="preload" as="fetch" crossorigin href="assets/fonts/MaterialIcons-Regular.otf">
  <link rel="preload" as="fetch" crossorigin href="assets/fonts/fallback/Roboto-Regular.ttf">
  <link rel="preload" as="fetch" crossorigin href="assets/assets/fonts/ChessVerseSerif.ttf">
  <link rel="preload" as="fetch" crossorigin href="assets/packages/cupertino_icons/assets/CupertinoIcons.ttf">
'@
    # On dual exports Flutter chooses the renderer at runtime. A fixed JS
    # preload would download the entire fallback even on Wasm browsers.
    $loaderConfig = [IO.File]::ReadAllText((Join-Path $build 'flutter_bootstrap.js'))
    if ($loaderConfig.Contains('"compileTarget":"dart2wasm"')) {
        foreach ($required in @('main.dart.wasm', 'main.dart.mjs', 'main.dart.js')) {
            if (!(Test-Path -LiteralPath (Join-Path $build $required))) {
                throw "Incomplete dual web export, missing $required."
            }
        }
        $portalHead = $portalHead.Replace('<link rel="preload" as="script" href="main.dart.js?v=daily-coin-rewards">', '')
    }
    $index = $index.
        Replace('<base href="/">', $portalHead).
        Replace($coinVideoTag, '<script src="zoko-preview.js"></script>').
        Replace('</head>', '<style>html,body{overscroll-behavior-y:contain}</style></head>')
    $index = [regex]::Replace($index, '(?m)^\s*<meta name="google-signin-client_id"[^>]*>\r?\n?', "`n")
    [IO.File]::WriteAllText($indexPath, $index)

    # Preserve the same transparent Staunton art at a size suited to the
    # browser board. Native and standalone web builds keep the source files.
    Add-Type -AssemblyName System.Drawing
    $pieceDir = Join-Path $build 'assets/assets/pieces'
    $pieces = @(Get-ChildItem -LiteralPath $pieceDir -File -Filter 'staunton_*.png')
    if ($pieces.Count -ne 12) { throw 'Expected a complete Staunton piece set.' }
    foreach ($piece in $pieces) {
        $sourceImage = [System.Drawing.Image]::FromFile($piece.FullName)
        $scaledImage = [System.Drawing.Bitmap]::new(192, 192, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [System.Drawing.Graphics]::FromImage($scaledImage)
        $pieceBytes = [IO.MemoryStream]::new()
        try {
            $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
            $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.DrawImage($sourceImage, 0, 0, 192, 192)
            $scaledImage.Save($pieceBytes, [System.Drawing.Imaging.ImageFormat]::Png)
            $optimized = $pieceBytes.ToArray()
        }
        finally {
            $graphics.Dispose()
            $scaledImage.Dispose()
            $sourceImage.Dispose()
            $pieceBytes.Dispose()
        }
        if ($optimized.Length -lt $piece.Length) {
            [IO.File]::WriteAllBytes($piece.FullName, $optimized)
        }
    }
}

# The Flutter SDK loader includes a CDN fallback and two legacy worker entry
# points even when this export uses local CanvasKit and no service worker.
# Remove those unused paths in the portal export while retaining Flutter's
# browser detection and CanvasKit variant selection.
$bootstrapPath = Join-Path $build 'flutter_bootstrap.js'
$bootstrap = [IO.File]::ReadAllText($bootstrapPath)
$workerClass = '(?s)var v=class\{setTrustedTypesPolicy\(e\)\{this\._ttPolicy=e\}loadServiceWorker\(e\).*?;(?=var y=class)'
$legacyWorker = 'let{serviceWorker:s,...t}=e||{},r=new y,i=new v;i.setTrustedTypesPolicy(r.policy),await i.loadServiceWorker(s).catch(c=>{console.warn("Exception while loading service worker:",c)});'
$loadWorker = 'd.flutterTT=new y,e&&(d.serviceWorkerLoader=new v,d.serviceWorkerLoader.setTrustedTypesPolicy(d.flutterTT.policy),await d.serviceWorkerLoader.loadServiceWorker(e).catch(u=>{console.warn("Exception while loading service worker:",u)}));'
$canvasFallback = 'return n.canvasKitBaseUrl?n.canvasKitBaseUrl:e.engineRevision&&!e.useLocalCanvasKit?W("https://www.gstatic.com/flutter-canvaskit",e.engineRevision):"canvaskit"'
if ($bootstrap -match 'www\.gstatic\.com|navigator\.serviceWorker') {
    if ([regex]::Matches($bootstrap, $workerClass).Count -ne 1) {
        throw 'Flutter worker implementation changed. Review the portal bootstrap before packaging.'
    }
    foreach ($part in @($legacyWorker, $loadWorker, $canvasFallback, 'serviceWorkerSettings:e,')) {
        if ([regex]::Matches($bootstrap, [regex]::Escape($part)).Count -ne 1) {
            throw 'Flutter loader changed. Review the portal bootstrap before packaging.'
        }
    }
    $bootstrap = [regex]::Replace($bootstrap, $workerClass, '').
        Replace($legacyWorker, 'let t=e||{},r=new y;').
        Replace('serviceWorkerSettings:e,', '').
        Replace($loadWorker, 'd.flutterTT=new y;').
        Replace($canvasFallback, 'return n.canvasKitBaseUrl || "canvaskit"')
    [IO.File]::WriteAllText($bootstrapPath, $bootstrap)
}
if ($bootstrap -match 'www\.gstatic\.com|serviceWorker|flutter_service_worker\.js') {
    throw 'An external CanvasKit or service worker reference remains in the portal bootstrap.'
}
$wasmFetch = 'let a=await fetch(n);if(r&&t&&a.ok)'
$retryFetch = 'let a=await window.chessverseFetchCanvasKit(n);if(r&&t&&a.ok)'
if (!$bootstrap.Contains($retryFetch)) {
    if ([regex]::Matches($bootstrap, [regex]::Escape($wasmFetch)).Count -ne 1) {
        throw 'Review the new Flutter CanvasKit loader before packaging.'
    }
    $bootstrap = $bootstrap.Replace($wasmFetch, $retryFetch)
    [IO.File]::WriteAllText($bootstrapPath, $bootstrap)
}
node --check $bootstrapPath
if ($LASTEXITCODE -ne 0) { throw 'Invalid portal bootstrap JavaScript.' }

# The custom bootstrap embeds the Flutter loader and does not register a
# service worker. The preview does not use the rewarded-video web adapter.
$omittedFiles = @('.last_build_id', 'flutter.js', 'flutter_service_worker.js', 'coin-video.js')
$files = @(Get-ChildItem -LiteralPath $build -Recurse -File |
    Where-Object { $_.Name -notin $omittedFiles -and $_.Extension -ne '.symbols' })
$unpacked = ($files | Measure-Object Length -Sum).Sum
if ($files.Count -gt 1500 -or $unpacked -gt 250000000) {
    throw 'The web build exceeds the ZokoGames size or file-count limit.'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression
$stream = [IO.File]::Open($zip, [IO.FileMode]::Create)
$archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($build.Length + 1).Replace('\', '/')
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $relative) | Out-Null
    }
}
finally {
    $archive.Dispose()
}

Get-Item -LiteralPath $zip | Select-Object FullName, Length
Get-FileHash -LiteralPath $zip -Algorithm SHA256
