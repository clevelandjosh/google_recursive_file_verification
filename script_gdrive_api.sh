#!/bin/bash

# Google Drive API Script - Hash CSV Generator
# This script uses Google Drive API to retrieve file hashes without downloading files
# Version: 1.0.0

VERSION="1.0.0"

# Configuration
OUTPUT_FILE="file_metadata_with_hash.csv"
HEADER="path,name,file_kind,md5_value,modification_date"
API_BASE="https://www.googleapis.com/drive/v3"
TOKEN_FILE="$HOME/.gdrive_api_token"
CREDENTIALS_FILE="$HOME/.gdrive_api_credentials"

# OAuth2 Configuration
REDIRECT_URI="urn:ietf:wg:oauth:2.0:oob"
SCOPES="https://www.googleapis.com/auth/drive.readonly%20https://www.googleapis.com/auth/drive.metadata.readonly"

# Function to display version
show_version() {
    echo "Google Drive API Hash CSV Generator v${VERSION}"
    exit 0
}

# Function to display usage
usage() {
    cat << EOF
Google Drive API Hash CSV Generator v${VERSION}

DESCRIPTION:
    Uses Google Drive API to recursively scan a folder and generate a CSV file
    containing file metadata and MD5 hashes WITHOUT downloading files.
    Hashes are retrieved directly from Google Drive's API.

USAGE:
    $0 [OPTIONS] <folder-id-or-path>

OPTIONS:
    -h, --help              Show this help message and exit
    -v, --version           Show version information and exit
    -o, --output FILE       Specify output CSV filename (default: file_metadata_with_hash.csv)
    -t, --token TOKEN       Provide OAuth access token directly
    -q, --quiet             Quiet mode - minimal output
    -f, --force             Force overwrite existing output file without prompting
    --setup                 Show detailed setup instructions

ARGUMENTS:
    folder-id-or-path       Google Drive folder ID (e.g., 1A2B3C4D5E6F7G8H9I0J)
                           OR shared drive name (if you have access)
                           OR "root" for your entire My Drive

OUTPUT FORMAT:
    CSV file with columns: path, name, file_kind, md5_value, modification_date
    Note: Google Drive API v3 only provides MD5 hashes (SHA1 and SHA256 not available)

AUTHENTICATION:
    This script requires a Google OAuth2 access token.

    To get started:
        Run: $0 --setup
        Follow the detailed instructions to create your OAuth credentials
        and obtain an access token

    The token will be cached in: $TOKEN_FILE

EXAMPLES:
    # First time setup - see instructions
    $0 --setup

    # Then scan entire My Drive (after obtaining token)
    $0 root

    # Scan specific folder by ID
    $0 1A2B3C4D5E6F7G8H9I0J

    # Use custom output file
    $0 -o my_hashes.csv 1A2B3C4D5E6F7G8H9I0J

    # Provide token directly
    $0 -t "ya29.a0A..." 1A2B3C4D5E6F7G8H9I0J

FINDING FOLDER IDs:
    1. Open Google Drive in browser
    2. Navigate to desired folder
    3. Copy ID from URL: https://drive.google.com/drive/folders/<FOLDER_ID>

NOTES:
    - Uses Google Drive API v3
    - No files are downloaded (hashes from API metadata only)
    - Much faster than local file scanning
    - Requires OAuth2 authentication
    - MD5 is provided by the API when available
    - Google Workspace files (.gdoc, .gsheet) don't have hashes (skipped)
    - API rate limits apply (typically 1000 queries per 100 seconds)

TROUBLESHOOTING:
    - "Invalid credentials" error: Run $0 --setup to get a new token
    - "File not found" error: Check folder ID and sharing permissions
    - "Rate limit exceeded": Script will automatically retry with backoff
    - Token expired: Access tokens last ~1 hour. Get a new token via --setup

EOF
    exit 1
}



