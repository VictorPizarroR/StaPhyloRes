process ARIBA_GETREF {
    tag "$db_name"
    label 'process_low'

    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine == 'singularity' && !task.ext.singularity_pull_docker_container ?
        'https://depot.galaxyproject.org/singularity/ariba:2.14.6--py39h67e14b5_3':
        'biocontainers/ariba:2.14.6--py39h67e14b5_3' }"

    input:
    val(db_name)

    output:
    path("${db_name}.tar.gz"), emit: db
    path "versions.yml"            , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    """
    # Parchea la URL de VFDB en el paquete ariba: http -> https
    ARIBA_PKG_FILE=\$(python3 -c "import ariba, os; print(os.path.join(os.path.dirname(ariba.__file__), 'ref_genes_getter.py'))")
    sed -i "s|http://www.mgc.ac.cn|https://www.mgc.ac.cn|g" "\$ARIBA_PKG_FILE"

    # Download, format database, and tarball it
    ariba \\
        getref \\
        ${db_name} \\
        ${db_name}

    ariba \\
        prepareref \\
        -f ${db_name}.fa \\
        -m ${db_name}.tsv \\
        ${db_name}

    tar -zcvf ${db_name}.tar.gz ${db_name}/

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        ariba:  \$(echo \$(ariba version 2>&1) | sed 's/^.*ARIBA version: //;s/ .*\$//')
    END_VERSIONS
    """
}
