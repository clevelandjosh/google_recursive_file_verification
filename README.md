A simple Google Apps Script that scans a Google Drive folder (recursively), collects file metadata and MD5 checksums (when available), and writes the results to a CSV file in your Google Drive — no command line, no manual tokens, no downloads.

This README is written for google_drive_hash_script and includes step‑by‑step instructions for non‑technical users and the full script ready to paste into the Apps Script editor.

## Quick summary
Run a small script in script.google.com, give it permission, enter a folder ID (or root), and receive a CSV in your Drive containing path, filename, MIME type, MD5 hash (or NOT_AVAILABLE), and modification date.

## What this script does
Recursively scans the selected folder and all subfolders in Google Drive.
Collects file metadata:
path (full path from the scanned folder)
name (file name)
file_kind (MIME type)
md5_value (MD5 checksum from Drive; NOT_AVAILABLE for Google Docs/Sheets/Slides and some files)
modification_date (ISO 8601)
Saves results as a timestamped CSV file in your Google Drive root.
What it does not do:

### It does not download files — only metadata is read from the Drive API.
### It cannot produce hashes for Google Workspace native files (Google Docs, Sheets, Slides) — those do not provide MD5 checksums via the Drive API.
## Who this is for
Non-technical users who want a simple way to export file hashes and metadata.
People who prefer a browser-based solution that runs inside their Google account.
Anyone who needs a CSV report of Drive files without installing or running command-line tools.
Differences from the original command-line script
Old (command-line) script:
Runs on your computer (bash)
Requires manually obtaining an OAuth access token and storing it locally
Uses curl and other command-line tools
New google_drive_hash_script (this script):
Runs in your browser via Google Apps Script (script.google.com)
Uses the account’s built-in OAuth flow — no manual token handling
Creates a CSV directly in your Google Drive
Easier for non-technical users
Step-by-step: Use google_drive_hash_script (non-technical)
Follow these steps exactly.

## Open Google Apps Script

Visit https://script.google.com/ and sign in with the same Google account you use for Drive.
Click “New project”.
Paste the script

In the new project, delete any default code in the editor.
Copy the entire script from the “Script code” section in this README and paste it into the editor (it will become Code.gs).
Save and name the project

Click the save icon or press Ctrl/Cmd+S.
Give the project a clear name, e.g. google_drive_hash_script.
Authorize the script

In the editor, select the function exportDriveHashes in the function dropdown.
Click the Run (▶) button.
A permission dialog will appear. Follow the prompts and allow the script to access your Google Drive. This authorization is required so the script can read file metadata and create the CSV file.
Run the export

After granting permissions, run exportDriveHashes again.
You will be prompted to enter a folder ID or root to scan your entire My Drive.
How to find a folder ID: open the folder in Google Drive and copy the long string at the end of the URL. Example: https://drive.google.com/drive/folders/1A2B3C4D5E6F7G8H9I0J The folder ID is 1A2B3C4D5E6F7G8H9I0J.
If you type root, the script will scan your whole My Drive.
The script will scan the folder and its subfolders and create a CSV file in your Drive root. The filename begins with drive_hashes_ and includes a timestamp.
Open or download the CSV

Go to Google Drive and search for files named drive_hashes_.
Open or download the CSV file.
Output format
CSV columns (in order):

path — Full path from the scanned folder root (e.g., /My Drive/Folder/Subfolder/file.pdf)
name — File name (e.g., file.pdf)
file_kind — MIME type (e.g., application/pdf)
md5_value — MD5 hash string or NOT_AVAILABLE
modification_date — Last modified timestamp in ISO 8601
Example CSV row: "/My Drive/Images/photo.jpg","photo.jpg","image/jpeg","098f6bcd4621d373cade4e832627b4f6","2024-09-01T10:30:00.000Z"

Script code (copy/paste into script.google.com -> Code.gs)
Copy the entire block below and paste it into the Apps Script editor.

JavaScript
// google_drive_hash_script - Google Apps Script
// Paste into script.google.com and run exportDriveHashes()

