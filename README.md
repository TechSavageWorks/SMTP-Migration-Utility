<p align="center">
  <img src="docs/images/icon.png" width="112" alt="SMTP Migration Utility icon: a white envelope with a blue flap and a teal arrow badge on a dark navy tile">
</p>

<h1 align="center">SMTP Migration Utility</h1>

<p align="center"><b>Move people's email addresses and sign-in names from an old domain to a new one in Active Directory, Exchange and Microsoft 365, with a check, a backup and an undo for every run.</b></p>

<p align="center">
  <a href="https://github.com/TechSavageWorks/SMTP-Migration-Utility/releases/latest"><img src="https://img.shields.io/github/v/release/TechSavageWorks/SMTP-Migration-Utility?label=latest&color=1765c5" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Windows-Server%202012%2B%20%7C%208.1%2F10%2F11-0b1f43" alt="Windows Server 2012 or later, Windows 8.1, 10 and 11">
  <img src="https://img.shields.io/badge/Windows%20PowerShell-3.0%2B-0b1f43" alt="Windows PowerShell 3.0 or later">
  <img src="https://img.shields.io/badge/install-single%20exe-ff8b17" alt="One file, nothing to install">
  <img src="https://img.shields.io/badge/code-signed-08b9f2" alt="Code-signed">
</p>

<p align="center">
  <a href="#download">Download</a> · <a href="#getting-started">Get started</a> · <a href="#features">Features</a> · <a href="#screenshots">Screenshots</a> · <a href="#updates-and-settings">Updates</a> · <a href="#development">Development</a>
</p>

<p align="center">
  <img src="docs/images/hero.png" width="900" alt="SMTP Migration Utility showing the Migrate page with sample accounts">
</p>

## Features

For IT staff who need to change an organization's email domain without scripting. One file, nothing to install.

<table>
  <tr>
    <td width="33%" valign="top"><h3>🏢 Where your accounts live</h3>On-premises AD (synced by Entra Connect), Exchange Online cloud-only mailboxes and groups, hybrid routing and Exchange Server.</td>
    <td width="33%" valign="top"><h3>🔎 Finds your domains</h3>Lists the AD domain, sign-in suffixes, mail domains and accepted domains, and adds a missing suffix for you.</td>
    <td width="33%" valign="top"><h3>👥 Pick the accounts</h3>A CSV, a typed list, or everyone still on the old domain in an OU or group you browse to.</td>
  </tr>
  <tr>
    <td valign="top"><h3>🛡️ Safe by design</h3>A check that changes nothing, a backup every run, typed <code>APPLY</code>, verify after each change and a full undo.</td>
    <td valign="top"><h3>📣 Tell people</h3>Designed notice emails sent from the app or as Outlook drafts, and a notice on their outgoing mail.</td>
    <td valign="top"><h3>📊 Reports and tools</h3>Mailboxes, groups, permissions, readiness and sync status, as CSV, web page, PDF, Word or Excel.</td>
  </tr>
</table>

### Migrate

- **Works where your accounts live:** on-premises Active Directory (including accounts synced to Microsoft 365 by Entra Connect), Exchange Online cloud-only mailboxes, shared mailboxes and Microsoft 365 groups, hybrid mail routing, and Exchange Server 2013–2019 / SE for reports and mailbox conversion.
- **Finds your domains for you:** shows the AD domain, its sign-in (UPN) suffixes, the mail domains in use with account counts, and Exchange accepted domains. Pick the old and new domain from a list.
- **Adds a missing sign-in suffix:** if the new domain isn't a UPN suffix of the forest yet, the app can add it after you type `ADD`. It checks your rights first, saves a backup and can undo it.
- **Pick OUs and groups from the real directory:** browse the OU tree or search it, and search for groups by name, instead of typing distinguished names.
- **Three ways to choose accounts:** a CSV (the app saves a **sample CSV** to start from), a typed list, or every account still on the old domain within an OU or group.
- **Old addresses keep working:** the new address becomes the reply-from address and every old address stays as an alias.
- **Google Workspace through GCDS:** choose **Google Workspace (synced by GCDS)** under **Where is your mail?** on Connect. The app changes `mail` and `proxyAddresses` in Active Directory (accounts that never had Exchange are read from `mail`), keeps the old address as an alias, and Google Cloud Directory Sync renames each Google account at its next sync. **Check GCDS setup...** reads your GCDS configuration file and warns when the email, alias or unique identifier settings would turn an address change into a new Google account. The Microsoft 365-only parts are hidden in this mode.

