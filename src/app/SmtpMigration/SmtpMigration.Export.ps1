# =============================================================================
# Report files without Office: Excel (.xlsx), Word (.docx) and PDF, written by the
# app itself, so they work on a server with nothing installed. Files only.
#
# Each writer takes the same table: -Headings (text per column), -Rows (one array
# of text per row) and -Classes (good, bad, warn, muted or '' per row, for the
# coloured mark), plus -Title, -Organization and -Meta (one line under the title).
# =============================================================================

function ConvertTo-MigXmlText {
    # Text that is safe inside an XML element: escaped, with characters XML does not allow removed.
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $clean = [regex]::Replace($Text, '[^\u0009\u000A\u000D\u0020-\uD7FF\uE000-\uFFFD]', '')
    return [System.Security.SecurityElement]::Escape($clean)
}

function Write-MigZipFile {
    # Writes a zip from an ordered list of @{ Name; Text } parts (UTF-8, no byte order mark).
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][object[]]$Parts)
    try {
        Add-Type -AssemblyName System.IO.Compression -ErrorAction Stop
        Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
    }
    catch { throw 'This format needs .NET Framework 4.5 or later on this computer. Choose the web page or CSV instead.' }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $file = [System.IO.File]::Open($Path, [System.IO.FileMode]::Create, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    try {
        $zip = New-Object System.IO.Compression.ZipArchive($file, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($part in $Parts) {
                $entry = $zip.CreateEntry([string]$part.Name)
                $stream = $entry.Open()
                try {
                    $bytes = $utf8.GetBytes([string]$part.Text)
                    $stream.Write($bytes, 0, $bytes.Length)
                }
                finally { $stream.Dispose() }
            }
        }
        finally { $zip.Dispose() }
    }
    finally { $file.Dispose() }
}

function ConvertTo-MigXlsxColumnName {
    # 1 -> A, 27 -> AA.
    param([int]$Number)
    $name = ''
    while ($Number -gt 0) {
        $rest = ($Number - 1) % 26
        $name = [string][char](65 + $rest) + $name
        $Number = [int][Math]::Floor(($Number - 1) / 26)
    }
    return $name
}

