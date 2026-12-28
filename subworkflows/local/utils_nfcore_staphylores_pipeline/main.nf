//
// Subworkflow with functionality specific to the StaPhyloRes pipeline
//

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT FUNCTIONS / MODULES / SUBWORKFLOWS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { UTILS_NFVALIDATION_PLUGIN } from '../../nf-core/utils_nfvalidation_plugin'
include { paramsSummaryMap          } from 'plugin/nf-validation'
include { fromSamplesheet           } from 'plugin/nf-validation'
include { UTILS_NEXTFLOW_PIPELINE   } from '../../nf-core/utils_nextflow_pipeline'
include { completionEmail           } from '../../nf-core/utils_nfcore_pipeline'
include { completionSummary         } from '../../nf-core/utils_nfcore_pipeline'
include { dashedLine                } from '../../nf-core/utils_nfcore_pipeline'
include { nfCoreLogo                } from '../../nf-core/utils_nfcore_pipeline'
include { imNotification            } from '../../nf-core/utils_nfcore_pipeline'
include { UTILS_NFCORE_PIPELINE     } from '../../nf-core/utils_nfcore_pipeline'
include { workflowCitation          } from '../../nf-core/utils_nfcore_pipeline'

/*
========================================================================================
    SUBWORKFLOW TO INITIALISE PIPELINE
========================================================================================
*/

workflow PIPELINE_INITIALISATION {

    take:
    version           // boolean: Display version and exit
    help              // boolean: Display help text
    validate_params   // boolean: Boolean whether to validate parameters against the schema at runtime
    monochrome_logs   // boolean: Do not use coloured log outputs
    nextflow_cli_args //   array: List of positional nextflow CLI args
    outdir            //  string: The output directory where the results will be saved
    input             //  string: Path to input samplesheet

    main:

    ch_versions = Channel.empty()

    //
    // Print version and exit if required and dump pipeline parameters to JSON file
    //
    UTILS_NEXTFLOW_PIPELINE (
        version,
        true,
        outdir,
        workflow.profile.tokenize(',').intersect(['conda', 'mamba']).size() >= 1
    )

    //
    // Validate parameters and generate parameter summary to stdout
    //
    pre_help_text = nfCoreLogo(monochrome_logs)
    post_help_text = '\n' + workflowCitation() + '\n' + dashedLine(monochrome_logs)
    def String workflow_command = "nextflow run ${workflow.manifest.name} -profile <docker/singularity/.../institute> --input samplesheet.csv --outdir <OUTDIR>"
    UTILS_NFVALIDATION_PLUGIN (
        help,
        workflow_command,
        pre_help_text,
        post_help_text,
        validate_params,
        "nextflow_schema.json"
    )

    //
    // Check config provided to the pipeline
    //
    UTILS_NFCORE_PIPELINE (
        nextflow_cli_args
    )
    //
    // Custom validation for pipeline parameters
    //
    validateInputParameters()

    //
    // Create channel from input file provided through params.input
    //
    Channel
        .fromSamplesheet("input")
        .map {
            meta, fastq_1, fastq_2 ->
                if (!fastq_2) {
                    return [ meta.id, meta + [ single_end:true ], [ fastq_1 ] ]
                } else {
                    return [ meta.id, meta + [ single_end:false ], [ fastq_1, fastq_2 ] ]
                }
        }
        .groupTuple()
        .map {
            validateInputSamplesheet(it)
        }
        .map {
            meta, fastqs ->
                return [ meta, fastqs.flatten() ]
        }
        .set { ch_samplesheet }

    emit:
    samplesheet = ch_samplesheet
    versions    = ch_versions
}

/*
========================================================================================
    SUBWORKFLOW FOR PIPELINE COMPLETION
========================================================================================
*/

workflow PIPELINE_COMPLETION {

    take:
    email           //  string: email address
    email_on_fail   //  string: email address sent on pipeline failure
    plaintext_email // boolean: Send plain-text email instead of HTML
    outdir          //    path: Path to output directory where results will be published
    monochrome_logs // boolean: Disable ANSI colour codes in log output
    hook_url        //  string: hook URL for notifications
    multiqc_report  //  string: Path to MultiQC report

    main:

    summary_params = paramsSummaryMap(workflow, parameters_schema: "nextflow_schema.json")

    //
    // Completion email and summary
    //
    workflow.onComplete {
        if (email || email_on_fail) {
            completionEmail(summary_params, email, email_on_fail, plaintext_email, outdir, monochrome_logs, multiqc_report.toList())
        }

        completionSummary(monochrome_logs)

        if (hook_url) {
            imNotification(summary_params, hook_url)
        }
    }
}

