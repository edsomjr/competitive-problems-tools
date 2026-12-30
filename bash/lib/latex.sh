#!/usr/bin/env bash
# Shared LaTeX generation helpers for gentex and genpdf.

[[ -n "${_CP_TOOLS_LATEX_SH:-}" ]] && return 0
readonly _CP_TOOLS_LATEX_SH=1

declare -grA CP_TOOLS_LATEX_LANGS=(
    [en_US]="english"
    [pt_BR]="portuguese"
)

latex_validate_language() {
    local lang="$1"
    [[ -n "${CP_TOOLS_LATEX_LANGS[$lang]+_}" ]]
}

# Format milliseconds as seconds with 1 decimal place (rounded, e.g. 1500 -> 1.5).
_latex_format_timelimit() {
    local ms="${1:-1000}"
    if [[ "$ms" =~ ^[0-9]+$ ]]; then
        local tenths=$(((ms + 50) / 100))
        printf '%d.%d\n' "$((tenths / 10))" "$((tenths % 10))"
    else
        LC_ALL=C awk -v v="$ms" 'BEGIN { printf "%.1f\n", v / 1000.0 }'
    fi
}

# Round a numeric value (possibly float) to the nearest integer.
_latex_round_int() {
    local val="${1:-256}"
    if [[ "$val" =~ ^[0-9]+$ ]]; then
        printf '%s\n' "$val"
    else
        LC_ALL=C awk -v v="$val" 'BEGIN { printf "%.0f\n", v }'
    fi
}

# List available LaTeX document classes from CP_TOOLS_CLASSES_DIR.
latex_list_classes() {
    local classes_dir="${CP_TOOLS_CLASSES_DIR}"

    if [[ ! -d "$classes_dir" ]]; then
        msg_failure "Directory '${classes_dir}' does not exist!"
        return "$CP_TOOLS_ERR_GENTEX_CLASSES_DIR"
    fi

    printf '\n'
    msg_header "    Class           Description"
    printf '\n'

    local file name first_line desc
    for file in "${classes_dir}"/*.cls; do
        [[ -f "$file" ]] || continue
        name="${file##*/}"
        name="${name%.cls}"
        [[ -z "$name" || "$name" == .* ]] && continue

        first_line=""
        IFS= read -r first_line < "$file" || true
        if [[ "$first_line" == *%* ]]; then
            desc="${first_line#*%}"
            # Trim leading/trailing whitespace.
            desc="${desc#"${desc%%[![:space:]]*}"}"
            desc="${desc%"${desc##*[![:space:]]}"}"
        else
            desc=""
        fi

        printf '    %-15s %s\n' "$name" "$desc"
    done

    printf '\n'
    return "$CP_TOOLS_OK"
}

