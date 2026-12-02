#!/bin/bash

# ==============================================================================
# CONFIGURATION & DEFAULTS
# ==============================================================================

# ==============================================================================
# UTILITY FUNCTIONS
# ==============================================================================

# Function for printing errors to stderr
die() {
    echo "Error: $1" >&2
    exit "${2:-1}"
}

# Function to show script usage
usage() {
    echo "Usage: $(basename "$0") [-d DEST] [-k KEEP] SOURCE"
    echo "  SOURCE          Folder to backup"
    echo "  -d DEST         Where to save backup (Default: $HOME/backups)"
    echo "  -k KEEP         How many backups to keep (Default: 5)"
    echo "  -h              Show this help menu"
    exit "${1:-0}"
}

# ==============================================================================
# CORE LOGIC FUNCTIONS
# ==============================================================================

create_backup() {
    local src="$1"
    local dest="$2"

    # Validate source exists and is a directory
    if [ ! -d "$src" ]; then
        die "Source directory '$src' does not exist or is not a folder." 1
    fi

    # Create destination in case it does not exist
    if ! mkdir -p "$dest"; then
        die "Could not create destination directory '$dest'." 1
    fi

    # Generate clean timestamp and filenames
    local timestamp
    timestamp=$(date +"%Y%m%d-%H%M%S")
    local folder_name
    folder_name=$(basename "$src")
    local backup_file="$dest/${folder_name}-${timestamp}.tar.gz"

    echo "Backing up $src to $backup_file..."

    # Compress using tar and gzip safely
    if tar -czf "$backup_file" -C "$(dirname "$src")" "$folder_name"; then
        echo "Success: $backup_file created successfully."
    else
        die "Backup failed to complete." 1
    fi
}

rotate_backups() {
    local dest="$1"
    local keep="$2"
    local folder_name="$3"

    echo "Rotating backups in '$dest' (keeping last $keep)..."

    # Find matching backups, sort oldest first, and delete if they exceed KEEP count
    # This safer approach prevents parsing errors from raw 'ls' piping
    local backup_count
    backup_count=$(find "$dest" -maxdepth 1 -name "${folder_name}-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9].tar.gz" | wc -l)

    if [ "$backup_count" -gt "$keep" ]; then
        local to_delete=$((backup_count - keep))
        echo "Found $backup_count backups. Deleting $to_delete oldest backup(s)..."
        
        # List oldest first and delete them
        find "$dest" -maxdepth 1 -name "${folder_name}-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9].tar.gz" -printf '%T+ %p\n' | \
            sort | head -n "$to_delete" | awk '{print $2}' | while read -r old_file; do
                rm -f "$old_file"
                echo "Deleted old backup: $old_file"
            done
    else
        echo "No backup rotation needed ($backup_count/$keep backups present)."
    fi
}

# ==============================================================================
# MAIN EXECUTION THREAD
# ==============================================================================

main() {
local SOURCE=""
local DEST="$HOME/backups"  
local KEEP=5
local FOLDER_NAME
local OPTIND=1


# Parse options using getopts flags
while getopts ":d:k:h" opt; do
    case "$opt" in
        d) DEST="$OPTARG" ;;
        k) KEEP="$OPTARG" ;;
        h) usage ;;
        :) die "Option -$OPTARG requires an argument." 2 ;;
        \?) die "Invalid option. Use -h for help." 2 ;;
    esac
done

# Shift off the options flags so $1 becomes our trailing SOURCE path
shift $((OPTIND -1))
if [ "$#" -ne 1 ]; then
    die "please provide exactly one SOURCE directory." 2
fi

# Check if SOURCE was provided
if [ -z "$1" ]; then
    die "SOURCE directory is required." 2
fi

SOURCE="$1"

# Validate that KEEP is a positive integer
if ! [[ "$KEEP" =~ ^[1-9][0-9]*$ ]]; then
    die "KEEP must be a positive number greater than 0." 2
fi

# Run the core tasks cleanly
FOLDER_NAME=$(basename "$SOURCE")
create_backup "$SOURCE" "$DEST"
rotate_backups "$DEST" "$KEEP" "$FOLDER_NAME"

echo "Backup process fully completed."
}
main "$@"