### Safety

- **Safe by design:** a check that changes nothing comes first, every run saves a backup, nothing changes until you type `APPLY`, each account is re-checked just before it changes and verified right after, and **Undo a run** puts everything back.
- **How to fix:** every skipped row explains the reason in plain words, with the steps to fix it.

### Reports, notices and the app

- **Reports and tools:** mail-enabled accounts, group members, mailboxes, permissions, environment readiness, sync status and mailbox moves, all saved as CSV. Also convert to shared/regular mailbox, and approve moves stuck in NeedsApproval.
- **Modern, responsive window** with light and dark themes that follows Windows, and a layout that adapts to small screens.
- **Built-in updates:** tells you when a new version is out, downloads only when you click, checks the download, and installs only when you choose to restart.

## Screenshots

Expand a screenshot to view it here without leaving the README.

<details>
<summary>Connect: the domains, sign-in suffixes and mail domains it found</summary>

<img src="docs/images/connect.png" alt="Connect page with the domains the app found">

</details>

<details>
<summary>Migrate in dark mode: domains, accounts, OU and group</summary>

<img src="docs/images/migrate-dark.png" alt="Migrate page in the dark theme">

</details>

<details>
<summary>How to fix: why a row was skipped, with the steps</summary>

<img src="docs/images/how-to-fix.png" alt="How to fix window for a skipped account">

</details>

<details>
<summary>Settings and app updates, light theme</summary>

<img src="docs/images/settings-light.png" alt="Settings page with the App updates section">

</details>

<details>
<summary><b>More screenshots</b></summary>

<details>
<summary>Steps 2 and 3 of the Migrate page before a check, at 1280 x 768</summary>

<img src="docs/images/migrate-settings.png" alt="Steps 2 and 3 of the Migrate page before a check, at 1280 x 768">

</details>

<details>
<summary>Confirm changes: each account with its address now and after</summary>

<img src="docs/images/confirm-changes.png" alt="Confirmation window listing each account with its address now and after">

</details>

<details>
<summary>Built-in guide (works offline)</summary>

<img src="docs/images/help-guide.png" alt="Built-in guide showing the Check step">

</details>

<details>
<summary>The notice email people receive</summary>

<img src="docs/images/notice-email.png" alt="The notice email people receive: old address, new address, date and what it means">

</details>

**Batches, the report builder and the Microsoft 365 comparison**

<details>
<summary>Batches window listing batch files</summary>

<img src="docs/images/batches.png" alt="Batches window listing batch files">

</details>

<details>
<summary>Report builder window choosing columns and a format</summary>

<img src="docs/images/report-builder.png" alt="Report builder window choosing columns and a format">

</details>

<details>
<summary>Microsoft 365 comparison window listing each account as a card with status filters</summary>

<img src="docs/images/rows-window.png" alt="Microsoft 365 comparison window listing each account as a card with status filters">

</details>

**Notice on outgoing mail and sending notices**

<details>
<summary>Notice on outgoing mail window with the choices and a preview of the notice</summary>

<img src="docs/images/outgoing-notice.png" alt="Notice on outgoing mail window with the choices and a preview of the notice">

</details>

<details>
<summary>Send the announcement and the notices window in demo mode</summary>

<img src="docs/images/send-both.png" alt="Send the announcement and the notices window in demo mode">

</details>

</details>

## Download

<p>
  <a href="https://github.com/TechSavageWorks/SMTP-Migration-Utility/releases/latest"><b>⬇️ Get the latest release</b></a> · <a href="https://github.com/TechSavageWorks/SMTP-Migration-Utility/releases">All releases</a>
