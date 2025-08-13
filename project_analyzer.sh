#!/bin/bash

# Colors for display
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;37m'
NC='\033[0m' # No Color

# Source directories to analyze
SOURCE_DIRS=("bitbucket" "cloud-source" "github" "gitlab")

# Function to get last Git activity
get_last_activity() {
    local project_dir="$1"
    if [ -d "$project_dir/.git" ]; then
        cd "$project_dir" 2>/dev/null || return
        # Last commit date
        last_commit=$(git log -1 --format="%ci" 2>/dev/null | cut -d' ' -f1)
        cd - >/dev/null 2>&1
        echo "${last_commit:-unknown}"
    else
        echo "non-git"
    fi
}

# Function to get Git status
get_git_status() {
    local project_dir="$1"
    if [ -d "$project_dir/.git" ]; then
        cd "$project_dir" 2>/dev/null || return
        # Check for uncommitted changes
        if ! git diff-index --quiet HEAD -- 2>/dev/null; then
            echo "modified"
        else
            echo "clean"
        fi
        cd - >/dev/null 2>&1
    else
        echo "non-git"
    fi
}

# Function to get the current branch
get_current_branch() {
    local project_dir="$1"
    if [ -d "$project_dir/.git" ]; then
        cd "$project_dir" 2>/dev/null || return
        branch=$(git branch --show-current 2>/dev/null)
        cd - >/dev/null 2>&1
        echo "${branch:-unknown}"
    else
        echo "non-git"
    fi
}

# Function to check if a directory contains Git sub-projects
has_git_subdirectories() {
    local dir="$1"
    find "$dir" -maxdepth 2 -name ".git" -type d 2>/dev/null | head -1 | grep -q ".git"
}

