#!/bin/bash

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;37m'
NC='\033[0m' # No Color

# Versions à conserver (selon vos spécifications)
KEEP_VERSIONS=(
    "3.8.3"
)

# Fonction pour obtenir le répertoire d'installation DVM
get_dvm_install_dir() {
    # Essayer d'obtenir le répertoire via dvm version
    local dvm_dir=$(dvm version 2>/dev/null | grep "installed at" | awk '{print $NF}')
    
    if [ -n "$dvm_dir" ] && [ -d "$dvm_dir" ]; then
        echo "$dvm_dir"
    else
        # Répertoire par défaut
        echo "$HOME/.dvm"
    fi
}

# Fonction pour obtenir le répertoire des versions Dart
get_dart_versions_dir() {
    local dvm_dir=$(get_dvm_install_dir)
    
    # Emplacements possibles pour les versions Dart
    local possible_dirs=(
        "$dvm_dir/darts"
        "$dvm_dir/versions"
        "$dvm_dir/dart-versions"
        "$HOME/.dart-versions"
    )
    
    # Retourner le premier répertoire existant
    for dir in "${possible_dirs[@]}"; do
        if [ -d "$dir" ]; then
            echo "$dir"
            return
        fi
    done
    
    # Si aucun trouvé, retourner le répertoire darts (le plus probable)
    echo "$dvm_dir/darts"
}

# Fonction pour vérifier si une version doit être conservée
should_keep_version() {
    local version="$1"
    for keep in "${KEEP_VERSIONS[@]}"; do
        if [ "$version" = "$keep" ]; then
            return 0  # Garder
        fi
    done
    return 1  # Supprimer
}

# Fonction pour calculer la taille d'un répertoire
get_directory_size() {
    local dir="$1"
    if [ -d "$dir" ]; then
        du -sm "$dir" 2>/dev/null | cut -f1
    else
        echo "0"
    fi
}