# Function to show setup instructions
show_setup() {
    cat << EOF
═══════════════════════════════════════════════════════════════════════
  Google Drive API Setup Instructions
═══════════════════════════════════════════════════════════════════════

This script needs a Google OAuth2 access token to access Google Drive API.

OPTION 1: Quick Setup (Using OAuth Playground) - RECOMMENDED
─────────────────────────────────────────────────────────────────────

1. Visit: https://developers.google.com/oauthplayground/

2. Click the gear icon (⚙️) in top right
   - Check "Use your own OAuth credentials"
   - Enter these values:
     * OAuth Client ID: (leave default or use your own, if the field is empty, you can leave it blank)
     * OAuth Client secret: (leave default or use your own, if the field is empty, you can leave it blank)
    - Close the settings dialog

3. In the left panel under "Step 1 Select & authorize APIs":
   - Find "Drive API v3"
   - Check these scopes:
     ☑ https://www.googleapis.com/auth/drive.readonly
     ☑ https://www.googleapis.com/auth/drive.metadata.readonly

4. Click "Authorize APIs" button

5. Sign in with your Google account and grant permissions

6. You'll see an "Authorization code" - click "Exchange authorization code for tokens"

7. Copy the "Access token" (starts with ya29...)

8. Save the token:
   echo "ya29.YOUR_TOKEN_HERE" > $TOKEN_FILE
   chmod 600 $TOKEN_FILE

9. Test it:
   $0 root


OPTION 2: Create Your Own OAuth App (For Production Use)
─────────────────────────────────────────────────────────────────────

1. Go to: https://console.cloud.google.com/

2. Create a new project or select existing one

3. Enable Google Drive API:
   - Go to "APIs & Services" > "Library"
   - Search for "Google Drive API"
   - Click "Enable"

4. Create OAuth credentials:
   - Go to "APIs & Services" > "Credentials"
   - Click "Create Credentials" > "OAuth client ID"
   - Choose "Desktop app"
   - Download the JSON file

5. Use a tool like 'gcloud' or manual OAuth flow to get access token

6. Save token to: $TOKEN_FILE


VERIFYING YOUR TOKEN:
─────────────────────────────────────────────────────────────────────

Test if your token works:

  curl -H "Authorization: Bearer \$(cat $TOKEN_FILE)" \\
       "https://www.googleapis.com/drive/v3/about?fields=user"

You should see your Google account information in JSON format.


SECURITY NOTES:
─────────────────────────────────────────────────────────────────────

⚠️  Your access token grants access to your Google Drive!
   - Keep it secret and secure
   - Don't commit it to version control
   - Token expires after ~1 hour (you'll need to refresh)
   - For long-term use, implement refresh token flow

═══════════════════════════════════════════════════════════════════════

EOF
    exit 0
}

# Parse command-line arguments
QUIET_MODE=false
FORCE_OVERWRITE=false
FOLDER_ID=""
ACCESS_TOKEN=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            usage
            ;;
        -v|--version)
            show_version
            ;;
        --setup)
            show_setup
            ;;
        -o|--output)
            if [[ -z "$2" ]] || [[ "$2" == -* ]]; then
                echo "Error: -o/--output requires a filename argument"
                echo ""
                usage
            fi
            OUTPUT_FILE="$2"
            shift 2
            ;;
        -t|--token)
            if [[ -z "$2" ]] || [[ "$2" == -* ]]; then
                echo "Error: -t/--token requires a token argument"
                echo ""
                usage
            fi
            ACCESS_TOKEN="$2"
            shift 2
            ;;
        -q|--quiet)
            QUIET_MODE=true
            shift
            ;;
        -f|--force)
            FORCE_OVERWRITE=true
            shift
            ;;
        -*)
            echo "Error: Unknown option '$1'"
            echo ""
            usage
            ;;
        *)
            if [[ -z "$FOLDER_ID" ]]; then
                FOLDER_ID="$1"
                shift
            else
                echo "Error: Multiple folder IDs provided. Only one is allowed."
                echo ""
                usage
            fi
            ;;
    esac
done

# Check if folder ID is provided
if [[ -z "$FOLDER_ID" ]]; then
    echo "Error: No folder ID provided."
    echo ""
    echo "Tip: Use 'root' for your entire My Drive"
    echo ""
    usage
fi

# Get access token (from argument, file, or prompt)
if [[ -z "$ACCESS_TOKEN" ]]; then
    if [[ -f "$TOKEN_FILE" ]]; then
        ACCESS_TOKEN=$(cat "$TOKEN_FILE" | tr -d '[:space:]')
        if [[ "$QUIET_MODE" == false ]]; then
            echo "✓ Using token from: $TOKEN_FILE"
        fi
    else
        echo "Error: No access token found."
        echo ""
        echo "To set up access to Google Drive, run:"
        echo "  $0 --setup"
        echo ""
        echo "Follow the instructions to obtain an access token."
        exit 1
    fi
fi

# Validate access token format
if [[ ! "$ACCESS_TOKEN" =~ ^ya29\. ]]; then
    echo "Warning: Access token doesn't start with 'ya29.' - may be invalid"
fi

# Test API connection
if [[ "$QUIET_MODE" == false ]]; then
    echo "Testing API connection..."
fi

TEST_RESPONSE=$(curl -s -w "\n%{http_code}" \
    -H "Authorization: Bearer $ACCESS_TOKEN" \
    "$API_BASE/about?fields=user")