function Write-MigXlsxFile {
    <#
        An Excel workbook: the table on the first sheet (headings in row 1, frozen, with filter
        buttons), and what the report is on a second sheet. Every cell is stored as text, so a
        value that starts with = is never run as a formula.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Title, [string]$Organization, [string]$Meta,
        [string[]]$Headings, [object[]]$Rows,
        [hashtable]$GroupSheet, [switch]$SheetOnly
    )
    $x = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    $cellText = {
        param([string]$Ref, [string]$Text, [int]$Style)
        if ($Text.Length -gt 32000) { $Text = $Text.Substring(0, 32000) }
        $styleAttr = ''
        if ($Style) { $styleAttr = ' s="' + $Style + '"' }
        return '<c r="' + $Ref + '" t="inlineStr"' + $styleAttr + '><is><t xml:space="preserve">' + (ConvertTo-MigXmlText $Text) + '</t></is></c>'
    }
    $review = $SheetOnly -or $null -ne $GroupSheet
    # Excel protection flags prohibit the named operation when set to 1.
    $protection = '<sheetProtection sheet="1" objects="1" scenarios="1" selectLockedCells="1" selectUnlockedCells="0" autoFilter="0"/>'
    $headerRow = 1
    if ($review) { $headerRow = 5 }
    $count = @($Headings).Count
    $widths = New-Object 'System.Collections.Generic.List[int]'
    for ($c = 0; $c -lt $count; $c++) { $widths.Add([Math]::Min(60, [Math]::Max(8, ([string]$Headings[$c]).Length + 4))) }
    $sb = New-Object System.Text.StringBuilder
    if ($review) {
        $caption = $(if ($SheetOnly) { 'Groups Review' } else { 'Users Review' })
        foreach ($band in @(@(1,$caption,2,36),@(2,$Meta,3,27),@(3,'Edit the gold columns. Choose Yes or No for each proposal. Use Client Notes for exceptions.',3,27))) {
            [void]$sb.Append(('<row r="{0}" ht="{1}" customHeight="1">{2}</row>' -f $band[0],$band[3],(& $cellText ('A'+$band[0]) $band[1] $band[2])))
        }
    }
    if ($review) {
        # Keep the import headings on row 5. Row 4 groups related columns for the reader.
        $sections = if ($SheetOnly) {
            @(@('A','B','Client decisions',8),@('C','F','Group and email change',9),@('G','K','Discovery and exceptions',10))
        } else {
            @(@('A','C','Client decisions',8),@('D','H','Account and proposed changes',9),@('I','Q','Discovery and exceptions',10))
        }
        $sectionMerges = ''
        [void]$sb.Append('<row r="4" ht="24" customHeight="1">')
        foreach ($section in $sections) {
            [void]$sb.Append((& $cellText ($section[0]+'4') $section[2] $section[3]))
            $sectionMerges += '<mergeCell ref="'+$section[0]+'4:'+$section[1]+'4"/>'
        }
        [void]$sb.Append('</row>')
    }
    if ($review) { [void]$sb.Append('<row r="5" ht="29" customHeight="1">') }
    else { [void]$sb.Append('<row r="1">') }
    for ($c = 0; $c -lt $count; $c++) { [void]$sb.Append((& $cellText "$(ConvertTo-MigXlsxColumnName ($c + 1))$headerRow" ([string]$Headings[$c]) 1)) }
    [void]$sb.Append('</row>')
    $n = $headerRow
    foreach ($row in @($Rows)) {
        $n++
        [void]$sb.Append("<row r=`"$n`">")
        for ($c = 0; $c -lt $count; $c++) {
            $v = [string]@($row)[$c]
            $style = 0
            if ($review) {
                $style = $(if ($n % 2) { 5 } else { 4 })
                if ($Headings[$c] -eq 'Client Notes' -or
                    ($Headings[$c] -in @('Email Domain Update','UPN Update') -and $v -ne 'N/A')) { $style = 12 }
                elseif ($Headings[$c] -like 'Proposed*' -and $v) { $style = 7 }
                elseif ($Headings[$c] -eq 'Review Notes' -and $v) { $style = 11 }
            }
            if ($v -eq '' -and -not $style) { continue }
            if ($v.Length + 2 -gt $widths[$c]) { $widths[$c] = [Math]::Min(60, $v.Length + 2) }
            [void]$sb.Append((& $cellText "$(ConvertTo-MigXlsxColumnName ($c + 1))$n" $v $style))
        }
        [void]$sb.Append('</row>')
    }
    if ($review) {
        for ($c = 0; $c -lt $count; $c++) {
            if ($Headings[$c] -eq 'Client Notes') { $widths[$c] = 32 }
            elseif ($Headings[$c] -like '*Update') { $widths[$c] = [Math]::Max(18,$widths[$c]) }
        }
    }
    $cols = New-Object System.Text.StringBuilder
    for ($c = 0; $c -lt $count; $c++) { [void]$cols.Append("<col min=`"$($c + 1)`" max=`"$($c + 1)`" width=`"$($widths[$c])`" customWidth=`"1`"/>") }
    $last = "$(ConvertTo-MigXlsxColumnName ([Math]::Max(1, $count)))$n"
    $sheet1 = $x + '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' +
        '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>' +
        "<cols>$($cols.ToString())</cols><sheetData>$($sb.ToString())</sheetData><autoFilter ref=`"A1:$last`"/></worksheet>"

    if ($review) {
        $edge = ConvertTo-MigXlsxColumnName $count
        $merges = '<mergeCells count="6"><mergeCell ref="A1:'+ $edge +'1"/><mergeCell ref="A2:'+ $edge +'2"/><mergeCell ref="A3:'+ $edge +'3"/>'+ $sectionMerges +'</mergeCells>'
        $sheet1 = $sheet1.Replace('</sheetData>', '</sheetData>'+ $protection)
        $tabColor = if ($SheetOnly) { 'FF69478A' } else { 'FF16756B' }
        $sheet1 = $sheet1.Replace('<sheetViews>', '<sheetPr><tabColor rgb="'+$tabColor+'"/></sheetPr><sheetViews>')
        $sheet1 = $sheet1.Replace('ySplit="1" topLeftCell="A2"', 'xSplit="3" ySplit="5" topLeftCell="D6"').Replace('activePane="bottomLeft"', 'activePane="bottomRight"').Replace('ref="A1:', 'ref="A5:').Replace('</worksheet>', $merges + '</worksheet>').Replace('<sheetView workbookViewId="0">','<sheetView workbookViewId="0" showGridLines="0">')
    }
    if ($review -and $n -gt $headerRow) {
        $validation = ''
        $conditional = ''
        foreach ($heading in @('Email Domain Update','UPN Update')) {
            $index = [array]::IndexOf($Headings,$heading)
            if ($index -lt 0) { continue }
            $column = ConvertTo-MigXlsxColumnName ($index + 1)
            $conditional += '<conditionalFormatting sqref="'+$column+'6:'+$column+$n+'">'
            $j = 0
            foreach ($state in @('Yes','No','Needs Review','N/A')) {
                $conditional += '<cfRule type="cellIs" dxfId="'+$j+'" priority="'+(1 + $index * 4 + $j)+'" operator="equal"><formula>"'+$state+'"</formula></cfRule>'
                $j++
            }
            $conditional += '</conditionalFormatting>'
            $validation += '<dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="' + $column + '6:' + $column + $n + '"><formula1>"Yes,No,Needs Review,N/A"</formula1></dataValidation>'
        }
        $sheet1 = $sheet1.Replace('</worksheet>', $conditional + '<dataValidations>' + $validation + '</dataValidations></worksheet>')
    }
    if ($SheetOnly) { return $sheet1 }

    $about = New-Object System.Text.StringBuilder
    $line = 0
    foreach ($pair in @(@('Report', $Title), @('Organization', $Organization), @('Details', $Meta), @('Made with', 'SMTP Migration Utility'))) {
        if (-not [string]$pair[1]) { continue }
        $line++
        $labelCell = & $cellText ('A' + $line) ([string]$pair[0]) 1
        $valueCell = & $cellText ('B' + $line) ([string]$pair[1]) 0
        [void]$about.Append('<row r="' + $line + '">' + $labelCell + $valueCell + '</row>')
    }
    $sheet2 = $x + '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><cols><col min="1" max="1" width="16" customWidth="1"/><col min="2" max="2" width="90" customWidth="1"/></cols>' +
        "<sheetData>$($about.ToString())</sheetData></worksheet>"

    $styles = $x + '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' +
        '<fonts count="2"><font><sz val="10"/><name val="Segoe UI"/></font><font><b/><sz val="10"/><name val="Segoe UI"/></font></fonts>' +
        '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFEEF1F6"/><bgColor indexed="64"/></patternFill></fill></fills>' +
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' +
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
        '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/></cellXfs>' +
        '</styleSheet>'
    $parts = @(
        @{ Name = '[Content_Types].xml'; Text = $x + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>' },
        @{ Name = '_rels/.rels'; Text = $x + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>' },
        @{ Name = 'xl/workbook.xml'; Text = $x + '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Report" sheetId="1" r:id="rId1"/><sheet name="About" sheetId="2" r:id="rId2"/></sheets></workbook>' },
        @{ Name = 'xl/_rels/workbook.xml.rels'; Text = $x + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>' },
        @{ Name = 'xl/styles.xml'; Text = $styles },
        @{ Name = 'xl/worksheets/sheet1.xml'; Text = $sheet1 },
        @{ Name = 'xl/worksheets/sheet2.xml'; Text = $sheet2 }
    )
    if ($GroupSheet) {
        $groupXml = Write-MigXlsxFile -Path $Path -Meta $Meta -Headings $GroupSheet.Headings -Rows $GroupSheet.Rows -SheetOnly
        $summary = New-Object Text.StringBuilder
        $addSummaryRow = {
            param($Number,$Cells,$Height)
            [void]$summary.Append(('<row r="{0}" ht="{1}" customHeight="1">{2}</row>' -f $Number,$Height,($Cells -join '')))
        }
        & $addSummaryRow 1 (& $cellText 'A1' 'Domain Migration | Client Review' 2) 42
        & $addSummaryRow 2 (& $cellText 'A2' $Meta 3) 32
        & $addSummaryRow 4 @((& $cellText 'A4' 'Source inventory' 1),(& $cellText 'B4' 'Recipients' 1),(& $cellText 'D4' 'Client decision' 1),(& $cellText 'E4' 'Email address' 1),(& $cellText 'F4' 'Sign-in name' 1)) 30
        $labels = @('Users','Groups','Total recipients','Managed in AD','Cloud only')
        $adCount = @($Rows | Where-Object { $_[8] -eq 'Active Directory' }).Count + @($GroupSheet.Rows | Where-Object { $_[6] -eq 'Active Directory' }).Count
        $total = $Rows.Count + $GroupSheet.Rows.Count
        $totals = @($Rows.Count,$GroupSheet.Rows.Count,$total,$adCount,($total-$adCount))
        $choices = @('Yes','No','Needs Review','N/A')
        for ($i=0; $i -lt $labels.Count; $i++) {
            $n = 5 + $i
            $cells = @((& $cellText "A$n" $labels[$i] 4),('<c r="B{0}" s="7"><v>{1}</v></c>' -f $n,$totals[$i]))
            if ($i -lt $choices.Count) {
                $cells += & $cellText "D$n" $choices[$i] 6
                $cells += '<c r="E'+$n+'" s="4"><f>COUNTIF(&apos;Users Review&apos;!A:A,D'+$n+')+COUNTIF(&apos;Groups Review&apos;!A:A,D'+$n+')</f></c>'
                $cells += '<c r="F'+$n+'" s="4"><f>COUNTIF(&apos;Users Review&apos;!B:B,D'+$n+')</f></c>'
            }
            & $addSummaryRow $n $cells 24
        }
        & $addSummaryRow 11 (& $cellText 'A11' 'Completing your review' 1) 30
        & $addSummaryRow 12 (& $cellText 'A12' '1. Open Users Review. Review each proposed email address and sign-in name separately.' 4) 29
        & $addSummaryRow 13 (& $cellText 'A13' '2. Open Groups Review. Choose Yes or No for each proposed group email change.' 5) 29
        & $addSummaryRow 14 (& $cellText 'A14' '3. Explain exceptions in Client Notes. Save the workbook and return it to your migration contact.' 4) 29
        & $addSummaryRow 16 (& $cellText 'A16' 'Review progress' 8) 26
        & $addSummaryRow 17 @((& $cellText 'A17' 'Email decisions remaining' 4),('<c r="B17" s="6"><f>E7</f></c>'),(& $cellText 'D17' 'Sign-in decisions remaining' 4),('<c r="E17" s="6"><f>F7</f></c>')) 26
        & $addSummaryRow 18 @((& $cellText 'A18' 'Users with review notes' 4),('<c r="B18" s="11"><f>COUNTIF(&apos;Users Review&apos;!O6:O1048576,"?*")</f></c>'),(& $cellText 'D18' 'Groups with review notes' 4),('<c r="E18" s="11"><f>COUNTIF(&apos;Groups Review&apos;!I6:I1048576,"?*")</f></c>')) 26
        & $addSummaryRow 20 (& $cellText 'A20' 'Open a review sheet' 9) 26
        & $addSummaryRow 21 @((& $cellText 'A21' 'Open Users Review' 9),(& $cellText 'D21' 'Open Groups Review' 10)) 30
        $links = '<hyperlinks><hyperlink ref="A21" location="&apos;Users Review&apos;!A5" display="Open Users Review"/><hyperlink ref="D21" location="&apos;Groups Review&apos;!A5" display="Open Groups Review"/></hyperlinks>'
        $parts[6].Text = $x + '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetPr><tabColor rgb="FF203864"/></sheetPr><sheetViews><sheetView showGridLines="0" workbookViewId="0"/></sheetViews><cols><col min="1" max="1" width="28" customWidth="1"/><col min="2" max="2" width="18" customWidth="1"/><col min="3" max="3" width="4" customWidth="1"/><col min="4" max="6" width="29" customWidth="1"/></cols><sheetData>'+ $summary.ToString() +'</sheetData><mergeCells count="10"><mergeCell ref="A16:F16"/><mergeCell ref="A20:F20"/><mergeCell ref="A21:B21"/><mergeCell ref="D21:F21"/><mergeCell ref="A1:F1"/><mergeCell ref="A2:F2"/><mergeCell ref="A11:F11"/><mergeCell ref="A12:F12"/><mergeCell ref="A13:F13"/><mergeCell ref="A14:F14"/></mergeCells>'+ $links +'</worksheet>'
        $parts[6].Text = $parts[6].Text.Replace('</sheetData>', '</sheetData>'+ $protection)
        $parts[2].Text = $parts[2].Text.Replace('<sheet name="Report" sheetId="1" r:id="rId1"/><sheet name="About" sheetId="2" r:id="rId2"/>','<sheet name="Project Review Summary" sheetId="2" r:id="rId2"/><sheet name="Report" sheetId="1" r:id="rId1"/>')
        $fonts = '<fonts count="3"><font><sz val="11"/><name val="Calibri"/><color rgb="FF20354D"/></font><font><b/><sz val="11"/><name val="Calibri"/><color rgb="FFFFFFFF"/></font><font><b/><sz val="19"/><name val="Calibri"/><color rgb="FFFFFFFF"/></font></fonts>'
        $fills = '<fills count="12"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
        foreach ($color in @('183653','176D75','F1F5F9','FFFFFF','FFF1BE','DBF1EC','926010','147369','674887','FCE1D8')) {
            $fills += '<fill><patternFill patternType="solid"><fgColor rgb="FF'+$color+'"/><bgColor indexed="64"/></patternFill></fill>'
        }
        $formats = '<cellXfs count="13">'
        foreach ($pair in @(@(0,0),@(1,3),@(2,2),@(1,2),@(0,5),@(0,4),@(0,6),@(0,7),@(1,8),@(1,9),@(1,10),@(0,11))) {
            $formats += '<xf numFmtId="0" fontId="'+$pair[0]+'" fillId="'+$pair[1]+'" borderId="0" xfId="0" applyFill="1" applyFont="1" applyAlignment="1"><alignment vertical="center"/></xf>'
        }
        # Style 12 applies only to editable review inputs. Summary cells reuse the locked gold fill.
        $formats += '<xf numFmtId="0" fontId="0" fillId="6" borderId="0" xfId="0" applyFill="1" applyAlignment="1" applyProtection="1"><alignment vertical="center"/><protection locked="0"/></xf>'
        $parts[4].Text = ($styles -replace '<fonts.*?</fonts>',$fonts -replace '<fills.*?</fills>',($fills+'</fills>') -replace '<cellXfs.*?</cellXfs>',($formats+'</cellXfs>'))
        $dxfs = '<dxfs count="4">'
        foreach ($color in @('C6E9D5','F7D8D5','FFE39C','E6EAF0')) {
            $dxfs += '<dxf><fill><patternFill patternType="solid"><fgColor rgb="FF'+$color+'"/><bgColor rgb="FF'+$color+'"/></patternFill></fill></dxf>'
        }
        $parts[4].Text = $parts[4].Text.Replace('</styleSheet>', $dxfs + '</dxfs></styleSheet>')
        $parts[0].Text = $parts[0].Text.Replace('</Types>', '<Override PartName="/xl/worksheets/sheet3.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>')
        $parts[2].Text = $parts[2].Text.Replace('name="Report"', 'name="Users Review"').Replace('</sheets>', '<sheet name="Groups Review" sheetId="3" r:id="rId4"/></sheets>')
        $parts[3].Text = $parts[3].Text.Replace('</Relationships>', '<Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet3.xml"/></Relationships>')
        $parts += @{ Name = 'xl/worksheets/sheet3.xml'; Text = $groupXml }
    }
    Write-MigZipFile -Path $Path -Parts $parts
}

function Write-MigDocxFile {
    # A Word document: the title, one line of details and the table, on landscape pages with
    # the heading row repeated on every page.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Title, [string]$Organization, [string]$Meta,
        [string[]]$Headings, [object[]]$Rows, [string[]]$Classes
    )
    $x = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    $fills = @{ good = 'E3F4EA'; bad = 'FCE6E5'; warn = 'FFF3DC'; muted = 'EEF1F6' }
    $para = {
        param([string]$Text, [int]$Size, [switch]$Bold, [string]$Color)
        $look = ''
        if ($Bold) { $look += '<w:b/>' }
        if ($Color) { $look += '<w:color w:val="' + $Color + '"/>' }
        return '<w:p><w:pPr><w:spacing w:after="60"/></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI" w:cs="Segoe UI"/>' + $look + '<w:sz w:val="' + $Size + '"/></w:rPr><w:t xml:space="preserve">' + (ConvertTo-MigXmlText $Text) + '</w:t></w:r></w:p>'
    }
    $cell = {
        param([string]$Text, [switch]$Bold, [string]$Fill)
        $shade = ''
        if ($Fill) { $shade = '<w:shd w:val="clear" w:color="auto" w:fill="' + $Fill + '"/>' }
        $weight = ''
        if ($Bold) { $weight = '<w:b/>' }
        return '<w:tc><w:tcPr>' + $shade + '</w:tcPr><w:p><w:pPr><w:spacing w:after="0"/></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI" w:cs="Segoe UI"/>' + $weight + '<w:sz w:val="15"/></w:rPr><w:t xml:space="preserve">' + (ConvertTo-MigXmlText $Text) + '</w:t></w:r></w:p></w:tc>'
    }
    $count = [Math]::Max(1, @($Headings).Count)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append($x)
    [void]$sb.Append('<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>')
    if ($Organization) { [void]$sb.Append((& $para $Organization 22 -Bold -Color '2B5FD9')) }
    [void]$sb.Append((& $para $Title 36 -Bold))
    if ($Meta) { [void]$sb.Append((& $para $Meta 18 -Color '5B6577')) }
    [void]$sb.Append('<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblBorders>')
    foreach ($edge in @('top', 'left', 'bottom', 'right', 'insideH', 'insideV')) { [void]$sb.Append("<w:$edge w:val=`"single`" w:sz=`"4`" w:space=`"0`" w:color=`"D9DEE7`"/>") }
    [void]$sb.Append('</w:tblBorders><w:tblCellMar><w:left w:w="70" w:type="dxa"/><w:right w:w="70" w:type="dxa"/></w:tblCellMar></w:tblPr><w:tblGrid>')
    $gridWidth = [int][Math]::Floor(15398 / $count)
    for ($c = 0; $c -lt $count; $c++) { [void]$sb.Append("<w:gridCol w:w=`"$gridWidth`"/>") }
    [void]$sb.Append('</w:tblGrid><w:tr><w:trPr><w:tblHeader/></w:trPr>')
    for ($c = 0; $c -lt $count; $c++) { [void]$sb.Append((& $cell ([string]@($Headings)[$c]) -Bold -Fill 'EEF1F6')) }
    [void]$sb.Append('</w:tr>')
    $n = 0
    foreach ($row in @($Rows)) {
        $class = ''
        if ($Classes -and $n -lt $Classes.Count) { $class = [string]$Classes[$n] }
        $n++
        [void]$sb.Append('<w:tr><w:trPr><w:cantSplit/></w:trPr>')
        for ($c = 0; $c -lt $count; $c++) {
            $fill = ''
            if ($c -eq 0 -and $class -and $fills.ContainsKey($class)) { $fill = $fills[$class] }
            [void]$sb.Append((& $cell ([string]@($row)[$c]) -Fill $fill))
        }
        [void]$sb.Append('</w:tr>')
    }
    [void]$sb.Append('</w:tbl>')
    [void]$sb.Append((& $para 'SMTP Migration Utility' 16 -Color '5B6577'))
    [void]$sb.Append('<w:sectPr><w:pgSz w:w="16838" w:h="11906" w:orient="landscape"/><w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" w:header="360" w:footer="360" w:gutter="0"/></w:sectPr></w:body></w:document>')
    $parts = @(
        @{ Name = '[Content_Types].xml'; Text = $x + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>' },
        @{ Name = '_rels/.rels'; Text = $x + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>' },
        @{ Name = 'word/document.xml'; Text = $sb.ToString() }
    )
    Write-MigZipFile -Path $Path -Parts $parts
}

function Split-MigPdfText {
    # Breaks text into lines of at most -Width characters, at spaces where it can.
    param([AllowEmptyString()][string]$Text, [int]$Width)
    if ($Width -lt 1) { $Width = 1 }
    $lines = New-Object System.Collections.Generic.List[string]
    $current = ''
    foreach ($word in ([string]$Text).Split(' ')) {
        $w = $word
        while ($w.Length -gt $Width) {
            if ($current) { $lines.Add($current); $current = '' }
            $lines.Add($w.Substring(0, $Width))
            $w = $w.Substring($Width)
        }
        if (-not $current) { $current = $w }
        elseif (($current.Length + 1 + $w.Length) -le $Width) { $current = "$current $w" }
        else { $lines.Add($current); $current = $w }
    }
    if ($current -or $lines.Count -eq 0) { $lines.Add($current) }
    return $lines.ToArray()
}

function Write-MigPdfFile {
    <#
        A PDF written directly (no printer driver, no Office): landscape A4, the table in a
        fixed-width font so columns line up, the heading row on every page, a coloured mark per
        row and page numbers. Characters outside Western European (Windows-1252) print as "?".
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Title, [string]$Organization, [string]$Meta,
        [string[]]$Headings, [object[]]$Rows, [string[]]$Classes
    )
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $enc = [System.Text.Encoding]::GetEncoding(1252)
    $num = { param($n) return ([double]$n).ToString('0.##', $inv) }
    $pdfText = {
        # Text as a PDF string: one byte per character, with the three special characters escaped.
        param([string]$s)
        $s = [regex]::Replace([string]$s, '[\x00-\x1F\x7F]', ' ')
        $s = $enc.GetString($enc.GetBytes($s))
        return '(' + $s.Replace('\', '\\').Replace('(', '\(').Replace(')', '\)') + ')'
    }
    $pageW = 842.0; $pageH = 595.0; $margin = 28.0
    $size = 7.0; $charW = $size * 0.6; $lead = 8.6
    $maxChars = [int][Math]::Floor(($pageW - 2 * $margin - 6) / $charW)
    $count = [Math]::Max(1, @($Headings).Count)

    # Column widths in characters: as wide as the content needs (up to 48), shrunk to fit the page.
    $want = New-Object 'System.Collections.Generic.List[int]'
    for ($c = 0; $c -lt $count; $c++) { $want.Add([Math]::Max(4, ([string]@($Headings)[$c]).Length)) }
    foreach ($row in @($Rows)) {
        for ($c = 0; $c -lt $count; $c++) {
            $len = ([string]@($row)[$c]).Length
            if ($len -gt $want[$c]) { $want[$c] = [Math]::Min(48, $len) }
        }
    }
    $gap = 2
    $room = $maxChars - ($gap * ($count - 1))
    $sum = 0
    foreach ($w in $want) { $sum += $w }
    if ($sum -gt $room -and $sum -gt 0) {
        $scaled = New-Object 'System.Collections.Generic.List[int]'
        foreach ($w in $want) { $scaled.Add([Math]::Max(3, [int][Math]::Floor($w * $room / $sum))) }
        $want = $scaled
    }
    $starts = New-Object 'System.Collections.Generic.List[int]'
    $at = 0
    foreach ($w in $want) { $starts.Add($at); $at += $w + $gap }

    $colours = @{ good = '0.118 0.498 0.31'; bad = '0.761 0.192 0.169'; warn = '0.541 0.353 0.031'; muted = '0.604 0.639 0.69' }
    $pages = New-Object System.Collections.Generic.List[object]
    $page = $null
    $y = 0.0
    $left = $margin + 6
    $newPage = {
        $sb = New-Object System.Text.StringBuilder
        $pages.Add($sb)
        $top = $pageH - $margin
        if ($pages.Count -eq 1) {
            if ($Organization) { [void]$sb.Append("0.169 0.373 0.851 rg BT /F4 10 Tf 1 0 0 1 $(& $num $margin) $(& $num ($top - 10)) Tm $(& $pdfText $Organization) Tj ET 0 g`n"); $top -= 16 }
            [void]$sb.Append("BT /F4 15 Tf 1 0 0 1 $(& $num $margin) $(& $num ($top - 14)) Tm $(& $pdfText $Title) Tj ET`n"); $top -= 22
            if ($Meta) { [void]$sb.Append("0.357 0.396 0.467 rg BT /F3 8.5 Tf 1 0 0 1 $(& $num $margin) $(& $num ($top - 9)) Tm $(& $pdfText $Meta) Tj ET 0 g`n"); $top -= 16 }
            $top -= 4
        }
        # Heading row: a grey band, bold text, wrapped like any other row.
        $headLines = 1
        $wrapped = @()
        for ($c = 0; $c -lt $count; $c++) {
            $w = @(Split-MigPdfText -Text ([string]@($Headings)[$c]) -Width $want[$c])
            $wrapped += , $w
            if ($w.Count -gt $headLines) { $headLines = $w.Count }
        }
        $bandH = ($headLines * $lead) + 5
        [void]$sb.Append("0.933 0.945 0.965 rg $(& $num $margin) $(& $num ($top - $bandH)) $(& $num ($pageW - 2 * $margin)) $(& $num $bandH) re f 0 g`n")
        for ($c = 0; $c -lt $count; $c++) {
            for ($l = 0; $l -lt $wrapped[$c].Count; $l++) {
                [void]$sb.Append("BT /F2 $(& $num $size) Tf 1 0 0 1 $(& $num ($left + $starts[$c] * $charW)) $(& $num ($top - 8 - $l * $lead)) Tm $(& $pdfText $wrapped[$c][$l]) Tj ET`n")
            }
        }
        return ($top - $bandH - 3)
    }
    $y = & $newPage
    $page = $pages[$pages.Count - 1]
    $n = 0
    foreach ($row in @($Rows)) {
        $class = ''
        if ($Classes -and $n -lt $Classes.Count) { $class = [string]$Classes[$n] }
        $n++
        $cells = @()
        $lines = 1
        for ($c = 0; $c -lt $count; $c++) {
            $w = @(Split-MigPdfText -Text ([regex]::Replace([string]@($row)[$c], '\s+', ' ')) -Width $want[$c])
            if ($w.Count -gt 12) { $w = @($w[0..10]) + @('...') }
            $cells += , $w
            if ($w.Count -gt $lines) { $lines = $w.Count }
        }
        $rowH = ($lines * $lead) + 3
        if (($y - $rowH) -lt ($margin + 14)) { $y = & $newPage; $page = $pages[$pages.Count - 1] }
        if ($class -and $colours.ContainsKey($class)) { [void]$page.Append("$($colours[$class]) rg $(& $num $margin) $(& $num ($y - $rowH + 2)) 2.5 $(& $num ($rowH - 3)) re f 0 g`n") }
        for ($c = 0; $c -lt $count; $c++) {
            for ($l = 0; $l -lt $cells[$c].Count; $l++) {
                if (-not $cells[$c][$l]) { continue }
                [void]$page.Append("BT /F1 $(& $num $size) Tf 1 0 0 1 $(& $num ($left + $starts[$c] * $charW)) $(& $num ($y - 7 - $l * $lead)) Tm $(& $pdfText $cells[$c][$l]) Tj ET`n")
            }
        }
        $y -= $rowH
        [void]$page.Append("0.851 0.871 0.906 RG 0.4 w $(& $num $margin) $(& $num ($y + 1)) m $(& $num ($pageW - $margin)) $(& $num ($y + 1)) l S`n")
    }
    for ($p = 0; $p -lt $pages.Count; $p++) {
        [void]$pages[$p].Append("0.357 0.396 0.467 rg BT /F3 7.5 Tf 1 0 0 1 $(& $num $margin) $(& $num ($margin - 10)) Tm $(& $pdfText "SMTP Migration Utility    Page $($p + 1) of $($pages.Count)") Tj ET 0 g`n")
    }

    # The file: catalog, page tree, four standard fonts, then a page and its content per page.
    $out = New-Object System.IO.MemoryStream
    $offsets = New-Object 'System.Collections.Generic.List[long]'
    $write = { param([string]$s) $b = $enc.GetBytes($s); $out.Write($b, 0, $b.Length) }
    $object = { param([int]$Id, [string]$Body) $offsets.Add($out.Position); & $write "$Id 0 obj`n$Body`nendobj`n" }
    & $write "%PDF-1.4`n"
    $kids = @()
    for ($p = 0; $p -lt $pages.Count; $p++) { $kids += "$(7 + 2 * $p) 0 R" }
    & $object 1 '<< /Type /Catalog /Pages 2 0 R >>'
    & $object 2 "<< /Type /Pages /Kids [$($kids -join ' ')] /Count $($pages.Count) >>"
    & $object 3 '<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>'
    & $object 4 '<< /Type /Font /Subtype /Type1 /BaseFont /Courier-Bold /Encoding /WinAnsiEncoding >>'
    & $object 5 '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>'
    & $object 6 '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>'
    for ($p = 0; $p -lt $pages.Count; $p++) {
        $content = $pages[$p].ToString()
        & $object (7 + 2 * $p) "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $(& $num $pageW) $(& $num $pageH)] /Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R /F4 6 0 R >> >> /Contents $(8 + 2 * $p) 0 R >>"
        & $object (8 + 2 * $p) "<< /Length $($enc.GetByteCount($content)) >>`nstream`n$content`nendstream"
    }
    $xref = $out.Position
    $total = $offsets.Count + 1
    & $write "xref`n0 $total`n0000000000 65535 f `n"
    foreach ($o in $offsets) { & $write ($o.ToString('0000000000', $inv) + " 00000 n `n") }
    & $write "trailer`n<< /Size $total /Root 1 0 R >>`nstartxref`n$xref`n%%EOF`n"
    [System.IO.File]::WriteAllBytes($Path, $out.ToArray())
    $out.Dispose()
}