/*
========================================================================================
    FUNCTIONS
========================================================================================
*/
//
// Check and validate pipeline parameters
//
def validateInputParameters() {
    // El estudio filogenético parte de los ensamblados de Unicycler.
    if (params.phylogeny && params.skip_unicycler) {
        error("--phylogeny requiere los ensamblados de Unicycler: no puede combinarse con --skip_unicycler.")
    }

    // MASH_SCREEN necesita un sketch de referencia.
    if (params.phylogeny && !params.mash_reference) {
        error("--phylogeny requiere --mash_reference con la ruta al sketch de MASH (p. ej. refseq.genomes.k21s1000.msh).")
    }

    // Abricate y Staramr trabajan sobre los ensamblados.
    if (!params.skip_assemblyanalisis && params.skip_unicycler) {
        log.warn("--skip_unicycler está activo: se omiten Abricate y Staramr porque requieren ensamblados.")
    }

    // El tipado molecular trabaja sobre los ensamblados.
    if (!params.skip_mlst && params.skip_unicycler) {
        log.warn("--skip_unicycler está activo: se omite el tipado molecular (MLST, spa, SCCmec, agr).")
    }
}

//
// Validate channels from input samplesheet
//
def validateInputSamplesheet(input) {
    def (metas, fastqs) = input[1..2]

    // Check that multiple runs of the same sample are of the same datatype i.e. single-end / paired-end
    def endedness_ok = metas.collect{ it.single_end }.unique().size == 1
    if (!endedness_ok) {
        error("Please check input samplesheet -> Multiple runs of a sample must be of the same datatype i.e. single-end or paired-end: ${metas[0].id}")
    }

    return [ metas[0], fastqs ]
}

//
// Generate methods description for MultiQC
//
def toolCitationText() {
    def citation_text = [
            "Tools used in the workflow included:",
            "FastQC (Andrews 2010),",
            "fastp (Chen et al. 2018),",
            params.skip_unicycler ? "" : "Unicycler (Wick et al. 2017),",
            params.skip_unicycler ? "" : "QUAST (Gurevich et al. 2013),",
            params.skip_unicycler ? "" : "Prokka (Seemann 2014),",
            params.skip_mykrobe ? "" : "Mykrobe (Hunt et al. 2019),",
            params.skip_ariba ? "" : "ARIBA (Hunt et al. 2017),",
            params.skip_assemblyanalisis ? "" : "ABRicate (Seemann 2016),",
            params.skip_assemblyanalisis ? "" : "staramr (Bharat et al. 2022),",
            params.skip_mlst ? "" : "mlst (Seemann 2016),",
            params.skip_mlst ? "" : "spaTyper (Sanchez-Herrero et al. 2020),",
            params.skip_mlst ? "" : "staphopia-sccmec (Petit & Read 2018),",
            params.skip_mlst ? "" : "AgrVATE (Raghuram et al. 2022),",
            params.phylogeny ? "MASH (Ondov et al. 2016)," : "",
            params.phylogeny ? "Snippy (Seemann 2015)," : "",
            params.phylogeny ? "IQ-TREE (Minh et al. 2020)," : "",
            params.phylogeny ? "Mashtree (Katz et al. 2019)," : "",
            params.phylogeny && params.gubbins ? "Gubbins (Croucher et al. 2015)," : "",
            "MultiQC (Ewels et al. 2016)",
            "."
        ].findAll { it }.join(' ').trim()

    return citation_text
}

