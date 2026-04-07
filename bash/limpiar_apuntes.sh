#!/bin/bash
# limpiar_sufijos.sh - Limpia sufijos _digitos y (digitos) de PDFs, manteniendo el más reciente
# Uso: ./limpiar_sufijos.sh [--dry-run] [--papelera] [DIRECTORIO]

set -euo pipefail
shopt -s nullglob

# ------------- Configuración inicial -------------
DRY_RUN=false
USE_TRASH=false
TARGET_DIR="."

# ------------- Procesar argumentos -------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=true ;;
        --papelera) USE_TRASH=true ;;
        --help) 
            echo "Uso: $0 [--dry-run] [--papelera] [DIRECTORIO]"
            echo "  --dry-run    Muestra qué haría sin ejecutar"
            echo "  --papelera   Mueve archivos eliminados a ~/.papelera_pdfs con timestamp"
            echo "  DIRECTORIO   Carpeta a procesar (por defecto: directorio actual)"
            exit 0
            ;;
        -*)
            echo "Error: Opción desconocida $1" >&2
            exit 1
            ;;
        *)
            TARGET_DIR="$1"
            ;;
    esac
    shift
done

# ------------- Funciones -------------
log() { 
    echo "[INFO] $(date '+%Y-%m-%d %H:%M:%S') - $1"
}

error() {
    echo "[ERROR] $(date '+%Y-%m-%d %H:%M:%S') - $1" >&2
}

# run ejecuta comandos de forma segura (sin eval)
run() {
    if $DRY_RUN; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

# ------------- Preparación -------------
cd "$TARGET_DIR" || { error "No se puede acceder a $TARGET_DIR"; exit 1; }
log "Procesando directorio: $(pwd)"

TRASH_DIR="$HOME/.papelera_pdfs"
if $USE_TRASH && ! $DRY_RUN; then
    mkdir -p "$TRASH_DIR"
fi

# ------------- Obtener archivos PDF -------------
archivos=( *.pdf )
if [ ${#archivos[@]} -eq 0 ]; then
    log "No hay PDFs en el directorio"
    exit 0
fi

# ------------- Agrupar por nombre base -------------
declare -A grupos
for f in "${archivos[@]}"; do
    base="${f%.pdf}"
    base="${base%_[0-9]*}"
    base="${base% ([0-9]*)}"
    grupos["$base"]+="$f|"
done

# ------------- Procesar cada grupo -------------
for base in "${!grupos[@]}"; do
    IFS='|' read -ra miembros <<< "${grupos["$base"]}"
    # eliminar entradas vacías
    miembros=( "${miembros[@]}" )
    [ ${#miembros[@]} -eq 0 ] && continue

    # encontrar el más reciente (usando stat, con fallback a fecha de modificación)
    newest=""
    newest_time=0
    for f in "${miembros[@]}"; do
        [ -z "$f" ] && continue
        # Linux: stat -c %Y, macOS: stat -f %m (si se necesita portabilidad)
        if t=$(stat -c %Y "$f" 2>/dev/null); then
            :
        elif t=$(stat -f %m "$f" 2>/dev/null); then
            :
        else
            t=0
        fi
        if (( t > newest_time )); then
            newest_time=$t
            newest="$f"
        fi
    done

    log "Grupo '$base': más reciente = '$newest'"

    # eliminar (o mover a papelera) los demás
    for f in "${miembros[@]}"; do
        [ -z "$f" ] || [ "$f" = "$newest" ] && continue
        if $USE_TRASH; then
            # añadir timestamp para evitar colisiones en la papelera
            timestamp=$(date +%s)
            run mv -- "$f" "$TRASH_DIR/${timestamp}_$f"
        else
            run rm -- "$f"
        fi
    done

    # renombrar el más reciente al nombre base (si es necesario)
    if [ "$newest" != "${base}.pdf" ]; then
        # Si ya existe un destino que no sea el mismo archivo, moverlo a papelera o borrarlo
        if [ -e "${base}.pdf" ] && [ "${base}.pdf" != "$newest" ]; then
            log "El destino ${base}.pdf ya existe. Se eliminará/moverá."
            if $USE_TRASH; then
                timestamp=$(date +%s)
                run mv -- "${base}.pdf" "$TRASH_DIR/${timestamp}_${base}.pdf"
            else
                run rm -- "${base}.pdf"
            fi
        fi
        run mv -- "$newest" "${base}.pdf"
    fi
done

log "Proceso completado."
