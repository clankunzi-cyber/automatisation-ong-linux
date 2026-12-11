#!/usr/bin/env bash
# Mini systeme de gestion pour une ONG - usage pedagogique
set -Eeuo pipefail
umask 027

ROOT="${ONG_ROOT:-$HOME/ong}"
DEPARTMENTS=(administration finances projets ressources_humaines)

usage() {
  cat <<'HELP'
Usage: ong-admin.sh {init|status|search MOTIF|backup|permissions}
  init         Cree l'arborescence de travail et des fichiers d'exemple
  status       Affiche les processus, CPU/memoire et espace disque
  search TEXTE Recherche un texte dans les fichiers de l'ONG
  backup       Cree une archive datee des donnees
  permissions Applique des permissions prudentes aux dossiers/fichiers

Variable optionnelle: ONG_ROOT (par defaut: $HOME/ong)
HELP
}

init_tree() {
  mkdir -p "$ROOT"/{departements,sauvegardes,rapports}
  for dept in "${DEPARTMENTS[@]}"; do
    mkdir -p "$ROOT/departements/$dept"/{documents,archives}
    touch "$ROOT/departements/$dept/README.txt"
  done
  if [[ ! -s "$ROOT/departements/administration/README.txt" ]]; then
    cat > "$ROOT/departements/administration/README.txt" <<'EOF'
Documents administratifs de l'ONG.
Ne placez pas de donnees personnelles sensibles dans cet exemple.
EOF
  fi
  printf 'Arborescence initialisee : %s\n' "$ROOT"
  find "$ROOT" -maxdepth 3 -type d -print
}

status_report() {
  local report="$ROOT/rapports/etat_$(date +%F_%H%M%S).txt"
  mkdir -p "$ROOT/rapports"
  {
    echo "Rapport systeme - $(date --iso-8601=seconds)"
    echo "Hote : $(hostname)"
    echo; echo '--- Processus (extrait) ---'; ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -n 11
    echo; echo '--- Memoire (MiB) ---'; free -m
    echo; echo '--- Disques ---'; df -h
    echo; echo '--- Instantane interactif top (5 secondes) ---'
    timeout 5 top -b -n 1 | head -n 15 || true
  } | tee "$report"
  echo "Rapport enregistre : $report"
}

search_files() {
  local query="${1:?Indiquez un texte a rechercher.}"
  [[ -d "$ROOT" ]] || { echo "Dossier absent : $ROOT (lancer init)" >&2; return 1; }
  # -I saute les binaires; -- rend un motif commencant par '-' non ambigu.
  find "$ROOT/departements" -type f -print0 | xargs -0 -r grep -nI -- "$query" || true
}

backup_data() {
  [[ -d "$ROOT/departements" ]] || { echo 'Lancer init avant la sauvegarde.' >&2; return 1; }
  local dest="$ROOT/sauvegardes" archive="$ROOT/sauvegardes/ong_$(date +%F_%H%M%S).tar.gz"
  mkdir -p "$dest"
  tar -czf "$archive" -C "$ROOT" departements rapports
  chmod 600 "$archive"
  echo "Sauvegarde creee : $archive"
  echo 'Verification de la liste archivee :'
  tar -tzf "$archive" | head -n 20
}

set_permissions() {
  [[ -d "$ROOT" ]] || { echo 'Dossier absent : lancer init.' >&2; return 1; }
  # Pas de sudo implicite : le proprietaire execute ce script sur son espace.
  find "$ROOT/departements" -type d -exec chmod 750 {} +
  find "$ROOT/departements" -type f -exec chmod 640 {} +
  find "$ROOT/sauvegardes" -type d -exec chmod 700 {} + 2>/dev/null || true
  find "$ROOT/sauvegardes" -type f -exec chmod 600 {} + 2>/dev/null || true
  echo 'Permissions appliquees : repertoires departements 750, fichiers 640, sauvegardes 700/600.'
}

main() {
  local action="${1:-}"
  case "$action" in
    init) init_tree ;;
    status) status_report ;;
    search) shift; search_files "$@" ;;
    backup) backup_data ;;
    permissions) set_permissions ;;
    -h|--help|help|'') usage ;;
    *) echo "Action inconnue : $action" >&2; usage >&2; return 2 ;;
  esac
}
main "$@"
