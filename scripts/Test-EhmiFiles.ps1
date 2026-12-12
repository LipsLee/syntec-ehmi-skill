[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$DiskCPath,

    [Parameter(Mandatory = $true)]
    [string[]]$RelativePath,

    [switch]$AsJson,

    [string]$OutputJson
)

$ErrorActionPreference = 'Stop'

function Resolve-EhmiDiskC {
    param([string]$Path)

    $full = [IO.Path]::GetFullPath($Path).TrimEnd([char]'\', [char]'/')
    if (-not (Test-Path -LiteralPath $full -PathType Container)) {
        throw "Path does not exist or is not a directory: $Path"
    }

    if ([IO.Path]::GetFileName($full) -ieq 'DiskC') {
        return (Resolve-Path -LiteralPath $full).ProviderPath.TrimEnd([char]'\')
    }

    $child = Join-Path $full 'DiskC'
    if (Test-Path -LiteralPath $child -PathType Container) {
        return (Resolve-Path -LiteralPath $child).ProviderPath.TrimEnd([char]'\')
    }

    throw "DiskC workspace not found. Pass either the DiskC directory or its parent: $Path"
}

function Test-PathInsideRoot {
    param(
        [string]$Path,
        [string]$Root
    )

    if ($Path.Equals($Root, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $prefix = $Root.TrimEnd([char]'\') + '\'
    return $Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
}

function Add-Issue {
    param(
        [System.Collections.ArrayList]$List,
        [string]$Message
    )

    [void]$List.Add($Message)
}

$diskC = Resolve-EhmiDiskC -Path $DiskCPath
$rootResolved = (Resolve-Path -LiteralPath $diskC).ProviderPath.TrimEnd([char]'\')

$targets = @()
foreach ($relative in $RelativePath) {
    if ([string]::IsNullOrWhiteSpace($relative)) {
        continue
    }

    $pattern = $relative
    if (-not [IO.Path]::IsPathRooted($pattern)) {
        $pattern = Join-Path $rootResolved $relative
    }
    $patternFull = [IO.Path]::GetFullPath($pattern)

    $matches = @(Get-Item -Path $patternFull -Force -ErrorAction SilentlyContinue | Where-Object {
        -not $_.PSIsContainer
    })
    if ($matches.Count -eq 0) {
        throw "No file matched: $relative"
    }

    foreach ($match in $matches) {
        $resolved = (Resolve-Path -LiteralPath $match.FullName).ProviderPath
        if (-not (Test-PathInsideRoot -Path $resolved -Root $rootResolved)) {
            throw "Refusing to validate a file outside DiskC: $resolved"
        }
        $targets += $resolved
    }
}

$targets = @($targets | Sort-Object -Unique)
if ($targets.Count -eq 0) {
    throw 'No files were provided.'
}

$results = @()
$totalErrors = 0
$totalWarnings = 0

foreach ($target in $targets) {
    $errors = New-Object System.Collections.ArrayList
    $warnings = New-Object System.Collections.ArrayList
    $item = Get-Item -LiteralPath $target
    $relativeOut = $target.Substring($rootResolved.Length).TrimStart([char]'\')
    $isXml = $false
    $duplicateIds = @()
    $duplicateMessageIds = @()

    if ($item.Length -eq 0) {
        Add-Issue -List $errors -Message 'File is empty.'
    }

    $text = $null
    try {
        $bytes = [IO.File]::ReadAllBytes($target)
        $strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
        $text = $strictUtf8.GetString($bytes)
        if ($text.Length -gt 0 -and [int]$text[0] -eq 0xFEFF) {
            $text = $text.Substring(1)
        }
    }
    catch {
        Add-Issue -List $errors -Message "File is not valid UTF-8: $($_.Exception.Message)"
    }

    $xml = $null
    if ($null -ne $text -and ($item.Extension -ieq '.xml' -or $item.Extension -ieq '.scr')) {
        try {
            $xml = New-Object System.Xml.XmlDocument
            $xml.PreserveWhitespace = $true
            $xml.LoadXml($text)
            $isXml = $true
        }
        catch {
            Add-Issue -List $errors -Message "XML parse failed: $($_.Exception.Message)"
        }
    }

    if ($null -ne $xml) {
        $idMap = @{}
        foreach ($node in @($xml.SelectNodes('//*'))) {
            if ($node.LocalName -ieq 'Message') {
                continue
            }
            $id = $node.GetAttribute('ID')
            if ([string]::IsNullOrWhiteSpace($id)) {
                continue
            }
            if (-not $idMap.ContainsKey($id)) {
                $idMap[$id] = New-Object System.Collections.ArrayList
            }
            [void]$idMap[$id].Add($node.LocalName)
        }

        $duplicateIds = @($idMap.GetEnumerator() |
            Where-Object { $_.Value.Count -gt 1 } |
            ForEach-Object {
                [pscustomobject]@{
                    id    = $_.Key
                    count = $_.Value.Count
                    kinds = @($_.Value | Sort-Object -Unique)
                }
            })

        if ($duplicateIds.Count -gt 0) {
            Add-Issue -List $warnings -Message "Duplicate ID definitions in one file: $($duplicateIds.Count)."
        }

        $messageIdMap = @{}
        foreach ($node in @($xml.SelectNodes("//*[local-name()='Message']"))) {
            $messageId = $node.GetAttribute('ID')
            if ([string]::IsNullOrWhiteSpace($messageId)) {
                continue
            }
            if (-not $messageIdMap.ContainsKey($messageId)) {
                $messageIdMap[$messageId] = 0
            }
            $messageIdMap[$messageId]++
        }
        $duplicateMessageIds = @($messageIdMap.GetEnumerator() |
            Where-Object { $_.Value -gt 1 } |
            ForEach-Object {
                [pscustomobject]@{
                    id    = $_.Key
                    count = $_.Value
                }
            })
        if ($duplicateMessageIds.Count -gt 0) {
            Add-Issue -List $warnings -Message "Duplicate Message ID definitions in one file: $($duplicateMessageIds.Count)."
        }

        $actionTokens = @()
        foreach ($actionNode in @($xml.SelectNodes("//*[local-name()='Action']"))) {
            $actionName = $actionNode.GetAttribute('Name')
            if ([string]::IsNullOrWhiteSpace($actionName)) {
                $actionName = $actionNode.GetAttribute('name')
            }
            if (-not [string]::IsNullOrWhiteSpace($actionName)) {
                $actionTokens += $actionName
            }
            if (-not [string]::IsNullOrWhiteSpace($actionNode.InnerText)) {
                $actionTokens += $actionNode.InnerText.Trim()
            }
        }
        $actionText = $actionTokens -join "`n"
        $isCustomXml = $relativeOut -match '\\OCRes\\Common\\AppData\\[^\\]+\.xml$'
        $isScreenTemplateBrowser = $relativeOut -match '\\OCRes\\Screen\\[^\\]+\\Scr_[^\\]+\.xml$'

        if ($isCustomXml -and $actionText -match '(?im)^\s*ShowScreen\s*$') {
            Add-Issue -List $warnings -Message 'CustomXml uses ShowScreen; ScreenTemplate navigation should use ShowScreen, CustomXml should use CUSTOMXML_*.'
        }
        if (($isScreenTemplateBrowser -or $item.Extension -ieq '.scr') -and
            $actionText -match '(?im)CUSTOMXML_|POPUPXML_|CUSTOMATTR_') {
            Add-Issue -List $warnings -Message 'ScreenTemplate uses a CustomXml-only Action; use ShowScreen/PushAnchorScreen/PopAnchorScreen for ScreenTemplate navigation.'
        }
        if ($isScreenTemplateBrowser) {
            $siblingScr = @(Get-ChildItem -LiteralPath (Split-Path -Parent $target) -File -Filter '*.scr' -ErrorAction SilentlyContinue)
            if ($siblingScr.Count -eq 0) {
                Add-Issue -List $warnings -Message 'Scr_*.xml has no sibling .scr; confirm this is a ScreenTemplate and not an orphaned/legacy layout.'
            }
        }
        if ($item.Extension -ieq '.scr') {
            $screenNameNode = $xml.SelectSingleNode("//*[local-name()='ScreenInfo']/*[local-name()='Name']")
            if ($null -eq $screenNameNode -or [string]::IsNullOrWhiteSpace($screenNameNode.InnerText)) {
                Add-Issue -List $errors -Message '.scr has no ScreenInfo/Name; ShowScreen cannot resolve the screen name.'
            }
            $browserNode = $xml.SelectSingleNode("//*[local-name()='Browser']")
            if ($null -eq $browserNode) {
                Add-Issue -List $errors -Message '.scr has no Browser node.'
            }
            else {
                $browserName = $browserNode.GetAttribute('Name')
                if ([string]::IsNullOrWhiteSpace($browserName)) {
                    Add-Issue -List $errors -Message '.scr Browser node has no Name attribute.'
                }
                else {
                    $browserPath = Join-Path (Split-Path -Parent $target) $browserName
                    if (-not (Test-Path -LiteralPath $browserPath -PathType Leaf)) {
                        Add-Issue -List $errors -Message ".scr Browser target does not exist: $browserName"
                    }
                }
            }
        }

        $fenuNodes = @($xml.SelectNodes("//*[local-name()='Fenu']"))
        if ($fenuNodes.Count -gt 0) {
            $fenuNameGroups = @($fenuNodes | Group-Object {
                $node = $_
                $node.GetAttribute('name')
            })
            $duplicateFenuNames = @($fenuNameGroups | Where-Object {
                -not [string]::IsNullOrWhiteSpace($_.Name) -and $_.Count -gt 1
            })
            if ($duplicateFenuNames.Count -gt 0) {
                Add-Issue -List $warnings -Message "Duplicate Fenu names: $($duplicateFenuNames.Count)."
            }

            foreach ($fenu in $fenuNodes) {
                $fenuName = $fenu.GetAttribute('name')
                if ([string]::IsNullOrWhiteSpace($fenuName)) {
                    Add-Issue -List $warnings -Message 'Fenu without a name attribute.'
                }

                $positions = @{}
                $buttons = @($fenu.SelectNodes("./*[local-name()='Button']"))
                foreach ($button in $buttons) {
                    $titleNode = $button.SelectSingleNode("./*[local-name()='Title']")
                    if ($null -eq $titleNode -or [string]::IsNullOrWhiteSpace($titleNode.InnerText)) {
                        $buttonName = $button.GetAttribute('name')
                        Add-Issue -List $warnings -Message "Fenu '$fenuName' button '$buttonName' has a missing/empty Title."
                    }

                    $positionNode = $button.SelectSingleNode("./*[local-name()='Position']")
                    if ($null -eq $positionNode) {
                        continue
                    }

                    $position = 0
                    $positionText = $positionNode.InnerText.Trim()
                    if (-not [int]::TryParse($positionText, [ref]$position)) {
                        Add-Issue -List $errors -Message "Fenu '$fenuName' has a non-integer Position: $positionText"
                        continue
                    }
                    if ($position -lt 1 -or $position -gt 10) {
                        Add-Issue -List $errors -Message "Fenu '$fenuName' has out-of-range Position: $position"
                    }
                    if ($positions.ContainsKey($position)) {
                        Add-Issue -List $errors -Message "Fenu '$fenuName' has duplicate Position: $position"
                    }
                    else {
                        $positions[$position] = $true
                    }
                }
            }
        }

        $actionLists = @($xml.SelectNodes("//*[local-name()='ActionList']"))
        foreach ($actionList in $actionLists) {
            if ($item.Name -notmatch '^Backgnd(_\d+)?\.xml$') {
                Add-Issue -List $warnings -Message 'ActionList/R5998 is only effective in Backgnd.xml.'
            }
            $valueNode = $actionList.SelectSingleNode("./*[local-name()='Value']")
            if ($null -eq $valueNode) {
                Add-Issue -List $errors -Message 'ActionList is missing Value.'
                continue
            }
            $actionValue = 0
            if (-not [int]::TryParse($valueNode.InnerText.Trim(), [ref]$actionValue) -or $actionValue -le 0) {
                Add-Issue -List $errors -Message "ActionList Value must be a positive integer: $($valueNode.InnerText.Trim())"
            }
        }

        $cycles = @($xml.SelectNodes("//*[local-name()='Cycle']"))
        if ($cycles.Count -gt 0) {
            $cycleNames = @($cycles | ForEach-Object { $_.GetAttribute('name') } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
            $duplicateCycles = @($cycleNames | Group-Object | Where-Object { $_.Count -gt 1 })
            if ($duplicateCycles.Count -gt 0) {
                Add-Issue -List $warnings -Message "Duplicate XMLDB Cycle names: $($duplicateCycles.Count)."
            }
            foreach ($cycle in $cycles) {
                foreach ($field in @($cycle.SelectNodes("./*[local-name()='Field']"))) {
                    $formatNode = $field.SelectSingleNode("./*[local-name()='InputFormat']")
                    $lengthNode = $field.SelectSingleNode("./*[local-name()='Length']")
                    if ($null -ne $formatNode -and $formatNode.InnerText.Trim() -ieq 'String' -and $null -eq $lengthNode) {
                        $fieldName = ''
                        $nameNode = $field.SelectSingleNode("./*[local-name()='Name']")
                        if ($null -ne $nameNode) {
                            $fieldName = $nameNode.InnerText.Trim()
                        }
                        Add-Issue -List $warnings -Message "XMLDB string field '$fieldName' is missing Length."
                    }
                }
            }
            if ($relativeOut -match '\\Common\\Schema\\' -and $item.Name -notmatch '^TMP' -and
                @($cycleNames | Where-Object { $_ -match '^CustomXMLDBData([2-5])?$' }).Count -eq 0) {
                Add-Issue -List $warnings -Message 'Schema file has no Cycle named CustomXMLDBData/CustomXMLDBData2-5 (required by eHMI CUSTOMFILE actions).'
            }
        }

        if ($item.Name -ieq 'SyntecKeyBoard.xml') {
            $componentNames = @{}
            foreach ($node in @($xml.SelectNodes('//*'))) {
                $attributeName = $node.GetAttribute('Name')
                if ([string]::IsNullOrWhiteSpace($attributeName)) {
                    $attributeName = $node.GetAttribute('name')
                }
                if (-not [string]::IsNullOrWhiteSpace($attributeName)) {
                    $componentNames[$attributeName] = $true
                }
                $nameNode = $node.SelectSingleNode("./*[local-name()='Name']")
                if ($null -ne $nameNode -and -not [string]::IsNullOrWhiteSpace($nameNode.InnerText)) {
                    $componentNames[$nameNode.InnerText.Trim()] = $true
                }
            }
            if (-not $componentNames.ContainsKey('SYNTECKEYBOARDVALUE')) {
                Add-Issue -List $warnings -Message 'SyntecKeyBoard.xml is missing SYNTECKEYBOARDVALUE.'
            }
            if (-not $componentNames.ContainsKey('SYNTECKEYBOARDRANGEHINT')) {
                Add-Issue -List $warnings -Message 'SyntecKeyBoard.xml is missing SYNTECKEYBOARDRANGEHINT (optional but recommended).'
            }
        }
    }

    $status = 'pass'
    if ($errors.Count -gt 0) {
        $status = 'fail'
    }
    elseif ($warnings.Count -gt 0) {
        $status = 'warn'
    }

    $totalErrors += $errors.Count
    $totalWarnings += $warnings.Count

    $results += [pscustomobject]@{
        path         = $target
        relativePath = $relativeOut
        extension    = $item.Extension
        length       = $item.Length
        modified     = $item.LastWriteTime.ToString('o')
        xmlParsed    = $isXml
        status       = $status
        duplicateIds = $duplicateIds
        duplicateMessageIds = $duplicateMessageIds
        errors       = @($errors)
        warnings     = @($warnings)
    }
}

$overallStatus = 'pass'
if ($totalErrors -gt 0) {
    $overallStatus = 'fail'
}
elseif ($totalWarnings -gt 0) {
    $overallStatus = 'warn'
}

$report = [pscustomobject]@{
    schema      = 'syntec-ehmi-validation/v1'
    checkedAt   = (Get-Date).ToString('o')
    diskC       = $rootResolved
    status      = $overallStatus
    fileCount   = $results.Count
    errorCount  = $totalErrors
    warningCount = $totalWarnings
    files       = $results
}

$json = $report | ConvertTo-Json -Depth 10
if (-not [string]::IsNullOrWhiteSpace($OutputJson)) {
    $outputFull = [IO.Path]::GetFullPath($OutputJson)
    $outputDir = Split-Path -Parent $outputFull
    if (-not (Test-Path -LiteralPath $outputDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }
    [IO.File]::WriteAllText($outputFull, $json, (New-Object System.Text.UTF8Encoding($false)))
}

if ($AsJson) {
    Write-Output $json
}
else {
    Write-Output $report
}

if ($totalErrors -gt 0) {
    exit 1
}