def toolBibliographyText() {
    def reference_text = [
            "<li>Andrews S, (2010) FastQC, URL: https://www.bioinformatics.babraham.ac.uk/projects/fastqc/.</li>",
            "<li>Chen S, Zhou Y, Chen Y, Gu J. (2018) fastp: an ultra-fast all-in-one FASTQ preprocessor. Bioinformatics, 34(17), i884-i890. doi: 10.1093/bioinformatics/bty560</li>",
            params.skip_unicycler ? "" : "<li>Wick RR, Judd LM, Gorrie CL, Holt KE. (2017) Unicycler: Resolving bacterial genome assemblies from short and long sequencing reads. PLoS Comput Biol, 13(6), e1005595. doi: 10.1371/journal.pcbi.1005595</li>",
            params.skip_unicycler ? "" : "<li>Gurevich A, Saveliev V, Vyahhi N, Tesler G. (2013) QUAST: quality assessment tool for genome assemblies. Bioinformatics, 29(8), 1072-1075. doi: 10.1093/bioinformatics/btt086</li>",
            params.skip_unicycler ? "" : "<li>Seemann T. (2014) Prokka: rapid prokaryotic genome annotation. Bioinformatics, 30(14), 2068-2069. doi: 10.1093/bioinformatics/btu153</li>",
            params.skip_mykrobe ? "" : "<li>Hunt M, Bradley P, Lapierre SG, et al. (2019) Antibiotic resistance prediction for Mycobacterium tuberculosis from genome sequence data with Mykrobe. Wellcome Open Res, 4, 191. doi: 10.12688/wellcomeopenres.15603.1</li>",
            params.skip_ariba ? "" : "<li>Hunt M, Mather AE, Sanchez-Buso L, et al. (2017) ARIBA: rapid antimicrobial resistance genotyping directly from sequencing reads. Microb Genom, 3(10), e000131. doi: 10.1099/mgen.0.000131</li>",
            params.skip_assemblyanalisis ? "" : "<li>Seemann T. (2016) ABRicate: mass screening of contigs for antimicrobial and virulence genes, URL: https://github.com/tseemann/abricate.</li>",
            params.skip_assemblyanalisis ? "" : "<li>Bharat A, Petkau A, Avery BP, et al. (2022) Correlation between phenotypic and in silico detection of antimicrobial resistance in Salmonella enterica in Canada using staramr. Microorganisms, 10(2), 292. doi: 10.3390/microorganisms10020292</li>",
            params.skip_mlst ? "" : "<li>Seemann T. (2016) mlst: scan contig files against PubMLST typing schemes, URL: https://github.com/tseemann/mlst.</li>",
            params.skip_mlst ? "" : "<li>Sanchez-Herrero JF, Sullivan MJ. (2020) spaTyper: Staphylococcal protein A (spa) characterization pipeline. doi: 10.5281/zenodo.4063625</li>",
            params.skip_mlst ? "" : "<li>Petit RA 3rd, Read TD. (2018) Staphylococcus aureus viewed from the perspective of 40,000+ genomes. PeerJ, 6, e5261. doi: 10.7717/peerj.5261</li>",
            params.skip_mlst ? "" : "<li>Raghuram V, Alexander AM, Loo HQ, et al. (2022) Species-wide phylogenomics of the Staphylococcus aureus Agr operon revealed convergent evolution of frameshift mutations. Microbiol Spectr, 10(1), e0133421. doi: 10.1128/spectrum.01334-21</li>",
            params.phylogeny ? "<li>Ondov BD, Treangen TJ, Melsted P, et al. (2016) Mash: fast genome and metagenome distance estimation using MinHash. Genome Biol, 17(1), 132. doi: 10.1186/s13059-016-0997-x</li>" : "",
            params.phylogeny ? "<li>Blin K. (2023) ncbi-genome-download, URL: https://github.com/kblin/ncbi-genome-download.</li>" : "",
            params.phylogeny ? "<li>Seemann T. (2015) Snippy: fast bacterial variant calling from NGS reads, URL: https://github.com/tseemann/snippy.</li>" : "",
            params.phylogeny ? "<li>Minh BQ, Schmidt HA, Chernomor O, et al. (2020) IQ-TREE 2: New models and efficient methods for phylogenetic inference in the genomic era. Mol Biol Evol, 37(5), 1530-1534. doi: 10.1093/molbev/msaa015</li>" : "",
            params.phylogeny ? "<li>Katz LS, Griswold T, Morrison SS, et al. (2019) Mashtree: a rapid comparison of whole genome sequence files. J Open Source Softw, 4(44), 1762. doi: 10.21105/joss.01762</li>" : "",
            params.phylogeny && params.gubbins ? "<li>Croucher NJ, Page AJ, Connor TR, et al. (2015) Rapid phylogenetic analysis of large samples of recombinant bacterial whole genome sequences using Gubbins. Nucleic Acids Res, 43(3), e15. doi: 10.1093/nar/gku1196</li>" : "",
            "<li>Ewels P, Magnusson M, Lundin S, Kaller M. (2016) MultiQC: summarize analysis results for multiple tools and samples in a single report. Bioinformatics, 32(19), 3047-3048. doi: 10.1093/bioinformatics/btw354</li>"
        ].findAll { it }.join(' ').trim()

    return reference_text
}

def methodsDescriptionText(mqc_methods_yaml) {
    // Convert  to a named map so can be used as with familar NXF ${workflow} variable syntax in the MultiQC YML file
    def meta = [:]
    meta.workflow = workflow.toMap()
    meta["manifest_map"] = workflow.manifest.toMap()

    // Pipeline DOI
    meta["doi_text"] = meta.manifest_map.doi ? "(doi: <a href=\'https://doi.org/${meta.manifest_map.doi}\'>${meta.manifest_map.doi}</a>)" : ""
    meta["nodoi_text"] = meta.manifest_map.doi ? "": "<li>If available, make sure to update the text to include the Zenodo DOI of version of the pipeline used. </li>"

    // Tool references
    meta["tool_citations"] = ""
    meta["tool_bibliography"] = ""

    meta["tool_citations"] = toolCitationText().replaceAll(", \\.", ".").replaceAll("\\. \\.", ".").replaceAll(", \\.", ".")
    meta["tool_bibliography"] = toolBibliographyText()


    def methods_text = mqc_methods_yaml.text

    def engine =  new groovy.text.SimpleTemplateEngine()
    def description_html = engine.createTemplate(methods_text).make(meta)

    return description_html.toString()
}