HTTP_CODE=$(echo "$TEST_RESPONSE" | tail -n1)
RESPONSE_BODY=$(echo "$TEST_RESPONSE" | sed '$d')

if [[ "$HTTP_CODE" != "200" ]]; then
    echo "Error: Failed to authenticate with Google Drive API"
    echo "HTTP Status: $HTTP_CODE"
    echo "Response: $RESPONSE_BODY"
    echo ""
    echo "Your token may be expired or invalid."
    echo "Run '$0 --setup' to get a new token."
    exit 1
fi

USER_EMAIL=$(echo "$RESPONSE_BODY" | grep -o '"emailAddress"[[:space:]]*:[[:space:]]*"[^"]*"' | cut -d'"' -f4)
if [[ "$QUIET_MODE" == false ]]; then
    echo "✓ Successfully authenticated as: $USER_EMAIL"
    echo ""
fi

# Create unique temporary file
TEMP_FILE=$(mktemp "${TMPDIR:-/tmp}/gdrive_api_hash_XXXXXX.csv") || {
    echo "Error: Failed to create temporary file."
    exit 1
}

# Ensure cleanup of temporary file on script exit
trap 'rm -f "$TEMP_FILE"' EXIT INT TERM

# Write CSV header
echo "$HEADER" > "$TEMP_FILE"

# Counters
file_count=0
error_count=0
skipped_count=0
folder_count=0

# Function to URL encode strings
url_encode() {
    echo "$1" | jq -sRr @uri
}

# Function to extract JSON field (simple grep-based, no jq required)
extract_json_field() {
    local json="$1"
    local field="$2"
    echo "$json" | grep -o "\"$field\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | cut -d'"' -f4
}

# Function to check if file is a Google Workspace file
is_workspace_file() {
    local mime_type="$1"
    [[ "$mime_type" == application/vnd.google-apps.* ]]
}

# Function to get files from a folder (with pagination)
get_files_in_folder() {
    local folder_id="$1"
    local path_prefix="$2"
    local page_token=""
    
    ((folder_count++))
    
    if [[ "$QUIET_MODE" == false ]]; then
        echo "Scanning folder: $path_prefix"
    fi
    
    while true; do
        # Build query
        local query="'$folder_id' in parents and trashed=false"
        local fields="nextPageToken,files(id,name,mimeType,md5Checksum,modifiedTime)"
        local encoded_query=$(printf %s "$query" | jq -sRr @uri 2>/dev/null || python3 -c "import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))" "$query")
        local url="$API_BASE/files?q=${encoded_query}&fields=${fields}&pageSize=1000"
        
        if [[ -n "$page_token" ]]; then
            url="${url}&pageToken=$(url_encode "$page_token")"
        fi
        
        # Make API request with retry logic
        local retry_count=0
        local max_retries=3
        local response=""
        local http_code=""
        
        while [[ $retry_count -lt $max_retries ]]; do
            response=$(curl -s -w "\n%{http_code}" \
                -H "Authorization: Bearer $ACCESS_TOKEN" \
                "$url")
            
            http_code=$(echo "$response" | tail -n1)
            response=$(echo "$response" | sed '$d')
            
            if [[ "$http_code" == "200" ]]; then
                break
            elif [[ "$http_code" == "429" ]] || [[ "$http_code" == "500" ]] || [[ "$http_code" == "503" ]]; then
                # Rate limit or server error - retry with backoff
                ((retry_count++))
                sleep_time=$((2 ** retry_count))
                if [[ "$QUIET_MODE" == false ]]; then
                    echo "  Rate limited or server error (HTTP $http_code). Retrying in ${sleep_time}s..."
                fi
                sleep $sleep_time
            else
                # Unrecoverable error
                echo "Error: API request failed with HTTP $http_code"
                echo "Response: $response"
                ((error_count++))
                return
            fi
        done
        
        if [[ "$http_code" != "200" ]]; then
            echo "Error: Failed after $max_retries retries"
            return
        fi
        
        # Process each file in response
        # Extract file IDs into an array (bash 3.2 compatible)
        local file_ids=()
        while IFS= read -r file_id; do
            [[ -n "$file_id" ]] && file_ids+=("$file_id")
        done < <(echo "$response" | grep -o '"id"[[:space:]]*:[[:space:]]*"[^"]*"' | cut -d'"' -f4)
        
        for file_id in "${file_ids[@]}"; do
            # Make individual API call for each file to get complete data
            file_info=$(curl -s \
                -H "Authorization: Bearer $ACCESS_TOKEN" \
                "$API_BASE/files/$file_id?fields=id,name,mimeType,md5Checksum,modifiedTime")
            
            local name=$(extract_json_field "$file_info" "name")
            local mime_type=$(extract_json_field "$file_info" "mimeType")
            local md5=$(extract_json_field "$file_info" "md5Checksum")
            local mod_date=$(extract_json_field "$file_info" "modifiedTime")
            
            local full_path="${path_prefix}/${name}"
            
            # Check if it's a folder
            if [[ "$mime_type" == "application/vnd.google-apps.folder" ]]; then
                # Recursively process subfolder
                get_files_in_folder "$file_id" "$full_path"
            elif is_workspace_file "$mime_type"; then
                # Skip Google Workspace files
                if [[ "$QUIET_MODE" == false ]]; then
                    echo "  Skipping Google Workspace file: $name"
                fi
                ((skipped_count++))
            else
                # Regular file - add to CSV
                if [[ -z "$md5" ]]; then
                    md5="NOT_AVAILABLE"
                fi
                
                # Escape quotes for CSV
                full_path_escaped="${full_path//\"/\"\"}"
                name_escaped="${name//\"/\"\"}"
                mime_type_escaped="${mime_type//\"/\"\"}"
                
                echo "\"$full_path_escaped\",\"$name_escaped\",\"$mime_type_escaped\",\"$md5\",\"$mod_date\"" >> "$TEMP_FILE"
                
                ((file_count++))
                if [[ "$QUIET_MODE" == false ]] && (( file_count % 50 == 0 )); then
                    echo "  Processed $file_count files..."
                fi
            fi
        done
        
        # Check for next page
        page_token=$(extract_json_field "$response" "nextPageToken")
        if [[ -z "$page_token" ]]; then
            break
        fi
    done
}

