process SUMMARY_STAPHYLOCOCCUS_TYPE {
    tag "$meta.id"
    label 'process_low'

    input:
    val (meta)
    path (agr_report)
    path (mlst_report)
    path (spatyper_report)
    path (staphopiasccmec_report)


    output:
    path "staph_types_consolidated.tsv", emit: consolidated

    script:
    """
    set -euo pipefail

    output_file="staph_types_consolidated.tsv"

    # --- MLST: columna 1 = archivo (ej. C2Sau001.scaffolds.fasta), columna 4 = ST ---
    awk -F'\\t' '{ print \$1 "\\t" \$4 }' "${mlst_report}" \\
        | sort -k1,1 > mlst_extracted.tsv

    # --- Spatyper: columna 1 = ID, columna 4 = spa-type ---
    tail -n +2 "${spatyper_report}" \\
        | awk -F'\\t' '{ print \$1 "\\t" \$4 }' \\
        | sort -k1,1 > spatyper_extracted.tsv

    # --- Agrvate: columna 1 = ID, columna 2 = agr group ---
    tail -n +2 "${agr_report}" \\
        | awk -F'\\t' '{ print \$1 "\\t" \$3 }' \\
        | sort -k1,1 > agr_extracted.tsv

    # --- StaphopiaSCCmec: construye el string de resultado conservando el ID (columna 1) ---
    header=\$(head -n 1 "${staphopiasccmec_report}")
    IFS=\$'\\t' read -r -a columns <<< "\$header"


    extract_results() {
        row=("\$@")
        result=()
        for i in "\${!row[@]}"; do
            if [[ "\${row[\$i]}" == "True" ]]; then
                result+=("\${columns[\$i]}")
            fi
        done
        echo "\${result[*]}" | tr ' ' '-'
    }

    > sccmec_extracted.tsv
    tail -n +2 "${staphopiasccmec_report}" | while IFS=\$'\\t' read -r -a row; do
        id="\${row[0]}"
        id="\${id%.*}"
        result=\$(extract_results "\${row[@]}")
        echo -e "\${id}\\t\${result}" >> sccmec_extracted.tsv
    done
    sort -k1,1 sccmec_extracted.tsv -o sccmec_extracted.tsv

    # --- Join por ID de muestra ---
    # -a1 -a2 conserva muestras que falten en algún reporte; -e NA rellena huecos
    join -t\$'\\t' -a1 -a2 -e "NA" -o auto mlst_extracted.tsv spatyper_extracted.tsv \\
        | join -t\$'\\t' -a1 -a2 -e "NA" -o auto - agr_extracted.tsv \\
        | join -t\$'\\t' -a1 -a2 -e "NA" -o auto - sccmec_extracted.tsv \\
        | sort -k1,1 > joined.tsv

    echo -e "Sample\\tmlst\\tspatyper\\tagr_group\\tscc_mec" > "\$output_file"
    cat joined.tsv >> "\$output_file"
    """
}