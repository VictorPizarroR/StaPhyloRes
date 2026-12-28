# StaPhyloRes: Changelog

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## v1.0.0 - [2026-12-28]

Primera versión estable de StaPhyloRes. Pipeline de análisis de resistencia,
virulencia, tipificación molecular y filogenia en *Staphylococcus aureus*,
desarrollado como Trabajo de Fin de Máster (Máster Universitario en
Bioinformática, Universidad Europea de Madrid) sobre la plantilla de
[nf-core](https://nf-co.re/).

### `Added`

- Perfiles de prueba reales (`test` y `test_full`) con dos aislados de
  *S. aureus* (`ERR044595`, `ERR064912`) de nf-core/test-datasets, en sustitución
  de los datos de SARS-CoV-2 que traía la plantilla.
- Integración continua operativa: un job `preview` que resuelve la configuración
  y construye el DAG en menos de un minuto, y la ejecución del perfil `test`
  sobre Nextflow 23.04.0 y `latest-everything`, con comprobación de que se
  generan el consolidado de tipado y el fichero de versiones de software.
- Validación de parámetros incompatibles: `--phylogeny` exige ensamblados y
  `--mash_reference`; se avisa cuando `--skip_unicycler` desactiva pasos
  dependientes.
- Citas y bibliografía de todas las herramientas en el informe de MultiQC,
  generadas según los análisis realmente ejecutados.
- Informe de MultiQC ampliado con las estadísticas de Prokka.
- `docs/output.md` describe la estructura real del directorio de resultados.

### `Fixed`

- El workflow de CI nunca se ejecutaba: la condición `github.repository` tenía
  una comilla sin cerrar y un nombre de repositorio incompleto.
- `--phylogeny` combinado con `--skip_unicycler` abortaba la ejecución al
  consumir un canal de ensamblados sin definir.
- Los contenedores Docker de ARIBA, MASH, Snippy y ncbi-genome-download no
  existían bajo el registro configurado (`quay.io`) o no coincidían con la
  versión declarada en conda y Singularity; ahora los tres perfiles resuelven
  exactamente la misma versión de cada herramienta.
- Dos desajustes heredados de los módulos de nf-core: MultiQC declaraba 1.19 en
  conda y 1.21 en el contenedor, y `snippy/core` usaba el build `hdfd78af_1` en
  Docker frente al `hdfd78af_2` de Singularity. Ambos quedan alineados.
- El reporte de versiones de software solo recogía fastp y FastQC: los
  subworkflows locales (`ARIBA`, `ABRICATE`, `STAPTYPES`) construían el canal de
  versiones pero nunca lo exportaban.
- Todos los alias de una misma herramienta publicaban en el mismo directorio
  (`abricate/`, `summary/`), con riesgo de sobrescritura. Los resultados se
  publican ahora en un árbol por análisis y base de datos.
- `resources/Crear_CSV.bash` no reconocía los nombres `_R1_001.fastq.gz` que
  documenta el propio README, partía los identificadores que contienen guiones
  bajos, escribía rutas relativas y no llegaba a ordenar la salida.
- Se elimina el borrado del fichero `LOCK` de la caché de Nextflow al cargar
  `main.nf`, que actuaba sobre la sesión en curso.
- `--ariba_db_dir` estaba documentado como `--ariba_bd_dir` y el valor por
  defecto de `--max_memory` figuraba como 12 GB en lugar de 128 GB.

### `Changed`

- `check_max()` se sustituye por `process.resourceLimits`, y la variable de
  nivel superior `trace_timestamp` por el parámetro `trace_report_suffix`: el
  parser de configuración de Nextflow >= 25 rechazaba ambas, de modo que el
  pipeline no arrancaba con las versiones actuales de Nextflow. Esto eleva el
  requisito mínimo a Nextflow 24.04.0, que es la versión que introdujo
  `resourceLimits`, y la matriz de CI pasa de 23.04.0 a 24.04.0.
- Recursos ajustados al coste real de cada paso sobre un genoma de ~2.8 Mb:
  ARIBA, Snippy, MASH_SCREEN, IQ-TREE y Gubbins dejan de ejecutarse con 2 CPU.
- `errorStrategy 'ignore'` sale del código de los módulos y pasa a
  `conf/modules.config`, reintentando los fallos de infraestructura y tolerando
  solo el fallo de una muestra concreta.
- Los módulos con parches propios se trasladan a `modules/local/`; los que solo
  diferían en su etiqueta de recursos (`fastp`, `fastqc`, `gubbins`, `iqtree`,
  `mashtree`, `quast`, `snippy/run`) vuelven a ser byte a byte idénticos al sha
  que fija `modules.json`, de modo que `nf-core modules lint` y
  `nf-core modules update` vuelven a ser utilizables. Los recursos pasan a
  ajustarse en `conf/base.config`, que es donde corresponde. Las dos únicas
  desviaciones que quedan en `modules/nf-core/` son la alineación de versión de
  `snippy/core` y de `multiqc` descritas más arriba.
- Los procesos locales que vivían en `subworkflows/local/` (`search.nf`,
  `search2.nf`, `staptype_sum.nf`) pasan a `modules/local/`.

### `Removed`

- Módulos instalados pero nunca utilizados: `abricate/summary`, `mash/dist`,
  `mash/sketch`, `phispy`, `plasmidfinder` y `plasmidid`.
- El proceso `GENOME` (`subworkflows/local/genome.nf`), nunca importado y escrito
  con argumentos posicionales inexistentes en Nextflow.
- El canal `ch_to_genome` duplicado y la llamada comentada a `MASH_DIST`.
- Restos de la plantilla `nf-core/resvirpredictor` en documentación, esquema,
  configuración y nombres de fichero.
- Ficheros `:Zone.Identifier` de Windows, ahora ignorados en `.gitignore`.

### `Dependencies`

| Herramienta | Versión |
| --- | --- |
| FastQC | 0.12.1 |
| fastp | 0.23.4 |
| Unicycler | 0.5.0 |
| QUAST | 5.2.0 |
| Prokka | 1.14.6 |
| Mykrobe | 0.11.0 |
| ARIBA | 2.14.6 |
| ABRicate | 1.0.1 |
| staramr | 0.10.0 |
| mlst | 2.23.0 |
| spaTyper | 0.3.3 |
| staphopia-sccmec | 1.0.0 |
| AgrVATE | 1.0.2 |
| MASH | 2.3 |
| ncbi-genome-download | 0.3.3 |
| Snippy | 4.6.0 |
| IQ-TREE | 2.3.0 |
| Mashtree | 1.2.0 |
| Gubbins | 3.0.0 |
| csvtk | 0.30.0 |
| MultiQC | 1.21 |

### `Deprecated`

- El plugin `nf-validation` está en desuso en favor de `nf-schema`. La migración
  queda pendiente para una versión posterior; a día de hoy sigue resolviéndose
  correctamente.
- La rama `edge` de Nextflow activa el parser estricto de ficheros `.nf` y el
  pipeline todavía no pasa por él. El CI lo vigila en un job no bloqueante
  (`forward compatibility`) en lugar de ignorarlo. `nextflow lint` señala las
  construcciones Groovy afectadas: `import` de nivel superior, bucles `for` clásicos,
  `new JsonSlurper()` y el parámetro implícito `it` en closures. Están casi todas
  en los subworkflows que aporta la plantilla de nf-core (`utils_nfcore_pipeline`,
  `utils_nextflow_pipeline`, `fastq_trim_fastp_fastqc`) y en los módulos `multiqc`
  y `prokka`. Hoy son solo avisos de lint: el runtime las ejecuta sin problema.
  Se resolverán al actualizar la plantilla.