</p>

| File | What it is |
| --- | --- |
| `SmtpMigrationUtility.exe` | The app. One file, nothing to install. Signed with Azure Artifact Signing. |
| `SmtpMigrationUtility.exe.sha256` | SHA-256 hash so you can check the download. |

## Requirements

| Part | Needs |
|---|---|
| The app | 64-bit Windows Server 2012 or later, or Windows 8.1/10/11, with Windows PowerShell 3.0 or later (built in). A domain-joined computer for Active Directory. No RSAT and no domain controller needed. |
| Active Directory | An account allowed to change those users and groups. Adding a UPN suffix needs an Enterprise Admin (or delegated rights on the Partitions container). |
| Exchange Online | Windows PowerShell 5.1 and .NET Framework 4.7.2 or later (Server 2012 needs both installed), the ExchangeOnlineManagement module (the **Install module** button) and an Exchange admin account. |
| Delta sync button | PowerShell remoting on the Entra Connect server, and admin rights there. |
| Google Workspace (GCDS) | GCDS set to read the email address from `mail`, with a unique identifier attribute (such as `objectGUID`), and the new domain verified in the Google Admin console. Nothing connects to Google; run GCDS (Simulate first) after each batch. |
| Exchange Server reports and tools | Exchange "Organization Management" ("View-Only Organization Management" is enough for reports), and the server reachable on `http://server/PowerShell/`. |

The **Check this PC** button tells you what is missing. Automated tests run on Windows PowerShell 5.1 (Windows Server 2022/2025). Windows PowerShell 3.0 on Server 2012 is supported by design but has not been tested on a real Server 2012 machine yet.

## Getting started

1. Download `SmtpMigrationUtility.exe` and save it anywhere, for example `C:\Tools`.
2. Double-click it. The first start takes a few seconds while it prepares its files.
3. New to the tool? Tick **Demo mode** (top right) to practise on sample accounts. Nothing real is touched. You can also start it with `SmtpMigrationUtility.exe --demo`.
4. Click **Connect**, pick the old and new domain, choose the accounts and run a **Check (no changes)**.

## How to use

For a client review, connect the discovery sources you need and select **Migration review wizard...** on **Connect**. You can also open it from **Migrate** under **Which accounts**. Confirm the current and new domains, and choose **Generate review workbook...**. Send the Excel file to the client for their choices. When they return it, reopen the wizard, choose **Open completed workbook...**, choose **Check whole workbook offline** to review every row, or load a batch and select **Step 4: Check workbook offline**. Use **Check live directory** before applying changes.

- **Connect:** click **Connect** under Active Directory, and under Exchange Online too for cloud-only mailboxes or groups. **Domains found** lists what it found.
- **What to change:** pick the old and new domain and choose **Email addresses** or **Sign-in names only**.
- **Which accounts:** a CSV, a typed list, or **Find all on the old domain**, optionally within an OU or group.
- **Check (no changes):** every account shows as READY, SKIP (with the reason) or ERROR, and a backup is saved.
- **Apply:** type `APPLY`, click **Apply changes** and confirm. Then run a delta sync and **Compare with Microsoft 365**.
- **Undo a run:** pick the run, **Preview**, type `ROLLBACK` and click **Undo changes**.
- **Help** opens the built-in guide (it works offline); the small **?** buttons open the part for that area of the window.

> ⚠️ Run a check and a small pilot first. Keep each run's `PreChange-Backup.json`: it is what **Undo a run** uses.

<details>
<summary><b>Step by step</b></summary>