# Function to analyze sub-projects in an organizational directory
analyze_organizational_dir() {
    local org_dir="$1"
    local indent="$2"
    
    echo -e "${indent}${CYAN}[+] Sub-projects in $(basename "$org_dir"):${NC}"
    
    local sub_count=0
    local sub_old=0
    local sub_modified=0
    
    # Date threshold for considering a project "old" (6 months)
    # Note: 'gdate' for GNU date (brew install coreutils on macOS), 'date -v' for BSD date (macOS default)
    if command -v gdate >/dev/null 2>&1; then
        local six_months_ago=$(gdate -d "6 months ago" +%Y-%m-%d)
    else
        local six_months_ago=$(date -v-6m +%Y-%m-%d 2>/dev/null || date -d "6 months ago" +%Y-%m-%d)
    fi
    
    for sub_project in "$org_dir"/*; do
        if [ -d "$sub_project" ] && [ -d "$sub_project/.git" ]; then
            sub_count=$((sub_count + 1))
            sub_name=$(basename "$sub_project")
            
            size_mb=$(du -sm "$sub_project" 2>/dev/null | cut -f1)
            
            size_color="$GREEN"
            if [ "$size_mb" -gt 1024 ]; then
                size_color="$RED"
            elif [ "$size_mb" -gt 100 ]; then
                size_color="$YELLOW"
            fi
            
            last_activity=$(get_last_activity "$sub_project")
            git_status=$(get_git_status "$sub_project")
            current_branch=$(get_current_branch "$sub_project")
            
            activity_color="$GREEN"
            if [[ "$last_activity" != "unknown" && "$last_activity" != "non-git" && "$last_activity" < "$six_months_ago" ]]; then
                activity_color="$GRAY"
                sub_old=$((sub_old + 1))
            fi
            
            status_color="$GREEN"
            if [ "$git_status" = "modified" ]; then
                status_color="$YELLOW"
                sub_modified=$((sub_modified + 1))
            fi
            
            printf "${indent}  ${size_color}[%4sM]${NC} %-45s ${activity_color}%s${NC} | ${status_color}%s${NC} | ${CYAN}%s${NC}\n" \
                "$size_mb" "$sub_name" "$last_activity" "$git_status" "$current_branch"
        fi
    done
    
    echo -e "${indent}  ${GRAY}→ $sub_count sub-projects, $sub_old old, $sub_modified modified${NC}"
    echo "$sub_count,$sub_old,$sub_modified"
}

# Function to analyze a source directory
analyze_source_dir() {
    local source_dir="$1"
    
    if [ ! -d "$source_dir" ]; then
        echo -e "${RED}Directory $source_dir not found${NC}"
        return
    fi
    
    echo -e "\n${BLUE}=== Analyzing $source_dir ===${NC}"
    echo -e "${GRAY}Format: [Size] Name - Last Activity | Status | Branch${NC}"
    echo ""
    
    local total_size=0
    local project_count=0
    local old_projects=0
    local modified_projects=0
    
    if command -v gdate >/dev/null 2>&1; then
        local six_months_ago=$(gdate -d "6 months ago" +%Y-%m-%d)
    else
        local six_months_ago=$(date -v-6m +%Y-%m-%d 2>/dev/null || date -d "6 months ago" +%Y-%m-%d)
    fi
    
    for project_path in "$source_dir"/*; do
        if [ -d "$project_path" ]; then
            project_name=$(basename "$project_path")
            project_count=$((project_count + 1))
            
            size_mb=$(du -sm "$project_path" 2>/dev/null | cut -f1)
            total_size=$((total_size + size_mb))
            
            size_display="${size_mb}M"
            size_color="$GREEN"
            if [ "$size_mb" -gt 1024 ]; then
                size_color="$RED"
            elif [ "$size_mb" -gt 100 ]; then
                size_color="$YELLOW"
            fi
            
            if [ -d "$project_path/.git" ]; then
                # Standard Git project
                last_activity=$(get_last_activity "$project_path")
                git_status=$(get_git_status "$project_path")
                current_branch=$(get_current_branch "$project_path")
                
                activity_color="$GREEN"
                if [[ "$last_activity" != "unknown" && "$last_activity" != "non-git" && "$last_activity" < "$six_months_ago" ]]; then
                    activity_color="$GRAY"
                    old_projects=$((old_projects + 1))
                fi
                
                status_color="$GREEN"
                if [ "$git_status" = "modified" ]; then
                    status_color="$YELLOW"
                    modified_projects=$((modified_projects + 1))
                fi
                
                printf "${size_color}[%4s]${NC} %-50s ${activity_color}%s${NC} | ${status_color}%s${NC} | ${CYAN}%s${NC}\n" \
                    "$size_display" "$project_name" "$last_activity" "$git_status" "$current_branch"
                    
            elif has_git_subdirectories "$project_path"; then
                # Organizational folder with Git projects inside
                printf "${size_color}[%4s]${NC} %-50s ${BLUE}%s${NC}\n" \
                    "$size_display" "$project_name" "org-folder"
                
                sub_stats=$(analyze_organizational_dir "$project_path" "  ")
                sub_count=$(echo "$sub_stats" | cut -d',' -f1)
                sub_old=$(echo "$sub_stats" | cut -d',' -f2)
                sub_modified=$(echo "$sub_stats" | cut -d',' -f3)
                
                old_projects=$((old_projects + sub_old))
                modified_projects=$((modified_projects + sub_modified))
                
            else
                # Non-Git directory
                printf "${size_color}[%4s]${NC} %-50s ${GRAY}%s${NC}\n" \
                    "$size_display" "$project_name" "non-git"
            fi
        fi
    done
    
    total_size_gb=$(echo "scale=1; $total_size/1024" | bc -l 2>/dev/null || echo "$((total_size/1024))")
    
    echo ""
    echo -e "${BLUE}Stats for $source_dir:${NC}"
    echo -e "  📁 Total Projects: $project_count"
    echo -e "  💾 Total Size: ${total_size}MB (${total_size_gb}G)"
    echo -e "  ⏰ Old Projects (>6 months): ${old_projects}"
    echo -e "  ✏️  Projects with modifications: ${modified_projects}"
}

# Function to list only old projects
list_old_projects() {
    echo -e "${BLUE}=== PROJECTS OLDER THAN 6 MONTHS (Cleanup Candidates) ===${NC}"
    echo ""
    
    if command -v gdate >/dev/null 2>&1; then
        local six_months_ago=$(gdate -d "6 months ago" +%Y-%m-%d)
    else
        local six_months_ago=$(date -v-6m +%Y-%m-%d 2>/dev/null || date -d "6 months ago" +%Y-%m-%d)
    fi
    local total_old_size=0
    
    for source_dir in "${SOURCE_DIRS[@]}"; do
        if [ ! -d "$source_dir" ]; then continue; fi
        
        for project_path in "$source_dir"/*; do
            if [ -d "$project_path" ] && [ -d "$project_path/.git" ]; then
                last_activity=$(get_last_activity "$project_path")
                if [[ "$last_activity" != "unknown" && "$last_activity" != "non-git" && "$last_activity" < "$six_months_ago" ]]; then
                    project_name=$(basename "$project_path")
                    size_mb=$(du -sm "$project_path" 2>/dev/null | cut -f1)
                    total_old_size=$((total_old_size + size_mb))
                    git_status=$(get_git_status "$project_path")
                    
                    status_indicator="${GREEN}[✓]${NC}"
                    if [ "$git_status" = "modified" ]; then
                        status_indicator="${YELLOW}[!]${NC}"
                    fi
                    
                    printf "  $status_indicator ${GRAY}[%4sM] %-40s %s${NC} in ${CYAN}$source_dir${NC}\n" "$size_mb" "$project_name" "$last_activity"
                fi
            fi
        done
    done
    
    local total_old_gb=$(echo "scale=1; $total_old_size/1024" | bc -l 2>/dev/null || echo "$((total_old_size/1024))")
    echo ""
    echo -e "${YELLOW}Potential space to be freed from old projects: ${total_old_size}M (~${total_old_gb}G)${NC}"
    echo -e "${GRAY}[!] = modified (uncommitted changes)${NC}"
}


# Function to show help
show_help() {
    echo -e "${BLUE}Git Project Analyzer${NC}"
    echo "Usage: $0 [OPTIONS] [SOURCE_DIR]"
    echo ""
    echo "Options:"
    echo "  -a, --all       Analyze all source directories (default)"
    echo "  -o, --old       List only old projects (> 6 months)"
    echo "  -h, --help      Displays this help message"
    echo ""
    echo "You can also specify a single directory to analyze, e.g., 'github'."
    echo ""
    echo "Examples:"
    echo "  $0                 # Full analysis"
    echo "  $0 github          # Analyze only the 'github' directory"
    echo "  $0 -o              # List all old projects"
    echo ""
}

# Main entry point
main() {
    case "${1:-}" in
        -o|--old)
            list_old_projects
            ;;
        -a|--all|"")
            for source_dir in "${SOURCE_DIRS[@]}"; do
                analyze_source_dir "$source_dir"
            done
            ;;
        -h|--help)
            show_help
            ;;
        *)
            if [[ " ${SOURCE_DIRS[*]} " == *" $1 "* ]]; then
                analyze_source_dir "$1"
            else
                echo -e "${RED}Unknown option or directory: $1${NC}"
                show_help
                exit 1
            fi
            ;;
    esac
}

main "$@"