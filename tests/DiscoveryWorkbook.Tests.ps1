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
        @($import.Lists | Where-Object Directory -eq 'AD').Count | Should -Be 1
    }
}
