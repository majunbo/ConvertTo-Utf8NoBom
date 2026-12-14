param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    
    # 新增参数：允许自定义要转换的文件后缀，默认包含常见的文本和代码文件
    [string[]]$Extensions = @("*.txt", "*.sql", "*.csv", "*.json", "*.xml", "*.java", "*.py", "*.js", "*.html", "*.css", "*.md", "*.yml", "*.yaml", "*.properties", "*.sh", "*.bat")
)

# 强制将 .NET 的当前工作目录同步为 PowerShell 的当前目录
[System.Environment]::CurrentDirectory = (Get-Location).Path

function Convert-FileToUtf8NoBom {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath
    )

    $resolvedPath = [System.IO.Path]::GetFullPath($FilePath)
    $bytes = [System.IO.File]::ReadAllBytes($resolvedPath)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)

    # 1. UTF-8 带 BOM：去掉 BOM，内容保持不变
    if ($bytes.Length -ge 3 -and
        $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and
        $bytes[2] -eq 0xBF) {

        $content = $utf8NoBom.GetString($bytes, 3, $bytes.Length - 3)
        [System.IO.File]::WriteAllText($resolvedPath, $content, $utf8NoBom)

        Write-Host "已转换：UTF-8 BOM -> UTF-8 无 BOM：$resolvedPath" -ForegroundColor Cyan
        return
    }

    # 2. UTF-8 无 BOM：不做任何修改
    $utf8Strict = New-Object System.Text.UTF8Encoding($false, $true)

    try {
        $null = $utf8Strict.GetString($bytes)
        Write-Host "已跳过：已经是 UTF-8 无 BOM：$resolvedPath" -ForegroundColor Yellow
        return
    }
    catch {
        # 3. 不是有效 UTF-8，按 GBK/GB2312/ANSI 转换
        $gbk = [System.Text.Encoding]::GetEncoding(936)
        $content = $gbk.GetString($bytes)
        [System.IO.File]::WriteAllText($resolvedPath, $content, $utf8NoBom)

        Write-Host "已转换：GBK/ANSI -> UTF-8 无 BOM：$resolvedPath" -ForegroundColor Green
    }
}

$resolvedInputPath = [System.IO.Path]::GetFullPath($Path)

if (Test-Path -LiteralPath $resolvedInputPath -PathType Leaf) {
    # 如果传入的是单个文件，直接转换
    Convert-FileToUtf8NoBom -FilePath $resolvedInputPath
}
elseif (Test-Path -LiteralPath $resolvedInputPath -PathType Container) {
    # 如果传入的是目录，使用 -Include 递归查找指定的所有后缀文件
    Get-ChildItem -LiteralPath $resolvedInputPath -File -Include $Extensions -Recurse |
        ForEach-Object {
            Convert-FileToUtf8NoBom -FilePath $_.FullName
        }
}
else {
    Write-Error "文件或目录不存在：$resolvedInputPath"
}