# VictorPizarroR/StaPhyloRes: Output

## Introducción

Este documento describe la salida que produce el pipeline. Los directorios que se listan a continuación se crean dentro del directorio indicado en `--outdir` cuando el pipeline termina. Todas las rutas son relativas a ese directorio.

Cada herramienta publica en un directorio propio y, cuando se ejecuta contra varias bases de datos, en un subdirectorio por base de datos. Además de los resultados por muestra, el pipeline genera un consolidado por análisis (`csvtk concat`) para facilitar la lectura en lote.

```text
<outdir>/
├── qc/
│   ├── fastqc/raw/        # calidad de las lecturas crudas
│   ├── fastqc/trim/       # calidad tras el trimado
│   └── fastp/             # informe y log del trimado
├── assembly/
│   ├── unicycler/         # ensamblados (*.scaffolds.fasta) y grafos (*.gfa.gz)
│   └── quast/             # métricas de calidad del ensamblado
├── annotation/
│   └── prokka/            # anotación estructural y funcional
├── resistance/
│   ├── mykrobe/           # predicción fenotípica de sensibilidad
│   ├── ariba/             # databases/, resfinder/, plasmidfinder/, card/
│   ├── abricate/resfinder/
│   └── staramr/
├── virulence/
│   ├── ariba/vfdb_core/
│   └── abricate/          # vfdb/ y staph/ (base personalizada)
├── typing/
│   ├── mlst/  spatyper/  sccmec/  agrvate/
│   └── staph_types_consolidated.tsv
├── phylogeny/
│   ├── mash_screen/       # *.screen.tab por muestra
│   ├── reference/         # genoma de referencia común y su descarga desde NCBI
│   ├── snippy/            # variantes por muestra y alineamiento core
│   ├── iqtree/            # árbol de máxima verosimilitud
│   ├── mashtree/          # árbol de distancias entre ensamblados
│   └── gubbins/           # árbol corregido por recombinación (--gubbins)
├── multiqc/
└── pipeline_info/
```

## Control de calidad y trimado

<details markdown="1">
<summary>Ficheros de salida</summary>

- `qc/fastqc/raw/`
  - `*_fastqc.html`: informe de calidad de las lecturas crudas.
  - `*_fastqc.zip`: datos tabulados e imágenes del informe.
- `qc/fastqc/trim/`
  - `*.trim_fastqc.html`: lo mismo, tras el trimado.
- `qc/fastp/`
  - `*.fastp.html` / `*.fastp.json`: informe del trimado.
  - `*.fastp.log`: log de ejecución.

</details>