# Fonction pour lister les versions DVM installées
list_dvm_versions() {
    echo -e "${BLUE}=== Versions Dart DVM installées ===${NC}"
    echo ""
    
    local dvm_dir=$(get_dvm_install_dir)
    local versions_dir=$(get_dart_versions_dir)
    
    echo -e "Répertoire DVM: ${CYAN}$dvm_dir${NC}"
    echo -e "Répertoire versions: ${CYAN}$versions_dir${NC}"
    echo ""
    
    if [ ! -d "$versions_dir" ]; then
        echo -e "${RED}Répertoire des versions Dart non trouvé!${NC}"
        echo -e "${YELLOW}Essayez de vérifier votre installation DVM avec: dvm version${NC}"
        return 1
    fi
    
    local total_size=0
    local keep_size=0
    local remove_size=0
    local keep_count=0
    local remove_count=0
    
    # Obtenir la version active/par défaut
    local active_version=$(dvm list 2>/dev/null | tail -1)
    
    echo -e "${GRAY}Format: [Taille] Version - Statut${NC}"
    echo ""
    
    # Vérifier d'abord s'il y a des versions installées
    local has_versions=false
    
    for version_dir in "$versions_dir"/*; do
        if [ -d "$version_dir" ]; then
            has_versions=true
            local version=$(basename "$version_dir")
            local size_mb=$(get_directory_size "$version_dir")
            total_size=$((total_size + size_mb))
            
            # Déterminer la couleur de la taille
            if [ "$size_mb" -gt 500 ]; then
                size_color="$RED"
            elif [ "$size_mb" -gt 200 ]; then
                size_color="$YELLOW"
            else
                size_color="$GREEN"
            fi
            
            # Déterminer le statut
            local status=""
            local status_color=""
            
            if should_keep_version "$version"; then
                status="GARDER"
                status_color="$GREEN"
                keep_size=$((keep_size + size_mb))
                keep_count=$((keep_count + 1))
            else
                status="SUPPRIMER"
                status_color="$RED"
                remove_size=$((remove_size + size_mb))
                remove_count=$((remove_count + 1))
            fi
            
            # Marquer la version active si détectée
            if [ "$version" = "$active_version" ]; then
                status="${status} (active)"
            fi
            
            printf "${size_color}[%4sM]${NC} %-20s ${status_color}%s${NC}\n" "$size_mb" "$version" "$status"
        fi
    done
    
    if [ "$has_versions" = false ]; then
        echo -e "${YELLOW}Aucune version trouvée dans $versions_dir${NC}"
        echo -e "${BLUE}Versions détectées par DVM:${NC}"
        dvm list 2>/dev/null | while read version; do
            echo -e "  ${CYAN}$version${NC}"
        done
        return 1
    fi
    
    echo ""
    echo -e "${BLUE}=== Résumé ===${NC}"
    echo -e "  ${GREEN}À garder: $keep_count versions (${keep_size}M)${NC}"
    echo -e "  ${RED}À supprimer: $remove_count versions (${remove_size}M)${NC}"
    echo -e "  ${CYAN}Total: $((keep_count + remove_count)) versions (${total_size}M)${NC}"
    echo ""
    local remove_size_gb=$(echo "scale=1; $remove_size/1024" | bc -l 2>/dev/null || echo "$((remove_size/1024))")
    echo -e "  ${YELLOW}Espace libérable: ${remove_size}M (~${remove_size_gb}GB)${NC}"
}

# Fonction pour nettoyer les versions DVM
cleanup_dvm_versions() {
    echo -e "${BLUE}=== Nettoyage des versions Dart DVM ===${NC}"
    echo ""
    
    local versions_dir=$(get_dart_versions_dir)
    
    if [ ! -d "$versions_dir" ]; then
        echo -e "${RED}Répertoire des versions Dart non trouvé!${NC}"
        return 1
    fi
    
    # Afficher ce qui va être supprimé
    echo -e "${YELLOW}Versions qui seront supprimées:${NC}"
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
        echo -e "${GREEN}Aucune version à supprimer. Seule la version 3.8.3 est installée ou aucune version trouvée.${NC}"
        return 0
    fi
    
    echo ""
    local total_gb=$(echo "scale=1; $total_to_remove/1024" | bc -l 2>/dev/null || echo "$((total_to_remove/1024))")
    echo -e "${YELLOW}Espace total à libérer: ${total_to_remove}M (~${total_gb}GB)${NC}"
    echo ""
    
    # Demander confirmation
    echo -e "${RED}ATTENTION: Cette action va supprimer définitivement ces versions Dart!${NC}"
    echo -e "${YELLOW}Version conservée: ${KEEP_VERSIONS[*]}${NC}"
    echo ""
    read -p "Confirmez-vous la suppression? (oui/non): " confirm
    
    if [[ "$confirm" != "oui" && "$confirm" != "y" && "$confirm" != "yes" ]]; then
        echo "Annulé."
        return 0
    fi
    
    # Effectuer la suppression
    echo ""
    echo -e "${BLUE}Suppression en cours...${NC}"
    
    local deleted_count=0
    local freed_space=0
    
    for version_dir in "${versions_to_remove[@]}"; do
        local version=$(basename "$version_dir")
        local size_mb=$(get_directory_size "$version_dir")
        
        echo -e "Suppression de ${YELLOW}$version${NC}..."
        
        if rm -rf "$version_dir" 2>/dev/null; then
            deleted_count=$((deleted_count + 1))
            freed_space=$((freed_space + size_mb))
            echo -e "  ${GREEN}[✓] $version supprimée (${size_mb}M)${NC}"
        else
            echo -e "  ${RED}[✗] Erreur lors de la suppression de $version${NC}"
        fi
    done
    
    echo ""
    echo -e "${GREEN}=== Nettoyage terminé ===${NC}"
    echo -e "${GREEN}[✓] $deleted_count versions supprimées${NC}"
    freed_gb=$(echo "scale=1; $freed_space/1024" | bc -l 2>/dev/null || echo "$((freed_space/1024))")
    echo -e "${GREEN}[✓] Espace libéré: ${freed_space}M (~${freed_gb}GB)${NC}"
    echo ""
    echo -e "${BLUE}Version conservée:${NC}"
    for version in "${KEEP_VERSIONS[@]}"; do
        echo -e "  ${GREEN}[✓] $version${NC}"
    done
    
    echo ""
    echo -e "${CYAN}💡 Conseil: Vous pouvez définir 3.8.3 comme version par défaut avec:${NC}"
    echo -e "   ${GRAY}dvm use 3.8.3${NC}"
}

# Fonction pour vérifier la configuration DVM
check_dvm_config() {
    echo -e "${BLUE}=== Vérification de la configuration DVM ===${NC}"
    echo ""
    
    # Vérifier si DVM est installé
    if ! command -v dvm >/dev/null 2>&1; then
        echo -e "${RED}[✗] DVM n'est pas installé ou pas dans le PATH${NC}"
        return 1
    fi
    
    echo -e "${GREEN}[✓] DVM est installé${NC}"
    
    # Afficher la version DVM
    local dvm_version=$(dvm version 2>/dev/null | head -1)
    if [ -n "$dvm_version" ]; then
        echo -e "${GREEN}[✓] $dvm_version${NC}"
    fi
    
    # Vérifier le répertoire d'installation
    local dvm_dir=$(get_dvm_install_dir)
    if [ -d "$dvm_dir" ]; then
        echo -e "${GREEN}[✓] Répertoire DVM: $dvm_dir${NC}"
    else
        echo -e "${RED}[✗] Répertoire DVM non trouvé: $dvm_dir${NC}"
    fi
    
    # Vérifier le répertoire des versions
    local versions_dir=$(get_dart_versions_dir)
    if [ -d "$versions_dir" ]; then
        echo -e "${GREEN}[✓] Répertoire versions: $versions_dir${NC}"
        local total_versions=$(find "$versions_dir" -maxdepth 1 -type d | wc -l)
        total_versions=$((total_versions - 1))  # Exclure le répertoire parent
        echo -e "${GREEN}[✓] Versions installées: $total_versions${NC}"
    else
        echo -e "${YELLOW}[!] Répertoire versions non trouvé: $versions_dir${NC}"
    fi
    
    # Lister les versions via DVM
    echo ""
    echo -e "${BLUE}Versions détectées par DVM:${NC}"
    if command -v dvm >/dev/null 2>&1; then
        dvm list 2>/dev/null | while read version; do
            if [ -n "$version" ]; then
                echo -e "  ${CYAN}$version${NC}"
            fi
        done
    fi
    
    echo ""
}

# Fonction pour afficher les versions à conserver
show_keep_list() {
    echo -e "${BLUE}=== Versions configurées pour être conservées ===${NC}"
    echo ""
    for version in "${KEEP_VERSIONS[@]}"; do
        echo -e "  ${GREEN}[✓] $version${NC}"
    done
    echo ""
    echo -e "${GRAY}Pour modifier cette liste, éditez la variable KEEP_VERSIONS dans le script.${NC}"
}

# Fonction d'aide
show_help() {
    echo -e "${BLUE}DVM Dart Cleaner${NC}"
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -l, --list      Liste toutes les versions installées avec leur statut"
    echo "  -c, --clean     Lance le nettoyage (par défaut)"
    echo "  -k, --keep      Affiche les versions configurées pour être conservées"
    echo "  -s, --status    Vérifie la configuration DVM"
    echo "  -h, --help      Affiche cette aide"
    echo ""
    echo "Exemples:"
    echo "  $0              # Lance le nettoyage"
    echo "  $0 -l           # Liste les versions"
    echo "  $0 -s           # Vérifie la config DVM"
    echo ""
    echo "Note: Ce script supprime toutes les versions Dart sauf 3.8.3"
}

# Point d'entrée principal
main() {
    case "${1:-}" in
        -l|--list)
            list_dvm_versions
            ;;
        -c|--clean|"")
            check_dvm_config
            echo ""
            list_dvm_versions
            echo ""
            cleanup_dvm_versions
            ;;
        -k|--keep)
            show_keep_list
            ;;
        -s|--status)
            check_dvm_config
            ;;
        -h|--help)
            show_help
            ;;
        *)
            echo -e "${RED}Option inconnue: $1${NC}"
            show_help
            exit 1
            ;;
    esac
}

main "$@"