function exportDriveHashes() {
  var input = Browser.inputBox('Enter folder ID to scan (or type root for My Drive):');
  if (!input || input == 'cancel') return;
  var folderId = input.trim();
  var token = ScriptApp.getOAuthToken();
  var rows = [['path','name','file_kind','md5_value','modification_date']];

  var rootName = (folderId === 'root') ? 'My Drive' : '';
  if (!rootName) {
    var folderMeta = getFileMetadata(folderId, token);
    rootName = folderMeta && folderMeta.name ? folderMeta.name : 'Folder';
  }

  scanFolder(folderId, '/' + rootName, token, rows);

  var csv = rows.map(function(r){
    return r.map(function(c){
      return '"' + String(c || '').replace(/"/g,'""') + '"';
    }).join(',');
  }).join('\n');

  DriveApp.createFile('drive_hashes_' + new Date().toISOString() + '.csv', csv, MimeType.PLAIN_TEXT);
  Browser.msgBox('CSV created in your Drive root. Search for files named "drive_hashes_"');
}

function scanFolder(folderId, currentPath, token, rows) {
  var pageToken = null;
  do {
    var q = encodeURIComponent("'" + folderId + "' in parents and trashed = false");
    var url = 'https://www.googleapis.com/drive/v3/files?pageSize=1000&fields=nextPageToken,files(id,name,mimeType,md5Checksum,modifiedTime)&q=' + q + (pageToken ? '&pageToken=' + pageToken : '');
    var res = UrlFetchApp.fetch(url, {headers: {Authorization: 'Bearer ' + token}, muteHttpExceptions: true});
    if (res.getResponseCode() !== 200) {
      Logger.log('Error fetching files: ' + res.getContentText());
      return;
    }
    var data = JSON.parse(res.getContentText());
    (data.files || []).forEach(function(f){
      if (f.mimeType === 'application/vnd.google-apps.folder') {
        scanFolder(f.id, currentPath + '/' + f.name, token, rows);
      } else {
        rows.push([currentPath + '/' + (f.name || ''), f.name || '', f.mimeType || '', f.md5Checksum || 'NOT_AVAILABLE', f.modifiedTime || '']);
      }
    });
    pageToken = data.nextPageToken;
  } while (pageToken);
}

function getFileMetadata(fileId, token) {
  try {
    var url = 'https://www.googleapis.com/drive/v3/files/' + encodeURIComponent(fileId) + '?fields=id,name';
    var res = UrlFetchApp.fetch(url, {headers: {Authorization: 'Bearer ' + token}});
    return JSON.parse(res.getContentText());
  } catch (e) { return null; }
}
Troubleshooting
Authorization prompt didn’t appear or access denied:
Make sure you ran the script and allowed Drive access.
If you previously denied access, open script.google.com -> Project Settings -> Reset OAuth and run again, or remove the app in your Google Account security settings.
Script seems slow or stops:
Scanning a very large Drive can take time and may hit API quotas. Try scanning smaller folders.
If you hit a quota error, wait a few minutes and run again.
CSV file not found:
Search your Drive for files starting with drive_hashes_.
The file is created in your Drive root (top level).
Folder ID not valid:
Double-check the folder ID from the Drive URL. If scanning a shared folder, ensure you have at least view access.
Security & privacy
The script uses your Google account’s OAuth authorization — you explicitly grant it permission to read metadata and create files in your Drive.
The script only reads file metadata (including MD5 when available); it does not download file contents.
Do not share the CSV publicly if it contains sensitive file names or paths.
You can review and revoke the script’s access at any time in your Google Account -> Security -> Third-party apps with account access.
Tips
Scan one folder at a time for very large drives.
If you need repeatable automated exports, consider adding a menu to a bound spreadsheet or setting up a time-driven trigger (advanced).
The CSV is RFC-style quoted, so filenames with commas/quotes are safe.
Limitations
MD5 is only available for files stored as blobs in Drive (not Google Docs/Sheets/Slides).
Google Apps Script runtime limits and Drive API quotas may limit very large or frequent scans.
Page size is set to 1000 files per request; very large folders will use multiple API requests.
License
This script is provided as-is. Use it at your own risk.