# Emit LaTeX source for a problem tutorial to stdout.
# Usage: latex_generate_tutorial <doc_class> <lang_code> <include_author:0|1> <include_contest:0|1> <label>
latex_generate_tutorial() {
    local doc_class="$1"
    local lang_code="$2"
    local flag_author="$3"
    local flag_contest="$4"
    local label="$5"

    local babel_lang="${CP_TOOLS_LATEX_LANGS[$lang_code]}"
    local event author title cfg_contest cfg_author

    event="$(config_get '.problem.contest' '' "$CP_TOOLS_CONFIG_FILE")"
    author="$(config_get '.problem.author // .author.name' '' "$CP_TOOLS_CONFIG_FILE")"
    title="$(config_get ".problem.title[\"${lang_code}\"]" 'Título' "$CP_TOOLS_CONFIG_FILE")"

    cfg_contest="$(config_get_bool '.PDF.include_contest' 'false' "$CP_TOOLS_CONFIG_FILE")"
    cfg_author="$(config_get_bool '.PDF.include_author' 'false' "$CP_TOOLS_CONFIG_FILE")"

    if [[ $flag_contest -eq 0 || "$cfg_contest" != "true" ]]; then
        event=""
    fi

    if [[ $flag_author -eq 0 || "$cfg_author" != "true" ]]; then
        author=""
    fi

    cat <<EOF
\\documentclass[${babel_lang}]{${doc_class}}

\\usepackage{amsmath}
\\usepackage{tikz}

\\newcommand{\\Mod}[1]{\\ (\\mathrm{mod}\\ #1)}

\\begin{document}

\\header{${event}}{${author}}

\\begin{flushleft}
\\textbf{\\Large{${label}. ${title}}}
\\end{flushleft}

\\vspace{0.2in}

\\input{tex/${lang_code}/tutorial}

\\trailer{${event}}{${author}}

\\end{document}
EOF

    return "$CP_TOOLS_OK"
}

# Emit LaTeX source for a problem statement (generating sample I/O files) to stdout.
# Usage: latex_generate_problem <doc_class> <lang_code> <include_author:0|1> <include_contest:0|1> <label>
latex_generate_problem() {
    local doc_class="$1"
    local lang_code="$2"
    local flag_author="$3"
    local flag_contest="$4"
    local label="$5"

    local babel_lang="${CP_TOOLS_LATEX_LANGS[$lang_code]}"
    local event author title timelimit_ms timelimit memory_raw memory_limit
    local c1_size c2_size cfg_contest cfg_author

    event="$(config_get '.problem.contest' '' "$CP_TOOLS_CONFIG_FILE")"
    author="$(config_get '.problem.author // .author.name' '' "$CP_TOOLS_CONFIG_FILE")"
    title="$(config_get ".problem.title[\"${lang_code}\"]" 'Título' "$CP_TOOLS_CONFIG_FILE")"
    timelimit_ms="$(config_get '.problem.timelimit' '1000' "$CP_TOOLS_CONFIG_FILE")"
    memory_raw="$(config_get '.problem.memory_limit' '256' "$CP_TOOLS_CONFIG_FILE")"
    c1_size="$(config_get '.PDF.first_column_size' '6cm' "$CP_TOOLS_CONFIG_FILE")"
    c2_size="$(config_get '.PDF.second_column_size' '8cm' "$CP_TOOLS_CONFIG_FILE")"

    timelimit="$(_latex_format_timelimit "$timelimit_ms")"
    memory_limit="$(_latex_round_int "$memory_raw")"

    cfg_contest="$(config_get_bool '.PDF.include_contest' 'false' "$CP_TOOLS_CONFIG_FILE")"
    cfg_author="$(config_get_bool '.PDF.include_author' 'false' "$CP_TOOLS_CONFIG_FILE")"

    if [[ $flag_contest -eq 0 || "$cfg_contest" != "true" ]]; then
        event=""
    fi

    if [[ $flag_author -eq 0 || "$cfg_author" != "true" ]]; then
        author=""
    fi

    # Generate sample I/O files before emitting LaTeX so errors abort cleanly.
    local rc=0
    task_generate_io_files "samples" 1 "$CP_TOOLS_CONFIG_FILE" || rc=$?
    if [[ $rc -ne 0 ]]; then
        return "$rc"
    fi

    cat <<EOF
\\documentclass[${babel_lang}]{${doc_class}}

\\begin{document}

\\header{${event}}{${author}}

\\begin{problem}{${label}}{${title}}{${timelimit}}{${memory_limit}}

\\input{tex/${lang_code}/statement}

\\begin{probleminput}{tex/${lang_code}/input}
\\end{probleminput}

\\begin{problemoutput}{tex/${lang_code}/output}
\\end{problemoutput}

\\begin{samples}{${c1_size}}{${c2_size}}
EOF

    local pair infile outfile
    for pair in "${TASK_IO_FILES[@]}"; do
        infile="${pair%%$'\t'*}"
        outfile="${pair#*$'\t'}"
        printf '    \\iosample{%s}{%s}{%s}{%s}\n' "$c1_size" "$c2_size" "$infile" "$outfile"
    done

    cat <<EOF
\\end{samples}

\\begin{problemnotes}{tex/${lang_code}/notes}
\\end{problemnotes}

\\trailer{${event}}{${author}}

\\end{problem}
\\end{document}
EOF

    return "$CP_TOOLS_OK"
}

# Store last error trace from pdflatex execution.
CP_TOOLS_LATEX_ERROR=""

# Compile a .tex file into a PDF using pdflatex (run twice for references).
# Usage: latex_build_pdf <output_pdf_path> <input_tex_path>
latex_build_pdf() {
    local output_pdf="$1"
    local tex_file="$2"
    CP_TOOLS_LATEX_ERROR=""

    if ! command -v pdflatex >/dev/null 2>&1; then
        CP_TOOLS_LATEX_ERROR="'pdflatex' is required to generate PDFs but was not found in PATH."
        return "$CP_TOOLS_ERR_MISSING_DEPENDENCY"
    fi

    if [[ ! -f "$tex_file" ]]; then
        CP_TOOLS_LATEX_ERROR="LaTeX input file '${tex_file}' not found."
        return "$CP_TOOLS_ERR_GENPDF_BUILD"
    fi

    local out_dir
    out_dir="$(dirname "$output_pdf")"
    if ! fs_make_dir "$out_dir"; then
        CP_TOOLS_LATEX_ERROR="$CP_TOOLS_FS_ERROR"
        return "$CP_TOOLS_ERR_CREATE_DIR"
    fi

    local pass out=""
    local texinputs=".:${CP_TOOLS_CLASSES_DIR}:${TEXINPUTS:-}"

    for pass in 1 2; do
        if ! out="$(TEXINPUTS="$texinputs" pdflatex -interaction=nonstopmode -halt-on-error -output-directory="$out_dir" "$tex_file" 2>&1)"; then
            CP_TOOLS_LATEX_ERROR="$out"
            return "$CP_TOOLS_ERR_GENPDF_BUILD"
        fi
    done

    if [[ ! -f "$output_pdf" ]]; then
        CP_TOOLS_LATEX_ERROR="Expected PDF '${output_pdf}' was not created by pdflatex."
        return "$CP_TOOLS_ERR_GENPDF_BUILD"
    fi

    return "$CP_TOOLS_OK"
}
