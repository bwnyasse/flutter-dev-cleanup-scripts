#!/bin/bash

# Colors for display
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;37m'
NC='\033[0m' # No Color

# Versions to keep (customize as needed)
KEEP_VERSIONS=(
    "3.8.3"
)

# Function to get the DVM installation directory
get_dvm_install_dir() {
    # Try to get the directory via dvm version
    local dvm_dir=$(dvm version 2>/dev/null | grep "installed at" | awk '{print $NF}')
    
    if [ -n "$dvm_dir" ] && [ -d "$dvm_dir" ]; then
        echo "$dvm_dir"
    else
        # Default fallback directory
        echo "$HOME/.dvm"
    fi
}

# Function to get the Dart versions directory
get_dart_versions_dir() {
    local dvm_dir=$(get_dvm_install_dir)
    
    # Possible locations for Dart versions
    local possible_dirs=(
        "$dvm_dir/darts"
        "$dvm_dir/versions"
        "$dvm_dir/dart-versions"
        "$HOME/.dart-versions"
    )
    
    # Return the first existing directory
    for dir in "${possible_dirs[@]}"; do
        if [ -d "$dir" ]; then
            echo "$dir"
            return
        fi
    done
    
    # If none found, return the most likely one
    echo "$dvm_dir/darts"
}

# Function to check if a version should be kept
should_keep_version() {
    local version="$1"
    for keep in "${KEEP_VERSIONS[@]}"; do
        if [ "$version" = "$keep" ]; then
            return 0  # Keep
        fi
    done
    return 1  # Remove
}

# Function to calculate directory size
get_directory_size() {
    local dir="$1"
    if [ -d "$dir" ]; then
        du -sm "$dir" 2>/dev/null | cut -f1
    else
        echo "0"
    fi
}