1. **Connect.** Click **Connect** under Active Directory (leave "Domain controller" blank to have one picked, or tick **Use other credentials**). For cloud-only mailboxes or groups, also click **Connect** under Exchange Online. The **Domains found** card then lists the AD domain, sign-in suffixes, mail domains and accepted domains. Click **Next: choose what to change**.
2. **What to change.** Choose **Active Directory (synced)** or **Exchange Online (cloud-only)**, pick the old and new domain, and choose **Email addresses** or **Sign-in names only**. If the new domain isn't a sign-in suffix yet, a note says so and **Add sign-in suffix...** adds it (type `ADD` to confirm). Hybrid options add the Microsoft 365 routing address, point mail to Microsoft 365, or repair a wrong targetAddress.
3. **Which accounts.**
   - **From a CSV:** click **Save sample CSV...** to save a starting file. Use one of the columns `Username`, `LogonName`, `SamAccountName`, `GroupName` or `EmailAddress`; add `UpdateUpn` (No) for anyone who keeps their sign-in name; add `Migrate` (Yes/No) to leave rows out, or `NewEmailAddress` to choose a specific new address.
   - **Type or paste names**, one per line.
   - **Find all on the old domain**, optionally limited to an OU (**Browse OUs...** opens the OU tree with search) or a group's members (**Search groups...** finds groups by name).
4. **Check (no changes).** Every account shows as READY, SKIP (with the reason) or ERROR. A backup and the plan are saved to `Documents\SMTP-Migration\...`. For a pilot, keep only the first few, or leave out selected rows. Each row says **Will change**, **Left out** or **No change**, and the coloured counts above the list filter it. **Save batch files...** saves the accounts that will change as separate CSV files you can load and apply one at a time; **Save user notice** writes who is affected and a message for them.
   A row that says **No change**? Select it and click **How to fix...** (or double-click it) for the full reason, what it means and the steps to fix it. When the new address is taken, How to fix can give that account an address of your own (no CSV edit), take the address off the other object, or delete an old duplicate contact; each of these is confirmed, backed up and can be undone. **Build a report...** turns any list (the check, the comparison, results, send logs, batches, past runs) into a web page, PDF, Word document, Excel workbook or CSV with the columns and filters you choose. **Open** shows it straight away; **Save report...** keeps it. Office is not needed to make them.
5. **Apply.** Type `APPLY` (or tick the box, if you chose tick-box confirmations in Settings), click **Apply changes** and confirm. For AD changes, click **Detect** to find your Entra Connect server, then **Run delta sync now**, or wait for the next sync. **Compare with Microsoft 365** then checks that every account matches in Exchange Online.
</details>

<details>
<summary><b>Telling people</b></summary>

**Notify people > Write and save the notices...** writes a filled-in notice for every person: a designed email with the old and new address, the date (pick it from a calendar, with **Today**, **Tomorrow** and **Now**) and who to contact, plus a plain-text version. Then choose **Send notices...** (signs in to Microsoft 365 and sends each one from the app, after a test message and a SEND confirmation; best for many people) or **Create Outlook drafts...** (review and send yourself; good for a pilot). **Copy log**, **Save log...** and **Copy rows** let you take any log or list with you.
</details>

<details>
<summary><b>Undo a run</b></summary>

On **Undo a run**, pick the run from the list (or browse to its `PreChange-Backup.json`), click **Preview**, type `ROLLBACK` (or tick the box) and click **Undo changes**. This covers address changes, routing changes, mailbox conversions and an added sign-in suffix (a suffix still used by accounts is not removed). To tidy up, select runs in that list and click **Delete selected...** (or **Delete all...**): the folders go to the Recycle Bin, and a deleted run can no longer be undone.
</details>

<details>
<summary><b>What it does to each account</b></summary>

- The new address becomes the main (reply-from) address; the old main address and every other address stay as aliases.
- Each extra old-domain alias gets a matching new one. X500, SIP and SPO addresses are not touched.
- Sign-in names are left alone unless you ask.
- Anything unsafe is skipped with the reason: an address already used by someone else (in AD or cloud-only), two main addresses, an account already on the new domain, an ambiguous name, or a synced account when you chose Exchange Online.
</details>

<details>
<summary><b>Reports and tools</b></summary>

Reports never change anything. Each saves CSV files in `Documents\SMTP-Migration\Report-...`: every mail-enabled AD account, members of mail-enabled groups, logon names from people's names, mailboxes, groups and members, mailbox permissions, environment and readiness checks, synced or cloud-only, and mailbox moves. Mailbox tools convert to shared or regular (undoable) and approve moves stuck in NeedsApproval (not undoable).
</details>