[FastQC](http://www.bioinformatics.babraham.ac.uk/projects/fastqc/) describe la distribución de calidades, el contenido por base, la contaminación por adaptadores y las secuencias sobrerrepresentadas. [fastp](https://github.com/OpenGene/fastp) recorta adaptadores y bases de baja calidad; su informe JSON es el que MultiQC usa para mostrar cuántas lecturas sobreviven al filtrado.

![MultiQC - FastQC sequence counts plot](images/mqc_fastqc_counts.png)

![MultiQC - FastQC mean quality scores plot](images/mqc_fastqc_quality.png)

![MultiQC - FastQC adapter content plot](images/mqc_fastqc_adapter.png)

## Ensamblaje y anotación

<details markdown="1">
<summary>Ficheros de salida</summary>

- `assembly/unicycler/`
  - `*.scaffolds.fasta`: ensamblado de la muestra. Es la entrada de todos los análisis sobre ensamblados.
  - `*.assembly.gfa.gz`: grafo del ensamblado.
  - `*.unicycler.log`: log de ejecución.
- `assembly/quast/`
  - `report.tsv` / `report.html`: N50, número de contigs, longitud total y GC de todas las muestras.
- `annotation/prokka/`
  - `<muestra>/*.gff`, `*.gbk`, `*.faa`, `*.ffn`: anotación en los formatos habituales.
  - `<muestra>/*.txt`: resumen de features anotadas (lo recoge MultiQC).

</details>

[Unicycler](https://github.com/rrwick/Unicycler) ensambla cada aislado a partir de las lecturas trimadas, [QUAST](https://github.com/ablab/quast) evalúa la calidad del ensamblado y [Prokka](https://github.com/tseemann/prokka) lo anota.

Una muestra cuyo ensamblado falle (por ejemplo, por cobertura insuficiente) no detiene la ejecución: se registra en el log y el resto de muestras continúa. Conviene revisar `assembly/quast/report.tsv` antes de interpretar los análisis posteriores.

## Resistencia y virulencia

<details markdown="1">
<summary>Ficheros de salida</summary>

- `resistance/mykrobe/`
  - `*.csv` / `*.json`: predicción de sensibilidad por antibiótico.
  - `mykrobe-report.csv`: consolidado de todas las muestras.
- `resistance/ariba/<base>/` y `virulence/ariba/vfdb_core/`
  - `<muestra>-report.tsv`: genes detectados por muestra, con la columna `Sample` añadida.
  - `ariba-<base>-report.tsv` / `ariba-<base>-summary.csv`: consolidados.
  - `resistance/ariba/databases/`: las bases descargadas e indexadas, reutilizables con `--ariba_db_dir`.
- `resistance/abricate/resfinder/`, `virulence/abricate/vfdb/`, `virulence/abricate/staph/`
  - `<muestra>_<base>.txt`: coincidencias por muestra.
  - `abricate-<base>-summary.tsv`: consolidado.
- `resistance/staramr/`
  - `<muestra>/`: `summary.tsv`, `detailed_summary.tsv`, `resfinder.tsv`, `plasmidfinder.tsv`, `pointfinder.tsv`, `results.xlsx`.
  - `staramr-summary.tsv`: consolidado.

</details>

[Mykrobe](https://github.com/Mykrobe-tools/mykrobe) predice el fenotipo de sensibilidad a partir de las lecturas. [ARIBA](https://github.com/sanger-pathogens/ariba) busca genes de resistencia y virulencia directamente sobre las lecturas cortas (ResFinder, CARD, PlasmidFinder y VFDB), mientras que [ABRicate](https://github.com/tseemann/abricate) y [staramr](https://github.com/phac-nml/staramr) trabajan sobre los ensamblados. Usar ambas aproximaciones permite contrastar los hallazgos: ARIBA detecta genes que el ensamblado puede haber colapsado, y ABRicate da el contexto genómico.

`staramr` se ejecuta con `--pointfinder-organism staphylococcus_aureus`, de modo que `pointfinder.tsv` recoge las mutaciones puntuales descritas para la especie.

## Tipificación molecular

<details markdown="1">
<summary>Ficheros de salida</summary>

- `typing/mlst/`: `<muestra>.tsv` y `mlst-report.tsv` (secuencia tipo, ST).
- `typing/spatyper/`: `<muestra>.tsv` y `spatyper-report.tsv` (tipo spa y repeticiones).
- `typing/sccmec/`: `<muestra>.tsv` y `staphopiasccmec-report.tsv` (tipo de casete SCCmec).
- `typing/agrvate/`: `<muestra>-summary.tab` y `agrvate-report.tsv` (grupo agr).
- `typing/staph_types_consolidated.tsv`: **tabla final de tipificación**, una fila por muestra con las columnas `Sample`, `mlst`, `spatyper`, `agr_group` y `scc_mec`.

</details>

[mlst](https://github.com/tseemann/mlst), [spaTyper](https://github.com/HCGB-IGTP/spaTyper), [staphopia-sccmec](https://github.com/staphopia/staphopia-sccmec) y [AgrVATE](https://github.com/VishnuRaghuram94/AgrVATE) cubren los cuatro esquemas de tipificación habituales en *S. aureus*. El fichero `staph_types_consolidated.tsv` los une por identificador de muestra; las muestras que falten en alguno de los informes aparecen con `NA` en la columna correspondiente en lugar de desaparecer de la tabla.

## Filogenia

<details markdown="1">
<summary>Ficheros de salida</summary>

- `phylogeny/mash_screen/`: `<muestra>.screen.tab`, con los genomas de RefSeq más próximos a cada aislado.
- `phylogeny/reference/`
  - `<muestra>.best_complete_match.tab`: mejor coincidencia completa por muestra.
  - `counter_complete_mash.tab`: recuento de coincidencias entre todas las muestras.
  - `best_genome.tab`: accession del genoma de referencia elegido para el conjunto.
  - `*_genomic.gbff`: el genoma descargado desde NCBI.
- `phylogeny/snippy/`
  - `<muestra>/`: variantes por muestra (`.vcf`, `.tab`, `.bam`, `.aligned.fa`).
  - `snp-core.aln` / `snp-core.full.aln`: alineamiento core de SNPs.
- `phylogeny/iqtree/`: `*.treefile` (árbol en Newick), `*.iqtree` (informe) y `*.log`.
- `phylogeny/mashtree/`: árbol de distancias entre ensamblados, sin alineamiento previo.
- `phylogeny/gubbins/`: árbol corregido por recombinación y predicciones de regiones recombinantes (solo con `--gubbins`).

</details>

Este bloque solo se ejecuta con `--phylogeny` y requiere `--mash_reference` con el sketch de RefSeq. [MASH](https://mash.readthedocs.io/) identifica el genoma de referencia más frecuente entre las muestras, [ncbi-genome-download](https://github.com/kblin/ncbi-genome-download) lo descarga, [Snippy](https://github.com/tseemann/snippy) llama variantes contra él y construye el alineamiento core, e [IQ-TREE](http://www.iqtree.org/) infiere el árbol. [Mashtree](https://github.com/lskatz/mashtree) ofrece una reconstrucción independiente, mucho más rápida, basada en distancias entre ensamblados: sirve de control de la topología obtenida por SNPs. [Gubbins](https://github.com/sanger-pathogens/gubbins) corrige el efecto de la recombinación sobre el árbol.

## MultiQC

<details markdown="1">
<summary>Ficheros de salida</summary>

- `multiqc/`
  - `multiqc_report.html`: informe único con todas las muestras.
  - `multiqc_data/`: estadísticas parseadas de cada herramienta.
  - `multiqc_plots/`: imágenes estáticas del informe.

</details>

[MultiQC](http://multiqc.info) reúne en un solo HTML la calidad de las lecturas (FastQC crudas y trimadas, fastp), del ensamblado (QUAST) y de la anotación (Prokka), junto con el resumen de parámetros y las versiones de software de la ejecución.

## Información de la ejecución

<details markdown="1">
<summary>Ficheros de salida</summary>

- `pipeline_info/`
  - Informes de Nextflow: `execution_report_*.html`, `execution_timeline_*.html`, `execution_trace_*.txt` y `pipeline_dag_*.html`.
  - `nf_core_pipeline_software_mqc_versions.yml`: versión exacta de cada herramienta ejecutada.
  - `pipeline_report.html` / `pipeline_report.txt`: solo si se usa `--email` o `--email_on_fail`.
  - `params_*.json`: parámetros de la ejecución.

</details>

[Nextflow](https://www.nextflow.io/docs/latest/tracing.html) genera estos informes para diagnosticar errores y revisar tiempos y consumo de recursos. El fichero de versiones es el que debe citarse en los métodos de una publicación: recoge la versión real con la que se ejecutó cada herramienta, no la documentada.
