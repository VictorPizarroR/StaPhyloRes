#!/usr/bin/env bash
#
# Crea la samplesheet que espera StaPhyloRes (--input) a partir de un directorio
# con lecturas pareadas.
#
#   Uso: ./Crear_CSV.bash <directorio_de_entrada> [archivo_de_salida]
#
# Reconoce los sufijos de lectura habituales de Illumina:
#   _R1.fastq.gz / _R2.fastq.gz
#   _R1_001.fastq.gz / _R2_001.fastq.gz   (salida de bcl2fastq)
#   _1.fastq.gz / _2.fastq.gz             (ENA/SRA)
# y sus equivalentes con extensión .fq.gz.
#
# Los campos _S<n> y _L00<n> que añade bcl2fastq se eliminan del nombre de la
# muestra, de modo que varios lanes del mismo aislado comparten identificador: el
# pipeline los agrupa y concatena por sí solo (groupTuple en PIPELINE_INITIALISATION).
#
# Las rutas se escriben en absoluto, que es lo que necesita Nextflow cuando el
# pipeline se lanza desde otro directorio de trabajo.

set -euo pipefail

input_dir="${1:-}"
output_file="${2:-prepared_input.csv}"

if [ -z "$input_dir" ]; then
  echo "Uso: $0 <directorio_de_entrada> [archivo_de_salida]" >&2
  exit 1
fi

if [ ! -d "$input_dir" ]; then
  echo "Error: El directorio '$input_dir' no existe." >&2
  exit 1
fi

# De "MUESTRA_S1_L002_R1_001.fastq.gz" devuelve "MUESTRA_S1_L002 1".
# Imprime una línea vacía si el nombre no es una lectura pareada reconocible.
parse_read_name() {
  local stem="$1"

  # Quitar la extensión (.fastq.gz / .fq.gz)
  stem="${stem%.gz}"
  stem="${stem%.fastq}"
  stem="${stem%.fq}"

  # Quitar el sufijo de chunk de bcl2fastq (_001, _002, ...)
  if [[ "$stem" =~ _[0-9]{3}$ ]]; then
    stem="${stem%_*}"
  fi

  # Identificar el marcador de lectura al final del nombre
  if [[ "$stem" =~ _R([12])$ ]] || [[ "$stem" =~ _([12])$ ]]; then
    local read_number="${BASH_REMATCH[1]}"
    local run_key="${stem%_*}"
    [ -n "$run_key" ] || return 0
    printf '%s %s\n' "$run_key" "$read_number"
  fi
}

# De "MUESTRA_S1_L002" devuelve "MUESTRA".
sample_name_from_key() {
  local key="$1"
  key="$(printf '%s' "$key" | sed -E 's/_L[0-9]{3,4}$//')"
  key="$(printf '%s' "$key" | sed -E 's/_S[0-9]+$//')"
  printf '%s' "$key"
}

declare -A r1_files
declare -A r2_files

while IFS= read -r -d '' file; do
  filename="$(basename "$file")"
  parsed="$(parse_read_name "$filename")"
  [ -n "$parsed" ] || continue

  run_key="${parsed% *}"
  read_number="${parsed##* }"

  # Ruta absoluta: Nextflow resuelve las rutas relativas contra su launch dir,
  # que no tiene por qué ser este directorio.
  abs_path="$(cd "$(dirname "$file")" && pwd)/$filename"

  if [ "$read_number" = "1" ]; then
    if [ -n "${r1_files[$run_key]:-}" ]; then
      echo "Advertencia: hay más de un R1 para '$run_key'; se conserva ${r1_files[$run_key]}." >&2
      continue
    fi
    r1_files[$run_key]="$abs_path"
  else
    if [ -n "${r2_files[$run_key]:-}" ]; then
      echo "Advertencia: hay más de un R2 para '$run_key'; se conserva ${r2_files[$run_key]}." >&2
      continue
    fi
    r2_files[$run_key]="$abs_path"
  fi
done < <(find "$input_dir" -type f \( -name "*.fastq.gz" -o -name "*.fq.gz" \) -print0)

if [ "${#r1_files[@]}" -eq 0 ]; then
  echo "Error: No se encontró ninguna lectura R1 en '$input_dir'." >&2
  echo "       Se esperan nombres del tipo MUESTRA_R1.fastq.gz, MUESTRA_R1_001.fastq.gz o MUESTRA_1.fastq.gz." >&2
  exit 1
fi

# Escribir la samplesheet ordenada de forma reproducible
{
  echo "sample,fastq_1,fastq_2"
  for run_key in "${!r1_files[@]}"; do
    if [ -n "${r2_files[$run_key]:-}" ]; then
      echo "$(sample_name_from_key "$run_key"),${r1_files[$run_key]},${r2_files[$run_key]}"
    else
      echo "Advertencia: Se encontró R1 para '$run_key' pero falta su pareja R2; se omite." >&2
    fi
  done | LC_ALL=C sort
} > "$output_file"

# Avisar de los R2 que quedaron sin R1
for run_key in "${!r2_files[@]}"; do
  if [ -z "${r1_files[$run_key]:-}" ]; then
    echo "Advertencia: Se encontró R2 para '$run_key' pero falta su pareja R1; se omite." >&2
  fi
done

written=$(( $(wc -l < "$output_file") - 1 ))
echo "¡Completado! $written pareja(s) de lecturas escritas en: $output_file"