<details>
<summary><b>Output of each run</b></summary>

| File | What it is |
|---|---|
| `PreChange-Backup.json` | The exact state before the run, used by Undo. **Keep this file.** |
| `PreChange-Backup.csv` | The same backup, easy to read |
| `Preflight-Plan.csv` | Every account with its status, planned change and reason |
| `PostChange-Results.csv` | The result for each account |
| `User-Notice-List.csv`, `User-Notice-Template.txt` | Who to tell, and what to tell them |
| `Batches\Batch-NN.csv` | Batch files you can load as input |
</details>

<details>
<summary><b>Command line (optional)</b></summary>

```powershell
SmtpMigrationUtility.exe --help
SmtpMigrationUtility.exe --selftest
SmtpMigrationUtility.exe --cli -OldDomain old.example.com -NewDomain new.example.org -CsvPath .\list.csv -PreflightOnly
SmtpMigrationUtility.exe --cli -RollbackFrom "...\PreChange-Backup.json"
SmtpMigrationUtility.exe --extract-scripts C:\Temp\SmtpMigrationScripts
```

From `cmd.exe`, use `start /wait SmtpMigrationUtility.exe --cli ...` so the prompt waits for it.
</details>

## Updates and settings

The app checks GitHub for a new release when it starts, every 5 minutes while it is open, and when you come back to it after 2 minutes away. **Settings → App updates → Check for updates** checks now. If it can't reach GitHub it says so; it never claims you are up to date when it couldn't check.

Nothing downloads or restarts on its own. A notice in the bottom-right shows what's new; click **Download update**, then **Review and restart**. The download is checked against the release's SHA-256 digest (and, for signed builds, the same publisher signature) before it can be installed. **Later** hides that version until the next one. The update replaces `SmtpMigrationUtility.exe` in place and puts the old version back if the new one doesn't open. Release notes are in [docs/releases](docs/releases).

<p align="center"><img src="docs/images/update-notice.png" width="600" alt="Update notice in the bottom-right corner of the window"></p>

| What | Where |
| --- | --- |
| Settings (theme, automatic checks, remembered form fields) | `%LOCALAPPDATA%\SmtpMigrationUtility\settings.json` |
| Previous version kept for rollback | `%LOCALAPPDATA%\SmtpMigrationUtility\rollback` |
| Startup logs | `%LOCALAPPDATA%\SmtpMigrationUtility\launcher.log`, `startup-error.log` |
| Run output (backups, plans, results, reports) | `Documents\SMTP-Migration` |

## Troubleshooting

- **Nothing happens or the app closes:** run `SmtpMigrationUtility.exe --selftest`, and look at `%LOCALAPPDATA%\SmtpMigrationUtility\launcher.log` and `startup-error.log`.
- **"This account cannot add sign-in (UPN) suffixes":** connect with **Use other credentials** as an Enterprise Admin, or ask one to add the suffix in *Active Directory Domains and Trusts*.
- **Group Policy requires signed scripts:** release builds sign the embedded scripts, so they run under `AllSigned` and `RemoteSigned`.
- **Something is missing on this computer:** click **Check this PC** to see which module, framework or right is needed.

## Development

Read [AGENTS.md](AGENTS.md) first, then [DEVELOPMENT_HANDOFF.md](DEVELOPMENT_HANDOFF.md) and [docs/REPOSITORY_STANDARDS.md](docs/REPOSITORY_STANDARDS.md). The app is PowerShell (WPF) under `src/app`, embedded in a small Go launcher.

```powershell
.\scripts\build.ps1 -Version 1.0.0 -OutputDir dist        # needs Go 1.20.14 and Python 3
Invoke-Pester .\tests                                      # Pester 5
.\tests\Test-Package.ps1 -Exe dist\SmtpMigrationUtility.exe -Version 1.0.0
python scripts/check_layout.py
```

Code signing is described in [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md); the safety design in [docs/SAFETY_REVIEW.md](docs/SAFETY_REVIEW.md).
