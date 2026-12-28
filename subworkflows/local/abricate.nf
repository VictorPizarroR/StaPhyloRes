//
// Subworkflow Instalar BD Persolanlizada, Run Abricate, Summary y concatenar resultados.
//

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT FUNCTIONS / MODULES / SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { ABRICATE_RUN                                 } from '../../modules/local/abricate/run/main'
include { CSVTK_CONCAT as SUMMARY_REPORT               } from '../../modules/local/csvtk/concat/main'

/*
========================================================================================
    SUBWORKFLOW TO INITIALISE PIPELINE
========================================================================================
*/

workflow ABRICATE {
    take:
    input_reads // channel: trimreads from fastp
    db_name     // string:  db version to use

    main:
    ch_versions = Channel.empty()
    
    //RUN ABRICATE
    ABRICATE_RUN (input_reads, db_name)

    ABRICATE_RUN.out.summary.collect{meta, summary -> summary}
        .map{ summary -> [[id:"abricate-${db_name}-summary"], summary]}
        .set{ ch_merge_summary }

    //RUN SUMMARY CSVTK
    SUMMARY_REPORT(ch_merge_summary, 'tsv', 'tsv', '--lazy-quotes')

    ch_versions = ch_versions.mix(
        ABRICATE_RUN.out.versions.first(),
        SUMMARY_REPORT.out.versions
    )

    emit:
    report   = ABRICATE_RUN.out.report    // channel: [ val(meta), path(txt) ]
    summary  = SUMMARY_REPORT.out.csv     // channel: [ val(meta), path(tsv) ]
    versions = ch_versions                // channel: [ path(versions.yml) ]
}