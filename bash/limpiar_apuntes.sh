#!/bin/bash
# limpiar_sufijos.sh
# Elimina sufijos _123 y (123) de todos los PDF, manteniendo el más reciente por base

cd "$(dirname "$0")" || exit 1
shopt -s nullglob

# 1. Obtener todos los PDFs
archivos=( *.pdf )
[ ${#archivos[@]} -eq 0 ] && exit 0

# 2. Agrupar por nombre base (sin sufijos)
declare -A grupos

for f in "${archivos[@]}"; do
    base="${f%.pdf}"
    base="${base%_[0-9]*}"      # elimina _123
    base="${base% ([0-9]*)}"    # elimina (123)
    grupos["$base"]+="$f|"      # guardar archivo en grupo separado por |
done

# 3. Procesar cada grupo
for base in "${!grupos[@]}"; do
    # Reconstruir lista de archivos del grupo
    IFS='|' read -ra miembros <<< "${grupos["$base"]}"
    
    # Si solo hay un miembro, renombrarlo directamente a base.pdf (si no es ya)
    if [ ${#miembros[@]} -eq 1 ]; then
        f="${miembros[0]}"
        if [ "$f" != "${base}.pdf" ]; then
            mv -f "$f" "${base}.pdf"
        fi
        continue
    fi
    
    # Si hay varios, encontrar el más reciente
    newest=$(ls -t "${miembros[@]}" 2>/dev/null | head -n1)
    
    # Eliminar los demás
    for f in "${miembros[@]}"; do
        [ "$f" != "$newest" ] && rm "$f"
    done
    
    # Renombrar el más reciente a base.pdf (si no lo es ya)
    if [ "$newest" != "${base}.pdf" ]; then
        mv -f "$newest" "${base}.pdf"
    fi
done
