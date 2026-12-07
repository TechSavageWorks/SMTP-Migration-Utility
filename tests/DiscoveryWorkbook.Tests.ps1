BeforeAll {
    $app = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/app'
    Import-Module (Join-Path $app 'SmtpMigration/SmtpMigration.psd1') -Force
    . (Join-Path $app 'Samples/DemoDirectory.ps1')
}
Describe 'Generate a discovery review workbook' {
    It 'exports demo recipients with pending decisions and imports a client selection' {
        Connect-SmtpMigrationDemo | Out-Null
        $path = Join-Path $TestDrive 'review.xlsx'
        Export-SmtpMigrationReviewWorkbook -Path $path -OldDomain old.example.com -NewDomain new.example.gov
        $book = Get-SmtpMigrationReviewWorkbook -Path $path
        $user = @($book.Rows | Where-Object { $_.Kind -eq 'User' -and $_.Directory -eq 'AD' -and $_.NewEmail })[0]
        $user.EmailDecision | Should -Be 'Review'
        @($book.Rows | Where-Object Kind -eq 'Group').Count | Should -BeGreaterThan 0
        $zip = [IO.Compression.ZipFile]::Open($path,'Update')
        try {
            $readPart = {
                param($name)
                $reader = New-Object IO.StreamReader($zip.GetEntry($name).Open())
                try { return ,([xml]$reader.ReadToEnd()) } finally { $reader.Dispose() }
            }
            $styles = & $readPart 'xl/styles.xml'
            $formats = $styles.styleSheet.cellXfs.xf
            foreach ($sheet in 1,2,3) {
                $part = & $readPart "xl/worksheets/sheet$sheet.xml"
                $part.worksheet.sheetProtection.sheet | Should -Be '1'
                $part.worksheet.sheetProtection.selectLockedCells | Should -Be '1'
                $part.worksheet.sheetProtection.selectUnlockedCells | Should -Be '0'
                foreach ($row in $part.worksheet.sheetData.row) {
                    foreach ($entryCell in $row.c) {
                        $column = $entryCell.r -replace '[0-9]', ''
                        $inputCell = $false
                        if ([int]$row.r -ge 6 -and $sheet -ne 2) {
                            $notesColumn = if ($sheet -eq 1) { 'C' } else { 'B' }
                            $decision = $column -eq 'A' -or ($sheet -eq 1 -and $column -eq 'B')
                            $inputCell = $column -eq $notesColumn -or ($decision -and $entryCell.InnerText -ne 'N/A')
                        }
                        $unlocked = $formats[[int]$entryCell.GetAttribute('s')].SelectSingleNode("*[local-name()='protection' and @locked='0']")
                        ($null -ne $unlocked) | Should -Be $inputCell
                    }
                }
            }
            $entry = $zip.GetEntry('xl/worksheets/sheet1.xml')
            $reader = New-Object IO.StreamReader($entry.Open())
            try { [xml]$xml = $reader.ReadToEnd() } finally { $reader.Dispose() }
            $cell = $xml.SelectSingleNode("//*[local-name()='c' and @r='A$($user.Row)']//*[local-name()='t']")
            $cell.InnerText = 'Yes'
            $entry.Delete()
            $stream = $zip.CreateEntry('xl/worksheets/sheet1.xml').Open()
            try { $xml.Save($stream) } finally { $stream.Dispose() }
        } finally { $zip.Dispose() }
        $import = Import-SmtpMigrationReviewWorkbook -Path $path -OutputRoot $TestDrive
        $batch = @($import.Lists | Where-Object Directory -eq 'AD')[0]
        @($batch.OfflineRows).Count | Should -Be $batch.Count
        $batch.OfflineRows[0].Row | Should -Be ([string]$user.Row)
        @($import.Lists | Where-Object Directory -eq 'AD').Count | Should -Be 1
    }
}