# Function to list installed DVM versions
list_dvm_versions() {
    echo -e "${BLUE}=== Installed DVM Dart Versions ===${NC}"
    echo ""
    
    local dvm_dir=$(get_dvm_install_dir)
    local versions_dir=$(get_dart_versions_dir)
    
    echo -e "DVM Directory: ${CYAN}$dvm_dir${NC}"
    echo -e "Versions Directory: ${CYAN}$versions_dir${NC}"
    echo ""
    
    if [ ! -d "$versions_dir" ]; then
        echo -e "${RED}Dart versions directory not found!${NC}"
        echo -e "${YELLOW}Try checking your DVM installation with: dvm version${NC}"
        return 1
    fi
    
    local total_size=0
    local keep_size=0
    local remove_size=0
    local keep_count=0
    local remove_count=0
    
    # Get the active/default version
    local active_version=$(dvm list 2>/dev/null | tail -1)
    
    echo -e "${GRAY}Format: [Size] Version - Status${NC}"
    echo ""
    
    local has_versions=false
    for version_dir in "$versions_dir"/*; do
        if [ -d "$version_dir" ]; then
            has_versions=true
            local version=$(basename "$version_dir")
            local size_mb=$(get_directory_size "$version_dir")
            total_size=$((total_size + size_mb))
            
            local size_color="$GREEN"
            if [ "$size_mb" -gt 500 ]; then
                size_color="$RED"
            elif [ "$size_mb" -gt 200 ]; then
                size_color="$YELLOW"
            fi
            
            local status=""
            local status_color=""
            
            if should_keep_version "$version"; then
                status="KEEP"
                status_color="$GREEN"
                keep_size=$((keep_size + size_mb))
                keep_count=$((keep_count + 1))
            else
                status="REMOVE"
                status_color="$RED"
                remove_size=$((remove_size + size_mb))
                remove_count=$((remove_count + 1))
            fi
            
            if [ "$version" = "$active_version" ]; then
                status="${status} (active)"
            fi
            
            printf "${size_color}[%4sM]${NC} %-20s ${status_color}%s${NC}\n" "$size_mb" "$version" "$status"
        fi
    done
    
    if [ "$has_versions" = false ]; then
        echo -e "${YELLOW}No versions found in $versions_dir${NC}"
        return 1
    fi
    
    echo ""
    echo -e "${BLUE}=== Summary ===${NC}"
    echo -e "  ${GREEN}To Keep: $keep_count versions (${keep_size}MB)${NC}"
    echo -e "  ${RED}To Remove: $remove_count versions (${remove_size}MB)${NC}"
    echo -e "  ${CYAN}Total: $((keep_count + remove_count)) versions (${total_size}MB)${NC}"
    echo ""
    local remove_size_gb=$(echo "scale=1; $remove_size/1024" | bc -l 2>/dev/null || echo "$((remove_size/1024))")
    echo -e "  ${YELLOW}Potential space to be freed: ${remove_size}MB (~${remove_size_gb}GB)${NC}"
}

# Function to clean up DVM versions
cleanup_dvm_versions() {
    echo -e "${BLUE}=== Cleaning up DVM Dart Versions ===${NC}"
    echo ""
    
    local versions_dir=$(get_dart_versions_dir)
    
    if [ ! -d "$versions_dir" ]; then
        echo -e "${RED}Dart versions directory not found!${NC}"
        return 1
    fi
    
    echo -e "${YELLOW}The following versions will be deleted:${NC}"
    local versions_to_remove=()
    local total_to_remove=0
    
    for version_dir in "$versions_dir"/*; do
        if [ -d "$version_dir" ]; then
            local version=$(basename "$version_dir")
            if ! should_keep_version "$version"; then
                local size_mb=$(get_directory_size "$version_dir")
                total_to_remove=$((total_to_remove + size_mb))
                versions_to_remove+=("$version_dir")
                printf "  ${RED}%-20s (%sM)${NC}\n" "$version" "$size_mb"
            fi
        fi
    done
    
    if [ ${#versions_to_remove[@]} -eq 0 ]; then
        echo -e "${GREEN}No versions to remove. All versions are in the keep list.${NC}"
        return 0
    fi
    
    echo ""
    local total_gb=$(echo "scale=1; $total_to_remove/1024" | bc -l 2>/dev/null || echo "$((total_to_remove/1024))")
    echo -e "${YELLOW}Total space to be freed: ${total_to_remove}MB (~${total_gb}GB)${NC}"
    echo ""
    
    echo -e "${RED}WARNING: This will permanently delete these Dart versions!${NC}"
    echo -e "${YELLOW}Version to keep: ${KEEP_VERSIONS[*]}${NC}"
    echo ""
    read -p "Confirm deletion? (yes/no): " confirm
    
    if [[ "$confirm" != "yes" && "$confirm" != "y" ]]; then
        echo "Cancelled."
        return 0
    fi
    
    echo ""
    echo -e "${BLUE}Deletion in progress...${NC}"
    
    local deleted_count=0
    local freed_space=0
    
    for version_dir in "${versions_to_remove[@]}"; do
        local version=$(basename "$version_dir")
        local size_mb=$(get_directory_size "$version_dir")
        
        echo -e "Deleting ${YELLOW}$version${NC}..."
        
        if rm -rf "$version_dir" 2>/dev/null; then
            deleted_count=$((deleted_count + 1))
            freed_space=$((freed_space + size_mb))
            echo -e "  ${GREEN}[✓] $version deleted (${size_mb}MB)${NC}"
        else
            echo -e "  ${RED}[✗] Error deleting $version${NC}"
        fi
    done
    
    echo ""
    echo -e "${GREEN}=== Cleanup Complete ===${NC}"
    echo -e "${GREEN}[✓] $deleted_count versions deleted${NC}"
    freed_gb=$(echo "scale=1; $freed_space/1024" | bc -l 2>/dev/null || echo "$((freed_space/1024))")
    echo -e "${GREEN}[✓] Space freed: ${freed_space}MB (~${freed_gb}GB)${NC}"
    echo ""
    echo -e "${BLUE}Version kept:${NC}"
    for version in "${KEEP_VERSIONS[@]}"; do
        echo -e "  ${GREEN}[✓] $version${NC}"
    done
    
    echo ""
    echo -e "${CYAN}💡 Tip: You can set 3.8.3 as your default version with:${NC}"
    echo -e "   ${GRAY}dvm use 3.8.3${NC}"
}

# Function to display help
show_help() {
    echo -e "${BLUE}DVM Dart Cleaner${NC}"
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -l, --list      Lists all installed versions with their status"
    echo "  -c, --clean     Starts the cleanup process (default)"
    echo "  -k, --keep      Shows the versions configured to be kept"
    echo "  -h, --help      Displays this help message"
    echo ""
}

# Main entry point
main() {
    case "${1:-}" in
        -l|--list)
            list_dvm_versions
            ;;
        -c|--clean|"")
            list_dvm_versions
            echo ""
            cleanup_dvm_versions
            ;;
        -k|--keep)
            echo -e "${BLUE}Version configured to be kept: ${GREEN}${KEEP_VERSIONS[*]}${NC}"
            ;;
        -h|--help)
            show_help
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            show_help
            exit 1
            ;;
    esac
}

main "$@"