# Start processing
if [[ "$QUIET_MODE" == false ]]; then
    echo "Starting metadata extraction from folder: $FOLDER_ID"
    echo "Temporary file: $TEMP_FILE"
    echo ""
fi

# Get folder name for root path
if [[ "$FOLDER_ID" == "root" ]]; then
    ROOT_PATH="/My Drive"
else
    folder_info=$(curl -s \
        -H "Authorization: Bearer $ACCESS_TOKEN" \
        "$API_BASE/files/$FOLDER_ID?fields=name,mimeType")
    
    folder_name=$(extract_json_field "$folder_info" "name")
    folder_mime=$(extract_json_field "$folder_info" "mimeType")
    
    if [[ -z "$folder_name" ]]; then
        echo "Error: Could not find folder with ID: $FOLDER_ID"
        echo "Make sure the ID is correct and you have access to it."
        exit 1
    fi
    
    if [[ "$folder_mime" != "application/vnd.google-apps.folder" ]]; then
        echo "Error: ID '$FOLDER_ID' is not a folder (type: $folder_mime)"
        exit 1
    fi
    
    ROOT_PATH="/$folder_name"
fi

# Process the folder recursively
get_files_in_folder "$FOLDER_ID" "$ROOT_PATH"

# Print summary
echo ""
echo "═══════════════════════════════════════"
echo "Summary:"
echo "  Folders scanned: $folder_count"
echo "  Files processed: $file_count"
echo "  Files with missing hashes: $error_count"
echo "  Google Workspace files skipped: $skipped_count"
echo "═══════════════════════════════════════"
echo ""

# Check if output file exists
if [[ -f "$OUTPUT_FILE" ]] && [[ "$FORCE_OVERWRITE" == false ]]; then
    echo ""
    echo "Warning: Output file '$OUTPUT_FILE' already exists."
    read -p "Do you want to overwrite it? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
        OUTPUT_FILE="file_metadata_with_hash_${TIMESTAMP}.csv"
        if [[ "$QUIET_MODE" == false ]]; then
            echo "Saving to alternative filename: $OUTPUT_FILE"
        fi
    fi
elif [[ -f "$OUTPUT_FILE" ]] && [[ "$QUIET_MODE" == false ]]; then
    echo "Overwriting existing file: $OUTPUT_FILE"
fi

# Move temp file to final location
mv "$TEMP_FILE" "$OUTPUT_FILE" || {
    echo "Error: Failed to move temporary file to '$OUTPUT_FILE'"
    echo "Data is preserved in temporary file: $TEMP_FILE"
    trap - EXIT
    exit 1
}

echo ""
echo "✓ Metadata extraction complete!"
echo "✓ Output saved to: $OUTPUT_FILE"
echo "✓ Total files processed: $file_count"

if [[ $error_count -gt 0 ]]; then
    echo ""
    echo "⚠ Note: $error_count file(s) were missing hash values in API metadata"
fi
